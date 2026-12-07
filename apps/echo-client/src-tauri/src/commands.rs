//! Typed IPC command DTOs & host state dispatcher matching `apps/echo-client/src/ipc/tauriAdapter.ts` 1:1.

use std::sync::Mutex;

use echo_core::CoreError;
use serde::{Deserialize, Serialize};

use crate::{HighRiskAction, PresenceGate};

/// Account summary DTO returned by `echo_list_accounts`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AccountSummaryDto {
    /// Global federated account ID (`uid@node_host`).
    pub account_id: String,
    /// User display name.
    pub display_name: String,
    /// Two-letter avatar initials.
    pub avatar_initials: String,
    /// Active device UUIDv7.
    pub device_id: String,
    /// Online status.
    pub online: bool,
}

/// Cryptographic suite DTO matching frontend `CryptoSuiteInfo`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CryptoSuiteDto {
    /// Preset name.
    pub preset: String,
    /// Hybrid KEM descriptor.
    pub kem: String,
    /// Dual signature descriptor.
    pub sig: String,
    /// AEAD mode descriptor.
    pub aead: String,
    /// KDF descriptor.
    pub kdf: String,
    /// Monotonic security tier (`1..=3`).
    pub security_level: u8,
}

/// Per-conversation settings patch DTO for `echo_update_conversation_settings`.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ConversationSettingsPatch {
    /// Per-conversation IP-Shield override.
    pub ip_shield_enabled: Option<bool>,
    /// Per-conversation default disappearing timer in seconds.
    pub default_disappear_secs: Option<u32>,
}

/// Global network & 4-tier power/Mesh settings DTO matching `NetworkPowerSettings`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct NetworkPowerSettingsDto {
    /// Default global PQC preset for new sessions.
    pub default_global_preset: String,
    /// Four-tier power policy (`Eco` | `Smart` | `AlwaysOnDirect` | `FullMeshNode`).
    pub power_policy: String,
    /// Heartbeat interval mode (`adaptive` | `manual`).
    pub heartbeat_mode: String,
    /// Manual forced NAT keepalive period in seconds.
    pub manual_heartbeat_secs: u64,
    /// Baseband wakeup coalescing enabled.
    pub coalescing_enabled: bool,
    /// Global IP-Shield default.
    pub ip_shield_global: bool,
    /// Tier 3 Public DHT hole-punching opt-in.
    pub public_dht_opt_in_punch: bool,
    /// Tier 3 Public DHT blind relay opt-in.
    pub public_dht_opt_in_relay: bool,
    /// Skip 20-minute warmup gate for always-on public hosts.
    pub skip_warmup_gate: bool,
    /// Default NAT table guard concurrent slots.
    pub nat_guard_max_slots: u32,
    /// Power-user override removing software connection/bandwidth caps.
    pub uncapped_override: bool,
}

impl Default for NetworkPowerSettingsDto {
    fn default() -> Self {
        Self {
            default_global_preset: "Echo-Balanced".into(),
            power_policy: "Smart".into(),
            heartbeat_mode: "adaptive".into(),
            manual_heartbeat_secs: 15,
            coalescing_enabled: true,
            ip_shield_global: false,
            public_dht_opt_in_punch: false,
            public_dht_opt_in_relay: false,
            skip_warmup_gate: false,
            nat_guard_max_slots: 192,
            uncapped_override: false,
        }
    }
}

/// Thread-safe Tauri host bridge state enforcing [`PresenceGate`] on high-risk commands.
#[derive(Debug, Default)]
pub struct HostBridgeState {
    /// Native one-time Presence Challenge gate.
    pub presence_gate: Mutex<PresenceGate>,
    /// Persisted global network & power settings.
    pub network_settings: Mutex<NetworkPowerSettingsDto>,
}

impl HostBridgeState {
    /// Reads current global network & power settings (`echo_get_network_settings`).
    pub fn get_network_settings(&self) -> Result<NetworkPowerSettingsDto, CoreError> {
        self.network_settings
            .lock()
            .map(|g| g.clone())
            .map_err(|_| CoreError::InvalidArg("host lock poisoned".into()))
    }

    /// Saves updated global network & power settings (`echo_save_network_settings`).
    pub fn save_network_settings(
        &self,
        next: NetworkPowerSettingsDto,
    ) -> Result<NetworkPowerSettingsDto, CoreError> {
        let mut guard = self
            .network_settings
            .lock()
            .map_err(|_| CoreError::InvalidArg("host lock poisoned".into()))?;
        *guard = next.clone();
        Ok(next)
    }

    /// Validates a high-risk IPC request (e.g. policy downgrade, QR approval, mnemonic export)
    /// against the Rust-side [`PresenceGate`] before executing.
    pub fn authorize_high_risk(
        &self,
        token: &str,
        action: HighRiskAction,
        now_ms: u64,
    ) -> Result<(), CoreError> {
        let mut gate = self
            .presence_gate
            .lock()
            .map_err(|_| CoreError::InvalidArg("presence gate lock poisoned".into()))?;
        gate.consume_and_verify(token, action, now_ms)
    }
}
