//! Tauri v2 host bridge for ECHO v2 (WP-2B/3A).
//!
//! Enforces:
//! - Airgapped WebView CSP (`tauri.conf.json`)
//! - High-risk IPC `PresenceGate` (one-time Rust-issued confirmation tokens for mnemonic export,
//!   QR device approval, policy downgrade, and WASM mod installation/privilege escalation)
//! - `echo-media://` Range streaming bridge without Base64 JSON IPC.

#![forbid(unsafe_code)]
#![warn(missing_docs)]

pub mod commands;
#[cfg(any(feature = "desktop-app", feature = "desktop-dev"))]
pub mod desktop;
pub mod node_client;

use std::collections::HashMap;

use echo_core::{CoreError, REQUIRED_ABI_VERSION};

/// High-risk IPC operations requiring an explicit native Presence Challenge token (`PLAN.md` §8.1).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum HighRiskAction {
    /// Exporting the 24-word BIP-39 recovery mnemonic.
    ExportMnemonic,
    /// Approving a new device via QR pairing.
    ApproveQrDevice,
    /// Downgrading a conversation's Hybrid PQC cryptographic suite.
    DowngradeCryptoPolicy,
    /// Installing or elevating permissions of a WASM mod.
    InstallOrElevateMod,
}

/// One-time Rust-side Presence Challenge gate preventing XSS / hijacked frontend contexts
/// from silently invoking high-risk native commands.
#[derive(Debug, Default)]
pub struct PresenceGate {
    pending_tokens: HashMap<String, (HighRiskAction, u64)>,
}

impl PresenceGate {
    /// Issues a single-use confirmation token valid until `expires_at_ms`.
    pub fn issue_challenge(
        &mut self,
        token: impl Into<String>,
        action: HighRiskAction,
        expires_at_ms: u64,
    ) {
        self.pending_tokens.insert(token.into(), (action, expires_at_ms));
    }

    /// Consumes and validates a single-use confirmation token for `expected_action`.
    pub fn consume_and_verify(
        &mut self,
        token: &str,
        expected_action: HighRiskAction,
        now_ms: u64,
    ) -> Result<(), CoreError> {
        let Some((action, expires_at_ms)) = self.pending_tokens.remove(token) else {
            return Err(CoreError::PermissionDenied(
                "missing or already-consumed Presence Challenge token".into(),
            ));
        };
        if action != expected_action || now_ms > expires_at_ms {
            return Err(CoreError::PermissionDenied(
                "Presence Challenge token action mismatch or expired".into(),
            ));
        }
        Ok(())
    }
}

/// Returns the expected C-ABI contract version for runtime diagnostics.
pub const fn host_abi_version() -> u32 {
    REQUIRED_ABI_VERSION
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn presence_gate_enforces_single_use_and_action_binding() {
        let mut gate = PresenceGate::default();
        gate.issue_challenge("tok-1", HighRiskAction::ExportMnemonic, 5_000);

        // Wrong action fails and consumes token
        assert!(gate
            .consume_and_verify("tok-1", HighRiskAction::ApproveQrDevice, 4_000)
            .is_err());

        gate.issue_challenge("tok-2", HighRiskAction::ApproveQrDevice, 5_000);
        assert!(gate
            .consume_and_verify("tok-2", HighRiskAction::ApproveQrDevice, 4_000)
            .is_ok());
        // Replay MUST fail
        assert!(gate
            .consume_and_verify("tok-2", HighRiskAction::ApproveQrDevice, 4_001)
            .is_err());
    }

    #[test]
    fn host_bridge_settings_and_high_risk_authorization() {
        use crate::commands::{HostBridgeState, NetworkPowerSettingsDto};

        let host = HostBridgeState::default();
        let updated = NetworkPowerSettingsDto {
            power_policy: "FullMeshNode".into(),
            uncapped_override: true,
            ..NetworkPowerSettingsDto::default()
        };
        assert_eq!(host.save_network_settings(updated.clone()).ok(), Some(updated.clone()));
        assert_eq!(host.get_network_settings().ok(), Some(updated));

        if let Ok(mut gate) = host.presence_gate.lock() {
            gate.issue_challenge("down-1", HighRiskAction::DowngradeCryptoPolicy, 9_000);
        }
        assert!(host
            .authorize_high_risk("down-1", HighRiskAction::DowngradeCryptoPolicy, 8_000)
            .is_ok());
    }
}
