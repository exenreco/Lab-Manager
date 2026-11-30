use eframe::egui::{self, Color32, Rect};
use std::path::{Path, PathBuf};

const STEPS: &[(&str, &str, &str)] = &[
    (
        "search",
        "Find a device",
        "Type a name, IP address, group or tag in the highlighted search field.",
    ),
    (
        "view",
        "Switch your view",
        "Click the highlighted control to switch between list and grid views.",
    ),
    (
        "add",
        "Add a device",
        "Open Add Device to explore the form. Saving is optional; Cancel closes it. The guide never creates sample devices.",
    ),
    (
        "Monitoring",
        "Check device health",
        "Open Monitoring to view availability and performance for your saved devices. Configure collectors in the device settings.",
    ),
    (
        "Local shell",
        "Your local terminal",
        "Open Local shell when you want a terminal on this computer. SSH terminals are available from a saved device’s actions. The guide never runs commands for you.",
    ),
    (
        "Settings",
        "Backups and preferences",
        "Open Settings for updates, backups, mobile QR transfer, security, licenses and the privacy policy.",
    ),
    (
        "profile",
        "Your account",
        "Click your avatar to open your account menu. You can replay this guide from Help at any time.",
    ),
];

#[derive(Clone, Copy)]
struct Target {
    rect: Rect,
    activated: bool,
}
fn id(name: &str) -> egui::Id {
    egui::Id::new(("walkthrough_target", name))
}
pub fn begin_frame(ctx: &egui::Context) {
    ctx.data_mut(|d| {
        for (name, _, _) in STEPS {
            d.remove::<Target>(id(name));
        }
    });
}
pub fn target(ctx: &egui::Context, name: &str, rect: Rect, activated: bool) {
    ctx.data_mut(|d| d.insert_temp(id(name), Target { rect, activated }));
}

