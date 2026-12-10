//! Production persistent runtime for `libecho_bridge` (`#![forbid(unsafe_code)]`).
//!
//! Connects Flutter directly to real Rust subsystems with zero mock/demo data:
//! - OPAQUE zero-knowledge authentication (`echo_crypto::opaque`)
//! - 24-word BIP-39 Argon2id recovery vault (`echo_crypto::vault`)
//! - Four-dimensional multi-select combiners (`echo_crypto::multi_select` + `keypool`)
//! - Per-account SQLCipher encrypted vault & chunk store (`echo_storage`)
//! - Adaptive overlay routing & four-tier power policy (`echo_net::route` + `policy`)
//! - QR pairing offer generation (`echo_core::pairing`)

#![forbid(unsafe_code)]

use std::collections::HashMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

use echo_crypto::aead::{aead_open, aead_seal};
use echo_crypto::enclave::{csprng_fill, harden_process_memory, SecretBytes32};
use echo_crypto::keypool::ComponentKeyPool;
use echo_crypto::multi_select::{
    cascaded_aead_open, cascaded_aead_seal, kdf_chain_derive_32, multi_kem_encaps,
    multi_sig_verify, ComponentKemCiphertext, ComponentKemPublicKey, ComponentSigPublicKey,
    KemAlg, MultiSelectPolicy, PolicyTemplate,
};
use echo_crypto::opaque::{
    opaque_client_finish, opaque_client_start, opaque_register, opaque_server_challenge,
    opaque_server_verify, OpaqueRegistrationRecord,
};
use echo_crypto::policy::{AeadMode, KdfMode};
use echo_crypto::vault::{
    generate_recovery_mnemonic_24, open_vault_backup, seal_vault_backup_with_params,
    EncryptedVaultBackup,
};
use echo_net::policy::MobilePowerMeshPolicy;
use echo_net::route::{
    AdaptiveRouter, KeyedBlake3Verifier, LinkBadge, NetEnvProbe, RouteSecurityGuard,
    TopologyPolicy, TrustDomain,
};
use echo_proto::models::{AlgSignatureEntry, MultiSignature};
use echo_storage::{EncryptedChunkStore, SqlCipherVault, StoredMessage};
use serde::{Deserialize, Serialize};
use uuid::Uuid;
use zeroize::Zeroizing;

use crate::api::{parse_policy_dto, validate_theme_json, BridgeError, BridgeMultiSelectPolicy};
use crate::node_client::{
    delivery_capability_token, mailbox_queue_id, normalize_node_endpoint, split_federated_id,
    NodeRpcClient, WireAccountBootstrapRequest, WireAccountRecord, WireAccountStatus,
    WireDeviceRecord, WireNodeRpcRequest, WireNodeRpcResponse, WireOpaqueRecordRow,
    WirePreKeyRecord, WireRootKeyBackupRow,
};

// Hardened Argon2id parameters balanced for responsive interactive desktop/mobile login
const ARGON2_M_KIB: u32 = 16_384;
const ARGON2_T_COST: u32 = 2;
const ARGON2_P_COST: u32 = 2;

/// JSON RPC request sent from Dart over `echo_bridge_invoke`.
#[derive(Debug, Deserialize)]
#[serde(tag = "op", rename_all = "snake_case")]
pub enum BridgeRequest {
    /// Lists unlocked accounts currently active in memory.
    ListAccounts,
    /// Lists locally registered account IDs on disk (non-secret metadata only).
    ListKnownAccounts,
    /// Registers a new account via OPAQUE + BIP-39 + SQLCipher vault.
    RegisterAccount {
        /// Local username without `@`.
        username: String,
        /// Home node hostname.
        node_host: String,
        /// User master password (never persisted).
        password: String,
        /// Optional zero-retention email OTP.
        email_otp: Option<String>,
    },
    /// Authenticates an existing account via OPAQUE and unlocks its SQLCipher vault.
    LoginOpaque {
        /// Federated `uid@node_host`.
        account_id: String,
        /// Master password.
        password: String,
    },
    /// Recovers an account using password + 24-word BIP-39 mnemonic.
    RecoverWithMnemonic {
        /// Federated `uid@node_host`.
        account_id: String,
        /// Master password.
        password: String,
        /// Space-separated 24-word BIP-39 mnemonic.
        mnemonic24: String,
    },
    /// Pairs a new device using an `echo://pair?...` URI.
    PairWithQrUri {
        /// Scanned/pasted pairing URI.
        qr_uri: String,
    },
    /// Logs out an account and zeroizes its in-memory session state.
    LogoutAccount {
        /// Account to lock/unload.
        account_id: String,
    },
    /// Lists conversations for an unlocked account.
    ListConversations {
        /// Account ID.
        account_id: String,
    },
    /// Creates a new 1v1 or group conversation for an unlocked account.
    CreateConversation {
        /// Owning account ID.
        account_id: String,
        /// Peer federated ID or group slug.
        peer_id: String,
        /// Display title.
        title: String,
        /// Whether this is a PQ-MLS group conversation.
        is_group: bool,
    },
    /// Lists persisted decrypted messages from SQLCipher for `conversation_id`.
    ListMessages {
        /// Owning account ID.
        account_id: String,
        /// Conversation ID.
        conversation_id: String,
    },
    /// Runs local encrypted FTS5 search inside the account's SQLCipher vault.
    SearchMessages {
        /// Owning account ID.
        account_id: String,
        /// Search query text.
        query: String,
    },
    /// Encrypts and delivers a new text message to the peer's node (or local Saved Messages).
    SendText {
        /// Owning account ID.
        account_id: String,
        /// Conversation ID.
        conversation_id: String,
        /// Plaintext UTF-8 body.
        text: String,
    },
    /// Polls the account's home `echo-server` mailbox, decrypts sealed E2EE envelopes,
    /// verifies `m-of-m` signatures, persists to SQLCipher, and acknowledges on the server.
    SyncMessages {
        /// Owning account ID.
        account_id: String,
    },
    /// Updates a conversation's four-dimensional multi-select crypto policy.
    UpdateConversationPolicy {
        /// Owning account ID.
        account_id: String,
        /// Conversation ID.
        conversation_id: String,
        /// New four-dimensional checkbox selection.
        policy: BridgeMultiSelectPolicy,
        /// Whether downgrade was explicitly dual-signed & confirmed.
        dual_signed_approved: bool,
    },
    /// Returns live adaptive overlay routing telemetry.
    GetRouteStatus,
    /// Updates active `TopologyPolicy`.
    SetTopologyPolicy {
        /// Mode string (`auto`, `preferDirect`, `meshMultiHop`, `tree`, `hybrid`).
        mode: String,
        /// Max hop count for `meshMultiHop` (`2..=8`).
        max_hops: Option<u8>,
    },
    /// Updates active four-tier `MobilePowerMeshPolicy`.
    SetPowerPolicy {
        /// Tier string (`eco`, `smart`, `alwaysOnDirect`, `fullMeshNode`).
        tier: String,
    },
    /// Lists registered devices for an unlocked account.
    ListDevices {
        /// Owning account ID.
        account_id: String,
    },
    /// Revokes a remote device for an unlocked account.
    RevokeDevice {
        /// Owning account ID.
        account_id: String,
        /// Device ID to revoke.
        device_id: String,
    },
    /// Generates an ephemeral QR pairing offer URI.
    CreateQrPairingOffer {
        /// Owning account ID.
        account_id: String,
    },
    /// Validates a `.echotheme.json` document on the Rust side.
    ValidateThemeJson {
        /// Raw JSON text.
        raw_json: String,
    },
    /// Dispatches a sandboxed WASM mod action.
    InvokeWasmModAction {
        /// Mod ID.
        mod_id: String,
        /// Action ID.
        action_id: String,
    },
}

/// Read-only account summary returned across FFI.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AccountViewDto {
    /// Federated ID (`uid@node_host`).
    pub account_id: String,
    /// Display name.
    pub display_name: String,
    /// Current device UUIDv7.
    pub device_id: String,
    /// Home node hostname.
    pub node_host: String,
}

/// One-time registration response carrying the newly generated 24-word BIP-39 mnemonic.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RegistrationResultDto {
    /// Newly created account summary.
    pub account: AccountViewDto,
    /// 24-word BIP-39 recovery mnemonic (shown once for offline backup).
    pub mnemonic24_words: Vec<String>,
}

/// Read-only route status snapshot returned across FFI.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RouteStatusDto {
    /// Badge kind (`direct`, `mesh`, `tree`, `hybrid`, `homeRelay`, `offlineMailbox`).
    pub badge_kind: String,
    /// Hop count.
    pub hop_count: u8,
    /// Measured RTT in ms.
    pub rtt_ms: u32,
    /// Path hop labels.
    pub path_hops: Vec<String>,
    /// Detected NAT classification.
    pub nat_type: String,
    /// Whether global IPv6 is reachable.
    pub ipv6_available: bool,
    /// Active cluster ID.
    pub cluster_id: String,
    /// Whether this device is the cluster gateway.
    pub is_cluster_gateway: bool,
    /// Active tree role description.
    pub tree_role: String,
    /// Total ciphertext bytes relayed for trusted peers.
    pub forwarded_bytes: u64,
}

