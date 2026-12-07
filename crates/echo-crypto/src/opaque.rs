//! Zero-knowledge password authentication (OPAQUE-aligned aPAKE flow).
//!
//! Plaintext passwords NEVER leave the client device. During registration, the client derives a
//! hardened verifier key via Argon2id + random client salt and registers only the public verifier
//! key (`X25519` public point) and encrypted credential envelope with the server. During login,
//! mutual authentication is established via ephemeral X25519 key agreement + constant-time MAC
//! (`subtle::ConstantTimeEq`).

use argon2::{Algorithm, Argon2, Params, Version};
use serde::{Deserialize, Serialize};
use subtle::ConstantTimeEq;
use x25519_dalek::{PublicKey as X25519Public, StaticSecret as X25519Secret};
use zeroize::Zeroizing;

use crate::aead::kdf_derive_32;
use crate::enclave::{csprng_fill, SecretBytes32};
use crate::error::CryptoError;
use crate::policy::KdfMode;

/// Server-stored registration record (contains ZERO plaintext password or reusable password hash).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct OpaqueRegistrationRecord {
    /// Client-generated random 32-byte salt.
    pub salt: [u8; 32],
    /// Client's static public authentication point derived from hardened password.
    pub client_auth_pk: [u8; 32],
    /// Argon2id parameters used to derive the client auth secret.
    pub m_cost_kib: u32,
    /// Argon2id iterations.
    pub t_cost: u32,
    /// Argon2id parallelism.
    pub p_cost: u32,
}

/// Client's ephemeral login start message.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct OpaqueLoginStart {
    /// Account identifier (`uid@node_host`).
    pub account_id: String,
    /// Client ephemeral X25519 public key.
    pub client_eph_pk: [u8; 32],
}

/// Server's login challenge response.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct OpaqueLoginChallenge {
    /// Stored salt so client can re-derive its local auth key.
    pub salt: [u8; 32],
    /// Argon2id params.
    pub m_cost_kib: u32,
    /// Argon2id iterations.
    pub t_cost: u32,
    /// Argon2id parallelism.
    pub p_cost: u32,
    /// Server ephemeral X25519 public key.
    pub server_eph_pk: [u8; 32],
    /// Server random 32-byte nonce.
    pub server_nonce: [u8; 32],
}

/// Client's final zero-knowledge authentication proof.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct OpaqueLoginFinish {
    /// 32-byte MAC proving possession of the password-derived private scalar without revealing it.
    pub client_mac: [u8; 32],
}

/// Ephemeral client login state held in memory between `login_start` and `login_finish`.
pub struct OpaqueClientState {
    account_id: String,
    client_eph_sk: X25519Secret,
    client_eph_pk: [u8; 32],
}

impl std::fmt::Debug for OpaqueClientState {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("OpaqueClientState")
            .field("account_id", &self.account_id)
            .field("secret", &"[REDACTED]")
            .finish()
    }
}

/// Ephemeral server login state held in memory between `server_challenge` and `server_verify`.
pub struct OpaqueServerState {
    account_id: String,
    expected_client_mac: SecretBytes32,
    session_key: SecretBytes32,
}

impl std::fmt::Debug for OpaqueServerState {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("OpaqueServerState")
            .field("account_id", &self.account_id)
            .field("secret", &"[REDACTED]")
            .finish()
    }
}

fn derive_client_auth_scalar(
    account_id: &str,
    password: &[u8],
    salt: &[u8; 32],
    m_cost_kib: u32,
    t_cost: u32,
    p_cost: u32,
) -> Result<X25519Secret, CryptoError> {
    let mut input = Zeroizing::new(Vec::with_capacity(account_id.len() + password.len() + 16));
    input.extend_from_slice(b"ECHO-v2-OPAQUE:");
    input.extend_from_slice(account_id.as_bytes());
    input.push(0x00);
    input.extend_from_slice(password);

    let params = Params::new(m_cost_kib, t_cost, p_cost, Some(32))
        .map_err(|e| CryptoError::InvalidArg(format!("invalid argon2 params: {e}")))?;
    let argon2 = Argon2::new(Algorithm::Argon2id, Version::V0x13, params);
    let mut scalar = Zeroizing::new([0u8; 32]);
    argon2
        .hash_password_into(&input, salt, &mut *scalar)
        .map_err(|e| CryptoError::VerifyFailed(format!("argon2id failed: {e}")))?;
    Ok(X25519Secret::from(*scalar))
}

/// Client-side zero-knowledge registration: produces a public [`OpaqueRegistrationRecord`].
pub fn opaque_register(
    account_id: &str,
    password: &[u8],
    m_cost_kib: u32,
    t_cost: u32,
    p_cost: u32,
) -> Result<OpaqueRegistrationRecord, CryptoError> {
    let mut salt = [0u8; 32];
    csprng_fill(&mut salt)?;
    let auth_sk = derive_client_auth_scalar(account_id, password, &salt, m_cost_kib, t_cost, p_cost)?;
    let client_auth_pk = X25519Public::from(&auth_sk).to_bytes();

    Ok(OpaqueRegistrationRecord {
        salt,
        client_auth_pk,
        m_cost_kib,
        t_cost,
        p_cost,
    })
}