#[derive(Default)]
pub struct Tour {
    pub active: bool,
    pub step: usize,
    marker: Option<PathBuf>,
    exploring_add: bool,
    pub error: Option<String>,
}
impl Tour {
    pub fn load(&mut self, root: &Path) {
        self.marker = Some(root.join("walkthrough-v1.done"));
        self.active = self
            .marker
            .as_ref()
            .is_some_and(|p| std::fs::read(p).ok().as_deref() != Some(b"1"));
        self.step = 0;
        self.exploring_add = false;
        self.error = None;
    }
    pub fn start(&mut self) {
        self.step = 0;
        self.exploring_add = false;
        self.active = true;
    }
    pub fn next(&mut self) {
        if !self.active {
            return;
        }
        if self.step + 1 < STEPS.len() {
            self.step += 1;
        } else {
            self.finish();
        }
    }
    pub fn previous(&mut self) {
        self.step = self.step.saturating_sub(1);
    }
    fn finish(&mut self) {
        self.active = false;
        if let Some(path) = &self.marker
            && let Err(error) = path
                .parent()
                .map_or(Ok(()), std::fs::create_dir_all)
                .and_then(|()| std::fs::write(path, b"1"))
        {
            self.error = Some(format!(
                "Could not remember walkthrough completion: {error}"
            ));
        }
    }
    /// Call after normal controls so the highlighted control retains real input.
    pub fn show(&mut self, ctx: &egui::Context, sidebar_open: bool) {
        if !self.active {
            return;
        }
        let (name, title, description) = STEPS[self.step];
        let target = ctx.data(|d| d.get_temp::<Target>(id(name)));
        if self.step == 2 {
            if sidebar_open {
                self.exploring_add = true;
                return;
            }
            if self.exploring_add {
                self.exploring_add = false;
                self.next();
                ctx.request_repaint();
                return;
            }
        }
        if target.is_some_and(|t| t.activated) {
            self.next();
            ctx.request_repaint();
            return;
        }
        let body = lab_manager::frosted_modal::body_rect(ctx);
        let hole = target.map(|t| t.rect.expand(5.0));
        let cut = hole.unwrap_or(Rect::NOTHING).intersect(body);
        let masks = if cut.is_positive() {
            vec![
                Rect::from_min_max(body.min, egui::pos2(body.right(), cut.top())),
                Rect::from_min_max(egui::pos2(body.left(), cut.bottom()), body.max),
                Rect::from_min_max(
                    egui::pos2(body.left(), cut.top()),
                    egui::pos2(cut.left(), cut.bottom()),
                ),
                Rect::from_min_max(
                    egui::pos2(cut.right(), cut.top()),
                    egui::pos2(body.right(), cut.bottom()),
                ),
            ]
        } else {
            vec![body]
        };
        for (index, rect) in masks.into_iter().filter(|r| r.is_positive()).enumerate() {
            egui::Area::new(egui::Id::new(("tour_mask", index)))
                .order(egui::Order::Foreground)
                .fixed_pos(rect.min)
                .movable(false)
                .show(ctx, |ui| {
                    let (r, _) = ui.allocate_exact_size(rect.size(), egui::Sense::click_and_drag());
                    ui.painter()
                        .rect_filled(r, 0.0, Color32::from_black_alpha(165));
                });
        }
        if let Some(hole) = hole {
            ctx.layer_painter(egui::LayerId::new(
                egui::Order::Foreground,
                egui::Id::new("tour_outline"),
            ))
            .rect_stroke(
                hole,
                12.0,
                egui::Stroke::new(2.0_f32, Color32::from_rgb(73, 185, 128)),
                egui::StrokeKind::Outside,
            );
        }
        let width = 360.0_f32.min(body.width() - 32.0);
        let anchor = hole.unwrap_or(body);
        let x = (anchor.left() + 16.0).clamp(body.left() + 16.0, body.right() - width - 16.0);
        let y = if anchor.center().y < body.center().y {
            anchor.bottom() + 16.0
        } else {
            anchor.top() - 245.0
        };
        let coach = egui::Area::new(egui::Id::new("walkthrough_coach"))
            .order(egui::Order::Foreground)
            .fixed_pos(egui::pos2(
                x,
                y.clamp(
                    body.top() + 16.0,
                    (body.bottom() - 250.0).max(body.top() + 16.0),
                ),
            ))
            .movable(false)
            .show(ctx, |ui| {
                crate::design::card().show(ui, |ui| {
                    ui.set_width((width - 40.0).max(120.0));
                    ui.small(format!("Step {} of {}", self.step + 1, STEPS.len()));
                    ui.heading(title);
                    ui.label(description);
                    ui.add_space(8.0);
                    ui.horizontal(|ui| {
                        if guide_button(ui, "Previous", self.step > 0).clicked() {
                            self.previous();
                        }
                        if guide_button(
                            ui,
                            if self.step + 1 == STEPS.len() {
                                "Finish"
                            } else {
                                "Next"
                            },
                            true,
                        )
                        .clicked()
                        {
                            self.next();
                        }
                    });
                    if guide_button(ui, "Skip walkthrough", true).clicked() {
                        self.finish();
                    }
                });
            });
        ctx.move_to_top(coach.response.layer_id);
    }
}

