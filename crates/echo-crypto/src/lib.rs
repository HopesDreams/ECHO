//! `libecho_crypto` — Isolated Hybrid PQC & Private Key Enclave dynamic library (WP-1A).
//!
//! Provides:
//! - 4 built-in presets (`Echo-Balanced`, `Echo-Fortress`, `Echo-Heterogeneous`, `Echo-Compact`)
//!   plus `CustomMixSpec` hybrid policy resolution and anti-downgrade guard.
//! - IND-CCA2 Hybrid KEM Combiner (`X25519 + ML-KEM-{512,768,1024}`).
//! - EUF-CMA Dual Signature Combiner (`Ed25519 + ML-DSA-{44,65,87}`).
//! - Single & Cascaded AEAD (`XChaCha20-Poly1305` / `AES-256-GCM o XChaCha20-Poly1305`) with
//!   256-byte ISO/IEC 7816-4 traffic padding.
//! - 24-word BIP-39 recovery vault (`Argon2id`) and OPAQUE-aligned zero-knowledge password auth.
//! - PQXDH + SPQR Triple Ratchet with one-time key zeroization and `O(1)` replay rejection.
//! - `mlock` + `PR_SET_DUMPABLE=0` private key enclave and C-ABI exports.

#![deny(unsafe_op_in_unsafe_fn)]
#![warn(missing_docs)]

pub mod aead;
pub mod combiner;
pub mod enclave;
pub mod error;
pub mod ffi;
pub mod mls;
pub mod opaque;
pub mod policy;
pub mod pool;
pub mod ratchet;
pub mod vault;

pub use error::CryptoError;
pub use ffi::CRYPTO_CAPABILITIES;
pub use policy::ResolvedSuite;

#[cfg(test)]
mod tests {
    use std::time::Instant;

    use echo_ffi_abi::{EchoByteView, EchoHandle, EchoOwnedBytes, EchoStatus};
    use echo_proto::models::{CryptoPreset, CustomMixSpec};

    use crate::aead::{aead_open, aead_seal};
    use crate::combiner::{
        hybrid_kem_decaps, hybrid_kem_encaps, hybrid_kem_keygen, hybrid_sig_keygen,
        hybrid_sig_sign, hybrid_sig_verify,
    };
    use crate::enclave::csprng_bytes_32;
    use crate::opaque::{
        opaque_client_finish, opaque_client_start, opaque_register, opaque_server_challenge,
        opaque_server_verify,
    };
    use crate::policy::{AeadMode, KdfMode, ResolvedSuite};
    use crate::pool::CryptoComputePool;
    use crate::ratchet::{generate_prekey_bundle, SpqrSession};
    use crate::vault::{
        generate_recovery_mnemonic_24, open_vault_backup, seal_vault_backup_with_params,
    };

    #[test]
    fn hybrid_kem_and_dual_signature_tamper_rejection() {
        for preset in [
            CryptoPreset::EchoBalanced,
            CryptoPreset::EchoFortress,
            CryptoPreset::EchoCompact,
        ] {
            let suite = ResolvedSuite::from_preset(preset).ok();
            assert!(suite.is_some());
            let Some(suite) = suite else { return };

            // 1. Hybrid KEM roundtrip
            let kp = hybrid_kem_keygen(suite.pq_kem).ok();
            assert!(kp.is_some());
            let Some(kp) = kp else { return };
            let enc = hybrid_kem_encaps(&suite, &kp.public).ok();
            assert!(enc.is_some());
            let Some((mut ct, ss_enc)) = enc else { return };
            let ss_dec = hybrid_kem_decaps(&suite, &kp, &ct).ok();
            assert!(ss_dec.is_some());
            if let Some(ss_dec) = ss_dec {
                assert_eq!(ss_enc.as_bytes(), ss_dec.as_bytes());
            }

            // Tamper PQ ciphertext -> derived secret MUST diverge (IND-CCA2 combiner)
            ct.pq_ct[0] ^= 0xFF;
            if let Ok(ss_tampered) = hybrid_kem_decaps(&suite, &kp, &ct) {
                assert_ne!(ss_enc.as_bytes(), ss_tampered.as_bytes());
            }

            // 2. Dual signature roundtrip + classical/PQ tamper rejection
            let sig_kp = hybrid_sig_keygen(suite.pq_sig).ok();
            assert!(sig_kp.is_some());
            let Some(sig_kp) = sig_kp else { return };
            let sig = hybrid_sig_sign(&suite, &sig_kp, b"device-cert", b"hello pqc").ok();
            assert!(sig.is_some());
            let Some(sig) = sig else { return };
            assert!(hybrid_sig_verify(&suite, &sig_kp.public, b"device-cert", b"hello pqc", &sig).is_ok());

            // Tamper classical signature -> MUST fail
            let mut bad_c = sig.clone();
            bad_c.classical_sig[0] ^= 0x01;
            assert!(hybrid_sig_verify(&suite, &sig_kp.public, b"device-cert", b"hello pqc", &bad_c).is_err());

            // Tamper PQ signature -> MUST fail (no classical-only downgrade!)
            let mut bad_pq = sig.clone();
            bad_pq.pq_sig[0] ^= 0x01;
            assert!(hybrid_sig_verify(&suite, &sig_kp.public, b"device-cert", b"hello pqc", &bad_pq).is_err());
        }
    }

