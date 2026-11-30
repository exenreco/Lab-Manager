fn main() {
    println!("cargo:rerun-if-changed=assets/app-icon.ico");
    #[cfg(windows)]
    {
        if std::env::var("CARGO_CFG_TARGET_ENV").as_deref() == Ok("gnu") {
            // Run windres with relative filenames: its GCC preprocessor otherwise
            // splits resource/include paths containing spaces on Windows.
            let out = std::path::PathBuf::from(std::env::var_os("OUT_DIR").expect("OUT_DIR"));
            std::fs::copy("assets/app-icon.ico", out.join("app-icon.ico")).expect("copy icon");
            std::fs::write(out.join("app-icon.rc"), "1 ICON \"app-icon.ico\"\n")
                .expect("write resource");
            let status = std::process::Command::new("windres")
                .current_dir(&out)
                .args([
                    "--use-temp-file",
                    "-O",
                    "coff",
                    "-i",
                    "app-icon.rc",
                    "-o",
                    "app-icon.o",
                ])
                .status()
                .expect("run windres");
            assert!(status.success(), "compile Windows icon resource");
            println!(
                "cargo:rustc-link-arg-bin=lab-manager={}",
                out.join("app-icon.o").display()
            );
        } else {
            winresource::WindowsResource::new()
                .set_icon("assets/app-icon.ico")
                .set("ProductName", "Lab Manager")
                .set("FileDescription", "Lab Manager")
                .compile()
                .expect("compile Windows icon resource");
        }
    }
}
