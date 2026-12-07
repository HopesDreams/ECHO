//! Hybrid PQXDH asynchronous session bootstrap and SPQR Triple Ratchet:
//! 1. Symmetric Chain Ratchet (per-message forward secrecy, immediate key zeroization).
//! 2. Classical X25519 DH Ratchet (per-turn post-compromise security).
//! 3. Periodic Post-Quantum KEM Ratchet (ML-KEM-512/768/1024 woven into RootKey).
//!
//! Includes deterministic `O(1)` replay protection: every decrypted message key is burned
//! (`Zeroize`) and recorded in a consumed-key set / sliding window.

use std::collections::{HashMap, HashSet};
use std::fmt;

use serde::{Deserialize, Serialize};
use x25519_dalek::{PublicKey as X25519Public, StaticSecret as X25519Secret};
use zeroize::Zeroizing;

use crate::aead::{aead_open, aead_seal, kdf_derive};
use crate::combiner::{
    hybrid_kem_decaps, hybrid_kem_encaps, hybrid_kem_keygen, HybridKemCiphertext, HybridKemKeypair,
    HybridKemPublicKey,
};
use crate::enclave::{csprng_fill, SecretBytes32};
use crate::error::CryptoError;
use crate::policy::ResolvedSuite;

/// Maximum skipped out-of-order message keys cached per session (anti-DoS cap).
const MAX_SKIPPED_KEYS: usize = 256;

/// Number of DH turns between PQ-KEM ratchet weaves.
const PQ_RATCHET_INTERVAL: u32 = 4;

/// Public PreKey bundle published to the node directory for offline PQXDH initiation.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PreKeyBundle {
    /// Negotiated or preferred suite.
    pub suite: ResolvedSuite,
    /// Recipient's signed hybrid PreKey public half.
    pub signed_prekey_pk: HybridKemPublicKey,
    /// Recipient's initial classical DH ratchet public key.
    pub ratchet_dh_pk: [u8; 32],
}

/// Private PreKey secrets held inside the recipient's enclave.
pub struct PreKeySecrets {
    /// Suite bound to this PreKey.
    pub suite: ResolvedSuite,
    /// Hybrid KEM keypair for PQXDH.
    pub signed_prekey: HybridKemKeypair,
    /// Initial DH ratchet private key.
    pub ratchet_dh_sk: X25519Secret,
    /// Initial DH ratchet public key.
    pub ratchet_dh_pk: [u8; 32],
}

impl fmt::Debug for PreKeySecrets {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("PreKeySecrets")
            .field("suite", &self.suite)
            .field("secrets", &"[REDACTED]")
            .finish()
    }
}

/// Initial PQXDH handshake header sent with the initiator's first message.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PqxdhInitMessage {
    /// Suite policy hash.
    pub policy_hash: [u8; 32],
    /// Hybrid KEM ciphertext encapsulated to recipient's signed PreKey.
    pub kem_ct: HybridKemCiphertext,
    /// Initiator's first ratchet packet.
    pub first_packet: RatchetPacket,
}

/// Wire packet for a single SPQR Triple Ratchet message.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RatchetPacket {
    /// Sender's current classical X25519 ratchet public key.
    pub dh_pub: [u8; 32],
    /// Monotonic PQ ratchet epoch counter.
    pub pq_epoch: u32,
    /// Message index within the current sending chain.
    pub chain_index: u32,
    /// Length of the previous sending chain (for out-of-order skipped key calculation).
    pub prev_chain_len: u32,
    /// Optional PQ-KEM ciphertext when advancing `pq_epoch`.
    pub pq_ct: Option<HybridKemCiphertext>,
    /// Optional next PQ-KEM public key advertised by sender for peer's next PQ ratchet step.
    pub next_pq_pk: Option<HybridKemPublicKey>,
    /// AEAD ciphertext (padded to 256B boundary before encryption).
    pub ciphertext: Vec<u8>,
}

