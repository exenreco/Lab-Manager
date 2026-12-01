//! A transparent launch window; progress advances only after real startup work.
use crate::{LabManager, design};
use eframe::egui::{self, Color32, FontId, Pos2, Rect, Vec2};
use std::{
    sync::mpsc,
    time::{Duration, Instant},
};

const GREEN: Color32 = Color32::from_rgb(73, 185, 128);
const STEPS: usize = 4;

enum Event {
    Artwork(egui::ColorImage),
    Completed(usize, &'static str),
    Ready(Box<LabManager>),
    Failed(String),
}

pub struct DesktopApp {
    events: mpsc::Receiver<Event>,
    artwork: Option<egui::TextureHandle>,
    completed: usize,
    label: &'static str,
    ready: Option<Box<LabManager>>,
    app: Option<Box<LabManager>>,
    error: Option<String>,
    started: Instant,
    preview: bool,
}

impl DesktopApp {
    pub fn new(ctx: &egui::Context) -> Self {
        design::configure(ctx);
        let (tx, events) = mpsc::channel();
        let repaint = ctx.clone();
        std::thread::spawn(move || {
            let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
                let decoded =
                    image::load_from_memory(include_bytes!("../assets/splash-artwork.png"))
                        .map_err(|error| format!("Cannot load startup artwork: {error}"))?
                        .into_rgba8();
                let size = [decoded.width() as usize, decoded.height() as usize];
                let _ = tx.send(Event::Artwork(egui::ColorImage::from_rgba_unmultiplied(
                    size,
                    decoded.as_raw(),
                )));
                let _ = tx.send(Event::Completed(1, "Artwork ready"));
                repaint.request_repaint();
                let mut app = Box::new(LabManager::new());
                let _ = tx.send(Event::Completed(2, "Local account loaded"));
                repaint.request_repaint();
                app.load_signed_in_inventory();
                let _ = tx.send(Event::Completed(3, "Workspace restored"));
                repaint.request_repaint();
                let _ = tx.send(Event::Ready(app));
                Ok::<_, String>(())
            }));
            match result {
                Ok(Ok(())) => (),
                Ok(Err(error)) => {
                    let _ = tx.send(Event::Failed(error));
                }
                Err(_) => {
                    let _ = tx.send(Event::Failed(
                        "Startup could not finish. Close Lab Manager and try again.".into(),
                    ));
                }
            }
            repaint.request_repaint();
        });
        Self {
            events,
            artwork: None,
            completed: 0,
            label: "Preparing your workspace…",
            ready: None,
            app: None,
            error: None,
            started: Instant::now(),
            preview: std::env::args().any(|arg| arg == "--splash-preview"),
        }
    }

    fn enter_workspace(&mut self, ctx: &egui::Context) {
        self.app = self.ready.take();
        self.artwork = None;
        ctx.send_viewport_cmd(egui::ViewportCommand::Resizable(true));
        ctx.send_viewport_cmd(egui::ViewportCommand::MinInnerSize(Vec2::new(760.0, 540.0)));
        ctx.send_viewport_cmd(egui::ViewportCommand::InnerSize(Vec2::new(1100.0, 760.0)));
        // Preserve the splash's center as the full workspace opens.
        if let Some(rect) = ctx.input(|i| i.viewport().outer_rect) {
            ctx.send_viewport_cmd(egui::ViewportCommand::OuterPosition(
                rect.center() - Vec2::new(550.0, 380.0),
            ));
        }
        ctx.request_repaint();
    }

    fn poll_startup(&mut self, ctx: &egui::Context) {
        // Consume at most one startup event per frame so completed stages are
        // actually rendered, even when disk reads finish faster than a frame.
        match self.events.try_recv() {
            Ok(Event::Artwork(image)) => {
                self.artwork =
                    Some(ctx.load_texture("startup-artwork", image, egui::TextureOptions::LINEAR));
            }
            Ok(Event::Completed(step, label)) => {
                self.completed = step;
                self.label = label;
            }
            Ok(Event::Ready(app)) => {
                self.ready = Some(app);
                self.completed = STEPS;
                self.label = "Ready to connect";
            }
            Ok(Event::Failed(error)) => self.error = Some(error),
            Err(mpsc::TryRecvError::Disconnected)
                if self.ready.is_none() && self.error.is_none() =>
            {
                self.error = Some("Startup worker stopped unexpectedly.".into());
            }
            Err(_) => (),
        }
    }

    fn splash(&mut self, ctx: &egui::Context) {
        egui::CentralPanel::default()
            .frame(egui::Frame::NONE)
            .show(ctx, |ui| {
                let bounds = ui.max_rect();
                let scale = (bounds.width() / 880.0).min(bounds.height() / 540.0);
                let origin = bounds.center() - Vec2::new(440.0, 270.0) * scale;
                let point = |x, y| origin + Vec2::new(x, y) * scale;
                let rect = |x, y, w, h| Rect::from_min_size(point(x, y), Vec2::new(w, h) * scale);
                let drag = ui.interact(bounds, ui.id().with("splash-drag"), egui::Sense::drag());
                if drag.drag_started() {
                    ctx.send_viewport_cmd(egui::ViewportCommand::StartDrag);
                }
                let p = ui.painter();
                // A single joined card: only its outer corners are rounded.
                // The native window remains transparent outside those corners.
                p.rect_filled(
                    rect(0.0, 0.0, 374.0, 540.0),
                    egui::CornerRadius {
                        nw: 22,
                        sw: 22,
                        ne: 0,
                        se: 0,
                    },
                    Color32::BLACK,
                );
                p.rect_filled(
                    rect(374.0, 0.0, 506.0, 540.0),
                    egui::CornerRadius {
                        nw: 0,
                        sw: 0,
                        ne: 22,
                        se: 22,
                    },
                    Color32::from_gray(223),
                );
                if let Some(texture) = &self.artwork {
                    let art = rect(392.0, 24.0, 470.0, 492.0);
                    let size = texture.size_vec2();
                    let factor = (art.width() / size.x).min(art.height() / size.y);
                    p.image(
                        texture.id(),
                        Rect::from_center_size(art.center(), size * factor),
                        Rect::from_min_max(Pos2::ZERO, egui::pos2(1.0, 1.0)),
                        Color32::WHITE,
                    );
                }
                lab_manager::svg_icons::paint(p, rect(36.0, 54.0, 44.0, 44.0), "app-logo", None);
                let text = |x, y, label: &str, size, color| {
                    p.text(
                        point(x, y),
                        egui::Align2::LEFT_TOP,
                        label,
                        FontId::proportional(size * scale),
                        color,
                    );
                };
                text(94.0, 60.0, "Lab Manager", 30.0, Color32::WHITE);
                text(
                    36.0,
                    250.0,
                    "Your lab. Connected.",
                    17.0,
                    Color32::from_gray(218),
                );
                text(
                    36.0,
                    279.0,
                    "Devices, monitoring, and a little peace of mind.",
                    12.0,
                    Color32::from_gray(155),
                );
                text(
                    36.0,
                    464.0,
                    self.error.as_deref().unwrap_or(self.label),
                    12.0,
                    Color32::from_gray(205),
                );
                let progress = progress(self.completed);
                let track = rect(36.0, 498.0, 302.0, 6.0);
                p.rect_filled(track, 3.0, Color32::from_gray(54));
                if progress > 0.0 {
                    p.rect_filled(
                        Rect::from_min_size(
                            track.min,
                            Vec2::new(track.width() * progress, track.height()),
                        ),
                        3.0,
                        GREEN,
                    );
                }
                text(
                    36.0,
                    516.0,
                    &format!("{}%", (progress * 100.0).round() as u32),
                    11.0,
                    GREEN,
                );
                text(
                    36.0,
                    422.0,
                    concat!("VERSION ", env!("CARGO_PKG_VERSION"), "  ·  APACHE 2.0"),
                    10.0,
                    Color32::from_gray(130),
                );
                let close = rect(336.0, 12.0, 28.0, 28.0);
                let response = ui
                    .interact(close, ui.id().with("splash-close"), egui::Sense::click())
                    .on_hover_text("Close Lab Manager");
                lab_manager::svg_icons::paint(
                    ui.painter(),
                    close.shrink(7.0 * scale),
                    "x",
                    Some(if response.hovered() {
                        Color32::LIGHT_RED
                    } else {
                        Color32::from_gray(150)
                    }),
                );
                if response.clicked() {
                    ctx.send_viewport_cmd(egui::ViewportCommand::Close);
                }
                if self.preview
                    && self.ready.is_some()
                    && ui
                        .put(
                            rect(156.0, 366.0, 182.0, 30.0),
                            egui::Button::new("Open workspace"),
                        )
                        .clicked()
                {
                    self.enter_workspace(ctx);
                }
            });
    }
}

