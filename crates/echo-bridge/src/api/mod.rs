//! Safe, zero-secret Flutter Rust Bridge (`FRB v2`) API surface (`#![forbid(unsafe_code)]`).
//!
//! Every struct returned to Dart is a read-only view model or opaque identifier; private keys,
//! raw session tokens, and SQLCipher master keys never cross this boundary.

#![forbid(unsafe_code)]

use std::path::Path;

use echo_core::{AccountSession, CoreError, MultiAccountManager};
use echo_crypto::multi_select::{
    AeadAlg, KdfAlg, KemAlg, MultiSelectPolicy, PolicyCostEstimate, PolicyTemplate, SigAlg,
};
use echo_crypto::policy::ResolvedSuite;
use echo_net::route::{
    AdaptiveRouter, KeyedBlake3Verifier, LinkBadge, NetEnvProbe, RouteSecurityGuard,
    TopologyPolicy, TrustDomain,
};
use echo_proto::models::CryptoPreset;
use serde::{Deserialize, Serialize};
use thiserror::Error;

/// Errors surfaced across the FRB boundary to Dart as structured exceptions.
#[derive(Debug, Error)]
pub enum BridgeError {
    /// Invalid user or wire input.
    #[error("invalid argument: {0}")]
    InvalidArg(String),
    /// Cryptographic validation or policy error.
    #[error("crypto error: {0}")]
    Crypto(#[from] echo_crypto::CryptoError),
    /// Core orchestration error.
    #[error("core error: {0}")]
    Core(#[from] CoreError),
    /// I/O error.
    #[error("io error: {0}")]
    Io(String),
    /// Internal runtime error.
    #[error("internal bridge error: {0}")]
    Internal(String),
}

/// Read-only account summary safe to pass across FRB to Dart.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct BridgeAccountSummary {
    /// Federated account ID (`uid@node_host`).
    pub account_id: String,
    /// Local device UUIDv7.
    pub device_id: String,
}

/// Serializable four-dimensional multi-select policy DTO for Dart.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct BridgeMultiSelectPolicy {
    /// Selected KEM algorithm IDs (`1..=4`).
    pub kem_algs: Vec<u32>,
    /// Selected signature algorithm IDs (`1..=4`).
    pub sig_algs: Vec<u32>,
    /// Ordered AEAD algorithm IDs (`1..=4`, inner -> outer).
    pub aead_algs: Vec<u32>,
    /// Ordered KDF algorithm IDs (`1..=4`).
    pub kdf_algs: Vec<u32>,
}

/// Serializable live route status DTO pushed to Dart via FRB Stream.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct BridgeRouteStatus {
    /// Badge type string (`direct`, `mesh`, `tree`, `hybrid`, `home_relay`, `offline_mailbox`).
    pub badge_kind: String,
    /// Active hop count (`1` for direct, `>= 2` for multi-hop).
    pub hop_count: u8,
    /// Current topology strategy name.
    pub topology_policy: String,
}

/// Top-level safe runtime managed inside `libecho_bridge`.
#[derive(Debug)]
pub struct EchoBridgeRuntime {
    accounts: MultiAccountManager,
    router: AdaptiveRouter,
    default_policy: MultiSelectPolicy,
}

impl EchoBridgeRuntime {
    /// Creates a new runtime anchored on `local_device_id`.
    pub fn new(local_device_id: impl Into<String>) -> Result<Self, BridgeError> {
        let default_policy = MultiSelectPolicy::from_template(PolicyTemplate::Balanced)?;
        let security = RouteSecurityGuard::new(
            TrustDomain::default(),
            Box::new(KeyedBlake3Verifier::default()),
        );
        let router = AdaptiveRouter::new(
            local_device_id,
            TopologyPolicy::Auto,
            NetEnvProbe::default(),
            security,
        );
        Ok(Self {
            accounts: MultiAccountManager::default(),
            router,
            default_policy,
        })
    }