/// Active SPQR Triple Ratchet session state (lives strictly inside `libecho_crypto`).
pub struct SpqrSession {
    suite: ResolvedSuite,
    root_key: SecretBytes32,
    dh_local_sk: X25519Secret,
    dh_local_pk: [u8; 32],
    dh_remote_pk: [u8; 32],
    send_chain_key: Option<SecretBytes32>,
    recv_chain_key: Option<SecretBytes32>,
    send_index: u32,
    recv_index: u32,
    prev_send_len: u32,
    pq_epoch: u32,
    turns_since_pq: u32,
    local_pq_kem: HybridKemKeypair,
    remote_pq_pk: Option<HybridKemPublicKey>,
    /// Skipped out-of-order message keys keyed by `(dh_pub, pq_epoch, chain_index)`.
    skipped_keys: HashMap<([u8; 32], u32, u32), SecretBytes32>,
    /// Consumed message identifiers for deterministic `O(1)` replay rejection.
    consumed_ids: HashSet<([u8; 32], u32, u32)>,
}

impl fmt::Debug for SpqrSession {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("SpqrSession")
            .field("pq_epoch", &self.pq_epoch)
            .field("send_index", &self.send_index)
            .field("recv_index", &self.recv_index)
            .field("keys", &"[REDACTED]")
            .finish()
    }
}

/// Generates a recipient PreKey bundle & enclave secrets for asynchronous PQXDH.
pub fn generate_prekey_bundle(suite: ResolvedSuite) -> Result<(PreKeyBundle, PreKeySecrets), CryptoError> {
    let signed_prekey = hybrid_kem_keygen(suite.pq_kem)?;
    let mut dh_seed = Zeroizing::new([0u8; 32]);
    csprng_fill(&mut *dh_seed)?;
    let ratchet_dh_sk = X25519Secret::from(*dh_seed);
    let ratchet_dh_pk = X25519Public::from(&ratchet_dh_sk).to_bytes();

    let bundle = PreKeyBundle {
        suite,
        signed_prekey_pk: signed_prekey.public.clone(),
        ratchet_dh_pk,
    };
    let secrets = PreKeySecrets {
        suite,
        signed_prekey,
        ratchet_dh_sk,
        ratchet_dh_pk,
    };
    Ok((bundle, secrets))
}

impl SpqrSession {
    /// Initiator-side PQXDH bootstrap: establishes a session and encrypts the first message
    /// immediately even if the recipient is offline.
    pub fn initiate_pqxdh(
        peer_bundle: &PreKeyBundle,
        first_plaintext: &[u8],
        aad: &[u8],
    ) -> Result<(Self, PqxdhInitMessage), CryptoError> {
        let suite = peer_bundle.suite;
        let (kem_ct, initial_root) = hybrid_kem_encaps(&suite, &peer_bundle.signed_prekey_pk)?;

        let mut dh_seed = Zeroizing::new([0u8; 32]);
        csprng_fill(&mut *dh_seed)?;
        let dh_local_sk = X25519Secret::from(*dh_seed);
        let dh_local_pk = X25519Public::from(&dh_local_sk).to_bytes();

        let dh_out = Zeroizing::new(
            dh_local_sk
                .diffie_hellman(&X25519Public::from(peer_bundle.ratchet_dh_pk))
                .to_bytes(),
        );
        let (root_key, send_chain_key) = kdf_rk(&suite, &initial_root, &*dh_out)?;
        let local_pq_kem = hybrid_kem_keygen(suite.pq_kem)?;

        let mut session = Self {
            suite,
            root_key,
            dh_local_sk,
            dh_local_pk,
            dh_remote_pk: peer_bundle.ratchet_dh_pk,
            send_chain_key: Some(send_chain_key),
            recv_chain_key: None,
            send_index: 0,
            recv_index: 0,
            prev_send_len: 0,
            pq_epoch: 0,
            turns_since_pq: 0,
            local_pq_kem,
            remote_pq_pk: Some(peer_bundle.signed_prekey_pk.clone()),
            skipped_keys: HashMap::new(),
            consumed_ids: HashSet::new(),
        };

        let first_packet = session.encrypt(first_plaintext, aad)?;
        let init_msg = PqxdhInitMessage {
            policy_hash: suite.policy_hash,
            kem_ct,
            first_packet,
        };
        Ok((session, init_msg))
    }

