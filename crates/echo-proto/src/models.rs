//! Protobuf v3 wire models matching `proto/echo_v2.proto` 1:1 without requiring system `protoc`.

use prost::{Enumeration, Message, Oneof};
use serde::{Deserialize, Serialize};

/// Preset cryptographic suite identifiers.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord, Enumeration, Serialize, Deserialize)]
#[repr(i32)]
pub enum CryptoPreset {
    Unspecified = 0,
    EchoBalanced = 1,
    EchoFortress = 2,
    EchoHeterogeneous = 3,
    EchoCompact = 4,
    CustomMix = 99,
}

/// Advanced user-defined hybrid PQC algorithm mix specification.
#[derive(Clone, PartialEq, Message, Serialize, Deserialize)]
pub struct CustomMixSpec {
    #[prost(string, tag = "1")]
    pub classical_kem: String,
    #[prost(string, repeated, tag = "2")]
    pub pq_kems: Vec<String>,
    #[prost(string, tag = "3")]
    pub classical_sig: String,
    #[prost(string, tag = "4")]
    pub pq_sig: String,
    #[prost(string, repeated, tag = "5")]
    pub aead_chain: Vec<String>,
    #[prost(string, tag = "6")]
    pub kdf: String,
}

/// Serializable, versioned cryptographic suite policy negotiated per session or globally.
#[derive(Clone, PartialEq, Message, Serialize, Deserialize)]
pub struct CryptoSuitePolicy {
    #[prost(uint32, tag = "1")]
    pub policy_version: u32,
    #[prost(enumeration = "CryptoPreset", tag = "2")]
    pub preset: i32,
    #[prost(message, optional, tag = "3")]
    pub custom_mix: Option<CustomMixSpec>,
    #[prost(bytes = "vec", tag = "4")]
    pub policy_hash: Vec<u8>,
}

/// Dual classical + post-quantum signature pair (both must verify).
#[derive(Clone, PartialEq, Message)]
pub struct HybridSignature {
    #[prost(bytes = "vec", tag = "1")]
    pub classical_sig: Vec<u8>,
    #[prost(bytes = "vec", tag = "2")]
    pub pq_sig: Vec<u8>,
}

/// Per-device certificate signed by the account's `AccountRootKey`.
#[derive(Clone, PartialEq, Message)]
pub struct DeviceCertificate {
    #[prost(string, tag = "1")]
    pub account_id: String,
    #[prost(string, tag = "2")]
    pub device_id: String,
    #[prost(string, tag = "3")]
    pub device_name: String,
    #[prost(string, tag = "4")]
    pub platform: String,
    #[prost(bytes = "vec", tag = "5")]
    pub device_classical_pk: Vec<u8>,
    #[prost(bytes = "vec", tag = "6")]
    pub device_pq_pk: Vec<u8>,
    #[prost(uint64, tag = "7")]
    pub issued_at_ms: u64,
    #[prost(uint64, tag = "8")]
    pub expires_at_ms: u64,
    #[prost(message, optional, tag = "9")]
    pub policy: Option<CryptoSuitePolicy>,
    #[prost(message, optional, tag = "10")]
    pub root_signature: Option<HybridSignature>,
}

/// Signed revocation certificate instructing peers and groups to stop encrypting to a revoked device.
#[derive(Clone, PartialEq, Message)]
pub struct DeviceRevocationCert {
    #[prost(string, tag = "1")]
    pub account_id: String,
    #[prost(string, tag = "2")]
    pub revoked_device_id: String,
    #[prost(uint64, tag = "3")]
    pub revoked_at_ms: u64,
    #[prost(string, tag = "4")]
    pub reason: String,
    #[prost(message, optional, tag = "5")]
    pub root_signature: Option<HybridSignature>,
}

