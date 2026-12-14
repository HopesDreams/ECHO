//! `1 MiB` BLAKE3 Merkle Tree encrypted chunked file transfer with breakpoint resume (`WP-4`).

use std::collections::BTreeMap;

use echo_crypto::aead::{aead_open, aead_seal, kdf_derive_32};
use echo_crypto::enclave::{csprng_bytes_32, SecretBytes32};
use echo_crypto::policy::{AeadMode, KdfMode};
use echo_storage::sanitize_received_filename;
use serde::{Deserialize, Serialize};

use crate::error::CoreError;

/// Standard chunk size (1 MiB per `PLAN.md` §4.6).
pub const FILE_CHUNK_SIZE: usize = 1024 * 1024;

/// Encrypted file manifest sent inside an E2EE chat message.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct FileMerkleManifest {
    /// Sanitized display filename.
    pub filename: String,
    /// Total plaintext file size in bytes.
    pub total_size: usize,
    /// Chunk size used for slicing (default 1 MiB, configurable for tests).
    pub chunk_size: usize,
    /// Ordered BLAKE3 hashes of each plaintext chunk.
    pub chunk_hashes: Vec<[u8; 32]>,
    /// BLAKE3 Merkle root computed over `chunk_hashes`.
    pub merkle_root: [u8; 32],
    /// Optional 32-byte ThumbHash preview for instant 0ms UI blur rendering.
    pub thumbhash: Option<Vec<u8>>,
}

/// Single AEAD-encrypted file chunk transmitted over QUIC `P3FileChunk` stream.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct EncryptedFileChunk {
    /// Zero-based chunk index.
    pub index: usize,
    /// AEAD ciphertext of this chunk.
    pub ciphertext: Vec<u8>,
}

/// Computes a binary BLAKE3 Merkle root over `chunk_hashes`.
pub fn compute_merkle_root(chunk_hashes: &[[u8; 32]]) -> [u8; 32] {
    if chunk_hashes.is_empty() {
        return *blake3::hash(b"ECHO-v2-EMPTY-MERKLE").as_bytes();
    }
    let mut level: Vec<[u8; 32]> = chunk_hashes.to_vec();
    while level.len() > 1 {
        let mut next = Vec::with_capacity(level.len().div_ceil(2));
        for pair in level.chunks(2) {
            let mut h = blake3::Hasher::new();
            h.update(b"ECHO-v2-MERKLE-NODE");
            h.update(&pair[0]);
            h.update(pair.get(1).unwrap_or(&pair[0]));
            next.push(*h.finalize().as_bytes());
        }
        level = next;
    }
    level[0]
}

/// Slices `data` into `chunk_size` chunks, builds the BLAKE3 Merkle manifest, and encrypts
/// every chunk with an independent derived per-chunk AEAD key.
pub fn prepare_chunked_file(
    raw_filename: &str,
    data: &[u8],
    chunk_size: usize,
    thumbhash: Option<Vec<u8>>,
) -> Result<(FileMerkleManifest, SecretBytes32, Vec<EncryptedFileChunk>), CoreError> {
    let filename = sanitize_received_filename(raw_filename)?;
    let eff_chunk = chunk_size.clamp(1, FILE_CHUNK_SIZE);
    let file_key = csprng_bytes_32()?;

    let mut chunk_hashes = Vec::new();
    let mut encrypted_chunks = Vec::new();

    for (idx, slice) in data.chunks(eff_chunk).enumerate() {
        let hash = *blake3::hash(slice).as_bytes();
        chunk_hashes.push(hash);

        let chunk_key = derive_chunk_key(&file_key, idx)?;
        let aad = format!("ECHO-v2-FILE-CHUNK|{idx}");
        let ciphertext = aead_seal(
            AeadMode::XChaCha20Poly1305,
            KdfMode::HkdfBlake3,
            &chunk_key,
            aad.as_bytes(),
            slice,
        )?;
        encrypted_chunks.push(EncryptedFileChunk {
            index: idx,
            ciphertext,
        });
    }

    let merkle_root = compute_merkle_root(&chunk_hashes);
    let manifest = FileMerkleManifest {
        filename,
        total_size: data.len(),
        chunk_size: eff_chunk,
        chunk_hashes,
        merkle_root,
        thumbhash,
    };

    Ok((manifest, file_key, encrypted_chunks))
}

