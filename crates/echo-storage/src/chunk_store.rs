//! `EncryptedChunkStore` — On-disk AEAD-encrypted (`XChaCha20-Poly1305`) media/file chunk store
//! outside SQLite BLOBs, keyed by BLAKE3 chunk ID with Range-slice support for `echo-media://`
//! and strict filename sanitization against path traversal, Windows reserved names, and Unicode RLO.

use std::fs;
use std::path::{Path, PathBuf};

use chacha20poly1305::{aead::Aead, aead::Payload, KeyInit, XChaCha20Poly1305, XNonce};
use zeroize::{Zeroize, ZeroizeOnDrop};

use crate::error::StorageError;

/// Standard chunk size cap (1 MiB per `PLAN.md` §4.6).
pub const MAX_CHUNK_PLAIN_BYTES: usize = 1024 * 1024;

/// Encrypted on-disk media chunk store.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct EncryptedChunkStore {
    #[zeroize(skip)]
    root_dir: PathBuf,
    master_key: [u8; 32],
}

impl std::fmt::Debug for EncryptedChunkStore {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("EncryptedChunkStore")
            .field("root_dir", &self.root_dir)
            .field("master_key", &"[REDACTED]")
            .finish()
    }
}

impl EncryptedChunkStore {
    /// Opens or creates an encrypted chunk directory.
    pub fn open(root_dir: impl AsRef<Path>, master_key: [u8; 32]) -> Result<Self, StorageError> {
        let dir = root_dir.as_ref().to_path_buf();
        fs::create_dir_all(&dir)?;
        Ok(Self {
            root_dir: dir,
            master_key,
        })
    }

    /// Encrypts `plain_chunk` (`<= 1 MiB`) and writes it to disk under its BLAKE3 hex chunk ID.
    pub fn put_chunk(&self, plain_chunk: &[u8]) -> Result<String, StorageError> {
        if plain_chunk.len() > MAX_CHUNK_PLAIN_BYTES {
            return Err(StorageError::InvalidArg(format!(
                "chunk size {} exceeds 1 MiB limit",
                plain_chunk.len()
            )));
        }

        let chunk_id = blake3::hash(plain_chunk).to_hex().to_string();
        let path = self.chunk_path(&chunk_id)?;
        if path.exists() {
            // Content-addressed deduplication: chunk already safely stored.
            return Ok(chunk_id);
        }

        let mut nonce_bytes = [0u8; 24];
        getrandom::getrandom(&mut nonce_bytes)
            .map_err(|e| StorageError::InvalidArg(format!("csprng failed: {e}")))?;

        let cipher = XChaCha20Poly1305::new_from_slice(&self.master_key)
            .map_err(|_| StorageError::InvalidArg("invalid chunk master key".into()))?;
        let ct = cipher
            .encrypt(
                XNonce::from_slice(&nonce_bytes),
                Payload {
                    msg: plain_chunk,
                    aad: chunk_id.as_bytes(),
                },
            )
            .map_err(|_| StorageError::IntegrityFailed("chunk seal failed".into()))?;

        let mut blob = Vec::with_capacity(24 + ct.len());
        blob.extend_from_slice(&nonce_bytes);
        blob.extend_from_slice(&ct);
        fs::write(&path, &blob)?;
        Ok(chunk_id)
    }

    /// Reads, decrypts, and BLAKE3-verifies a stored chunk by its hex `chunk_id`.
    pub fn get_chunk(&self, chunk_id: &str) -> Result<Vec<u8>, StorageError> {
        let path = self.chunk_path(chunk_id)?;
        if !path.exists() {
            return Err(StorageError::NotFound(chunk_id.to_owned()));
        }
        let blob = fs::read(&path)?;
        if blob.len() < 24 + 16 {
            return Err(StorageError::IntegrityFailed("truncated chunk file".into()));
        }
        let nonce = XNonce::from_slice(&blob[..24]);
        let ct = &blob[24..];

        let cipher = XChaCha20Poly1305::new_from_slice(&self.master_key)
            .map_err(|_| StorageError::InvalidArg("invalid chunk master key".into()))?;
        let pt = cipher
            .decrypt(
                nonce,
                Payload {
                    msg: ct,
                    aad: chunk_id.as_bytes(),
                },
            )
            .map_err(|_| StorageError::IntegrityFailed("chunk AEAD tag mismatch".into()))?;

        let actual_id = blake3::hash(&pt).to_hex().to_string();
        if actual_id != chunk_id {
            return Err(StorageError::IntegrityFailed("chunk BLAKE3 hash mismatch".into()));
        }
        Ok(pt)
    }

    /// Reads an inclusive-start, exclusive-end byte range from a decrypted chunk (for `echo-media://`).
    pub fn get_chunk_range(
        &self,
        chunk_id: &str,
        start: usize,
        end: usize,
    ) -> Result<Vec<u8>, StorageError> {
        let pt = self.get_chunk(chunk_id)?;
        if start > end || end > pt.len() {
            return Err(StorageError::InvalidArg(format!(
                "invalid byte range {start}..{end} for chunk len {}",
                pt.len()
            )));
        }
        Ok(pt[start..end].to_vec())
    }

    fn chunk_path(&self, chunk_id: &str) -> Result<PathBuf, StorageError> {
        if chunk_id.len() != 64 || !chunk_id.bytes().all(|b| b.is_ascii_hexdigit()) {
            return Err(StorageError::InvalidArg("invalid BLAKE3 hex chunk_id".into()));
        }
        Ok(self.root_dir.join(format!("{chunk_id}.echk")))
    }
}

/// Sanitizes an untrusted received filename per `PLAN.md` §8.1:
/// rejects path traversal (`..`, `/`, `\`), control chars, Unicode BiDi RLO (`\u{202E}`),
/// and Windows reserved device names (`CON`, `PRN`, `AUX`, `NUL`, `COM1`-`COM9`, `LPT1`-`LPT9`).
pub fn sanitize_received_filename(raw: &str) -> Result<String, StorageError> {
    let trimmed = raw.trim();
    if trimmed.is_empty() || trimmed.len() > 255 {
        return Err(StorageError::InvalidArg("empty or oversized filename".into()));
    }
    if trimmed.contains("..") || trimmed.contains('/') || trimmed.contains('\\') {
        return Err(StorageError::InvalidArg("path traversal rejected".into()));
    }
    for ch in trimmed.chars() {
        if ch.is_control()
            || matches!(
                ch,
                '\u{202A}'..='\u{202E}' | '\u{2066}'..='\u{2069}' | '\u{200E}' | '\u{200F}'
            )
        {
            return Err(StorageError::InvalidArg(
                "control or BiDi override character rejected".into(),
            ));
        }
    }

    let stem = trimmed
        .split('.')
        .next()
        .unwrap_or(trimmed)
        .to_ascii_uppercase();
    let is_windows_reserved = matches!(
        stem.as_str(),
        "CON"
            | "PRN"
            | "AUX"
            | "NUL"
            | "COM1"
            | "COM2"
            | "COM3"
            | "COM4"
            | "COM5"
            | "COM6"
            | "COM7"
            | "COM8"
            | "COM9"
            | "LPT1"
            | "LPT2"
            | "LPT3"
            | "LPT4"
            | "LPT5"
            | "LPT6"
            | "LPT7"
            | "LPT8"
            | "LPT9"
    );
    if is_windows_reserved {
        return Err(StorageError::InvalidArg(
            "Windows reserved device filename rejected".into(),
        ));
    }

    Ok(trimmed.to_owned())
}