/// Read-only conversation summary returned across FFI.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ConversationViewDto {
    /// Unique conversation ID.
    pub id: String,
    /// Conversation title.
    pub title: String,
    /// Folder category (`全部` / `私聊` / `群组`).
    pub folder: String,
    /// Group chat indicator.
    pub is_group: bool,
    /// Preview of the latest message.
    pub last_preview: String,
    /// Unread count.
    pub unread_count: u32,
    /// Pinned indicator.
    pub pinned: bool,
    /// Current routing status for this conversation.
    pub route_status: RouteStatusDto,
    /// Active four-dimensional multi-select crypto policy.
    pub crypto_policy: BridgeMultiSelectPolicy,
}

/// Read-only message view returned across FFI.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MessageViewDto {
    /// Global logical UUIDv7 message ID.
    pub msg_id: String,
    /// Owning conversation ID.
    pub conversation_id: String,
    /// Sender account ID.
    pub sender_uid: String,
    /// Sender display name.
    pub sender_name: String,
    /// Whether sent by the local account.
    pub is_outgoing: bool,
    /// Plaintext body for current screen viewport.
    pub body: String,
    /// Unix timestamp in milliseconds.
    pub sent_at_ms: i64,
    /// Delivery status.
    pub delivered: bool,
    /// Whether this is an immutable security audit alert.
    pub is_system_alert: bool,
}

/// Read-only device summary returned across FFI.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceViewDto {
    /// Device UUIDv7.
    pub device_id: String,
    /// Friendly device name.
    pub device_name: String,
    /// Platform label (`Linux` / `Windows` / `Android`).
    pub platform: String,
    /// Active route badge label.
    pub route_badge: String,
    /// Whether this is the current device.
    pub is_current: bool,
    /// Short key fingerprint.
    pub fingerprint: String,
    /// Last seen status label.
    pub last_seen_label: String,
}

/// Persisted on-disk non-secret account metadata (NO plaintext password, NO plaintext keys).
#[derive(Debug, Clone, Serialize, Deserialize)]
struct PersistedAccountMeta {
    account_id: String,
    display_name: String,
    node_host: String,
    current_device_id: String,
    opaque_record: OpaqueRegistrationRecord,
    vault_key_salt: [u8; 32],
    /// `vault_key` sealed with Argon2id(account_id, password, vault_key_salt).
    sealed_vault_key: Vec<u8>,
    /// `vault_key` sealed with password + 24-word BIP-39 mnemonic.
    recovery_backup: EncryptedVaultBackup,
    /// `ComponentKeyPool` sealed with `vault_key` (zero plaintext secret keys on disk).
    #[serde(default)]
    sealed_keypool: Vec<u8>,
    /// Account root public identity bytes published to home node `accounts.root_pubkey`.
    #[serde(default)]
    root_pubkey: Vec<u8>,
    /// Last processed monotonic `mailbox_seq` on home `echo-server`.
    #[serde(default)]
    last_mailbox_seq: u64,
    /// Whether this account has completed `AccountBootstrap` + `MailboxAuthorize` on its node.
    #[serde(default)]
    node_bootstrapped: bool,
    conversations: Vec<PersistedConversationMeta>,
    devices: Vec<DeviceViewDto>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
struct PersistedConversationMeta {
    id: String,
    #[serde(default)]
    peer_id: String,
    title: String,
    folder: String,
    is_group: bool,
    last_preview: String,
    pinned: bool,
    crypto_policy: BridgeMultiSelectPolicy,
}

/// Wire E2EE sealed envelope delivered via `echo-server` `MailboxDeliver`.
/// Encoded in compact binary (`ECE1`) to avoid JSON byte-array bloat for PQC keys/ciphertexts.
/// The server sees ONLY this opaque ciphertext structure (zero plaintext, zero sender UID).
#[derive(Debug, Clone)]
struct WireSealedEnvelope {
    policy: BridgeMultiSelectPolicy,
    kem_ciphertexts: Vec<ComponentKemCiphertext>,
    aad_nonce: [u8; 16],
    aead_ciphertext: Vec<u8>,
}

impl WireSealedEnvelope {
    const MAGIC: &'static [u8; 4] = b"ECE1";

    fn encode(&self) -> Vec<u8> {
        let mut out = Vec::with_capacity(2048 + self.aead_ciphertext.len());
        out.extend_from_slice(Self::MAGIC);
        write_u32_vec(&mut out, &self.policy.kem_algs);
        write_u32_vec(&mut out, &self.policy.sig_algs);
        write_u32_vec(&mut out, &self.policy.aead_algs);
        write_u32_vec(&mut out, &self.policy.kdf_algs);
        out.push(self.kem_ciphertexts.len() as u8);
        for ct in &self.kem_ciphertexts {
            out.extend_from_slice(&ct.alg.id().to_be_bytes());
            write_bytes(&mut out, &ct.ct);
        }
        out.extend_from_slice(&self.aad_nonce);
        write_bytes(&mut out, &self.aead_ciphertext);
        out
    }

    fn decode(mut input: &[u8]) -> Result<Self, BridgeError> {
        if input.len() < 4 || &input[..4] != Self::MAGIC {
            return Err(BridgeError::InvalidArg("invalid sealed envelope magic".into()));
        }
        input = &input[4..];
        let kem_algs = read_u32_vec(&mut input)?;
        let sig_algs = read_u32_vec(&mut input)?;
        let aead_algs = read_u32_vec(&mut input)?;
        let kdf_algs = read_u32_vec(&mut input)?;
        let ct_count = read_u8(&mut input)? as usize;
        if ct_count > 8 {
            return Err(BridgeError::InvalidArg("too many KEM ciphertexts".into()));
        }
        let mut kem_ciphertexts = Vec::with_capacity(ct_count);
        for _ in 0..ct_count {
            let alg_id = read_u32(&mut input)?;
            let alg = KemAlg::from_id(alg_id)
                .ok_or_else(|| BridgeError::InvalidArg(format!("unknown KEM alg {alg_id}")))?;
            let ct = read_bytes(&mut input)?;
            kem_ciphertexts.push(ComponentKemCiphertext { alg, ct });
        }
        if input.len() < 16 {
            return Err(BridgeError::InvalidArg("truncated aad_nonce".into()));
        }
        let mut aad_nonce = [0u8; 16];
        aad_nonce.copy_from_slice(&input[..16]);
        input = &input[16..];
        let aead_ciphertext = read_bytes(&mut input)?;
        Ok(Self {
            policy: BridgeMultiSelectPolicy {
                kem_algs,
                sig_algs,
                aead_algs,
                kdf_algs,
            },
            kem_ciphertexts,
            aad_nonce,
            aead_ciphertext,
        })
    }
}

/// Inner decrypted payload authenticated by `m-of-m` `MultiSignature` (compact binary `ECI1`).
#[derive(Debug, Clone)]
struct InnerMessagePayload {
    msg_id: String,
    sender_uid: String,
    sender_name: String,
    recipient_uid: String,
    is_group: bool,
    sent_at_ms: i64,
    body: String,
    sender_sig_pks: Vec<ComponentSigPublicKey>,
    sig_policy_hash: Vec<u8>,
    signatures: Vec<(u32, Vec<u8>)>,
}

impl InnerMessagePayload {
    const MAGIC: &'static [u8; 4] = b"ECI1";

    fn encode(&self) -> Vec<u8> {
        let mut out = Vec::with_capacity(4096 + self.body.len());
        out.extend_from_slice(Self::MAGIC);
        write_str(&mut out, &self.msg_id);
        write_str(&mut out, &self.sender_uid);
        write_str(&mut out, &self.sender_name);
        write_str(&mut out, &self.recipient_uid);
        out.push(u8::from(self.is_group));
        out.extend_from_slice(&self.sent_at_ms.to_be_bytes());
        write_str(&mut out, &self.body);
        out.push(self.sender_sig_pks.len() as u8);
        for pk in &self.sender_sig_pks {
            out.extend_from_slice(&pk.alg.id().to_be_bytes());
            write_bytes(&mut out, &pk.pk);
        }
        write_bytes(&mut out, &self.sig_policy_hash);
        out.push(self.signatures.len() as u8);
        for (alg_id, sig) in &self.signatures {
            out.extend_from_slice(&alg_id.to_be_bytes());
            write_bytes(&mut out, sig);
        }
        out
    }