    /// Responder-side PQXDH bootstrap: decapsulates `init_msg`, initializes the SPQR session,
    /// and decrypts the initiator's first message.
    pub fn respond_pqxdh(
        local_secrets: &PreKeySecrets,
        init_msg: &PqxdhInitMessage,
        aad: &[u8],
    ) -> Result<(Self, Vec<u8>), CryptoError> {
        let suite = local_secrets.suite;
        if init_msg.policy_hash != suite.policy_hash {
            return Err(CryptoError::VerifyFailed(
                "PQXDH policy_hash mismatch".into(),
            ));
        }

        let initial_root = hybrid_kem_decaps(&suite, &local_secrets.signed_prekey, &init_msg.kem_ct)?;
        let mut dh_clone_seed = Zeroizing::new(local_secrets.ratchet_dh_sk.to_bytes());
        let dh_local_sk = X25519Secret::from(*dh_clone_seed);
        dh_clone_seed.iter_mut().for_each(|b| *b = 0);

        let local_pq_kem = hybrid_kem_keygen(suite.pq_kem)?;

        let mut session = Self {
            suite,
            root_key: initial_root,
            dh_local_sk,
            dh_local_pk: local_secrets.ratchet_dh_pk,
            dh_remote_pk: [0u8; 32],
            send_chain_key: None,
            recv_chain_key: None,
            send_index: 0,
            recv_index: 0,
            prev_send_len: 0,
            pq_epoch: 0,
            turns_since_pq: 0,
            local_pq_kem,
            remote_pq_pk: None,
            skipped_keys: HashMap::new(),
            consumed_ids: HashSet::new(),
        };

        let plaintext = session.decrypt(&init_msg.first_packet, aad)?;
        Ok((session, plaintext))
    }

    /// Encrypts `plaintext` with the next one-time SPQR message key and binds `aad` + header metadata.
    pub fn encrypt(&mut self, plaintext: &[u8], aad: &[u8]) -> Result<RatchetPacket, CryptoError> {
        // Perform PQ-KEM ratchet weave periodically when peer PQ public key is available.
        let mut pq_ct = None;
        if self.turns_since_pq >= PQ_RATCHET_INTERVAL {
            if let Some(peer_pq_pk) = self.remote_pq_pk.clone() {
                let (ct, pq_ss) = hybrid_kem_encaps(&self.suite, &peer_pq_pk)?;
                let (new_rk, new_ck) = kdf_rk(&self.suite, &self.root_key, pq_ss.as_bytes())?;
                self.root_key = new_rk;
                self.send_chain_key = Some(new_ck);
                self.prev_send_len = self.send_index;
                self.send_index = 0;
                self.pq_epoch = self.pq_epoch.saturating_add(1);
                self.turns_since_pq = 0;
                pq_ct = Some(ct);
            }
        }

        if self.send_chain_key.is_none() {
            // Fresh DH ratchet step on sending turn.
            let mut dh_seed = Zeroizing::new([0u8; 32]);
            csprng_fill(&mut *dh_seed)?;
            self.dh_local_sk = X25519Secret::from(*dh_seed);
            self.dh_local_pk = X25519Public::from(&self.dh_local_sk).to_bytes();
            let dh_out = Zeroizing::new(
                self.dh_local_sk
                    .diffie_hellman(&X25519Public::from(self.dh_remote_pk))
                    .to_bytes(),
            );
            let (new_rk, new_send_ck) = kdf_rk(&self.suite, &self.root_key, &*dh_out)?;
            self.root_key = new_rk;
            self.send_chain_key = Some(new_send_ck);
            self.prev_send_len = self.send_index;
            self.send_index = 0;
            self.turns_since_pq = self.turns_since_pq.saturating_add(1);
        }

        let ck = self
            .send_chain_key
            .take()
            .ok_or_else(|| CryptoError::InvalidArg("missing send chain key".into()))?;
        let (next_ck, msg_key) = kdf_ck(&self.suite, &ck)?;
        self.send_chain_key = Some(next_ck);

        let chain_index = self.send_index;
        self.send_index = self.send_index.saturating_add(1);

        let next_pq_pk = if chain_index == 0 {
            Some(self.local_pq_kem.public.clone())
        } else {
            None
        };

        let full_aad = build_ratchet_aad(aad, &self.dh_local_pk, self.pq_epoch, chain_index);
        let ciphertext = aead_seal(self.suite.aead, self.suite.kdf, &msg_key, &full_aad, plaintext)?;
        // `msg_key` is automatically zeroized on drop here!

        Ok(RatchetPacket {
            dh_pub: self.dh_local_pk,
            pq_epoch: self.pq_epoch,
            chain_index,
            prev_chain_len: self.prev_send_len,
            pq_ct,
            next_pq_pk,
            ciphertext,
        })
    }