    /// Registers a new local isolated account session (secrets remain strictly in Rust).
    pub fn create_local_account(
        &mut self,
        account_id: &str,
        data_dir: impl AsRef<Path>,
    ) -> Result<BridgeAccountSummary, BridgeError> {
        let mut vault_key = [0u8; 32];
        getrandom::getrandom(&mut vault_key)
            .map_err(|e| BridgeError::Internal(format!("OS CSPRNG failed: {e}")))?;
        let suite = ResolvedSuite::from_preset(CryptoPreset::EchoBalanced)?;
        let session = AccountSession::open_new(account_id, suite, data_dir, &vault_key)?;
        let summary = BridgeAccountSummary {
            account_id: session.account_id.clone(),
            device_id: session.device_id.clone(),
        };
        self.accounts.add_account(session);
        Ok(summary)
    }

    /// Lists active accounts as read-only summaries (never exposes keys or tokens).
    pub fn list_accounts(&self) -> Vec<BridgeAccountSummary> {
        self.accounts
            .list_accounts()
            .into_iter()
            .filter_map(|id| {
                self.accounts.get(id).map(|s| BridgeAccountSummary {
                    account_id: s.account_id.clone(),
                    device_id: s.device_id.clone(),
                })
            })
            .collect()
    }

    /// Validates a four-dimensional multi-select policy DTO and returns its real-time cost &
    /// security estimate for the Flutter quiz dashboard.
    pub fn evaluate_multi_select_policy(
        &self,
        dto: &BridgeMultiSelectPolicy,
    ) -> Result<PolicyCostEstimate, BridgeError> {
        let policy = parse_policy_dto(dto)?;
        Ok(policy.estimate_cost())
    }

    /// Sets the active default four-dimensional multi-select policy (enforcing anti-downgrade).
    pub fn set_default_policy(
        &mut self,
        dto: &BridgeMultiSelectPolicy,
        dual_signed_approved: bool,
    ) -> Result<PolicyCostEstimate, BridgeError> {
        let next = parse_policy_dto(dto)?;
        next.ensure_all_implemented()?;
        if self.default_policy.is_downgrade_to(&next) && !dual_signed_approved {
            return Err(BridgeError::Crypto(echo_crypto::CryptoError::PolicyDowngrade(
                "policy downgrade requires dual ALL-MUST-PASS signature".into(),
            )));
        }
        let est = next.estimate_cost();
        self.default_policy = next;
        Ok(est)
    }

    /// Updates the adaptive overlay [`TopologyPolicy`].
    pub fn set_topology_policy(&mut self, policy: TopologyPolicy) {
        self.router.set_policy(policy);
    }

    /// Returns a read-only routing status snapshot for the UI badge.
    pub fn route_status_for_badge(&self, badge: LinkBadge) -> BridgeRouteStatus {
        let (kind, hops) = match badge {
            LinkBadge::Direct => ("direct", 1),
            LinkBadge::Mesh(h) => ("mesh", h),
            LinkBadge::Tree => ("tree", 2),
            LinkBadge::Hybrid => ("hybrid", 2),
            LinkBadge::HomeRelay => ("home_relay", 2),
            LinkBadge::OfflineMailbox => ("offline_mailbox", 0),
        };
        BridgeRouteStatus {
            badge_kind: kind.to_owned(),
            hop_count: hops,
            topology_policy: format!("{:?}", self.router.policy()),
        }
    }
}

/// Parses a [`BridgeMultiSelectPolicy`] DTO into a validated [`MultiSelectPolicy`].
pub fn parse_policy_dto(dto: &BridgeMultiSelectPolicy) -> Result<MultiSelectPolicy, BridgeError> {
    let kems: Result<Vec<KemAlg>, _> = dto
        .kem_algs
        .iter()
        .map(|&id| {
            KemAlg::from_id(id)
                .ok_or_else(|| BridgeError::InvalidArg(format!("unknown kem_alg: {id:#x}")))
        })
        .collect();
    let sigs: Result<Vec<SigAlg>, _> = dto
        .sig_algs
        .iter()
        .map(|&id| {
            SigAlg::from_id(id)
                .ok_or_else(|| BridgeError::InvalidArg(format!("unknown sig_alg: {id:#x}")))
        })
        .collect();
    let aeads: Result<Vec<AeadAlg>, _> = dto
        .aead_algs
        .iter()
        .map(|&id| {
            AeadAlg::from_id(id)
                .ok_or_else(|| BridgeError::InvalidArg(format!("unknown aead_alg: {id:#x}")))
        })
        .collect();
    let kdfs: Result<Vec<KdfAlg>, _> = dto
        .kdf_algs
        .iter()
        .map(|&id| {
            KdfAlg::from_id(id)
                .ok_or_else(|| BridgeError::InvalidArg(format!("unknown kdf_alg: {id:#x}")))
        })
        .collect();

    Ok(MultiSelectPolicy::new(kems?, sigs?, aeads?, kdfs?)?)
}

