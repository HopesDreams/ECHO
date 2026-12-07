//! Error types for `echo-core`, mapped cleanly to [`echo_ffi_abi::EchoStatus`].

use echo_ffi_abi::EchoStatus;
use thiserror::Error;

/// Errors returned by `echo-core` orchestration.
#[derive(Debug, Error)]
pub enum CoreError {
    /// Invalid argument or malformed URI/request.
    #[error("invalid core argument: {0}")]
    InvalidArg(String),

    /// Dynamic library integrity check (BLAKE3 hash or path containment) failed.
    #[error("dynamic library integrity verification failed: {0}")]
    IntegrityFailed(String),

    /// Account, device, or session not found.
    #[error("not found: {0}")]
    NotFound(String),

    /// High-risk operation rejected by Presence Challenge gate.
    #[error("permission denied: {0}")]
    PermissionDenied(String),

    /// Underlying cryptographic error.
    #[error("crypto error: {0}")]
    Crypto(#[from] echo_crypto::CryptoError),

    /// Underlying storage error.
    #[error("storage error: {0}")]
    Storage(#[from] echo_storage::StorageError),

    /// Underlying network error.
    #[error("network error: {0}")]
    Net(#[from] echo_net::NetError),

    /// Underlying I/O error.
    #[error("io error: {0}")]
    Io(#[from] std::io::Error),
}

impl From<&CoreError> for EchoStatus {
    fn from(err: &CoreError) -> Self {
        match err {
            CoreError::InvalidArg(_) => EchoStatus::ErrInvalidArg,
            CoreError::IntegrityFailed(_) => EchoStatus::ErrCryptoVerifyFailed,
            CoreError::NotFound(_) => EchoStatus::ErrNotFound,
            CoreError::PermissionDenied(_) => EchoStatus::ErrPermissionDenied,
            CoreError::Crypto(e) => EchoStatus::from(e),
            CoreError::Storage(e) => EchoStatus::from(e),
            CoreError::Net(e) => EchoStatus::from(e),
            CoreError::Io(_) => EchoStatus::ErrStorageIo,
        }
    }
}