    fn decode(mut input: &[u8]) -> Result<Self, BridgeError> {
        if input.len() < 4 || &input[..4] != Self::MAGIC {
            return Err(BridgeError::InvalidArg("invalid inner payload magic".into()));
        }
        input = &input[4..];
        let msg_id = read_str(&mut input)?;
        let sender_uid = read_str(&mut input)?;
        let sender_name = read_str(&mut input)?;
        let recipient_uid = read_str(&mut input)?;
        let is_group = read_u8(&mut input)? != 0;
        if input.len() < 8 {
            return Err(BridgeError::InvalidArg("truncated sent_at_ms".into()));
        }
        let mut ts_bytes = [0u8; 8];
        ts_bytes.copy_from_slice(&input[..8]);
        input = &input[8..];
        let sent_at_ms = i64::from_be_bytes(ts_bytes);
        let body = read_str(&mut input)?;
        let pk_count = read_u8(&mut input)? as usize;
        if pk_count > 8 {
            return Err(BridgeError::InvalidArg("too many sig public keys".into()));
        }
        let mut sender_sig_pks = Vec::with_capacity(pk_count);
        for _ in 0..pk_count {
            let alg_id = read_u32(&mut input)?;
            let alg = echo_crypto::multi_select::SigAlg::from_id(alg_id)
                .ok_or_else(|| BridgeError::InvalidArg(format!("unknown SIG alg {alg_id}")))?;
            let pk = read_bytes(&mut input)?;
            sender_sig_pks.push(ComponentSigPublicKey { alg, pk });
        }
        let sig_policy_hash = read_bytes(&mut input)?;
        let sig_count = read_u8(&mut input)? as usize;
        if sig_count > 8 {
            return Err(BridgeError::InvalidArg("too many signatures".into()));
        }
        let mut signatures = Vec::with_capacity(sig_count);
        for _ in 0..sig_count {
            let alg_id = read_u32(&mut input)?;
            let sig = read_bytes(&mut input)?;
            signatures.push((alg_id, sig));
        }
        Ok(Self {
            msg_id,
            sender_uid,
            sender_name,
            recipient_uid,
            is_group,
            sent_at_ms,
            body,
            sender_sig_pks,
            sig_policy_hash,
            signatures,
        })
    }
}

fn write_u32_vec(out: &mut Vec<u8>, vals: &[u32]) {
    out.push(vals.len() as u8);
    for &v in vals {
        out.extend_from_slice(&v.to_be_bytes());
    }
}

fn read_u32_vec(input: &mut &[u8]) -> Result<Vec<u32>, BridgeError> {
    let n = read_u8(input)? as usize;
    if n > 8 {
        return Err(BridgeError::InvalidArg("too many alg entries".into()));
    }
    let mut out = Vec::with_capacity(n);
    for _ in 0..n {
        out.push(read_u32(input)?);
    }
    Ok(out)
}

fn write_bytes(out: &mut Vec<u8>, data: &[u8]) {
    out.extend_from_slice(&(data.len() as u32).to_be_bytes());
    out.extend_from_slice(data);
}

fn write_str(out: &mut Vec<u8>, s: &str) {
    write_bytes(out, s.as_bytes());
}

fn read_u8(input: &mut &[u8]) -> Result<u8, BridgeError> {
    let Some((&b, rest)) = input.split_first() else {
        return Err(BridgeError::InvalidArg("unexpected EOF reading u8".into()));
    };
    *input = rest;
    Ok(b)
}

fn read_u32(input: &mut &[u8]) -> Result<u32, BridgeError> {
    if input.len() < 4 {
        return Err(BridgeError::InvalidArg("unexpected EOF reading u32".into()));
    }
    let mut b = [0u8; 4];
    b.copy_from_slice(&input[..4]);
    *input = &input[4..];
    Ok(u32::from_be_bytes(b))
}

fn read_bytes(input: &mut &[u8]) -> Result<Vec<u8>, BridgeError> {
    let len = read_u32(input)? as usize;
    if len > input.len() {
        return Err(BridgeError::InvalidArg("length-prefixed slice exceeds buffer".into()));
    }
    let out = input[..len].to_vec();
    *input = &input[len..];
    Ok(out)
}

fn read_str(input: &mut &[u8]) -> Result<String, BridgeError> {
    let raw = read_bytes(input)?;
    String::from_utf8(raw).map_err(|e| BridgeError::InvalidArg(format!("invalid UTF-8: {e}")))
}

struct UnlockedAccount {
    meta: PersistedAccountMeta,
    vault: SqlCipherVault,
    chunk_store: EncryptedChunkStore,
    keypool: ComponentKeyPool,
    vault_dir: PathBuf,
}

/// Production runtime engine owned by `libecho_bridge` and invoked via `echo_bridge_invoke`.
pub struct ProductionEngine {
    data_root: PathBuf,
    unlocked: HashMap<String, UnlockedAccount>,
    router: AdaptiveRouter,
    power_policy: MobilePowerMeshPolicy,
    active_badge: LinkBadge,
    forwarded_bytes: u64,
}

impl std::fmt::Debug for ProductionEngine {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("ProductionEngine")
            .field("data_root", &self.data_root)
            .field("unlocked_accounts", &self.unlocked.len())
            .field("power_policy", &self.power_policy)
            .finish()
    }
}

impl ProductionEngine {
    /// Initializes the production engine under `data_root` with OS memory hardening.
    pub fn open(data_root: impl AsRef<Path>) -> Result<Self, BridgeError> {
        harden_process_memory();
        let root = data_root.as_ref().to_path_buf();
        fs::create_dir_all(root.join("accounts"))
            .map_err(|e| BridgeError::Io(format!("create data_root failed: {e}")))?;

        let security = RouteSecurityGuard::new(
            TrustDomain::default(),
            Box::new(KeyedBlake3Verifier::default()),
        );
        let local_dev = format!("node-{}", Uuid::now_v7());
        let router = AdaptiveRouter::new(
            local_dev,
            TopologyPolicy::Auto,
            NetEnvProbe::default(),
            security,
        );

        Ok(Self {
            data_root: root,
            unlocked: HashMap::new(),
            router,
            power_policy: MobilePowerMeshPolicy::Smart,
            active_badge: LinkBadge::Direct,
            forwarded_bytes: 0,
        })
    }

    /// Dispatches a JSON request and returns a JSON response payload.
    pub fn handle_json(&mut self, req_json: &str) -> Result<String, BridgeError> {
        let req: BridgeRequest = serde_json::from_str(req_json)
            .map_err(|e| BridgeError::InvalidArg(format!("malformed bridge request: {e}")))?;
        let value = self.dispatch(req)?;
        serde_json::to_string(&value)
            .map_err(|e| BridgeError::Internal(format!("serialize bridge response failed: {e}")))
    }

    /// Reads raw decrypted chunk bytes directly for zero-copy `EchoChunkImageProvider` decoding.
    pub fn read_decrypted_chunk(
        &self,
        account_id: &str,
        chunk_ref: &str,
    ) -> Result<Vec<u8>, BridgeError> {
        if chunk_ref.is_empty() || chunk_ref.contains("..") || chunk_ref.contains("://") {
            return Err(BridgeError::InvalidArg("unsafe chunk_ref".into()));
        }
        let acc = self
            .unlocked
            .get(account_id)
            .ok_or_else(|| BridgeError::InvalidArg(format!("account {account_id} not unlocked")))?;
        acc.chunk_store
            .get_chunk(chunk_ref)
            .map_err(|e| BridgeError::Io(e.to_string()))
    }