/// Rust-side strict `.echotheme.json` validator (`ThemePackageHelp.md` §1.1 / §1.2):
/// rejects invalid schema versions, `url(...)`, external HTTP/HTTPS/data links, and out-of-range
/// pixel bounds (`surface.glassBlurPx > 64`, `bubble.radiusPx > 32`).
pub fn validate_theme_json(raw_json: &str) -> Result<(), BridgeError> {
    let val: serde_json::Value = serde_json::from_str(raw_json)
        .map_err(|e| BridgeError::InvalidArg(format!("malformed theme JSON: {e}")))?;
    let obj = val
        .as_object()
        .ok_or_else(|| BridgeError::InvalidArg("theme root must be JSON object".into()))?;
    if obj.get("schemaVersion").and_then(|v| v.as_u64()) != Some(2) {
        return Err(BridgeError::InvalidArg(
            "theme schemaVersion must be 2".into(),
        ));
    }
    let tokens = obj
        .get("tokens")
        .and_then(|v| v.as_object())
        .ok_or_else(|| BridgeError::InvalidArg("theme missing tokens object".into()))?;

    for (k, v) in tokens {
        if let Some(s) = v.as_str() {
            let lower = s.to_ascii_lowercase();
            if lower.contains("url(")
                || lower.contains("http://")
                || lower.contains("https://")
                || lower.contains("data:")
                || lower.contains("@import")
            {
                return Err(BridgeError::InvalidArg(format!(
                    "forbidden external reference in token '{k}'"
                )));
            }
        }
        if k == "surface.glassBlurPx" {
            let blur = v
                .as_f64()
                .ok_or_else(|| BridgeError::InvalidArg("glassBlurPx must be numeric".into()))?;
            if !(0.0..=64.0).contains(&blur) {
                return Err(BridgeError::InvalidArg(format!(
                    "glassBlurPx {blur} out of allowed range [0, 64]"
                )));
            }
        }
        if k == "bubble.radiusPx" {
            let radius = v
                .as_f64()
                .ok_or_else(|| BridgeError::InvalidArg("radiusPx must be numeric".into()))?;
            if !(0.0..=32.0).contains(&radius) {
                return Err(BridgeError::InvalidArg(format!(
                    "radiusPx {radius} out of allowed range [0, 32]"
                )));
            }
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use std::sync::Arc;

    use echo_proto::models::{aead_alg_id, kdf_alg_id, kem_alg_id, sig_alg_id};
    use echo_storage::EncryptedChunkStore;
    use tokio::io::{AsyncReadExt, AsyncWriteExt};
    use tokio::net::TcpStream;

    use super::*;
    use crate::loopback_media::LoopbackMediaServer;

    #[test]
    fn bridge_multi_select_policy_cost_and_theme_validation() {
        let rt = EchoBridgeRuntime::new("dev-linux-1").ok();
        assert!(rt.is_some());
        let Some(mut rt) = rt else { return };

        let het_dto = BridgeMultiSelectPolicy {
            kem_algs: vec![
                kem_alg_id::X25519,
                kem_alg_id::ML_KEM_768,
                kem_alg_id::ML_KEM_1024,
            ],
            sig_algs: vec![
                sig_alg_id::ED25519,
                sig_alg_id::ML_DSA_65,
                sig_alg_id::ML_DSA_87,
            ],
            aead_algs: vec![aead_alg_id::XCHACHA20_POLY1305, aead_alg_id::AES_256_GCM],
            kdf_algs: vec![kdf_alg_id::HKDF_BLAKE3, kdf_alg_id::SHAKE256],
        };
        let est = rt.set_default_policy(&het_dto, false).ok();
        assert!(est.is_some());
        assert_eq!(
            est.as_ref().map(|e| e.message_overhead_bytes),
            Some(32)
        );

        // Downgrading to classical-only without dual_signed_approved MUST fail
        let classical_dto = BridgeMultiSelectPolicy {
            kem_algs: vec![kem_alg_id::X25519],
            sig_algs: vec![sig_alg_id::ED25519],
            aead_algs: vec![aead_alg_id::CHACHA20_POLY1305],
            kdf_algs: vec![kdf_alg_id::HKDF_BLAKE3],
        };
        assert!(rt.set_default_policy(&classical_dto, false).is_err());
        assert!(rt.set_default_policy(&classical_dto, true).is_ok());

        // Theme validator: accepts valid, rejects url() and blur > 64
        let valid_theme = r##"{"schemaVersion":2,"id":"t1","name":"T","tokens":{"surface.bgPrimary":"#0e1621","surface.glassBlurPx":16}}"##;
        assert!(validate_theme_json(valid_theme).is_ok());
        let evil_theme = r##"{"schemaVersion":2,"id":"t2","name":"E","tokens":{"surface.bgPrimary":"url(https://evil.example/x.png)"}}"##;
        assert!(validate_theme_json(evil_theme).is_err());
        let blur_bomb = r##"{"schemaVersion":2,"id":"t3","name":"B","tokens":{"surface.glassBlurPx":128}}"##;
        assert!(validate_theme_json(blur_bomb).is_err());
    }

    #[tokio::test]
    async fn loopback_media_range_server_enforces_256bit_token_and_revocation() {
        let dir = tempfile::tempdir().ok();
        assert!(dir.is_some());
        let Some(dir) = dir else { return };

        let store = EncryptedChunkStore::open(dir.path(), [0x42u8; 32]).ok();
        assert!(store.is_some());
        let Some(store) = store else { return };
        let store = Arc::new(store);
        let chunk_id = store.put_chunk(b"0123456789ABCDEF_ECHO_MEDIA").ok();
        assert!(chunk_id.is_some());
        let Some(chunk_id) = chunk_id else { return };

        let server = LoopbackMediaServer::start().await.ok();
        assert!(server.is_some());
        let Some(server) = server else { return };
        let grant = server.issue_grant(Arc::clone(&store), &chunk_id).ok();
        assert!(grant.is_some());
        let Some(grant) = grant else { return };

        // 1. Range request with valid 256-bit token -> 206 Partial Content
        let resp = http_get(
            server.local_addr(),
            &format!("/media/{}/{chunk_id}", grant.token_id),
            Some("bytes=0-9"),
        )
        .await;
        assert!(resp.starts_with("HTTP/1.1 206 Partial Content"));
        assert!(resp.ends_with("0123456789"));

        // 2. Request with wrong token -> 403 Forbidden
        let wrong_tok = "0".repeat(64);
        let resp_bad = http_get(
            server.local_addr(),
            &format!("/media/{wrong_tok}/{chunk_id}"),
            None,
        )
        .await;
        assert!(resp_bad.starts_with("HTTP/1.1 403 Forbidden"));

        // 3. Revoke token -> subsequent request immediately returns 403 Forbidden
        assert_eq!(server.revoke_grant(&grant.token_id).ok(), Some(true));
        let resp_revoked = http_get(
            server.local_addr(),
            &format!("/media/{}/{chunk_id}", grant.token_id),
            None,
        )
        .await;
        assert!(resp_revoked.starts_with("HTTP/1.1 403 Forbidden"));
    }

    #[tokio::test(flavor = "multi_thread", worker_threads = 2)]
    async fn production_engine_register_opaque_login_sqlcipher_and_mnemonic_recovery() {
        let bind_addr: std::net::SocketAddr = match "127.0.0.1:0".parse() {
            Ok(a) => a,
            Err(_) => return,
        };
        let bound = echo_server::server::bind_node_server(bind_addr, false).await;
        assert!(bound.is_ok());
        let Ok((server_addr, server_handle)) = bound else {
            return;
        };
        let node_host = server_addr.to_string();
        let alice_id = format!("alice@{node_host}");

        let dir = tempfile::tempdir().ok();
        assert!(dir.is_some());
        let Some(dir) = dir else { return };
        let dir_path = dir.path().to_path_buf();

        let join = tokio::task::spawn_blocking(move || {
            let engine = crate::production::ProductionEngine::open(&dir_path).ok();
            assert!(engine.is_some());
            let Some(mut engine) = engine else { return };

            // 1. Register new account via OPAQUE + BIP-39 + SQLCipher + echo-server bootstrap
            let reg_req = serde_json::json!({
                "op": "register_account",
                "username": "alice",
                "node_host": node_host,
                "password": "super-secret-password"
            })
            .to_string();
            let reg_raw = engine.handle_json(&reg_req).ok();
            assert!(reg_raw.is_some());
            let Some(reg_raw) = reg_raw else { return };
            let reg_val: serde_json::Value = serde_json::from_str(&reg_raw).unwrap_or_default();
            assert_eq!(reg_val["account"]["account_id"].as_str(), Some(alice_id.as_str()));
            let words: Vec<String> = reg_val["mnemonic24_words"]
                .as_array()
                .map(|arr| {
                    arr.iter()
                        .filter_map(|v| v.as_str().map(str::to_owned))
                        .collect()
                })
                .unwrap_or_default();
            assert_eq!(words.len(), 24);

            // 2. Send cascaded-AEAD encrypted message to local Saved Messages persisted in SQLCipher
            let saved_conv_id = format!("saved-{alice_id}");
            let send_req = serde_json::json!({
                "op": "send_text",
                "account_id": alice_id,
                "conversation_id": saved_conv_id,
                "text": "Hello production SQLCipher!"
            })
            .to_string();
            assert!(engine.handle_json(&send_req).is_ok());

            // 3. Drop engine (simulate app restart) -> reopen -> wrong password fails, right password succeeds
            drop(engine);
            let engine2 = crate::production::ProductionEngine::open(&dir_path).ok();
            assert!(engine2.is_some());
            let Some(mut engine2) = engine2 else { return };

            let bad_login = serde_json::json!({
                "op": "login_opaque",
                "account_id": alice_id,
                "password": "wrong-password"
            })
            .to_string();
            assert!(engine2.handle_json(&bad_login).is_err());

            let good_login = serde_json::json!({
                "op": "login_opaque",
                "account_id": alice_id,
                "password": "super-secret-password"
            })
            .to_string();
            assert!(engine2.handle_json(&good_login).is_ok());

            // 4. Verify SQLCipher persisted message survived restart
            let list_req = serde_json::json!({
                "op": "list_messages",
                "account_id": alice_id,
                "conversation_id": saved_conv_id
            })
            .to_string();
            let msgs_raw = engine2.handle_json(&list_req).ok();
            assert!(msgs_raw.is_some());
            if let Some(m) = msgs_raw {
                assert!(m.contains("Hello production SQLCipher!"));
            }

            // 5. Logout & verify 24-word BIP-39 mnemonic recovery unlocks vault
            let logout_req = serde_json::json!({
                "op": "logout_account",
                "account_id": alice_id
            })
            .to_string();
            assert!(engine2.handle_json(&logout_req).is_ok());

            let rec_req = serde_json::json!({
                "op": "recover_with_mnemonic",
                "account_id": alice_id,
                "password": "super-secret-password",
                "mnemonic24": words.join(" ")
            })
            .to_string();
            assert!(engine2.handle_json(&rec_req).is_ok());
        })
        .await;
        assert!(join.is_ok());
        server_handle.abort();
    }

    async fn http_get(addr: std::net::SocketAddr, path: &str, range: Option<&str>) -> String {
        let Ok(mut stream) = TcpStream::connect(addr).await else {
            return String::new();
        };
        let mut req = format!("GET {path} HTTP/1.1\r\nHost: 127.0.0.1\r\n");
        if let Some(r) = range {
            req.push_str(&format!("Range: {r}\r\n"));
        }
        req.push_str("\r\n");
        let _ = stream.write_all(req.as_bytes()).await;
        let mut buf = Vec::new();
        let _ = stream.read_to_end(&mut buf).await;
        String::from_utf8_lossy(&buf).into_owned()
    }
}