/// Resumable receiver assembling and verifying chunks against [`FileMerkleManifest`].
pub struct ChunkedFileReceiver {
    manifest: FileMerkleManifest,
    file_key: SecretBytes32,
    received: BTreeMap<usize, Vec<u8>>,
}

impl std::fmt::Debug for ChunkedFileReceiver {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("ChunkedFileReceiver")
            .field("filename", &self.manifest.filename)
            .field("received_chunks", &self.received.len())
            .field("total_chunks", &self.manifest.chunk_hashes.len())
            .finish()
    }
}

impl ChunkedFileReceiver {
    /// Creates a new resumable receiver after verifying `manifest.merkle_root`.
    pub fn new(manifest: FileMerkleManifest, file_key: SecretBytes32) -> Result<Self, CoreError> {
        let expected_root = compute_merkle_root(&manifest.chunk_hashes);
        if expected_root != manifest.merkle_root {
            return Err(CoreError::IntegrityFailed(
                "file manifest BLAKE3 Merkle root mismatch".into(),
            ));
        }
        Ok(Self {
            manifest,
            file_key,
            received: BTreeMap::new(),
        })
    }

    /// Decrypts and verifies a single chunk against its Merkle leaf hash.
    pub fn accept_chunk(&mut self, chunk: &EncryptedFileChunk) -> Result<(), CoreError> {
        let expected_hash = self
            .manifest
            .chunk_hashes
            .get(chunk.index)
            .ok_or_else(|| CoreError::InvalidArg(format!("chunk index {} out of range", chunk.index)))?;

        let chunk_key = derive_chunk_key(&self.file_key, chunk.index)?;
        let aad = format!("ECHO-v2-FILE-CHUNK|{}", chunk.index);
        let pt = aead_open(
            AeadMode::XChaCha20Poly1305,
            KdfMode::HkdfBlake3,
            &chunk_key,
            aad.as_bytes(),
            &chunk.ciphertext,
        )?;

        let actual_hash = *blake3::hash(&pt).as_bytes();
        if actual_hash != *expected_hash {
            return Err(CoreError::IntegrityFailed(format!(
                "chunk {} BLAKE3 hash mismatch",
                chunk.index
            )));
        }
        self.received.insert(chunk.index, pt);
        Ok(())
    }

    /// Returns the list of missing chunk indices for breakpoint resume.
    pub fn missing_chunks(&self) -> Vec<usize> {
        (0..self.manifest.chunk_hashes.len())
            .filter(|idx| !self.received.contains_key(idx))
            .collect()
    }

    /// Reassembles the complete verified plaintext file once all chunks have arrived.
    pub fn finalize_file(&self) -> Result<Vec<u8>, CoreError> {
        if !self.missing_chunks().is_empty() {
            return Err(CoreError::InvalidArg(format!(
                "cannot finalize file: {} chunks still missing",
                self.missing_chunks().len()
            )));
        }
        let mut out = Vec::with_capacity(self.manifest.total_size);
        for chunk in self.received.values() {
            out.extend_from_slice(chunk);
        }
        Ok(out)
    }
}

fn derive_chunk_key(file_key: &SecretBytes32, index: usize) -> Result<SecretBytes32, CoreError> {
    let info = (index as u64).to_be_bytes();
    Ok(kdf_derive_32(
        KdfMode::HkdfBlake3,
        "ECHO-v2-FILE-CHUNK-KEY",
        file_key.as_bytes(),
        &info,
    )?)
}