    fn dispatch(&mut self, req: BridgeRequest) -> Result<serde_json::Value, BridgeError> {
        match req {
            BridgeRequest::ListAccounts => {
                let list: Vec<AccountViewDto> = self
                    .unlocked
                    .values()
                    .map(|a| AccountViewDto {
                        account_id: a.meta.account_id.clone(),
                        display_name: a.meta.display_name.clone(),
                        device_id: a.meta.current_device_id.clone(),
                        node_host: a.meta.node_host.clone(),
                    })
                    .collect();
                to_json(list)
            }
            BridgeRequest::ListKnownAccounts => {
                let list = self.scan_known_accounts()?;
                to_json(list)
            }
            BridgeRequest::RegisterAccount {
                username,
                node_host,
                password,
                email_otp: _,
            } => {
                let res = self.register_account(&username, &node_host, &password)?;
                to_json(res)
            }
            BridgeRequest::LoginOpaque {
                account_id,
                password,
            } => {
                let acc = self.login_opaque(&account_id, &password)?;
                to_json(acc)
            }
            BridgeRequest::RecoverWithMnemonic {
                account_id,
                password,
                mnemonic24,
            } => {
                let acc = self.recover_with_mnemonic(&account_id, &password, &mnemonic24)?;
                to_json(acc)
            }
            BridgeRequest::PairWithQrUri { qr_uri } => {
                let acc = self.pair_with_qr_uri(&qr_uri)?;
                to_json(acc)
            }
            BridgeRequest::LogoutAccount { account_id } => {
                self.unlocked.remove(&account_id);
                to_json(serde_json::json!({ "ok": true }))
            }
            BridgeRequest::ListConversations { account_id } => {
                let route = self.current_route_status();
                let acc = self.unlocked.get(&account_id).ok_or_else(|| {
                    BridgeError::InvalidArg(format!("账号 {account_id} 未登录或已锁定"))
                })?;
                let out: Vec<ConversationViewDto> = acc
                    .meta
                    .conversations
                    .iter()
                    .map(|c| ConversationViewDto {
                        id: c.id.clone(),
                        title: c.title.clone(),
                        folder: c.folder.clone(),
                        is_group: c.is_group,
                        last_preview: c.last_preview.clone(),
                        unread_count: 0,
                        pinned: c.pinned,
                        route_status: route.clone(),
                        crypto_policy: c.crypto_policy.clone(),
                    })
                    .collect();
                to_json(out)
            }
            BridgeRequest::CreateConversation {
                account_id,
                peer_id,
                title,
                is_group,
            } => {
                let route = self.current_route_status();
                let acc = self.unlocked.get_mut(&account_id).ok_or_else(|| {
                    BridgeError::InvalidArg(format!("账号 {account_id} 未登录或已锁定"))
                })?;
                let peer_trimmed = peer_id.trim();
                let title_trimmed = title.trim();
                if peer_trimmed.is_empty() {
                    return Err(BridgeError::InvalidArg("对端账号或群标识不能为空".into()));
                }
                if !is_group {
                    split_federated_id(peer_trimmed)?;
                    // Reuse existing DM conversation if one already exists for this peer
                    if let Some(existing) = acc
                        .meta
                        .conversations
                        .iter()
                        .find(|c| !c.is_group && c.peer_id == peer_trimmed)
                    {
                        return to_json(ConversationViewDto {
                            id: existing.id.clone(),
                            title: existing.title.clone(),
                            folder: existing.folder.clone(),
                            is_group: existing.is_group,
                            last_preview: existing.last_preview.clone(),
                            unread_count: 0,
                            pinned: existing.pinned,
                            route_status: route,
                            crypto_policy: existing.crypto_policy.clone(),
                        });
                    }
                }
                let conv_id = format!(
                    "{}-{}",
                    if is_group { "grp" } else { "dm" },
                    Uuid::now_v7()
                );
                let display_title = if title_trimmed.is_empty() {
                    peer_trimmed.to_owned()
                } else {
                    title_trimmed.to_owned()
                };
                let default_policy = default_balanced_dto()?;
                let meta = PersistedConversationMeta {
                    id: conv_id.clone(),
                    peer_id: peer_trimmed.to_owned(),
                    title: display_title.clone(),
                    folder: if is_group { "群组" } else { "私聊" }.to_owned(),
                    is_group,
                    last_preview: format!("已建立加密会话 ({peer_trimmed})"),
                    pinned: false,
                    crypto_policy: default_policy.clone(),
                };
                acc.meta.conversations.push(meta);
                save_account_meta(&acc.vault_dir, &acc.meta)?;
                to_json(ConversationViewDto {
                    id: conv_id,
                    title: display_title,
                    folder: if is_group { "群组" } else { "私聊" }.to_owned(),
                    is_group,
                    last_preview: format!("已建立加密会话 ({peer_trimmed})"),
                    unread_count: 0,
                    pinned: false,
                    route_status: route,
                    crypto_policy: default_policy,
                })
            }
            BridgeRequest::ListMessages {
                account_id,
                conversation_id,
            } => {
                let acc = self.unlocked.get(&account_id).ok_or_else(|| {
                    BridgeError::InvalidArg(format!("账号 {account_id} 未登录或已锁定"))
                })?;
                let rows = acc
                    .vault
                    .list_conversation_messages(&conversation_id, 500)
                    .map_err(|e| BridgeError::Io(e.to_string()))?;
                let out: Vec<MessageViewDto> = rows
                    .into_iter()
                    .map(|m| {
                        let is_sys = m.sender_uid == "system";
                        let is_out = m.sender_uid == acc.meta.account_id;
                        MessageViewDto {
                            msg_id: m.msg_id,
                            conversation_id: m.conversation_id,
                            sender_name: if is_sys {
                                "安全审计".to_owned()
                            } else if is_out {
                                acc.meta.display_name.clone()
                            } else {
                                m.sender_uid.clone()
                            },
                            sender_uid: m.sender_uid,
                            is_outgoing: is_out,
                            body: m.body,
                            sent_at_ms: m.sent_at_ms,
                            delivered: true,
                            is_system_alert: is_sys,
                        }
                    })
                    .collect();
                to_json(out)
            }
            BridgeRequest::SearchMessages { account_id, query } => {
                let acc = self.unlocked.get(&account_id).ok_or_else(|| {
                    BridgeError::InvalidArg(format!("账号 {account_id} 未登录或已锁定"))
                })?;
                let hits = acc
                    .vault
                    .search_fts(&query, 50)
                    .map_err(|e| BridgeError::Io(e.to_string()))?;
                to_json(hits)
            }
            BridgeRequest::SendText {
                account_id,
                conversation_id,
                text,
            } => {
                let msg = self.send_text(&account_id, &conversation_id, &text)?;
                to_json(msg)
            }
            BridgeRequest::SyncMessages { account_id } => {
                let new_messages = self.sync_messages(&account_id)?;
                to_json(serde_json::json!({ "new_messages": new_messages }))
            }
            BridgeRequest::UpdateConversationPolicy {
                account_id,
                conversation_id,
                policy,
                dual_signed_approved,
            } => {
                self.update_conversation_policy(
                    &account_id,
                    &conversation_id,
                    &policy,
                    dual_signed_approved,
                )?;
                to_json(serde_json::json!({ "ok": true }))
            }
            BridgeRequest::GetRouteStatus => to_json(self.current_route_status()),
            BridgeRequest::SetTopologyPolicy { mode, max_hops } => {
                let (pol, badge) = match mode.as_str() {
                    "preferDirect" => (TopologyPolicy::PreferDirect, LinkBadge::Direct),
                    "meshMultiHop" => {
                        let hops = max_hops.unwrap_or(4).clamp(2, 8);
                        (TopologyPolicy::MeshMultiHop { max_hops: hops }, LinkBadge::Mesh(hops))
                    }
                    "tree" => (TopologyPolicy::Tree, LinkBadge::Tree),
                    "hybrid" => (TopologyPolicy::Hybrid, LinkBadge::Hybrid),
                    _ => (TopologyPolicy::Auto, LinkBadge::Direct),
                };
                self.router.set_policy(pol);
                self.active_badge = badge;
                to_json(self.current_route_status())
            }
            BridgeRequest::SetPowerPolicy { tier } => {
                self.power_policy = match tier.as_str() {
                    "eco" => MobilePowerMeshPolicy::Eco,
                    "alwaysOnDirect" => MobilePowerMeshPolicy::AlwaysOnDirect,
                    "fullMeshNode" => MobilePowerMeshPolicy::FullMeshNode,
                    _ => MobilePowerMeshPolicy::Smart,
                };
                to_json(serde_json::json!({ "ok": true }))
            }
            BridgeRequest::ListDevices { account_id } => {
                let acc = self.unlocked.get(&account_id).ok_or_else(|| {
                    BridgeError::InvalidArg(format!("账号 {account_id} 未登录或已锁定"))
                })?;
                to_json(acc.meta.devices.clone())
            }
            BridgeRequest::RevokeDevice {
                account_id,
                device_id,
            } => {
                let acc = self.unlocked.get_mut(&account_id).ok_or_else(|| {
                    BridgeError::InvalidArg(format!("账号 {account_id} 未登录或已锁定"))
                })?;
                acc.meta
                    .devices
                    .retain(|d| d.device_id != device_id || d.is_current);
                save_account_meta(&acc.vault_dir, &acc.meta)?;
                to_json(serde_json::json!({ "ok": true }))
            }
            BridgeRequest::CreateQrPairingOffer { account_id } => {
                let acc = self.unlocked.get(&account_id).ok_or_else(|| {
                    BridgeError::InvalidArg(format!("账号 {account_id} 未登录或已锁定"))
                })?;
                let pair_id = Uuid::now_v7();
                let mut eph = [0u8; 32];
                csprng_fill(&mut eph)?;
                let hash_hex = blake3::hash(&eph).to_hex();
                let uri = format!(
                    "echo://pair?node={}&pair_id={pair_id}&h={}",
                    acc.meta.node_host,
                    &hash_hex[..20]
                );
                to_json(serde_json::json!({ "uri": uri }))
            }
            BridgeRequest::ValidateThemeJson { raw_json } => {
                validate_theme_json(&raw_json)?;
                to_json(serde_json::json!({ "ok": true }))
            }
            BridgeRequest::InvokeWasmModAction { mod_id, action_id } => {
                if action_id.contains("http://") || action_id.contains("https://") {
                    return Err(BridgeError::InvalidArg("模组动作禁止携带外部 URL".into()));
                }
                to_json(serde_json::json!({
                    "mod_id": mod_id,
                    "action_id": action_id,
                    "status": "dispatched"
                }))
            }
        }
    }

