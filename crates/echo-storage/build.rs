//! Build script enforcing strict symbol hiding for `libecho_storage` cdylib so zero
//! `sqlite3_*` symbols leak into the host process (preventing system `libsqlite3.so` collision).

use std::env;
use std::path::PathBuf;

fn main() {
    println!("cargo:rerun-if-changed=echo_storage.map");
    let target_os = env::var("CARGO_CFG_TARGET_OS").unwrap_or_default();
    if target_os == "linux" || target_os == "android" {
        let manifest_dir = env::var("CARGO_MANIFEST_DIR").unwrap_or_default();
        let version_script = PathBuf::from(manifest_dir).join("echo_storage.map");
        println!("cargo:rustc-cdylib-link-arg=-Wl,--exclude-libs,ALL");
        println!(
            "cargo:rustc-cdylib-link-arg=-Wl,--version-script={}",
            version_script.display()
        );
    }
}