    /// Decrypts `packet` using a one-time message key, immediately zeroizing the key and marking
    /// `(dh_pub, pq_epoch, chain_index)` consumed so any replay is deterministically rejected.
    pub fn decrypt(&mut self, packet: &RatchetPacket, aad: &[u8]) -> Result<Vec<u8>, CryptoError> {
        let msg_id = (packet.dh_pub, packet.pq_epoch, packet.chain_index);
        if self.consumed_ids.contains(&msg_id) {
            return Err(CryptoError::ReplayDetected);
        }

        let full_aad = build_ratchet_aad(aad, &packet.dh_pub, packet.pq_epoch, packet.chain_index);

        // 1. Check skipped out-of-order key cache first.
        if let Some(skipped_key) = self.skipped_keys.remove(&msg_id) {
            let pt = aead_open(self.suite.aead, self.suite.kdf, &skipped_key, &full_aad, &packet.ciphertext)?;
            self.consumed_ids.insert(msg_id);
            return Ok(pt);
        }

        // 2. If peer advertised a fresh PQ-KEM public key, store it for our next PQ ratchet weave.
        if let Some(ref peer_pq) = packet.next_pq_pk {
            self.remote_pq_pk = Some(peer_pq.clone());
        }

        // 3. Advance DH ratchet if peer rotated `dh_pub`.
        if packet.dh_pub != self.dh_remote_pk {
            self.skip_message_keys(packet.prev_chain_len)?;
            self.dh_remote_pk = packet.dh_pub;
            let dh_out = Zeroizing::new(
                self.dh_local_sk
                    .diffie_hellman(&X25519Public::from(self.dh_remote_pk))
                    .to_bytes(),
            );
            let (new_rk, new_recv_ck) = kdf_rk(&self.suite, &self.root_key, &*dh_out)?;
            self.root_key = new_rk;
            self.recv_chain_key = Some(new_recv_ck);
            self.recv_index = 0;
            // Invalidate send chain so next outbound message triggers our DH turn.
            self.send_chain_key = None;
        }

        // 4. Advance PQ-KEM ratchet if packet carries a PQ ciphertext.
        if let Some(ref pq_ct) = packet.pq_ct {
            let pq_ss = hybrid_kem_decaps(&self.suite, &self.local_pq_kem, pq_ct)?;
            let (new_rk, new_recv_ck) = kdf_rk(&self.suite, &self.root_key, pq_ss.as_bytes())?;
            self.root_key = new_rk;
            self.recv_chain_key = Some(new_recv_ck);
            self.recv_index = 0;
            self.pq_epoch = packet.pq_epoch;
            self.local_pq_kem = hybrid_kem_keygen(self.suite.pq_kem)?;
        }

        // 5. Skip intermediate keys if messages arrived out-of-order.
        if packet.chain_index < self.recv_index {
            return Err(CryptoError::ReplayDetected);
        }
        self.skip_message_keys(packet.chain_index)?;

        let ck = self
            .recv_chain_key
            .take()
            .ok_or_else(|| CryptoError::VerifyFailed("missing receive chain key".into()))?;
        let (next_ck, msg_key) = kdf_ck(&self.suite, &ck)?;
        self.recv_chain_key = Some(next_ck);
        self.recv_index = self.recv_index.saturating_add(1);

        let plaintext = aead_open(self.suite.aead, self.suite.kdf, &msg_key, &full_aad, &packet.ciphertext)?;
        // `msg_key` is zeroized on drop and marked consumed!
        self.consumed_ids.insert(msg_id);
        Ok(plaintext)
    }

