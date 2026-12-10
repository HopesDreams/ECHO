//! Protocol error types mapped cleanly to [`echo_ffi_abi::EchoStatus`].

use echo_ffi_abi::EchoStatus;
use thiserror::Error;

/// Errors produced during `EchoFrameV2` framing, padding, compression, or Protobuf decoding.
#[derive(Debug, Error)]
pub enum ProtoError {
    /// Frame header is shorter than the fixed 9-byte prefix.
    #[error("incomplete frame header: expected at least {expected} bytes, got {actual}")]
    IncompleteHeader {
        /// Minimum required header bytes.
        expected: usize,
        /// Actual bytes available.
        actual: usize,
    },

    /// Frame magic bytes do not match `0xEC 0x4F`.
    #[error("invalid frame magic: expected [0xEC, 0x4F], got [{0:#04X}, {1:#04X}]")]
    InvalidMagic(u8, u8),

    /// Unsupported wire protocol version.
    #[error("unsupported protocol version: {0}")]
    UnsupportedVersion(u8),

    /// Unknown stream type byte.
    #[error("unknown stream type: {0}")]
    UnknownStreamType(u8),

    /// Unknown compression flag bits.
    #[error("unknown compression algorithm bits: {0:#04X}")]
    UnknownCompression(u8),

    /// Reserved bits `[7:3]` in `Flags` were non-zero (must be zero per CPHelp v2.1 §1.2).
    #[error("non-zero reserved flag bits: {0:#04X}")]
    InvalidReservedFlags(u8),

    /// Frame payload exceeds the strict maximum bound for its stream type.
    #[error("frame payload too large: {actual} bytes exceeds limit {limit} bytes")]
    FrameTooLarge {
        /// Declared or actual payload byte length.
        actual: usize,
        /// Maximum permitted byte length for the stream type.
        limit: usize,
    },

    /// Frame payload is truncated relative to header `payload_len`.
    #[error("incomplete frame payload: expected {expected} bytes, got {actual}")]
    IncompletePayload {
        /// Expected payload bytes declared in frame header.
        expected: usize,
        /// Actual payload bytes available in buffer.
        actual: usize,
    },

    /// Decompressed size would exceed the anti-zip-bomb limit.
    #[error("decompressed size exceeds safety limit of {limit} bytes")]
    DecompressionBomb {
        /// Maximum permitted decompressed byte length.
        limit: usize,
    },

    /// Underlying compression or decompression error.
    #[error("compression codec error: {0}")]
    Codec(String),

    /// Invalid ISO/IEC 7816-4 padding bytes.
    #[error("invalid ISO/IEC 7816-4 padding")]
    InvalidPadding,

    /// Protobuf encode/decode failure.
    #[error("protobuf decode error: {0}")]
    ProtobufDecode(#[from] prost::DecodeError),
}

impl From<&ProtoError> for EchoStatus {
    fn from(err: &ProtoError) -> Self {
        match err {
            ProtoError::FrameTooLarge { .. } | ProtoError::DecompressionBomb { .. } => {
                EchoStatus::ErrQuotaExceeded
            }
            ProtoError::UnsupportedVersion(_) => EchoStatus::ErrUnsupported,
            _ => EchoStatus::ErrInvalidArg,
        }
    }
}