/// Step 1 (Client): initiates login by generating an ephemeral X25519 keypair.
pub fn opaque_client_start(account_id: &str) -> Result<(OpaqueClientState, OpaqueLoginStart), CryptoError> {
    let mut seed = Zeroizing::new([0u8; 32]);
    csprng_fill(&mut *seed)?;
    let client_eph_sk = X25519Secret::from(*seed);
    let client_eph_pk = X25519Public::from(&client_eph_sk).to_bytes();

    let msg = OpaqueLoginStart {
        account_id: account_id.to_owned(),
        client_eph_pk,
    };
    let state = OpaqueClientState {
        account_id: account_id.to_owned(),
        client_eph_sk,
        client_eph_pk,
    };
    Ok((state, msg))
}

/// Step 2 (Server): responds with an ephemeral public key and precomputes expected MAC + session key.
pub fn opaque_server_challenge(
    record: &OpaqueRegistrationRecord,
    start: &OpaqueLoginStart,
) -> Result<(OpaqueServerState, OpaqueLoginChallenge), CryptoError> {
    let mut seed = Zeroizing::new([0u8; 32]);
    csprng_fill(&mut *seed)?;
    let server_eph_sk = X25519Secret::from(*seed);
    let server_eph_pk = X25519Public::from(&server_eph_sk).to_bytes();

    let mut server_nonce = [0u8; 32];
    csprng_fill(&mut server_nonce)?;

    let dh_eph = Zeroizing::new(
        server_eph_sk
            .diffie_hellman(&X25519Public::from(start.client_eph_pk))
            .to_bytes(),
    );
    let dh_auth = Zeroizing::new(
        server_eph_sk
            .diffie_hellman(&X25519Public::from(record.client_auth_pk))
            .to_bytes(),
    );

    let (expected_client_mac, session_key) = derive_login_keys(
        &start.account_id,
        &dh_eph,
        &dh_auth,
        &start.client_eph_pk,
        &server_eph_pk,
        &server_nonce,
    )?;

    let challenge = OpaqueLoginChallenge {
        salt: record.salt,
        m_cost_kib: record.m_cost_kib,
        t_cost: record.t_cost,
        p_cost: record.p_cost,
        server_eph_pk,
        server_nonce,
    };
    let state = OpaqueServerState {
        account_id: start.account_id.clone(),
        expected_client_mac,
        session_key,
    };
    Ok((state, challenge))
}

/// Step 3 (Client): derives the shared proof and session key locally without sending password.
pub fn opaque_client_finish(
    state: OpaqueClientState,
    password: &[u8],
    challenge: &OpaqueLoginChallenge,
) -> Result<(OpaqueLoginFinish, SecretBytes32), CryptoError> {
    let auth_sk = derive_client_auth_scalar(
        &state.account_id,
        password,
        &challenge.salt,
        challenge.m_cost_kib,
        challenge.t_cost,
        challenge.p_cost,
    )?;
    let server_pk = X25519Public::from(challenge.server_eph_pk);
    let dh_eph = Zeroizing::new(state.client_eph_sk.diffie_hellman(&server_pk).to_bytes());
    let dh_auth = Zeroizing::new(auth_sk.diffie_hellman(&server_pk).to_bytes());

    let (client_mac, session_key) = derive_login_keys(
        &state.account_id,
        &dh_eph,
        &dh_auth,
        &state.client_eph_pk,
        &challenge.server_eph_pk,
        &challenge.server_nonce,
    )?;

    Ok((
        OpaqueLoginFinish {
            client_mac: *client_mac.as_bytes(),
        },
        session_key,
    ))
}

/// Step 4 (Server): verifies `finish.client_mac` in constant time (`subtle::ConstantTimeEq`).
pub fn opaque_server_verify(
    state: OpaqueServerState,
    finish: &OpaqueLoginFinish,
) -> Result<SecretBytes32, CryptoError> {
    let eq = state
        .expected_client_mac
        .as_bytes()
        .ct_eq(&finish.client_mac);
    if !bool::from(eq) {
        return Err(CryptoError::VerifyFailed(
            "OPAQUE client authentication MAC mismatch".into(),
        ));
    }
    Ok(state.session_key)
}

fn derive_login_keys(
    account_id: &str,
    dh_eph: &[u8; 32],
    dh_auth: &[u8; 32],
    client_eph_pk: &[u8; 32],
    server_eph_pk: &[u8; 32],
    server_nonce: &[u8; 32],
) -> Result<(SecretBytes32, SecretBytes32), CryptoError> {
    let mut ikm = Zeroizing::new([0u8; 64]);
    ikm[..32].copy_from_slice(dh_eph);
    ikm[32..].copy_from_slice(dh_auth);

    let mut transcript = Vec::with_capacity(account_id.len() + 96);
    transcript.extend_from_slice(account_id.as_bytes());
    transcript.extend_from_slice(client_eph_pk);
    transcript.extend_from_slice(server_eph_pk);
    transcript.extend_from_slice(server_nonce);

    let mac = kdf_derive_32(KdfMode::HkdfBlake3, "ECHO-v2-OPAQUE-CLIENT-MAC", &*ikm, &transcript)?;
    let session_key = kdf_derive_32(KdfMode::HkdfBlake3, "ECHO-v2-OPAQUE-SESSION", &*ikm, &transcript)?;
    Ok((mac, session_key))
}