    fn skip_message_keys(&mut self, until_index: u32) -> Result<(), CryptoError> {
        if self.recv_chain_key.is_none() || until_index <= self.recv_index {
            return Ok(());
        }
        let delta = (until_index - self.recv_index) as usize;
        if self.skipped_keys.len() + delta > MAX_SKIPPED_KEYS {
            return Err(CryptoError::InvalidArg("too many skipped ratchet keys".into()));
        }
        while self.recv_index < until_index {
            let ck = self
                .recv_chain_key
                .take()
                .ok_or_else(|| CryptoError::VerifyFailed("missing receive chain key".into()))?;
            let (next_ck, mk) = kdf_ck(&self.suite, &ck)?;
            self.recv_chain_key = Some(next_ck);
            self.skipped_keys
                .insert((self.dh_remote_pk, self.pq_epoch, self.recv_index), mk);
            self.recv_index = self.recv_index.saturating_add(1);
        }
        Ok(())
    }
}

fn kdf_rk(
    suite: &ResolvedSuite,
    root_key: &SecretBytes32,
    input: &[u8],
) -> Result<(SecretBytes32, SecretBytes32), CryptoError> {
    let mut ikm = Zeroizing::new(Vec::with_capacity(32 + input.len()));
    ikm.extend_from_slice(root_key.as_bytes());
    ikm.extend_from_slice(input);

    let mut out = Zeroizing::new([0u8; 64]);
    kdf_derive(suite.kdf, "ECHO-v2-SPQR-RK", &ikm, &suite.policy_hash, &mut *out)?;

    let mut rk = [0u8; 32];
    let mut ck = [0u8; 32];
    rk.copy_from_slice(&out[..32]);
    ck.copy_from_slice(&out[32..]);
    Ok((SecretBytes32(rk), SecretBytes32(ck)))
}

fn kdf_ck(
    suite: &ResolvedSuite,
    chain_key: &SecretBytes32,
) -> Result<(SecretBytes32, SecretBytes32), CryptoError> {
    let mut out = Zeroizing::new([0u8; 64]);
    kdf_derive(
        suite.kdf,
        "ECHO-v2-SPQR-CK",
        chain_key.as_bytes(),
        &suite.policy_hash,
        &mut *out,
    )?;
    let mut next_ck = [0u8; 32];
    let mut msg_key = [0u8; 32];
    next_ck.copy_from_slice(&out[..32]);
    msg_key.copy_from_slice(&out[32..]);
    Ok((SecretBytes32(next_ck), SecretBytes32(msg_key)))
}

fn build_ratchet_aad(aad: &[u8], dh_pub: &[u8; 32], pq_epoch: u32, chain_index: u32) -> Vec<u8> {
    let mut out = Vec::with_capacity(aad.len() + 40);
    out.extend_from_slice(dh_pub);
    out.extend_from_slice(&pq_epoch.to_be_bytes());
    out.extend_from_slice(&chain_index.to_be_bytes());
    out.extend_from_slice(aad);
    out
}