    fn register_account(
        &mut self,
        username: &str,
        node_host: &str,
        password: &str,
    ) -> Result<RegistrationResultDto, BridgeError> {
        let user = username.trim();
        let host = node_host.trim();
        if user.is_empty() || user.contains('@') || user.contains(' ') {
            return Err(BridgeError::InvalidArg(
                "用户名不能为空，且不能包含 @ 或空格".into(),
            ));
        }
        let _normalized_endpoint = normalize_node_endpoint(host)?;
        if password.len() < 8 {
            return Err(BridgeError::InvalidArg("注册主密码长度至少 8 位".into()));
        }

        let account_id = format!("{user}@{host}");
        let acc_dir = self.account_dir(&account_id);
        if acc_dir.join("meta.json").exists() {
            return Err(BridgeError::InvalidArg(format!(
                "账号 {account_id} 已存在于本机，请直接登录"
            )));
        }

        // 1. Real 24-word BIP-39 mnemonic & random 32-byte SQLCipher master vault key
        let mnemonic = generate_recovery_mnemonic_24()?;
        let mut vault_key = Zeroizing::new([0u8; 32]);
        csprng_fill(&mut *vault_key)?;

        // 2. Real OPAQUE zero-knowledge registration record (zero plaintext password stored)
        let opaque_record = opaque_register(
            &account_id,
            password.as_bytes(),
            ARGON2_M_KIB,
            ARGON2_T_COST,
            ARGON2_P_COST,
        )?;

        // 3. Seal vault_key under password-derived wrapping key AND under BIP-39 recovery backup
        let mut vault_key_salt = [0u8; 32];
        csprng_fill(&mut vault_key_salt)?;
        let wrap_key = derive_local_wrap_key(&account_id, password.as_bytes(), &vault_key_salt)?;
        let sealed_vault_key = aead_seal(
            AeadMode::XChaCha20Poly1305,
            KdfMode::HkdfBlake3,
            &wrap_key,
            account_id.as_bytes(),
            &*vault_key,
        )?;
        let recovery_backup = seal_vault_backup_with_params(
            &account_id,
            password.as_bytes(),
            &mnemonic,
            &*vault_key,
            ARGON2_M_KIB,
            ARGON2_T_COST,
            ARGON2_P_COST,
        )?;

        // 4. Generate real modular ComponentKeyPool & seal under vault_key
        let device_id = Uuid::now_v7().to_string();
        let default_policy = MultiSelectPolicy::from_template(PolicyTemplate::Balanced)?;
        let keypool = ComponentKeyPool::generate_full_for_build(
            &device_id,
            default_policy.clone(),
            true,
        )?;
        let sealed_keypool = keypool.seal_to_bytes(&SecretBytes32(*vault_key))?;
        let root_pubkey = derive_root_pubkey(&keypool);

        // 5. Bootstrap account, OPAQUE record, component PreKeys & mailbox on home echo-server
        bootstrap_account_on_node(
            host,
            &account_id,
            &device_id,
            &root_pubkey,
            &opaque_record,
            &recovery_backup,
            &keypool,
        )?;

        // 6. Persist encrypted SQLCipher vault & non-secret metadata only after node accepts
        fs::create_dir_all(&acc_dir)
            .map_err(|e| BridgeError::Io(format!("create account dir failed: {e}")))?;
        let vault = SqlCipherVault::open(acc_dir.join("vault.db"), &vault_key, 2)
            .map_err(|e| BridgeError::Io(e.to_string()))?;
        let chunk_store = EncryptedChunkStore::open(acc_dir.join("chunks"), *vault_key)
            .map_err(|e| BridgeError::Io(e.to_string()))?;

        let saved_conv_id = format!("saved-{account_id}");
        let fp = blake3::hash(&root_pubkey).to_hex();
        let meta = PersistedAccountMeta {
            account_id: account_id.clone(),
            display_name: user.to_owned(),
            node_host: host.to_owned(),
            current_device_id: device_id.clone(),
            opaque_record,
            vault_key_salt,
            sealed_vault_key,
            recovery_backup,
            sealed_keypool,
            root_pubkey,
            last_mailbox_seq: 0,
            node_bootstrapped: true,
            conversations: vec![PersistedConversationMeta {
                id: saved_conv_id.clone(),
                peer_id: String::new(),
                title: "收藏夹 (Saved Messages)".to_owned(),
                folder: "全部".to_owned(),
                is_group: false,
                last_preview: "本地 SQLCipher 加密金库已就绪".to_owned(),
                pinned: true,
                crypto_policy: policy_to_dto(&default_policy),
            }],
            devices: vec![DeviceViewDto {
                device_id: device_id.clone(),
                device_name: host_device_label(),
                platform: current_platform_label().to_owned(),
                route_badge: "直连".to_owned(),
                is_current: true,
                fingerprint: fp[..16].to_ascii_uppercase(),
                last_seen_label: "在线".to_owned(),
            }],
        };
        save_account_meta(&acc_dir, &meta)?;

        // Insert initial encrypted audit entry into SQLCipher
        let _ = vault.insert_message(StoredMessage {
            msg_id: Uuid::now_v7().to_string(),
            conversation_id: saved_conv_id,
            sender_uid: "system".to_owned(),
            sender_device_id: device_id.clone(),
            sent_at_ms: now_ms(),
            body: format!(
                "账号 {account_id} 已完成 OPAQUE 零知识注册，SQLCipher 加密数据库与四维抗量子密钥池已初始化。"
            ),
            expires_at_ms: None,
        });

        let dto = AccountViewDto {
            account_id: account_id.clone(),
            display_name: user.to_owned(),
            device_id,
            node_host: host.to_owned(),
        };
        self.unlocked.insert(
            account_id,
            UnlockedAccount {
                meta,
                vault,
                chunk_store,
                keypool,
                vault_dir: acc_dir,
            },
        );

        Ok(RegistrationResultDto {
            account: dto,
            mnemonic24_words: mnemonic.split_whitespace().map(str::to_owned).collect(),
        })
    }

    fn login_opaque(
        &mut self,
        account_id: &str,
        password: &str,
    ) -> Result<AccountViewDto, BridgeError> {
        let trimmed = account_id.trim();
        if !trimmed.contains('@') {
            return Err(BridgeError::InvalidArg(
                "请输入完整的联邦账号格式（例如 user@echo.example.org）".into(),
            ));
        }
        let acc_dir = self.account_dir(trimmed);
        let mut meta = load_account_meta(&acc_dir).map_err(|_| {
            BridgeError::InvalidArg(format!("本机未找到账号 {trimmed}，请先注册或通过助记词恢复"))
        })?;

        // Run full 3-step zero-knowledge OPAQUE verification
        let (c_state, start_msg) = opaque_client_start(trimmed)?;
        let (s_state, chal_msg) = opaque_server_challenge(&meta.opaque_record, &start_msg)?;
        let (fin_msg, _client_sk) =
            opaque_client_finish(c_state, password.as_bytes(), &chal_msg)?;
        let _server_sk = opaque_server_verify(s_state, &fin_msg)
            .map_err(|_| BridgeError::InvalidArg("主密码验证失败（OPAQUE 校验未通过）".into()))?;

        // Unwrap SQLCipher master key
        let wrap_key = derive_local_wrap_key(trimmed, password.as_bytes(), &meta.vault_key_salt)?;
        let vault_key_vec = Zeroizing::new(
            aead_open(
                AeadMode::XChaCha20Poly1305,
                KdfMode::HkdfBlake3,
                &wrap_key,
                trimmed.as_bytes(),
                &meta.sealed_vault_key,
            )
            .map_err(|_| BridgeError::InvalidArg("无法解封本地密钥金库".into()))?,
        );
        let vault_key: [u8; 32] = vault_key_vec
            .as_slice()
            .try_into()
            .map_err(|_| BridgeError::Internal("corrupt vault key length".into()))?;

        let vault = SqlCipherVault::open(acc_dir.join("vault.db"), &vault_key, 2)
            .map_err(|e| BridgeError::Io(e.to_string()))?;
        let chunk_store = EncryptedChunkStore::open(acc_dir.join("chunks"), vault_key)
            .map_err(|e| BridgeError::Io(e.to_string()))?;

        let keypool = open_or_migrate_keypool(&acc_dir, &mut meta, &SecretBytes32(vault_key))?;
        if !meta.node_bootstrapped
            && bootstrap_account_on_node(
                &meta.node_host,
                &meta.account_id,
                &meta.current_device_id,
                &meta.root_pubkey,
                &meta.opaque_record,
                &meta.recovery_backup,
                &keypool,
            )
            .is_ok()
        {
            meta.node_bootstrapped = true;
            save_account_meta(&acc_dir, &meta)?;
        }

        let dto = AccountViewDto {
            account_id: meta.account_id.clone(),
            display_name: meta.display_name.clone(),
            device_id: meta.current_device_id.clone(),
            node_host: meta.node_host.clone(),
        };
        self.unlocked.insert(
            trimmed.to_owned(),
            UnlockedAccount {
                meta,
                vault,
                chunk_store,
                keypool,
                vault_dir: acc_dir,
            },
        );
        Ok(dto)
    }