fn progress(completed: usize) -> f32 {
    completed.min(STEPS) as f32 / STEPS as f32
}

impl eframe::App for DesktopApp {
    fn clear_color(&self, visuals: &egui::Visuals) -> [f32; 4] {
        self.app
            .as_ref()
            .map_or([0.0; 4], |app| app.clear_color(visuals))
    }
    fn update(&mut self, ctx: &egui::Context, frame: &mut eframe::Frame) {
        if let Some(app) = self.app.as_mut() {
            app.update(ctx, frame);
            return;
        }
        self.poll_startup(ctx);
        self.splash(ctx);
        // A short minimum display keeps fast starts readable. The completed
        // bar stays at 100%; elapsed time never advances startup progress.
        if self.ready.is_some()
            && !self.preview
            && self.started.elapsed() >= Duration::from_millis(1200)
        {
            self.enter_workspace(ctx);
        }
        if self.error.is_none() && (!self.preview || self.ready.is_none()) {
            ctx.request_repaint_after(Duration::from_millis(16));
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn waiting_and_worker_failure_never_claim_startup_is_complete() {
        let (tx, events) = mpsc::channel();
        let mut splash = DesktopApp {
            events,
            artwork: None,
            completed: 0,
            label: "Starting",
            ready: None,
            app: None,
            error: None,
            started: Instant::now() - Duration::from_secs(60),
            preview: false,
        };
        let ctx = egui::Context::default();
        splash.poll_startup(&ctx);
        assert_eq!(progress(splash.completed), 0.0);
        tx.send(Event::Completed(2, "Account loaded")).unwrap();
        splash.poll_startup(&ctx);
        assert_eq!(progress(splash.completed), 0.5);
        splash.poll_startup(&ctx);
        assert_eq!(progress(splash.completed), 0.5);
        assert!(splash.ready.is_none());
        drop(tx);
        splash.poll_startup(&ctx);
        assert!(splash.error.is_some());
        assert_eq!(progress(splash.completed), 0.5);
        assert!(splash.app.is_none());
    }
    #[test]
    fn artwork_has_real_transparency_and_visible_content() {
        let image = image::load_from_memory(include_bytes!("../assets/splash-artwork.png"))
            .unwrap()
            .into_rgba8();
        assert!(image.pixels().any(|pixel| pixel[3] == 0));
        assert!(image.pixels().any(|pixel| pixel[3] > 200));
        for corner in [
            (0, 0),
            (image.width() - 1, 0),
            (0, image.height() - 1),
            (image.width() - 1, image.height() - 1),
        ] {
            assert_eq!(image.get_pixel(corner.0, corner.1)[3], 0);
        }
    }
}
