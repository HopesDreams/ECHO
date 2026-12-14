//! KDF derivation (`HKDF-BLAKE3` / `HKDF-SHA3-512`) and single / cascaded AEAD
//! (`ChaCha20-Poly1305`, `XChaCha20-Poly1305`, and `AES-256-GCM o XChaCha20-Poly1305`)
//! integrated with ISO/IEC 7816-4 256-byte traffic-length padding.

use aes_gcm::{aead::Aead, aead::Payload, Aes256Gcm, KeyInit, Nonce as AesNonce};
use chacha20poly1305::{ChaCha20Poly1305, Nonce as ChaChaNonce, XChaCha20Poly1305, XNonce};
use echo_proto::{pad_256, unpad_256};
use hkdf::Hkdf;
use sha3::Sha3_512;
use zeroize::Zeroizing;

use crate::enclave::SecretBytes32;
use crate::error::CryptoError;
use crate::policy::{AeadMode, KdfMode};

/// Derives `out.len()` bytes of key material using the configured [`KdfMode`].
pub fn kdf_derive(
    mode: KdfMode,
    label: &str,
    ikm: &[u8],
    info: &[u8],
    out: &mut [u8],
) -> Result<(), CryptoError> {
    match mode {
        KdfMode::HkdfBlake3 => {
            let mut hasher = blake3::Hasher::new_derive_key(label);
            hasher.update(&(ikm.len() as u64).to_be_bytes());
            hasher.update(ikm);
            hasher.update(&(info.len() as u64).to_be_bytes());
            hasher.update(info);
            hasher.finalize_xof().fill(out);
            Ok(())
        }
        KdfMode::HkdfSha3_512 => {
            let hk = Hkdf::<Sha3_512>::new(Some(label.as_bytes()), ikm);
            hk.expand(info, out)
                .map_err(|_| CryptoError::InvalidArg("HKDF-SHA3-512 output length too large".into()))
        }
    }
}

/// Convenience helper deriving a 32-byte [`SecretBytes32`].
pub fn kdf_derive_32(
    mode: KdfMode,
    label: &str,
    ikm: &[u8],
    info: &[u8],
) -> Result<SecretBytes32, CryptoError> {
    let mut out = [0u8; 32];
    kdf_derive(mode, label, ikm, info, &mut out)?;
    Ok(SecretBytes32(out))
}

/// Pads `plaintext` to a 256-byte boundary (ISO/IEC 7816-4) and encrypts with the selected
/// [`AeadMode`], binding `aad` into every encryption layer.
///
/// For [`AeadMode::CascadedAes256GcmXChaCha20`], independent `(K_inner, N_inner)` and
/// `(K_outer, N_outer)` are derived via `kdf_mode`; inner layer uses `XChaCha20-Poly1305` and
/// outer layer wraps with `AES-256-GCM`.
pub fn aead_seal(
    aead_mode: AeadMode,
    kdf_mode: KdfMode,
    msg_key: &SecretBytes32,
    aad: &[u8],
    plaintext: &[u8],
) -> Result<Vec<u8>, CryptoError> {
    let padded = Zeroizing::new(pad_256(plaintext)?);

    match aead_mode {
        AeadMode::ChaCha20Poly1305 => {
            let mut km = Zeroizing::new([0u8; 44]);
            kdf_derive(kdf_mode, "ECHO-v2-AEAD-CHACHA20", msg_key.as_bytes(), aad, &mut *km)?;
            let cipher = ChaCha20Poly1305::new_from_slice(&km[..32])
                .map_err(|_| CryptoError::InvalidArg("invalid ChaCha20 key".into()))?;
            let nonce = ChaChaNonce::from_slice(&km[32..44]);
            cipher
                .encrypt(nonce, Payload { msg: &padded, aad })
                .map_err(|_| CryptoError::VerifyFailed("ChaCha20-Poly1305 seal failed".into()))
        }
        AeadMode::XChaCha20Poly1305 => {
            let mut km = Zeroizing::new([0u8; 56]);
            kdf_derive(kdf_mode, "ECHO-v2-AEAD-XCHACHA20", msg_key.as_bytes(), aad, &mut *km)?;
            let cipher = XChaCha20Poly1305::new_from_slice(&km[..32])
                .map_err(|_| CryptoError::InvalidArg("invalid XChaCha20 key".into()))?;
            let nonce = XNonce::from_slice(&km[32..56]);
            cipher
                .encrypt(nonce, Payload { msg: &padded, aad })
                .map_err(|_| CryptoError::VerifyFailed("XChaCha20-Poly1305 seal failed".into()))
        }
        AeadMode::CascadedAes256GcmXChaCha20 => {
            // Derive two completely independent key+nonce pairs:
            // Inner: XChaCha20-Poly1305 (32B key + 24B nonce = 56B)
            // Outer: AES-256-GCM        (32B key + 12B nonce = 44B)
            let mut km = Zeroizing::new([0u8; 100]);
            kdf_derive(kdf_mode, "ECHO-v2-AEAD-CASCADED", msg_key.as_bytes(), aad, &mut *km)?;

            let inner_cipher = XChaCha20Poly1305::new_from_slice(&km[..32])
                .map_err(|_| CryptoError::InvalidArg("invalid inner XChaCha20 key".into()))?;
            let inner_nonce = XNonce::from_slice(&km[32..56]);
            let inner_ct = inner_cipher
                .encrypt(inner_nonce, Payload { msg: &padded, aad })
                .map_err(|_| CryptoError::VerifyFailed("inner XChaCha20 seal failed".into()))?;

            let outer_cipher = Aes256Gcm::new_from_slice(&km[56..88])
                .map_err(|_| CryptoError::InvalidArg("invalid outer AES-256-GCM key".into()))?;
            let outer_nonce = AesNonce::from_slice(&km[88..100]);
            outer_cipher
                .encrypt(outer_nonce, Payload { msg: &inner_ct, aad })
                .map_err(|_| CryptoError::VerifyFailed("outer AES-256-GCM seal failed".into()))
        }
    }
}

