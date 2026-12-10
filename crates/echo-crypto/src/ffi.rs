//! C-ABI exports for `libecho_crypto`.
//!
//! Every exported function:
//! - Is wrapped in [`echo_ffi_guard!`] (zero panics across `extern "C"`).
//! - Exposes private keys and ratchet sessions ONLY via generational [`EchoHandle`]s.
//! - Returns heap bytes via [`EchoOwnedBytes`] with `echo_default_vec_free` for allocator symmetry.

use std::sync::OnceLock;

use echo_ffi_abi::{
    echo_default_vec_free, echo_ffi_guard, EchoByteView, EchoHandle, EchoLibInfo, EchoOwnedBytes,
    EchoStatus, ECHO_ABI_VERSION,
};
use echo_proto::models::CryptoPreset;

use crate::combiner::{
    hybrid_sig_keygen, hybrid_sig_sign, hybrid_sig_verify, HybridDualSignature, HybridSigKeypair,
    HybridSigPublicKey,
};
use crate::enclave::{harden_process_memory, EnclaveTable};
use crate::policy::ResolvedSuite;
use crate::ratchet::{generate_prekey_bundle, PqxdhInitMessage, PreKeyBundle, PreKeySecrets, RatchetPacket, SpqrSession};

/// Capability bitmask exported by `libecho_crypto`:
/// - bit 0: Hybrid KEM (`X25519 + ML-KEM-512/768/1024`)
/// - bit 1: Dual Signature (`Ed25519 + ML-DSA-44/65/87`)
/// - bit 2: Single & Cascaded AEAD (`XChaCha20` / `AES-256-GCM o XChaCha20`)
/// - bit 3: PQXDH + SPQR Triple Ratchet
/// - bit 4: OPAQUE + BIP-39 Argon2id Vault
/// - bit 5: v2.1 Four-Dimensional Multi-Select Combiners (`N`-KEM / `m`-SIG / `p`-AEAD / `q`-KDF)
pub const CRYPTO_CAPABILITIES: u64 = 0b11_1111;

struct CryptoEnclaveState {
    sig_keys: EnclaveTable<(ResolvedSuite, HybridSigKeypair)>,
    prekeys: EnclaveTable<PreKeySecrets>,
    sessions: EnclaveTable<SpqrSession>,
}

static ENCLAVE: OnceLock<CryptoEnclaveState> = OnceLock::new();

fn enclave() -> &'static CryptoEnclaveState {
    ENCLAVE.get_or_init(|| {
        harden_process_memory();
        CryptoEnclaveState {
            sig_keys: EnclaveTable::default(),
            prekeys: EnclaveTable::default(),
            sessions: EnclaveTable::default(),
        }
    })
}

/// Returns ABI metadata for `libecho_crypto`.
///
/// # Safety
/// `out_info` must be a valid, aligned, writable pointer to [`EchoLibInfo`].
#[no_mangle]
pub unsafe extern "C" fn echo_crypto_abi_version(out_info: *mut EchoLibInfo) -> EchoStatus {
    echo_ffi_guard!({
        if out_info.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        // SAFETY: Caller guarantees `out_info` is valid for writes of `EchoLibInfo`.
        unsafe {
            out_info.write(EchoLibInfo {
                abi_version: ECHO_ABI_VERSION,
                capabilities: CRYPTO_CAPABILITIES,
            });
        }
        EchoStatus::Ok
    })
}

/// Initializes process memory hardening (`PR_SET_DUMPABLE = 0`) and the enclave tables.
#[no_mangle]
pub extern "C" fn echo_crypto_init() -> EchoStatus {
    echo_ffi_guard!({
        let _ = enclave();
        EchoStatus::Ok
    })
}

