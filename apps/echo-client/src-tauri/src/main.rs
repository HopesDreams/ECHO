//! ECHO v2 Desktop Host Executable Entrypoint.

#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]
#![forbid(unsafe_code)]

fn main() {
    #[cfg(any(feature = "desktop-app", feature = "desktop-dev"))]
    {
        if let Err(err) = echo_client_lib::desktop::run_desktop_app() {
            eprintln!("ECHO v2 desktop host error: {err}");
        }
    }
    #[cfg(not(any(feature = "desktop-app", feature = "desktop-dev")))]
    {
        println!(
            "ECHO v2 host library ready (ABI v{}). Build with `--features desktop-app` to launch the Tauri v2 GUI.",
            echo_client_lib::host_abi_version()
        );
    }
}
