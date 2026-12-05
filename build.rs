fn main() {
    println!("cargo:rerun-if-changed=assets/app-icon.ico");
    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("macos") {
        build_storekit();
    }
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

fn build_storekit() {
    use std::{path::PathBuf, process::Command};

    println!("cargo:rerun-if-changed=native/macos/GoPro.swift");
    let out = PathBuf::from(std::env::var_os("OUT_DIR").expect("OUT_DIR"));
    let arch = match std::env::var("CARGO_CFG_TARGET_ARCH").as_deref() {
        Ok("aarch64") => "arm64",
        Ok("x86_64") => "x86_64",
        _ => panic!("unsupported macOS architecture"),
    };
    let swift = Command::new("xcrun")
        .args(["--find", "swiftc"])
        .output()
        .expect("locate Swift compiler");
    assert!(swift.status.success(), "Xcode Swift compiler is required");
    let swift = String::from_utf8(swift.stdout).expect("Swift compiler path");
    let swift = PathBuf::from(swift.trim());
    let runtime = swift.parent().unwrap().join("../lib/swift/macosx");
    let sdk = Command::new("xcrun")
        .args(["--sdk", "macosx", "--show-sdk-path"])
        .output()
        .expect("locate macOS SDK");
    assert!(sdk.status.success(), "macOS SDK is required");
    let sdk = String::from_utf8(sdk.stdout).expect("macOS SDK path");
    let status = Command::new(&swift)
        .args(["-sdk", sdk.trim(), "-module-cache-path"])
        .arg(out.join("swift-module-cache"))
        .args([
            "-target",
            &format!("{arch}-apple-macosx12.0"),
            "-O",
            "-emit-library",
            "-static",
            "-module-name",
            "LabManagerStoreKit",
            "native/macos/GoPro.swift",
            "-o",
        ])
        .arg(out.join("liblab_manager_storekit.a"))
        .status()
        .expect("compile StoreKit bridge");
    assert!(status.success(), "compile StoreKit bridge");
    println!("cargo:rustc-link-search=native={}", out.display());
    println!("cargo:rustc-link-search=native={}", runtime.display());
    println!("cargo:rustc-link-arg-bin=lab-manager=-Wl,-rpath,/usr/lib/swift");
}