/// Generates a hybrid `Ed25519 + ML-DSA` identity keypair inside the enclave, returning only
/// an opaque [`EchoHandle`] and the serialized public key bytes.
///
/// # Safety
/// `out_handle` and `out_public_json` must be valid writable pointers.
#[no_mangle]
pub unsafe extern "C" fn echo_crypto_sig_keygen(
    preset_id: i32,
    out_handle: *mut EchoHandle,
    out_public_json: *mut EchoOwnedBytes,
) -> EchoStatus {
    echo_ffi_guard!({
        if out_handle.is_null() || out_public_json.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        let Ok(preset) = CryptoPreset::try_from(preset_id) else {
            return EchoStatus::ErrInvalidArg;
        };
        let suite = match ResolvedSuite::from_preset(preset) {
            Ok(s) => s,
            Err(e) => return EchoStatus::from(&e),
        };
        let kp = match hybrid_sig_keygen(suite.pq_sig) {
            Ok(k) => k,
            Err(e) => return EchoStatus::from(&e),
        };
        let Ok(pk_json) = serde_json::to_vec(&kp.public) else {
            return EchoStatus::ErrInternalPanic;
        };
        let handle = match enclave().sig_keys.insert((suite, kp)) {
            Ok(h) => h,
            Err(e) => return EchoStatus::from(&e),
        };
        // SAFETY: Caller guarantees pointers are valid and writable.
        unsafe {
            out_handle.write(handle);
            out_public_json.write(EchoOwnedBytes::from_vec(pk_json, echo_default_vec_free));
        }
        EchoStatus::Ok
    })
}

/// Signs `message` using the enclave key at `sig_handle`.
///
/// # Safety
/// `context` and `message` must be valid readable views; `out_sig_json` must be a valid writable pointer.
#[no_mangle]
pub unsafe extern "C" fn echo_crypto_sig_sign(
    sig_handle: EchoHandle,
    context: EchoByteView,
    message: EchoByteView,
    out_sig_json: *mut EchoOwnedBytes,
) -> EchoStatus {
    echo_ffi_guard!({
        if out_sig_json.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        // SAFETY: Caller guarantees valid views for this call duration.
        let (Ok(ctx_bytes), Ok(msg_bytes)) = (unsafe { context.as_slice() }, unsafe { message.as_slice() }) else {
            return EchoStatus::ErrInvalidArg;
        };
        let res = enclave().sig_keys.with_ref(sig_handle, |(suite, kp)| {
            hybrid_sig_sign(suite, kp, ctx_bytes, msg_bytes)
        });
        let sig = match res {
            Ok(s) => s,
            Err(e) => return EchoStatus::from(&e),
        };
        let Ok(sig_json) = serde_json::to_vec(&sig) else {
            return EchoStatus::ErrInternalPanic;
        };
        // SAFETY: Caller guarantees `out_sig_json` is valid and writable.
        unsafe {
            out_sig_json.write(EchoOwnedBytes::from_vec(sig_json, echo_default_vec_free));
        }
        EchoStatus::Ok
    })
}

/// Verifies a dual signature (`Ed25519 && ML-DSA`).
///
/// # Safety
/// All [`EchoByteView`] parameters must be valid readable views for the duration of the call.
#[no_mangle]
pub unsafe extern "C" fn echo_crypto_sig_verify(
    preset_id: i32,
    public_json: EchoByteView,
    context: EchoByteView,
    message: EchoByteView,
    sig_json: EchoByteView,
) -> EchoStatus {
    echo_ffi_guard!({
        let Ok(preset) = CryptoPreset::try_from(preset_id) else {
            return EchoStatus::ErrInvalidArg;
        };
        let suite = match ResolvedSuite::from_preset(preset) {
            Ok(s) => s,
            Err(e) => return EchoStatus::from(&e),
        };
        // SAFETY: Caller guarantees valid views.
        let (Ok(pk_b), Ok(ctx_b), Ok(msg_b), Ok(sig_b)) = (
            unsafe { public_json.as_slice() },
            unsafe { context.as_slice() },
            unsafe { message.as_slice() },
            unsafe { sig_json.as_slice() },
        ) else {
            return EchoStatus::ErrInvalidArg;
        };
        let Ok(pk) = serde_json::from_slice::<HybridSigPublicKey>(pk_b) else {
            return EchoStatus::ErrInvalidArg;
        };
        let Ok(sig) = serde_json::from_slice::<HybridDualSignature>(sig_b) else {
            return EchoStatus::ErrInvalidArg;
        };
        match hybrid_sig_verify(&suite, &pk, ctx_b, msg_b, &sig) {
            Ok(()) => EchoStatus::Ok,
            Err(e) => EchoStatus::from(&e),
        }
    })
}