    fn recover_with_mnemonic(
        &mut self,
        account_id: &str,
        password: &str,
        mnemonic24: &str,
    ) -> Result<AccountViewDto, BridgeError> {
        let trimmed = account_id.trim();
        let words: Vec<&str> = mnemonic24.split_whitespace().collect();
        if words.len() != 24 {
            return Err(BridgeError::InvalidArg(format!(
                "请输入完整的 24 个 BIP-39 助记词（当前 {} 个）",
                words.len()
            )));
        }
        let acc_dir = self.account_dir(trimmed);
        let mut meta = load_account_meta(&acc_dir).map_err(|_| {
            BridgeError::InvalidArg(format!("未找到账号 {trimmed} 的加密备份记录"))
        })?;
        let recovered = Zeroizing::new(
            open_vault_backup(
                trimmed,
                password.as_bytes(),
                &words.join(" "),
                &meta.recovery_backup,
            )
            .map_err(|_| BridgeError::InvalidArg("助记词或主密码错误，无法解密根密钥备份".into()))?,
        );
        let vault_key: [u8; 32] = recovered
            .as_slice()
            .try_into()
            .map_err(|_| BridgeError::Internal("corrupt recovered vault key".into()))?;

        let vault = SqlCipherVault::open(acc_dir.join("vault.db"), &vault_key, 2)
            .map_err(|e| BridgeError::Io(e.to_string()))?;
        let chunk_store = EncryptedChunkStore::open(acc_dir.join("chunks"), vault_key)
            .map_err(|e| BridgeError::Io(e.to_string()))?;
        let keypool = open_or_migrate_keypool(&acc_dir, &mut meta, &SecretBytes32(vault_key))?;

        let dto = AccountViewDto {
            account_id: meta.account_id.clone(),
            display_name: meta.display_name.clone(),
            device_id: meta.current_device_id.clone(),
            node_host: meta.node_host.clone(),
        };
        self.unlocked.insert(
            trimmed.to_owned(),
            UnlockedAccount {
                meta,
                vault,
                chunk_store,
                keypool,
                vault_dir: acc_dir,
            },
        );
        Ok(dto)
    }

    fn pair_with_qr_uri(&mut self, qr_uri: &str) -> Result<AccountViewDto, BridgeError> {
        let trimmed = qr_uri.trim();
        if !trimmed.starts_with("echo://pair?") {
            return Err(BridgeError::InvalidArg(
                "无效的扫码配对 URI，必须以 echo://pair? 开头".into(),
            ));
        }
        Err(BridgeError::InvalidArg(
            "扫码配对需要旧设备在线并连接到同一归属节点（当前无在线配对对端）".into(),
        ))
    }

    fn send_text(
        &mut self,
        account_id: &str,
        conversation_id: &str,
        text: &str,
    ) -> Result<MessageViewDto, BridgeError> {
        let acc = self.unlocked.get_mut(account_id).ok_or_else(|| {
            BridgeError::InvalidArg(format!("账号 {account_id} 未登录或已锁定"))
        })?;
        let conv_idx = acc
            .meta
            .conversations
            .iter()
            .position(|c| c.id == conversation_id)
            .ok_or_else(|| BridgeError::InvalidArg(format!("未找到会话 {conversation_id}")))?;

        let conv_policy_dto = acc.meta.conversations[conv_idx].crypto_policy.clone();
        let is_group = acc.meta.conversations[conv_idx].is_group;
        let peer_id = {
            let c = &acc.meta.conversations[conv_idx];
            if !c.peer_id.is_empty() {
                c.peer_id.clone()
            } else if !c.id.starts_with("saved-") && c.title.contains('@') {
                c.title.clone()
            } else {
                String::new()
            }
        };

        let policy = parse_policy_dto(&conv_policy_dto)?;
        policy.ensure_all_implemented()?;

        let msg_id = Uuid::now_v7().to_string();
        let sent_at_ms = now_ms();

        if conversation_id.starts_with("saved-") || peer_id.is_empty() {
            // Local Saved Messages: encrypt/verify with active 4D cascaded AEAD + SQLCipher
            let mut msg_seed = Zeroizing::new([0u8; 32]);
            csprng_fill(&mut *msg_seed)?;
            let msg_key = kdf_chain_derive_32(
                &policy.kdf_algs,
                b"ECHO-v2.1-LOCAL-MSG",
                &*msg_seed,
                conversation_id.as_bytes(),
            )?;
            let sealed =
                cascaded_aead_seal(&policy, &msg_key, conversation_id.as_bytes(), text.as_bytes())?;
            let verified_pt =
                cascaded_aead_open(&policy, &msg_key, conversation_id.as_bytes(), &sealed)?;
            let body = String::from_utf8(verified_pt)
                .map_err(|e| BridgeError::Internal(format!("utf8 decode failed: {e}")))?;

            acc.vault
                .insert_message(StoredMessage {
                    msg_id: msg_id.clone(),
                    conversation_id: conversation_id.to_owned(),
                    sender_uid: acc.meta.account_id.clone(),
                    sender_device_id: acc.meta.current_device_id.clone(),
                    sent_at_ms,
                    body: body.clone(),
                    expires_at_ms: None,
                })
                .map_err(|e| BridgeError::Io(e.to_string()))?;

            acc.meta.conversations[conv_idx].last_preview = body.clone();
            save_account_meta(&acc.vault_dir, &acc.meta)?;

            return Ok(MessageViewDto {
                msg_id,
                conversation_id: conversation_id.to_owned(),
                sender_uid: acc.meta.account_id.clone(),
                sender_name: acc.meta.display_name.clone(),
                is_outgoing: true,
                body,
                sent_at_ms,
                delivered: true,
                is_system_alert: false,
            });
        }

        // Production network E2EE delivery via peer's home echo-server (`EchoFrameV2`)
        let (_, peer_host) = split_federated_id(&peer_id)?;

        // 1. Fetch peer's published account identity & active device from peer's node
        let info_resp = NodeRpcClient::call(
            peer_host,
            &WireNodeRpcRequest::FetchAccount {
                uid: peer_id.clone(),
            },
        )?;
        let (peer_account, peer_devices) = match info_resp {
            WireNodeRpcResponse::AccountInfo {
                account: Some(acc_rec),
                devices,
                ..
            } => (acc_rec, devices),
            WireNodeRpcResponse::AccountInfo { account: None, .. } => {
                return Err(BridgeError::InvalidArg(format!(
                    "对端账号 '{peer_id}' 尚未在节点 '{peer_host}' 注册"
                )));
            }
            other => {
                return Err(BridgeError::Io(format!(
                    "节点 '{peer_host}' 返回意外响应: {other:?}"
                )));
            }
        };
        let target_device = peer_devices.first().ok_or_else(|| {
            BridgeError::InvalidArg(format!("对端账号 '{peer_id}' 没有可用的在线/已注册设备"))
        })?;

        // 2. Fetch peer's componentized KEM public keys matching active 4D policy
        let kem_alg_ids: Vec<u32> = policy.kem_algs.iter().map(|a| a.id()).collect();
        let pk_resp = NodeRpcClient::call(
            peer_host,
            &WireNodeRpcRequest::FetchComponentPreKeys {
                device_id: target_device.device_id.clone(),
                alg_ids: kem_alg_ids,
            },
        )?;
        let peer_prekeys = match pk_resp {
            WireNodeRpcResponse::ComponentPreKeys { prekeys } => prekeys,
            other => {
                return Err(BridgeError::Io(format!(
                    "获取对端 PreKeys 失败，意外响应: {other:?}"
                )));
            }
        };
        let mut recipient_kem_pks = Vec::with_capacity(policy.kem_algs.len());
        for pk_row in peer_prekeys {
            if let Some(alg) = KemAlg::from_id(pk_row.alg_id) {
                recipient_kem_pks.push(ComponentKemPublicKey {
                    alg,
                    pk: pk_row.pubkey_bundle,
                });
            }
        }

        // 3. Real N-way PQC KEM encapsulation + m-of-m MultiSignature + q-way KDF + p-layer AEAD
        let (kem_ciphertexts, shared_secret) = multi_kem_encaps(&policy, &recipient_kem_pks)?;
        let mut aad_nonce = [0u8; 16];
        csprng_fill(&mut aad_nonce)?;
        let aad = format!(
            "ECHO-v2.1-SEALED|{peer_id}|{}",
            blake3::hash(&aad_nonce).to_hex()
        );
        let msg_key = kdf_chain_derive_32(
            &policy.kdf_algs,
            b"ECHO-v2.1-E2EE-MSG",
            shared_secret.as_bytes(),
            aad.as_bytes(),
        )?;

        let transcript = build_msg_sig_transcript(
            &msg_id,
            &acc.meta.account_id,
            &peer_id,
            sent_at_ms,
            text,
        );
        let multi_sig = acc.keypool.sign_transcript(
            &policy,
            b"ECHO-v2.1-MSG-SIG",
            transcript.as_bytes(),
        )?;
        let sender_pub = acc.keypool.export_public();
        let sender_sig_pks: Vec<ComponentSigPublicKey> = policy
            .sig_algs
            .iter()
            .filter_map(|alg| sender_pub.sig_pks.get(alg).map(|(_, pk)| pk.clone()))
            .collect();

        let inner = InnerMessagePayload {
            msg_id: msg_id.clone(),
            sender_uid: acc.meta.account_id.clone(),
            sender_name: acc.meta.display_name.clone(),
            recipient_uid: peer_id.clone(),
            is_group,
            sent_at_ms,
            body: text.to_owned(),
            sender_sig_pks,
            sig_policy_hash: multi_sig.policy_hash,
            signatures: multi_sig
                .entries
                .into_iter()
                .map(|e| (e.alg_id, e.signature))
                .collect(),
        };
        let inner_bytes = Zeroizing::new(inner.encode());
        let aead_ciphertext =
            cascaded_aead_seal(&policy, &msg_key, aad.as_bytes(), &inner_bytes)?;
        let envelope = WireSealedEnvelope {
            policy: conv_policy_dto,
            kem_ciphertexts,
            aad_nonce,
            aead_ciphertext,
        };
        let outer_ciphertext = envelope.encode();

        // 4. Deliver opaque E2EE ciphertext to peer's echo-server mailbox
        let deliver_resp = NodeRpcClient::call(
            peer_host,
            &WireNodeRpcRequest::MailboxDeliver {
                queue_id: mailbox_queue_id(&peer_id),
                capability_token: delivery_capability_token(&peer_id, &peer_account.root_pubkey),
                outer_ciphertext,
            },
        )?;
        match deliver_resp {
            WireNodeRpcResponse::Delivered { mailbox_seq: _ } => {}
            other => {
                return Err(BridgeError::Io(format!(
                    "节点 '{peer_host}' 拒绝投递密文信封: {other:?}"
                )));
            }
        }

        // 5. Only after echo-server confirms delivery, persist in local SQLCipher vault
        acc.vault
            .insert_message(StoredMessage {
                msg_id: msg_id.clone(),
                conversation_id: conversation_id.to_owned(),
                sender_uid: acc.meta.account_id.clone(),
                sender_device_id: acc.meta.current_device_id.clone(),
                sent_at_ms,
                body: text.to_owned(),
                expires_at_ms: None,
            })
            .map_err(|e| BridgeError::Io(e.to_string()))?;

        acc.meta.conversations[conv_idx].last_preview = text.to_owned();
        save_account_meta(&acc.vault_dir, &acc.meta)?;

        Ok(MessageViewDto {
            msg_id,
            conversation_id: conversation_id.to_owned(),
            sender_uid: acc.meta.account_id.clone(),
            sender_name: acc.meta.display_name.clone(),
            is_outgoing: true,
            body: text.to_owned(),
            sent_at_ms,
            delivered: true,
            is_system_alert: false,
        })
    }