fn guide_button(ui: &mut egui::Ui, label: &str, enabled: bool) -> egui::Response {
    let response = ui.add_enabled(enabled, egui::Button::new(label));
    #[cfg(test)]
    ui.ctx()
        .data_mut(|d| d.insert_temp(egui::Id::new(("walkthrough_button", label)), response.rect));
    if response.clicked() {
        ui.ctx().request_repaint();
    }
    response
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn coach_buttons_stay_above_masks_after_steps_change() {
        let ctx = egui::Context::default();
        let mut tour = Tour::default();
        tour.start();
        fn draw(ctx: &egui::Context, tour: &mut Tour, events: Vec<egui::Event>) {
            let _ = ctx.run(
                egui::RawInput {
                    screen_rect: Some(Rect::from_min_size(
                        egui::Pos2::ZERO,
                        egui::vec2(1100.0, 760.0),
                    )),
                    events,
                    ..Default::default()
                },
                |ctx| {
                    begin_frame(ctx);
                    let (name, _, _) = STEPS[tour.step];
                    let x = if tour.step == 0 { 88.0 } else { 740.0 };
                    target(
                        ctx,
                        name,
                        Rect::from_min_size(egui::pos2(x, 174.0), egui::vec2(100.0, 46.0)),
                        false,
                    );
                    ctx.move_to_top(egui::LayerId::new(
                        egui::Order::Foreground,
                        egui::Id::new(("tour_mask", 0_usize)),
                    ));
                    tour.show(ctx, false);
                },
            );
        }
        for label in ["Next", "Previous", "Next", "Skip walkthrough"] {
            draw(&ctx, &mut tour, vec![]);
            draw(&ctx, &mut tour, vec![]);
            let point = ctx
                .data(|d| d.get_temp::<Rect>(egui::Id::new(("walkthrough_button", label))))
                .unwrap()
                .center();
            for pressed in [true, false] {
                draw(
                    &ctx,
                    &mut tour,
                    vec![
                        egui::Event::PointerMoved(point),
                        egui::Event::PointerButton {
                            pos: point,
                            button: egui::PointerButton::Primary,
                            pressed,
                            modifiers: Default::default(),
                        },
                    ],
                );
            }
            match label {
                "Previous" => assert_eq!(tour.step, 0),
                "Skip walkthrough" => assert!(!tour.active),
                _ => assert_eq!(tour.step, 1),
            }
        }
    }
    #[test]
    fn real_control_click_advances_and_add_form_stays_interactive() {
        let ctx = egui::Context::default();
        let mut tour = Tour::default();
        tour.start();
        tour.next();
        let mut rect = Rect::NOTHING;
        let mut run = |events, sidebar_open| {
            let _ = ctx.run(
                egui::RawInput {
                    screen_rect: Some(Rect::from_min_size(
                        egui::Pos2::ZERO,
                        egui::vec2(900.0, 700.0),
                    )),
                    events,
                    ..Default::default()
                },
                |ctx| {
                    begin_frame(ctx);
                    egui::CentralPanel::default().show(ctx, |ui| {
                        ui.add_space(60.0);
                        let response = ui.button("Real view switch");
                        rect = response.rect;
                        target(ctx, "view", rect, response.clicked());
                    });
                    tour.show(ctx, sidebar_open);
                },
            );
            (tour.step, rect)
        };
        run(vec![], false);
        let (_, button) = run(vec![], false);
        let point = button.center();
        let click = |pressed| egui::Event::PointerButton {
            pos: point,
            button: egui::PointerButton::Primary,
            pressed,
            modifiers: Default::default(),
        };
        run(vec![egui::Event::PointerMoved(point), click(true)], false);
        assert_eq!(run(vec![click(false)], false).0, 2);
        assert_eq!(run(vec![], true).0, 2);
        assert_eq!(run(vec![], false).0, 3);
    }

    #[test]
    fn completion_is_account_local_and_navigation_has_boundaries() {
        let root = std::env::temp_dir().join(format!(
            "lab-tour-{}-{}",
            std::process::id(),
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .unwrap()
                .as_nanos()
        ));
        let a = root.join("a");
        let b = root.join("b");
        std::fs::create_dir_all(&a).unwrap();
        std::fs::create_dir_all(&b).unwrap();
        let mut tour = Tour::default();
        tour.load(&a);
        assert!(tour.active);
        tour.previous();
        assert_eq!(tour.step, 0);
        for _ in 0..STEPS.len() {
            tour.next();
        }
        assert!(!tour.active);
        tour.load(&a);
        assert!(!tour.active);
        tour.start();
        assert!(tour.active);
        assert_eq!(tour.step, 0);
        tour.load(&b);
        assert!(tour.active);
        std::fs::remove_dir_all(root).unwrap();
    }
}