/// Generates a PQXDH PreKey bundle inside the enclave, returning an opaque handle and public bundle JSON.
///
/// # Safety
/// `out_handle` and `out_bundle_json` must be valid writable pointers.
#[no_mangle]
pub unsafe extern "C" fn echo_crypto_prekey_generate(
    preset_id: i32,
    out_handle: *mut EchoHandle,
    out_bundle_json: *mut EchoOwnedBytes,
) -> EchoStatus {
    echo_ffi_guard!({
        if out_handle.is_null() || out_bundle_json.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        let Ok(preset) = CryptoPreset::try_from(preset_id) else {
            return EchoStatus::ErrInvalidArg;
        };
        let suite = match ResolvedSuite::from_preset(preset) {
            Ok(s) => s,
            Err(e) => return EchoStatus::from(&e),
        };
        let (bundle, secrets) = match generate_prekey_bundle(suite) {
            Ok(pair) => pair,
            Err(e) => return EchoStatus::from(&e),
        };
        let Ok(bundle_json) = serde_json::to_vec(&bundle) else {
            return EchoStatus::ErrInternalPanic;
        };
        let handle = match enclave().prekeys.insert(secrets) {
            Ok(h) => h,
            Err(e) => return EchoStatus::from(&e),
        };
        // SAFETY: Caller guarantees valid writable pointers.
        unsafe {
            out_handle.write(handle);
            out_bundle_json.write(EchoOwnedBytes::from_vec(bundle_json, echo_default_vec_free));
        }
        EchoStatus::Ok
    })
}

/// Initiates a PQXDH + SPQR session against a peer's `PreKeyBundle` JSON.
///
/// # Safety
/// Input views must be valid readable views; output pointers must be valid writable pointers.
#[no_mangle]
pub unsafe extern "C" fn echo_crypto_session_initiate(
    peer_bundle_json: EchoByteView,
    first_plaintext: EchoByteView,
    aad: EchoByteView,
    out_session_handle: *mut EchoHandle,
    out_init_msg_json: *mut EchoOwnedBytes,
) -> EchoStatus {
    echo_ffi_guard!({
        if out_session_handle.is_null() || out_init_msg_json.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        // SAFETY: Caller guarantees valid views.
        let (Ok(bundle_b), Ok(pt_b), Ok(aad_b)) = (
            unsafe { peer_bundle_json.as_slice() },
            unsafe { first_plaintext.as_slice() },
            unsafe { aad.as_slice() },
        ) else {
            return EchoStatus::ErrInvalidArg;
        };
        let Ok(bundle) = serde_json::from_slice::<PreKeyBundle>(bundle_b) else {
            return EchoStatus::ErrInvalidArg;
        };
        let (session, init_msg) = match SpqrSession::initiate_pqxdh(&bundle, pt_b, aad_b) {
            Ok(pair) => pair,
            Err(e) => return EchoStatus::from(&e),
        };
        let Ok(init_json) = serde_json::to_vec(&init_msg) else {
            return EchoStatus::ErrInternalPanic;
        };
        let handle = match enclave().sessions.insert(session) {
            Ok(h) => h,
            Err(e) => return EchoStatus::from(&e),
        };
        // SAFETY: Caller guarantees valid writable pointers.
        unsafe {
            out_session_handle.write(handle);
            out_init_msg_json.write(EchoOwnedBytes::from_vec(init_json, echo_default_vec_free));
        }
        EchoStatus::Ok
    })
}

