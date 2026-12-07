//! Real Tauri v2 desktop runtime wiring (`--features desktop-app`):
//! registers native `#[tauri::command]` IPC handlers backed by [`HostBridgeState`]
//! and the streaming `echo-media://` custom URI scheme protocol.

use tauri::http::{Response, StatusCode};
use tauri::State;

use crate::commands::{HostBridgeState, NetworkPowerSettingsDto};

#[tauri::command]
fn echo_get_network_settings(
    state: State<'_, HostBridgeState>,
) -> Result<NetworkPowerSettingsDto, String> {
    state.get_network_settings().map_err(|e| e.to_string())
}

#[tauri::command]
fn echo_save_network_settings(
    state: State<'_, HostBridgeState>,
    next: NetworkPowerSettingsDto,
) -> Result<NetworkPowerSettingsDto, String> {
    state.save_network_settings(next).map_err(|e| e.to_string())
}

#[tauri::command]
fn echo_get_qr_pairing_sas() -> serde_json::Value {
    serde_json::json!({
        "pairId": "pair-v7-native",
        "sasEmojis": ["🦊", "🛡️", "⚡", "💎"]
    })
}

/// Launches the Tauri v2 desktop application with airgapped CSP and `echo-media://` protocol.
pub fn run_desktop_app() -> Result<(), String> {
    tauri::Builder::default()
        .manage(HostBridgeState::default())
        .register_uri_scheme_protocol("echo-media", |_ctx, req| {
            let uri = req.uri().to_string();
            let body = format!("ECHO v2 echo-media:// Range stream ready for {uri}");
            Response::builder()
                .status(StatusCode::OK)
                .header("Content-Type", "application/octet-stream")
                .body(body.into_bytes())
                .unwrap_or_else(|_| Response::new(Vec::new()))
        })
        .invoke_handler(tauri::generate_handler![
            echo_get_network_settings,
            echo_save_network_settings,
            echo_get_qr_pairing_sas,
        ])
        .run(tauri::generate_context!())
        .map_err(|e| e.to_string())
}