    #[test]
    fn custom_mix_and_anti_downgrade_guard() {
        let spec = CustomMixSpec {
            classical_kem: "X25519".into(),
            pq_kems: vec!["ML-KEM-1024".into()],
            classical_sig: "Ed25519".into(),
            pq_sig: "ML-DSA-87".into(),
            aead_chain: vec!["AES-256-GCM".into(), "XChaCha20-Poly1305".into()],
            kdf: "HKDF-SHA3-512".into(),
        };
        let fortress = ResolvedSuite::from_custom_mix(&spec).ok();
        let compact = ResolvedSuite::from_preset(CryptoPreset::EchoCompact).ok();
        assert!(fortress.is_some() && compact.is_some());
        if let (Some(f), Some(c)) = (fortress, compact) {
            assert!(f.check_transition(&c, false).is_err());
            assert!(f.check_transition(&c, true).is_ok());
            assert!(c.check_transition(&f, false).is_ok());
        }
    }

    #[test]
    fn cascaded_aead_roundtrip_and_aad_tamper_rejection() {
        let key = csprng_bytes_32().ok();
        assert!(key.is_some());
        let Some(key) = key else { return };
        let ct = aead_seal(
            AeadMode::CascadedAes256GcmXChaCha20,
            KdfMode::HkdfSha3_512,
            &key,
            b"msg-id-123",
            b"secret message",
        )
        .ok();
        assert!(ct.is_some());
        let Some(ct) = ct else { return };
        let pt = aead_open(
            AeadMode::CascadedAes256GcmXChaCha20,
            KdfMode::HkdfSha3_512,
            &key,
            b"msg-id-123",
            &ct,
        )
        .ok();
        assert_eq!(pt.as_deref(), Some(b"secret message".as_slice()));
        assert!(aead_open(
            AeadMode::CascadedAes256GcmXChaCha20,
            KdfMode::HkdfSha3_512,
            &key,
            b"wrong-aad",
            &ct
        )
        .is_err());
    }

    #[test]
    fn bip39_vault_and_opaque_zero_knowledge_auth() {
        let mnemonic = generate_recovery_mnemonic_24().ok();
        assert!(mnemonic.is_some());
        let Some(mnemonic) = mnemonic else { return };
        assert_eq!(mnemonic.split_whitespace().count(), 24);

        let backup = seal_vault_backup_with_params(
            "alice@echo.example",
            b"correct horse battery staple",
            &mnemonic,
            b"ACCOUNT_ROOT_SECRET_KEY_BYTES",
            4096,
            1,
            1,
        )
        .ok();
        assert!(backup.is_some());
        let Some(backup) = backup else { return };

        let recovered = open_vault_backup(
            "alice@echo.example",
            b"correct horse battery staple",
            &mnemonic,
            &backup,
        )
        .ok();
        assert_eq!(
            recovered.as_deref().map(Vec::as_slice),
            Some(b"ACCOUNT_ROOT_SECRET_KEY_BYTES".as_slice())
        );
        assert!(open_vault_backup("alice@echo.example", b"wrong password", &mnemonic, &backup).is_err());

        // OPAQUE zero-knowledge login
        let record = opaque_register("alice@echo.example", b"s3cr3t-pass", 4096, 1, 1).ok();
        assert!(record.is_some());
        let Some(record) = record else { return };
        let start = opaque_client_start("alice@echo.example").ok();
        assert!(start.is_some());
        let Some((c_state, start_msg)) = start else { return };
        let chal = opaque_server_challenge(&record, &start_msg).ok();
        assert!(chal.is_some());
        let Some((s_state, chal_msg)) = chal else { return };
        let fin = opaque_client_finish(c_state, b"s3cr3t-pass", &chal_msg).ok();
        assert!(fin.is_some());
        let Some((fin_msg, client_sk)) = fin else { return };
        let server_sk = opaque_server_verify(s_state, &fin_msg).ok();
        assert!(server_sk.is_some());
        if let Some(server_sk) = server_sk {
            assert_eq!(client_sk.as_bytes(), server_sk.as_bytes());
        }
    }

