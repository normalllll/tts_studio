use std::{env, path::PathBuf};

// The Jianying injector is an independent Visual Studio project. Cargo never
// compiles its C++; it only links the prebuilt host library and embeds the DLL.
// Without those artifacts the crate still builds and the injector API reports
// that it is unavailable.
fn main() {
    println!("cargo:rerun-if-changed=build.rs");
    println!("cargo:rerun-if-env-changed=JIANYING_NATIVE_DIR");
    if env::var("TARGET").as_deref() != Ok("x86_64-pc-windows-msvc") {
        return;
    }
    let root = PathBuf::from(env::var_os("CARGO_MANIFEST_DIR").expect("Cargo manifest directory"));
    let directory = env::var_os("JIANYING_NATIVE_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|| root.join("../../../JianyingTtsBridge/build/native/x64/Release"));
    let directory = if directory.is_absolute() {
        directory
    } else {
        root.join(directory)
    };
    let files =
        ["JianyingTtsBridge.dll", "JianyingPluginHost.lib"].map(|name| directory.join(name));
    for file in &files {
        println!("cargo:rerun-if-changed={}", file.display());
    }
    if let Some(missing) = files.iter().find(|file| !file.is_file()) {
        println!(
            "cargo:warning=Jianying injector disabled: missing {}. Build JianyingTtsBridge with build.ps1 or set JIANYING_NATIVE_DIR.",
            missing.display()
        );
        return;
    }
    println!("cargo:rustc-cfg=jianying_injector");
    println!("cargo:rustc-link-search=native={}", directory.display());
    println!("cargo:rustc-link-lib=static=JianyingPluginHost");
    println!("cargo:rustc-link-lib=user32");
    println!("cargo:rustc-env=JIANYING_PLUGIN_DLL={}", files[0].display());
}
