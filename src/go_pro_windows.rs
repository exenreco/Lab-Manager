use super::{Action, Reply, Snapshot};
use raw_window_handle::{HasWindowHandle, RawWindowHandle};
use windows::{
    Services::Store::{StoreContext, StorePurchaseStatus},
    Win32::{
        Foundation::{ERROR_INSUFFICIENT_BUFFER, HWND},
        Storage::Packaging::Appx::GetCurrentPackageFullName,
        System::WinRT::{
            RO_INIT_MULTITHREADED, RO_INIT_SINGLETHREADED, RO_INIT_TYPE, RoInitialize,
            RoUninitialize,
        },
        UI::Shell::IInitializeWithWindow,
    },
    core::{HSTRING, Interface, Result},
};
use windows_collections::IIterable;

// This is the Partner Center product ID. Microsoft supplies the separate Store ID.
const PRODUCT_ID: &str = "go_pro";

#[derive(Default)]
pub(super) struct Store {
    window: Option<std::num::NonZeroIsize>,
    product: Option<HSTRING>,
}

impl Store {
    pub(super) fn set_window(&mut self, frame: &eframe::Frame) {
        self.window = frame
            .window_handle()
            .ok()
            .and_then(|handle| match handle.as_raw() {
                RawWindowHandle::Win32(window) => Some(window.hwnd),
                _ => None,
            });
    }

    pub(super) fn set_product(&mut self, product: Option<HSTRING>) {
        self.product = product;
    }

    pub(super) fn start(&self, action: Action, reply: Reply) {
        if action == Action::Buy {
            let Some((window, product)) = self.window.zip(self.product.as_ref()) else {
                send(
                    reply,
                    snapshot("Go Pro is unavailable. Check the store and try again."),
                );
                return;
            };
            let purchase = (|| {
                let _apartment = Apartment::new(RO_INIT_SINGLETHREADED)?;
                let store = StoreContext::GetDefault()?;
                unsafe {
                    store
                        .cast::<IInitializeWithWindow>()?
                        .Initialize(HWND(window.get() as *mut _))?
                };
                let purchase = store.RequestPurchaseAsync(product)?;
                Ok::<_, windows::core::Error>((store, purchase))
            })();
            match purchase {
                Ok((store, purchase)) => {
                    std::thread::spawn(move || {
                        let result = (|| {
                            let _apartment = Apartment::new(RO_INIT_MULTITHREADED)?;
                            let status = purchase.get()?.Status()?;
                            let mut state = lookup(&store, Action::Refresh);
                            if status == StorePurchaseStatus::Succeeded
                                || status == StorePurchaseStatus::AlreadyPurchased
                            {
                                for _ in 0..3 {
                                    if state.owned == Some(true) {
                                        break;
                                    }
                                    std::thread::sleep(std::time::Duration::from_secs(1));
                                    state.owned = ownership(&store).ok();
                                }
                                if state.owned == Some(true) {
                                    state.status = "Go Pro is active.".into();
                                } else {
                                    state.status = "Purchase reported by Microsoft Store. Check the store to verify your license.".into();
                                }
                            } else if status == StorePurchaseStatus::NotPurchased {
                                state.status = "Purchase was not completed.".into();
                            } else {
                                state.status = "The purchase could not complete. Try again.".into();
                            }
                            Ok::<_, windows::core::Error>(state)
                        })();
                        send(reply, result.unwrap_or_else(|_| purchase_error()));
                    });
                }
                Err(_) => send(reply, purchase_error()),
            }
            return;
        }

        std::thread::spawn(move || {
            let mut size = 0;
            if unsafe { GetCurrentPackageFullName(&mut size, None) } != ERROR_INSUFFICIENT_BUFFER {
                send(
                    reply,
                    snapshot("Go Pro purchases and restores require the Microsoft Store build."),
                );
                return;
            }
            let result = (|| {
                let _apartment = Apartment::new(RO_INIT_MULTITHREADED)?;
                Ok::<_, windows::core::Error>(lookup(&StoreContext::GetDefault()?, action))
            })();
            send(
                reply,
                result.unwrap_or_else(|_| {
                    snapshot("Could not connect to the Microsoft Store. Try again.")
                }),
            );
        });
    }
}

struct Apartment;

impl Apartment {
    fn new(kind: RO_INIT_TYPE) -> Result<Self> {
        unsafe { RoInitialize(kind)? };
        Ok(Self)
    }
}

impl Drop for Apartment {
    fn drop(&mut self) {
        unsafe { RoUninitialize() };
    }
}

fn send(reply: Reply, state: Snapshot) {
    let _ = reply.sender.send(Some(state));
    reply.ctx.request_repaint();
}

fn snapshot(status: &str) -> Snapshot {
    Snapshot {
        owned: None,
        price: None,
        status: status.into(),
        store_available: false,
        store_id: None,
    }
}

fn purchase_error() -> Snapshot {
    let mut state = snapshot(
        "The Microsoft Store could not complete the purchase. Check the store and try again.",
    );
    state.store_available = true;
    state
}

fn ownership(store: &StoreContext) -> Result<bool> {
    for entry in store.GetAppLicenseAsync()?.get()?.AddOnLicenses()? {
        let license = entry.Value()?;
        if license.InAppOfferToken()? == PRODUCT_ID && license.IsActive()? {
            return Ok(true);
        }
    }
    Ok(false)
}

fn lookup(store: &StoreContext, action: Action) -> Snapshot {
    let mut state = snapshot("Could not check your Microsoft Store license. Try again.");
    state.store_available = true;
    state.owned = ownership(store).ok();
    let Some(owned) = state.owned else {
        return state;
    };
    if owned {
        state.status = if action == Action::Restore {
            "Go Pro restored."
        } else {
            "Go Pro is active."
        }
        .into();
        return state;
    }
    if action == Action::Restore {
        state.status = "No Go Pro purchase was found for this Microsoft account.".into();
        return state;
    }

    let product = (|| {
        let kinds = IIterable::from(vec![HSTRING::from("Durable")]);
        let result = store.GetAssociatedStoreProductsAsync(&kinds)?.get()?;
        result.ExtendedError()?.ok()?;
        for entry in result.Products()? {
            let product = entry.Value()?;
            if product.InAppOfferToken()? == PRODUCT_ID {
                return Ok(Some((
                    product.StoreId()?,
                    product.Price()?.FormattedPrice()?,
                )));
            }
        }
        Ok::<_, windows::core::Error>(None)
    })();
    match product {
        Ok(Some((id, price))) => {
            state.store_id = Some(id);
            state.price = Some(price.to_string_lossy());
            state.status = "One-time purchase.".into();
        }
        Ok(None) => state.status = "Go Pro is unavailable in this storefront.".into(),
        Err(_) => {
            state.status = "Could not load Go Pro from the Microsoft Store. Try again.".into()
        }
    }
    state
}
