use crate::design;
use eframe::egui::{self, Color32, RichText};
#[cfg(target_os = "macos")]
use serde::Deserialize;
#[cfg(target_os = "macos")]
use std::ffi::{CStr, c_char, c_void};
use std::{
    sync::mpsc::{self, Receiver, Sender},
    time::{Duration, Instant},
};

#[cfg(windows)]
#[path = "go_pro_windows.rs"]
mod microsoft;

#[cfg(windows)]
const STORE: &str = "Microsoft Store";
#[cfg(target_os = "macos")]
const STORE: &str = "App Store";

#[cfg(target_os = "macos")]
#[link(name = "lab_manager_storekit", kind = "static")]
unsafe extern "C" {
    fn lab_manager_go_pro(
        action: u8,
        context: *mut c_void,
        reply: unsafe extern "C" fn(*mut c_void, *const c_char),
    );
    fn lab_manager_finish_go_pro();
}

#[derive(Clone, Copy, PartialEq)]
#[repr(u8)]
enum Action {
    Refresh,
    Buy,
    Restore,
}

#[cfg_attr(target_os = "macos", derive(Deserialize))]
struct Snapshot {
    owned: Option<bool>,
    price: Option<String>,
    status: String,
    #[cfg_attr(target_os = "macos", serde(rename = "storeAvailable"))]
    store_available: bool,
    #[cfg(windows)]
    store_id: Option<windows::core::HSTRING>,
}

struct Reply {
    sender: Sender<Option<Snapshot>>,
    ctx: egui::Context,
}

#[cfg(target_os = "macos")]
unsafe extern "C" fn receive_reply(context: *mut c_void, json: *const c_char) {
    // Swift invokes this callback once. The reply string is borrowed for this call.
    let reply = unsafe { Box::from_raw(context.cast::<Reply>()) };
    let json = unsafe { CStr::from_ptr(json) };
    let _ = reply
        .sender
        .send(serde_json::from_slice(json.to_bytes()).ok());
    reply.ctx.request_repaint();
}

#[derive(Default)]
pub struct GoPro {
    pub owned: bool,
    price: Option<String>,
    status: Option<String>,
    store_available: bool,
    pending: Option<(Action, Receiver<Option<Snapshot>>)>,
    last_check: Option<Instant>,
    #[cfg(windows)]
    microsoft: microsoft::Store,
}

impl GoPro {
    #[cfg(windows)]
    pub fn set_window(&mut self, frame: &eframe::Frame) {
        self.microsoft.set_window(frame);
    }

    fn start(&mut self, ctx: &egui::Context, action: Action) {
        if self.pending.is_some() {
            return;
        }
        let (sender, receiver) = mpsc::channel();
        self.pending = Some((action, receiver));
        let reply = Reply {
            sender,
            ctx: ctx.clone(),
        };
        #[cfg(target_os = "macos")]
        {
            // Swift owns the reply pointer until receive_reply takes it back.
            unsafe {
                lab_manager_go_pro(
                    action as u8,
                    Box::into_raw(Box::new(reply)).cast(),
                    receive_reply,
                );
            }
        }
        #[cfg(windows)]
        self.microsoft.start(action, reply);
    }

    pub fn tick(&mut self, ctx: &egui::Context) {
        if let Some((action, receiver)) = &self.pending {
            match receiver.try_recv() {
                Ok(Some(snapshot)) => {
                    self.store_available = snapshot.store_available;
                    if let Some(owned) = snapshot.owned {
                        self.owned = owned;
                        #[cfg(target_os = "macos")]
                        if owned {
                            unsafe { lab_manager_finish_go_pro() };
                        }
                    }
                    if *action != Action::Restore {
                        self.price = snapshot.price;
                        #[cfg(windows)]
                        self.microsoft.set_product(snapshot.store_id);
                    }
                    self.status = Some(snapshot.status);
                }
                Err(mpsc::TryRecvError::Empty) => return,
                _ => self.status = Some(format!("Could not check the {STORE}. Try again.")),
            }
            self.pending = None;
            self.last_check = Some(Instant::now());
        }

        let interval = Duration::from_secs(60);
        let remaining = self.last_check.map_or(Duration::ZERO, |last| {
            interval.saturating_sub(last.elapsed())
        });
        if remaining.is_zero() {
            self.start(ctx, Action::Refresh);
        } else {
            ctx.request_repaint_after(remaining);
        }
    }

    pub fn show(&mut self, ui: &mut egui::Ui) {
        design::settings_heading(
            ui,
            if self.owned {
                "Go Pro active"
            } else {
                "Go Pro"
            },
            "shield",
        );
        ui.add_space(10.0);
        ui.label(format!(
            "The free plan includes {} devices. Go Pro unlocks unlimited devices.",
            crate::FREE_DEVICE_LIMIT
        ));
        ui.add_space(12.0);
        let status = match self.pending.as_ref().map(|(action, _)| *action) {
            Some(Action::Refresh) => format!("Checking the {STORE}…"),
            Some(Action::Buy) => format!("Complete your purchase in the {STORE}…"),
            Some(Action::Restore) => "Restoring purchases…".into(),
            None => self
                .status
                .clone()
                .unwrap_or_else(|| format!("Connect to the {STORE} to check Go Pro.")),
        };
        ui.label(RichText::new(status).size(12.0));
        ui.add_space(16.0);
        ui.horizontal_wrapped(|ui| {
            let idle = self.pending.is_none();
            if !self.owned {
                let label = self.price.as_ref().map_or_else(
                    || "Go Pro · $9.99 USD".to_owned(),
                    |price| format!("Go Pro · {price}"),
                );
                if ui
                    .add_enabled(
                        idle && self.price.is_some(),
                        egui::Button::new(RichText::new(label).color(design::BLACK))
                            .fill(Color32::from_rgb(73, 185, 128))
                            .corner_radius(24.0),
                    )
                    .clicked()
                {
                    self.start(ui.ctx(), Action::Buy);
                }
            }
            if ui
                .add_enabled(
                    idle && self.store_available,
                    egui::Button::new("Restore purchases"),
                )
                .clicked()
            {
                self.start(ui.ctx(), Action::Restore);
            }
            if ui
                .add_enabled(idle, egui::Button::new("Check store").frame(false))
                .clicked()
            {
                self.start(ui.ctx(), Action::Refresh);
            }
        });
    }
}