/// Responds to a PQXDH `PqxdhInitMessage` JSON using a local PreKey handle.
///
/// # Safety
/// Input views must be valid readable views; output pointers must be valid writable pointers.
#[no_mangle]
pub unsafe extern "C" fn echo_crypto_session_respond(
    prekey_handle: EchoHandle,
    init_msg_json: EchoByteView,
    aad: EchoByteView,
    out_session_handle: *mut EchoHandle,
    out_plaintext: *mut EchoOwnedBytes,
) -> EchoStatus {
    echo_ffi_guard!({
        if out_session_handle.is_null() || out_plaintext.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        // SAFETY: Caller guarantees valid views.
        let (Ok(init_b), Ok(aad_b)) = (unsafe { init_msg_json.as_slice() }, unsafe { aad.as_slice() }) else {
            return EchoStatus::ErrInvalidArg;
        };
        let Ok(init_msg) = serde_json::from_slice::<PqxdhInitMessage>(init_b) else {
            return EchoStatus::ErrInvalidArg;
        };
        let res = enclave().prekeys.with_ref(prekey_handle, |secrets| {
            SpqrSession::respond_pqxdh(secrets, &init_msg, aad_b)
        });
        let (session, pt) = match res {
            Ok(pair) => pair,
            Err(e) => return EchoStatus::from(&e),
        };
        let handle = match enclave().sessions.insert(session) {
            Ok(h) => h,
            Err(e) => return EchoStatus::from(&e),
        };
        // SAFETY: Caller guarantees valid writable pointers.
        unsafe {
            out_session_handle.write(handle);
            out_plaintext.write(EchoOwnedBytes::from_vec(pt, echo_default_vec_free));
        }
        EchoStatus::Ok
    })
}

/// Encrypts a message inside an active SPQR session handle.
///
/// # Safety
/// Input views must be readable; `out_packet_json` must be writable.
#[no_mangle]
pub unsafe extern "C" fn echo_crypto_session_encrypt(
    session_handle: EchoHandle,
    plaintext: EchoByteView,
    aad: EchoByteView,
    out_packet_json: *mut EchoOwnedBytes,
) -> EchoStatus {
    echo_ffi_guard!({
        if out_packet_json.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        // SAFETY: Caller guarantees valid views.
        let (Ok(pt_b), Ok(aad_b)) = (unsafe { plaintext.as_slice() }, unsafe { aad.as_slice() }) else {
            return EchoStatus::ErrInvalidArg;
        };
        let pkt = match enclave()
            .sessions
            .with_mut(session_handle, |sess| sess.encrypt(pt_b, aad_b))
        {
            Ok(p) => p,
            Err(e) => return EchoStatus::from(&e),
        };
        let Ok(pkt_json) = serde_json::to_vec(&pkt) else {
            return EchoStatus::ErrInternalPanic;
        };
        // SAFETY: Caller guarantees valid writable pointer.
        unsafe {
            out_packet_json.write(EchoOwnedBytes::from_vec(pkt_json, echo_default_vec_free));
        }
        EchoStatus::Ok
    })
}

/// Decrypts a `RatchetPacket` JSON inside an active SPQR session handle (burning the one-time key).
///
/// # Safety
/// Input views must be readable; `out_plaintext` must be writable.
#[no_mangle]
pub unsafe extern "C" fn echo_crypto_session_decrypt(
    session_handle: EchoHandle,
    packet_json: EchoByteView,
    aad: EchoByteView,
    out_plaintext: *mut EchoOwnedBytes,
) -> EchoStatus {
    echo_ffi_guard!({
        if out_plaintext.is_null() {
            return EchoStatus::ErrInvalidArg;
        }
        // SAFETY: Caller guarantees valid views.
        let (Ok(pkt_b), Ok(aad_b)) = (unsafe { packet_json.as_slice() }, unsafe { aad.as_slice() }) else {
            return EchoStatus::ErrInvalidArg;
        };
        let Ok(pkt) = serde_json::from_slice::<RatchetPacket>(pkt_b) else {
            return EchoStatus::ErrInvalidArg;
        };
        let pt = match enclave()
            .sessions
            .with_mut(session_handle, |sess| sess.decrypt(&pkt, aad_b))
        {
            Ok(p) => p,
            Err(e) => return EchoStatus::from(&e),
        };
        // SAFETY: Caller guarantees valid writable pointer.
        unsafe {
            out_plaintext.write(EchoOwnedBytes::from_vec(pt, echo_default_vec_free));
        }
        EchoStatus::Ok
    })
}

/// Destroys and zeroizes all handles in the enclave (used on account logout or revocation).
#[no_mangle]
pub extern "C" fn echo_crypto_wipe_all() -> EchoStatus {
    echo_ffi_guard!({
        let e = enclave();
        e.sig_keys.clear_all();
        e.prekeys.clear_all();
        e.sessions.clear_all();
        EchoStatus::Ok
    })
}
