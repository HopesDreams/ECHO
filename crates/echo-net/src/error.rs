//! Error types for `echo-net`, mapped cleanly to [`echo_ffi_abi::EchoStatus`].

use echo_ffi_abi::EchoStatus;
use thiserror::Error;

/// Errors returned by `echo-net` transport, hole-punching, and relay subsystems.
#[derive(Debug, Error)]
pub enum NetError {
    /// Invalid configuration or argument.
    #[error("invalid network argument: {0}")]
    InvalidArg(String),

    /// Rate limit, NAT table guard, or relay reservation quota exceeded.
    #[error("network quota exceeded: {0}")]
    QuotaExceeded(String),

    /// Operation denied by power/mesh policy or IP-Shield.
    #[error("network operation denied by policy: {0}")]
    PolicyDenied(String),

    /// Peer or relay unreachable.
    #[error("network peer unreachable: {0}")]
    Unreachable(String),

    /// Overlay routing layer could not find any reachable path (`EchoStatus::ErrNoRoute`).
    #[error("no overlay route available: {0}")]
    NoRoute(String),

    /// Multi-hop packet exceeded its `hop_limit` (`EchoStatus::ErrHopLimitExceeded`).
    #[error("routed packet hop limit exceeded: {0}")]
    HopLimitExceeded(String),

    /// Route announcement or forwarded packet rejected by trust-domain or signature check.
    #[error("untrusted route control or payload: {0}")]
    UntrustedRoute(String),

    /// Protocol framing error.
    #[error("protocol error: {0}")]
    Proto(#[from] echo_proto::ProtoError),
}

impl From<&NetError> for EchoStatus {
    fn from(err: &NetError) -> Self {
        match err {
            NetError::InvalidArg(_) | NetError::Proto(_) => EchoStatus::ErrInvalidArg,
            NetError::QuotaExceeded(_) => EchoStatus::ErrQuotaExceeded,
            NetError::PolicyDenied(_) | NetError::UntrustedRoute(_) => {
                EchoStatus::ErrPermissionDenied
            }
            NetError::Unreachable(_) => EchoStatus::ErrNetworkUnreachable,
            NetError::NoRoute(_) => EchoStatus::ErrNoRoute,
            NetError::HopLimitExceeded(_) => EchoStatus::ErrHopLimitExceeded,
        }
    }
}
