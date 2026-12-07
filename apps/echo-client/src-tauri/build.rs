fn main() {
    #[cfg(any(feature = "desktop-app", feature = "desktop-dev"))]
    {
        tauri_build::build();
    }
}
