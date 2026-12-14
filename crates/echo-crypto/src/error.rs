//! Error types for `echo-crypto`, mapped cleanly to [`echo_ffi_abi::EchoStatus`].

use echo_ffi_abi::EchoStatus;
use thiserror::Error;

/// Errors returned by `echo-crypto` operations.
#[derive(Debug, Error)]
pub enum CryptoError {
    /// Invalid argument, malformed key length, or unsupported policy configuration.
    #[error("invalid cryptographic argument: {0}")]
    InvalidArg(String),

    /// OS CSPRNG (`getrandom`) failed.
    #[error("CSPRNG failure: {0}")]
    RngFailed(String),

    /// Signature, AEAD authentication tag, MAC, or KEM combiner verification failed.
    #[error("cryptographic verification failed: {0}")]
    VerifyFailed(String),

    /// Replayed or already-consumed ratchet message key detected.
    #[error("replay detected: message key already consumed")]
    ReplayDetected,

    /// Attempted downgrade to a weaker cryptographic suite without dual-signed approval.
    #[error("cryptographic policy downgrade rejected: {0}")]
    PolicyDowngrade(String),

    /// Enclave handle is invalid, expired, or generation mismatched.
    #[error("invalid or expired enclave handle")]
    InvalidHandle,

    /// Requested algorithm is not supported in this build.
    #[error("unsupported cryptographic algorithm: {0}")]
    Unsupported(String),

    /// Protocol padding or framing error.
    #[error("protocol error: {0}")]
    Proto(#[from] echo_proto::ProtoError),
}

impl From<&CryptoError> for EchoStatus {
    fn from(err: &CryptoError) -> Self {
        match err {
            CryptoError::InvalidArg(_) | CryptoError::Proto(_) => EchoStatus::ErrInvalidArg,
            CryptoError::VerifyFailed(_) => EchoStatus::ErrCryptoVerifyFailed,
            CryptoError::ReplayDetected => EchoStatus::ErrReplayDetected,
            CryptoError::PolicyDowngrade(_) => EchoStatus::ErrPolicyDowngrade,
            CryptoError::InvalidHandle => EchoStatus::ErrInvalidHandle,
            CryptoError::Unsupported(_) => EchoStatus::ErrUnsupported,
            CryptoError::RngFailed(_) => EchoStatus::ErrInternalPanic,
        }
    }
}
