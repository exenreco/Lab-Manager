fn main() {
    let args: Vec<String> = std::env::args().collect();
    let input = args
        .get(1)
        .map(String::as_str)
        .unwrap_or("assets/app-icon.svg");
    let output = args
        .get(2)
        .map(String::as_str)
        .unwrap_or("assets/app-icon.png");
    let source = std::fs::read(input).expect("SVG source");
    let tree = resvg::usvg::Tree::from_data(&source, &Default::default()).expect("valid SVG");
    let size = tree.size().to_int_size();
    let mut pixels = resvg::tiny_skia::Pixmap::new(size.width(), size.height()).expect("image");
    resvg::render(
        &tree,
        resvg::tiny_skia::Transform::identity(),
        &mut pixels.as_mut(),
    );
    pixels.save_png(output).expect("save PNG");
}
