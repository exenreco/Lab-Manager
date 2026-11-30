fn main() {
    let source = std::fs::read("assets/app-icon.svg").expect("brand SVG");
    let tree = resvg::usvg::Tree::from_data(&source, &Default::default()).expect("valid SVG");
    let mut pixels = resvg::tiny_skia::Pixmap::new(1024, 1024).expect("image");
    resvg::render(
        &tree,
        resvg::tiny_skia::Transform::identity(),
        &mut pixels.as_mut(),
    );
    pixels.save_png("assets/app-icon.png").expect("save PNG");
}