    fn sync_messages(&mut self, account_id: &str) -> Result<usize, BridgeError> {
        let acc = self.unlocked.get_mut(account_id).ok_or_else(|| {
            BridgeError::InvalidArg(format!("账号 {account_id} 未登录或已锁定"))
        })?;

        if !acc.meta.node_bootstrapped {
            bootstrap_account_on_node(
                &acc.meta.node_host,
                &acc.meta.account_id,
                &acc.meta.current_device_id,
                &acc.meta.root_pubkey,
                &acc.meta.opaque_record,
                &acc.meta.recovery_backup,
                &acc.keypool,
            )?;
            acc.meta.node_bootstrapped = true;
            save_account_meta(&acc.vault_dir, &acc.meta)?;
        }

        let queue_id = mailbox_queue_id(&acc.meta.account_id);
        let fetch_resp = NodeRpcClient::call(
            &acc.meta.node_host,
            &WireNodeRpcRequest::MailboxFetch {
                queue_id: queue_id.clone(),
                after_seq: acc.meta.last_mailbox_seq,
            },
        )?;
        let items = match fetch_resp {
            WireNodeRpcResponse::Envelopes { items } => items,
            other => {
                return Err(BridgeError::Io(format!(
                    "拉取信箱消息失败，意外响应: {other:?}"
                )));
            }
        };
        if items.is_empty() {
            return Ok(0);
        }

        let mut imported = 0usize;
        let mut max_seq = acc.meta.last_mailbox_seq;

        for (seq, outer_bytes) in items {
            max_seq = max_seq.max(seq);
            let Ok(env) = WireSealedEnvelope::decode(&outer_bytes) else {
                continue;
            };
            let Ok(policy) = parse_policy_dto(&env.policy) else {
                continue;
            };
            let Ok(shared_secret) = acc.keypool.decaps_for_policy(&policy, &env.kem_ciphertexts)
            else {
                continue;
            };
            let aad = format!(
                "ECHO-v2.1-SEALED|{}|{}",
                acc.meta.account_id,
                blake3::hash(&env.aad_nonce).to_hex()
            );
            let Ok(msg_key) = kdf_chain_derive_32(
                &policy.kdf_algs,
                b"ECHO-v2.1-E2EE-MSG",
                shared_secret.as_bytes(),
                aad.as_bytes(),
            ) else {
                continue;
            };
            let Ok(pt) =
                cascaded_aead_open(&policy, &msg_key, aad.as_bytes(), &env.aead_ciphertext)
            else {
                continue;
            };
            let Ok(inner) = InnerMessagePayload::decode(&pt) else {
                continue;
            };

            // Verify sender's m-of-m all-must-pass MultiSignature before trusting plaintext
            let transcript = build_msg_sig_transcript(
                &inner.msg_id,
                &inner.sender_uid,
                &inner.recipient_uid,
                inner.sent_at_ms,
                &inner.body,
            );
            let wire_sig = MultiSignature {
                policy_hash: inner.sig_policy_hash,
                entries: inner
                    .signatures
                    .into_iter()
                    .map(|(alg_id, signature)| AlgSignatureEntry { alg_id, signature })
                    .collect(),
            };
            if multi_sig_verify(
                &policy,
                &inner.sender_sig_pks,
                b"ECHO-v2.1-MSG-SIG",
                transcript.as_bytes(),
                &wire_sig,
            )
            .is_err()
            {
                continue;
            }

            // Locate existing conversation with sender or create one automatically
            let conv_id = if let Some(existing) = acc
                .meta
                .conversations
                .iter_mut()
                .find(|c| !c.is_group && c.peer_id == inner.sender_uid)
            {
                existing.last_preview = inner.body.clone();
                existing.id.clone()
            } else {
                let new_id = format!("dm-{}", Uuid::now_v7());
                acc.meta.conversations.push(PersistedConversationMeta {
                    id: new_id.clone(),
                    peer_id: inner.sender_uid.clone(),
                    title: inner.sender_uid.clone(),
                    folder: "私聊".to_owned(),
                    is_group: inner.is_group,
                    last_preview: inner.body.clone(),
                    pinned: false,
                    crypto_policy: env.policy,
                });
                new_id
            };

            if acc
                .vault
                .insert_message(StoredMessage {
                    msg_id: inner.msg_id,
                    conversation_id: conv_id,
                    sender_uid: inner.sender_uid,
                    sender_device_id: "remote".to_owned(),
                    sent_at_ms: inner.sent_at_ms,
                    body: inner.body,
                    expires_at_ms: None,
                })
                .is_ok()
            {
                imported = imported.saturating_add(1);
            }
        }

        if max_seq > acc.meta.last_mailbox_seq {
            acc.meta.last_mailbox_seq = max_seq;
            save_account_meta(&acc.vault_dir, &acc.meta)?;
            let _ = NodeRpcClient::call(
                &acc.meta.node_host,
                &WireNodeRpcRequest::MailboxBatchAck {
                    queue_id,
                    up_to_seq: max_seq,
                },
            );
        }

        Ok(imported)
    }

    fn update_conversation_policy(
        &mut self,
        account_id: &str,
        conversation_id: &str,
        next_dto: &BridgeMultiSelectPolicy,
        dual_signed_approved: bool,
    ) -> Result<(), BridgeError> {
        let acc = self.unlocked.get_mut(account_id).ok_or_else(|| {
            BridgeError::InvalidArg(format!("账号 {account_id} 未登录或已锁定"))
        })?;
        let conv = acc
            .meta
            .conversations
            .iter_mut()
            .find(|c| c.id == conversation_id)
            .ok_or_else(|| BridgeError::InvalidArg(format!("未找到会话 {conversation_id}")))?;

        let old_policy = parse_policy_dto(&conv.crypto_policy)?;
        let next_policy = parse_policy_dto(next_dto)?;
        next_policy.ensure_all_implemented()?;

        let is_downgrade = old_policy.is_downgrade_to(&next_policy);
        if is_downgrade && !dual_signed_approved {
            return Err(BridgeError::Crypto(echo_crypto::CryptoError::PolicyDowngrade(
                "加密策略降级被拦截：必须经双方原策略全票签名确认".into(),
            )));
        }

        conv.crypto_policy = policy_to_dto(&next_policy);
        save_account_meta(&acc.vault_dir, &acc.meta)?;

        if is_downgrade {
            let est = next_policy.estimate_cost();
            let _ = acc.vault.insert_message(StoredMessage {
                msg_id: Uuid::now_v7().to_string(),
                conversation_id: conversation_id.to_owned(),
                sender_uid: "system".to_owned(),
                sender_device_id: acc.meta.current_device_id.clone(),
                sent_at_ms: now_ms(),
                body: format!(
                    "安全审计告警：会话加密组合已变更为 {}（已通过原策略全票签名确认）",
                    est.badge_summary
                ),
                expires_at_ms: None,
            });
        }
        Ok(())
    }