/// Decrypts `ciphertext` with [`AeadMode`] and removes 256-byte ISO/IEC 7816-4 padding.
pub fn aead_open(
    aead_mode: AeadMode,
    kdf_mode: KdfMode,
    msg_key: &SecretBytes32,
    aad: &[u8],
    ciphertext: &[u8],
) -> Result<Vec<u8>, CryptoError> {
    let padded = match aead_mode {
        AeadMode::ChaCha20Poly1305 => {
            let mut km = Zeroizing::new([0u8; 44]);
            kdf_derive(kdf_mode, "ECHO-v2-AEAD-CHACHA20", msg_key.as_bytes(), aad, &mut *km)?;
            let cipher = ChaCha20Poly1305::new_from_slice(&km[..32])
                .map_err(|_| CryptoError::InvalidArg("invalid ChaCha20 key".into()))?;
            let nonce = ChaChaNonce::from_slice(&km[32..44]);
            Zeroizing::new(
                cipher
                    .decrypt(nonce, Payload { msg: ciphertext, aad })
                    .map_err(|_| CryptoError::VerifyFailed("ChaCha20-Poly1305 tag mismatch".into()))?,
            )
        }
        AeadMode::XChaCha20Poly1305 => {
            let mut km = Zeroizing::new([0u8; 56]);
            kdf_derive(kdf_mode, "ECHO-v2-AEAD-XCHACHA20", msg_key.as_bytes(), aad, &mut *km)?;
            let cipher = XChaCha20Poly1305::new_from_slice(&km[..32])
                .map_err(|_| CryptoError::InvalidArg("invalid XChaCha20 key".into()))?;
            let nonce = XNonce::from_slice(&km[32..56]);
            Zeroizing::new(
                cipher
                    .decrypt(nonce, Payload { msg: ciphertext, aad })
                    .map_err(|_| CryptoError::VerifyFailed("XChaCha20-Poly1305 tag mismatch".into()))?,
            )
        }
        AeadMode::CascadedAes256GcmXChaCha20 => {
            let mut km = Zeroizing::new([0u8; 100]);
            kdf_derive(kdf_mode, "ECHO-v2-AEAD-CASCADED", msg_key.as_bytes(), aad, &mut *km)?;

            let outer_cipher = Aes256Gcm::new_from_slice(&km[56..88])
                .map_err(|_| CryptoError::InvalidArg("invalid outer AES-256-GCM key".into()))?;
            let outer_nonce = AesNonce::from_slice(&km[88..100]);
            let inner_ct = outer_cipher
                .decrypt(outer_nonce, Payload { msg: ciphertext, aad })
                .map_err(|_| CryptoError::VerifyFailed("outer AES-256-GCM tag mismatch".into()))?;

            let inner_cipher = XChaCha20Poly1305::new_from_slice(&km[..32])
                .map_err(|_| CryptoError::InvalidArg("invalid inner XChaCha20 key".into()))?;
            let inner_nonce = XNonce::from_slice(&km[32..56]);
            Zeroizing::new(
                inner_cipher
                    .decrypt(inner_nonce, Payload { msg: &inner_ct, aad })
                    .map_err(|_| CryptoError::VerifyFailed("inner XChaCha20 tag mismatch".into()))?,
            )
        }
    };

    Ok(unpad_256(&padded)?.to_vec())
}