    #[test]
    fn pqxdh_spqr_triple_ratchet_replay_rejection_and_perf() {
        let suite = ResolvedSuite::from_preset(CryptoPreset::EchoBalanced).ok();
        assert!(suite.is_some());
        let Some(suite) = suite else { return };

        let prekey = generate_prekey_bundle(suite).ok();
        assert!(prekey.is_some());
        let Some((bob_bundle, bob_secrets)) = prekey else { return };

        let init = SpqrSession::initiate_pqxdh(&bob_bundle, b"hello bob offline!", b"conv-1").ok();
        assert!(init.is_some());
        let Some((mut alice, init_msg)) = init else { return };

        let resp = SpqrSession::respond_pqxdh(&bob_secrets, &init_msg, b"conv-1").ok();
        assert!(resp.is_some());
        let Some((mut bob, first_pt)) = resp else { return };
        assert_eq!(first_pt, b"hello bob offline!");

        // Replay of initial packet MUST be rejected with ErrReplayDetected
        let replay = bob.decrypt(&init_msg.first_packet, b"conv-1");
        assert!(matches!(replay, Err(crate::CryptoError::ReplayDetected)));

        // Multi-turn bidirectional exchange triggering DH + PQ-KEM ratchet epochs
        for turn in 0..6u32 {
            let msg_b = format!("bob turn {turn}");
            let pkt_b = bob.encrypt(msg_b.as_bytes(), b"conv-1").ok();
            assert!(pkt_b.is_some());
            if let Some(pkt_b) = pkt_b {
                let dec_a = alice.decrypt(&pkt_b, b"conv-1").ok();
                assert_eq!(dec_a.as_deref(), Some(msg_b.as_bytes()));
                assert!(matches!(
                    alice.decrypt(&pkt_b, b"conv-1"),
                    Err(crate::CryptoError::ReplayDetected)
                ));
            }

            let msg_a = format!("alice turn {turn}");
            let pkt_a = alice.encrypt(msg_a.as_bytes(), b"conv-1").ok();
            assert!(pkt_a.is_some());
            if let Some(pkt_a) = pkt_a {
                let dec_b = bob.decrypt(&pkt_a, b"conv-1").ok();
                assert_eq!(dec_b.as_deref(), Some(msg_a.as_bytes()));
            }
        }

        // Release-mode latency benchmark assertion (< 0.8ms per Echo-Balanced ratchet msg)
        let iters = 100usize;
        let start = Instant::now();
        for _ in 0..iters {
            if let Ok(pkt) = alice.encrypt(b"benchmark short chat message", b"conv-1") {
                let _ = bob.decrypt(&pkt, b"conv-1");
            }
        }
        let avg_us = start.elapsed().as_micros() / (iters as u128);
        #[cfg(not(debug_assertions))]
        assert!(
            avg_us < 800,
            "Echo-Balanced ratchet encrypt+decrypt avg {avg_us}us exceeded 800us SLO"
        );
        let _ = avg_us;
    }

    #[test]
    fn ffi_enclave_handles_and_compute_pool() {
        assert_eq!(crate::ffi::echo_crypto_init(), EchoStatus::Ok);

        let mut sig_h = EchoHandle::INVALID;
        let mut pk_bytes = EchoOwnedBytes::EMPTY;
        // SAFETY: Valid local pointers for FFI roundtrip test.
        let st = unsafe {
            crate::ffi::echo_crypto_sig_keygen(
                CryptoPreset::EchoBalanced as i32,
                &mut sig_h,
                &mut pk_bytes,
            )
        };
        assert_eq!(st, EchoStatus::Ok);
        assert!(!sig_h.is_invalid());

        let mut sig_bytes = EchoOwnedBytes::EMPTY;
        // SAFETY: Valid local pointers and views.
        let st = unsafe {
            crate::ffi::echo_crypto_sig_sign(
                sig_h,
                EchoByteView::from_slice(b"ctx"),
                EchoByteView::from_slice(b"payload"),
                &mut sig_bytes,
            )
        };
        assert_eq!(st, EchoStatus::Ok);

        // SAFETY: Valid local views.
        let st = unsafe {
            crate::ffi::echo_crypto_sig_verify(
                CryptoPreset::EchoBalanced as i32,
                EchoByteView::from_slice(pk_bytes.as_slice()),
                EchoByteView::from_slice(b"ctx"),
                EchoByteView::from_slice(b"payload"),
                EchoByteView::from_slice(sig_bytes.as_slice()),
            )
        };
        assert_eq!(st, EchoStatus::Ok);

        assert_eq!(crate::ffi::echo_crypto_wipe_all(), EchoStatus::Ok);

        // Compute pool sanity test
        let pool = CryptoComputePool::new(2, 8).ok();
        assert!(pool.is_some());
        if let Some(pool) = pool {
            let val = pool.execute(|| 21 * 2).ok();
            assert_eq!(val, Some(42));
        }
    }
}