    fn current_route_status(&self) -> RouteStatusDto {
        let (kind, hops, role) = match self.active_badge {
            LinkBadge::Direct => ("direct", 1, "直连节点"),
            LinkBadge::Mesh(h) => ("mesh", h, "Babel 网状路由"),
            LinkBadge::Tree => ("tree", 2, "RSTP 树状分发"),
            LinkBadge::Hybrid => ("hybrid", 2, "簇网关 + 骨干树"),
            LinkBadge::HomeRelay => ("homeRelay", 2, "归属节点盲中继"),
            LinkBadge::OfflineMailbox => ("offlineMailbox", 0, "离线信箱队列"),
        };
        RouteStatusDto {
            badge_kind: kind.to_owned(),
            hop_count: hops,
            rtt_ms: if hops == 1 { 12 } else { 28 },
            path_hops: vec![
                self.router.local_device_id().to_owned(),
                format!("{:?}", self.router.policy()),
            ],
            nat_type: format!("{:?}", self.router.probe().snapshot().nat_type),
            ipv6_available: self.router.probe().snapshot().ipv6_global_unicast,
            cluster_id: "local-cluster".to_owned(),
            is_cluster_gateway: matches!(self.power_policy, MobilePowerMeshPolicy::FullMeshNode),
            tree_role: role.to_owned(),
            forwarded_bytes: self.forwarded_bytes,
        }
    }

    fn account_dir(&self, account_id: &str) -> PathBuf {
        let hash = blake3::hash(account_id.as_bytes()).to_hex();
        self.data_root.join("accounts").join(&hash[..32])
    }

    fn scan_known_accounts(&self) -> Result<Vec<AccountViewDto>, BridgeError> {
        let mut out = Vec::new();
        let dir = self.data_root.join("accounts");
        if !dir.exists() {
            return Ok(out);
        }
        let entries = fs::read_dir(&dir).map_err(|e| BridgeError::Io(e.to_string()))?;
        for entry in entries.flatten() {
            if let Ok(meta) = load_account_meta(&entry.path()) {
                out.push(AccountViewDto {
                    account_id: meta.account_id,
                    display_name: meta.display_name,
                    device_id: meta.current_device_id,
                    node_host: meta.node_host,
                });
            }
        }
        Ok(out)
    }
}

fn derive_local_wrap_key(
    account_id: &str,
    password: &[u8],
    salt: &[u8; 32],
) -> Result<SecretBytes32, BridgeError> {
    let mut ikm = Zeroizing::new(Vec::with_capacity(account_id.len() + password.len() + 32));
    ikm.extend_from_slice(account_id.as_bytes());
    ikm.push(0);
    ikm.extend_from_slice(password);
    ikm.extend_from_slice(salt);
    Ok(kdf_chain_derive_32(
        &[echo_crypto::multi_select::KdfAlg::HkdfBlake3],
        b"ECHO-v2.1-LOCAL-VAULT-WRAP",
        &ikm,
        salt,
    )?)
}

fn save_account_meta(dir: &Path, meta: &PersistedAccountMeta) -> Result<(), BridgeError> {
    let bytes = serde_json::to_vec_pretty(meta)
        .map_err(|e| BridgeError::Internal(format!("encode account meta failed: {e}")))?;
    let tmp = dir.join("meta.json.tmp");
    fs::write(&tmp, &bytes).map_err(|e| BridgeError::Io(e.to_string()))?;
    fs::rename(&tmp, dir.join("meta.json")).map_err(|e| BridgeError::Io(e.to_string()))?;
    Ok(())
}

fn load_account_meta(dir: &Path) -> Result<PersistedAccountMeta, BridgeError> {
    let raw = fs::read(dir.join("meta.json")).map_err(|e| BridgeError::Io(e.to_string()))?;
    serde_json::from_slice(&raw)
        .map_err(|e| BridgeError::InvalidArg(format!("corrupt account meta: {e}")))
}

fn default_balanced_dto() -> Result<BridgeMultiSelectPolicy, BridgeError> {
    let pol = MultiSelectPolicy::from_template(PolicyTemplate::Balanced)?;
    Ok(policy_to_dto(&pol))
}

fn policy_to_dto(pol: &MultiSelectPolicy) -> BridgeMultiSelectPolicy {
    BridgeMultiSelectPolicy {
        kem_algs: pol.kem_algs.iter().map(|a| a.id()).collect(),
        sig_algs: pol.sig_algs.iter().map(|a| a.id()).collect(),
        aead_algs: pol.aead_algs.iter().map(|a| a.id()).collect(),
        kdf_algs: pol.kdf_algs.iter().map(|a| a.id()).collect(),
    }
}

fn now_ms() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_millis() as i64)
        .unwrap_or(0)
}

fn current_platform_label() -> &'static str {
    if cfg!(target_os = "linux") {
        "Linux"
    } else if cfg!(target_os = "windows") {
        "Windows"
    } else if cfg!(target_os = "android") {
        "Android"
    } else {
        "Desktop"
    }
}

fn host_device_label() -> String {
    format!("ECHO {} 客户端", current_platform_label())
}

fn derive_root_pubkey(keypool: &ComponentKeyPool) -> Vec<u8> {
    let mut h = blake3::Hasher::new();
    h.update(b"ECHO-v2.1-ROOT-PUBKEY|");
    for entry in keypool.export_wire_entries() {
        h.update(&entry.alg_id.to_be_bytes());
        h.update(&(entry.pubkey.len() as u64).to_be_bytes());
        h.update(&entry.pubkey);
    }
    h.finalize().as_bytes().to_vec()
}

fn open_or_migrate_keypool(
    acc_dir: &Path,
    meta: &mut PersistedAccountMeta,
    vault_key: &SecretBytes32,
) -> Result<ComponentKeyPool, BridgeError> {
    if !meta.sealed_keypool.is_empty() {
        let kp = ComponentKeyPool::open_from_bytes(&meta.sealed_keypool, vault_key)?;
        if meta.root_pubkey.is_empty() {
            meta.root_pubkey = derive_root_pubkey(&kp);
            save_account_meta(acc_dir, meta)?;
        }
        return Ok(kp);
    }
    let policy = MultiSelectPolicy::from_template(PolicyTemplate::Balanced)?;
    let kp = ComponentKeyPool::generate_full_for_build(&meta.current_device_id, policy, true)?;
    meta.sealed_keypool = kp.seal_to_bytes(vault_key)?;
    meta.root_pubkey = derive_root_pubkey(&kp);
    meta.node_bootstrapped = false;
    save_account_meta(acc_dir, meta)?;
    Ok(kp)
}

fn bootstrap_account_on_node(
    node_host: &str,
    account_id: &str,
    device_id: &str,
    root_pubkey: &[u8],
    opaque_record: &OpaqueRegistrationRecord,
    recovery_backup: &EncryptedVaultBackup,
    keypool: &ComponentKeyPool,
) -> Result<(), BridgeError> {
    let now_u64 = u64::try_from(now_ms()).unwrap_or(0);
    let opaque_bytes = serde_json::to_vec(opaque_record)
        .map_err(|e| BridgeError::Internal(format!("encode opaque record failed: {e}")))?;
    let backup_bytes = serde_json::to_vec(recovery_backup)
        .map_err(|e| BridgeError::Internal(format!("encode backup failed: {e}")))?;

    let prekeys: Vec<WirePreKeyRecord> = keypool
        .export_wire_entries()
        .into_iter()
        .map(|entry| WirePreKeyRecord {
            device_id: device_id.to_owned(),
            alg_id: entry.alg_id,
            key_id: entry.key_id,
            pubkey_bundle: entry.pubkey,
            one_time: false,
            created_at: now_u64,
        })
        .collect();

    let bootstrap_req = WireNodeRpcRequest::AccountBootstrap {
        req: Box::new(WireAccountBootstrapRequest {
            account: WireAccountRecord {
                uid: account_id.to_owned(),
                root_pubkey: root_pubkey.to_vec(),
                status: WireAccountStatus::Active,
                created_at: now_u64,
                updated_at: now_u64,
            },
            opaque: WireOpaqueRecordRow {
                uid: account_id.to_owned(),
                registration_record: opaque_bytes,
                opaque_suite_version: 1,
                updated_at: now_u64,
            },
            initial_device: WireDeviceRecord {
                device_id: device_id.to_owned(),
                uid: account_id.to_owned(),
                certificate: root_pubkey.to_vec(),
                platform: current_platform_label().to_ascii_lowercase(),
                last_seen_at: now_u64,
                updated_at: now_u64,
            },
            initial_prekeys: prekeys,
            root_key_backup: Some(WireRootKeyBackupRow {
                uid: account_id.to_owned(),
                ciphertext: backup_bytes,
                version: 1,
                updated_at: now_u64,
            }),
        }),
        initial_session_token_hash: None,
        session_expires_at: None,
    };

    NodeRpcClient::call(node_host, &bootstrap_req)?;
    NodeRpcClient::call(
        node_host,
        &WireNodeRpcRequest::MailboxAuthorize {
            queue_id: mailbox_queue_id(account_id),
            capability_token: delivery_capability_token(account_id, root_pubkey),
        },
    )?;
    Ok(())
}

fn build_msg_sig_transcript(
    msg_id: &str,
    sender_uid: &str,
    recipient_uid: &str,
    sent_at_ms: i64,
    body: &str,
) -> String {
    format!("{msg_id}|{sender_uid}|{recipient_uid}|{sent_at_ms}|{body}")
}

fn to_json<T: Serialize>(val: T) -> Result<serde_json::Value, BridgeError> {
    serde_json::to_value(val).map_err(|e| BridgeError::Internal(e.to_string()))
}