/// Sealed-sender offline mailbox envelope with blinded delivery capability and content-addressed ID.
#[derive(Clone, PartialEq, Message)]
pub struct SealedEnvelope {
    #[prost(bytes = "vec", tag = "1")]
    pub queue_id: Vec<u8>,
    #[prost(bytes = "vec", tag = "2")]
    pub delivery_capability: Vec<u8>,
    #[prost(bytes = "vec", tag = "3")]
    pub envelope_id: Vec<u8>,
    #[prost(bytes = "vec", tag = "4")]
    pub outer_ciphertext: Vec<u8>,
    #[prost(uint64, tag = "5")]
    pub client_timestamp_ms: u64,
}

/// Authenticated cursor acknowledgment allowing the offline mailbox server to purge delivered envelopes.
#[derive(Clone, PartialEq, Message)]
pub struct MailboxBatchAck {
    #[prost(bytes = "vec", tag = "1")]
    pub queue_id: Vec<u8>,
    #[prost(uint64, tag = "2")]
    pub up_to_mailbox_seq: u64,
}

/// Inner E2EE message classification.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord, Enumeration)]
#[repr(i32)]
pub enum MessageKind {
    Unspecified = 0,
    Text = 1,
    MediaChunkRef = 2,
    Reaction = 3,
    Edit = 4,
    RecallTombstone = 5,
    ReadReceipt = 6,
    SyncOpLog = 7,
    PolicyNegotiation = 8,
}

/// Inner decrypted message payload carrying global logical UUIDv7 `msg_id` bound to AEAD AAD.
#[derive(Clone, PartialEq, Message)]
pub struct InnerMessagePayload {
    #[prost(string, tag = "1")]
    pub msg_id: String,
    #[prost(string, tag = "2")]
    pub conversation_id: String,
    #[prost(string, tag = "3")]
    pub sender_uid: String,
    #[prost(string, tag = "4")]
    pub sender_device_id: String,
    #[prost(uint64, tag = "5")]
    pub sent_at_ms: u64,
    #[prost(enumeration = "MessageKind", tag = "6")]
    pub kind: i32,
    #[prost(bytes = "vec", tag = "7")]
    pub body: Vec<u8>,
    #[prost(string, tag = "8")]
    pub reply_to_msg_id: String,
    #[prost(uint32, tag = "9")]
    pub disappear_after_secs: u32,
}

/// Payload variants carried inside [`WireEnvelope`].
#[derive(Clone, PartialEq, Oneof)]
pub enum WirePayload {
    #[prost(message, tag = "10")]
    SealedEnvelope(SealedEnvelope),
    #[prost(message, tag = "11")]
    MailboxAck(MailboxBatchAck),
    #[prost(message, tag = "12")]
    DeviceCert(Box<DeviceCertificate>),
    #[prost(message, tag = "13")]
    DeviceRevocation(DeviceRevocationCert),
    #[prost(bytes, tag = "14")]
    RawRatchetPacket(Vec<u8>),
    #[prost(bytes, tag = "15")]
    GossipFrame(Vec<u8>),
    #[prost(bytes, tag = "16")]
    FileChunkFrame(Vec<u8>),
    #[prost(bytes, tag = "17")]
    CallSignal(Vec<u8>),
}

/// Top-level Protobuf envelope carried inside `EchoFrameV2::payload`.
#[derive(Clone, PartialEq, Message)]
pub struct WireEnvelope {
    #[prost(uint64, tag = "1")]
    pub seq: u64,
    #[prost(uint32, tag = "2")]
    pub stream_priority: u32,
    #[prost(oneof = "WirePayload", tags = "10, 11, 12, 13, 14, 15, 16, 17")]
    pub payload: Option<WirePayload>,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn wire_envelope_protobuf_roundtrip() {
        let env = WireEnvelope {
            seq: 42,
            stream_priority: 1,
            payload: Some(WirePayload::MailboxAck(MailboxBatchAck {
                queue_id: vec![1, 2, 3, 4],
                up_to_mailbox_seq: 99,
            })),
        };
        let encoded = env.encode_to_vec();
        let decoded = WireEnvelope::decode(encoded.as_slice()).ok();
        assert_eq!(decoded, Some(env));
    }
}
