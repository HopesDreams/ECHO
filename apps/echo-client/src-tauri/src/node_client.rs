//! Real `EchoFrameV2` wire client bridge connecting the Tauri v2 desktop host
//! to a live `echo-server` node (`Ping/Pong` RTT, Sealed-Sender `MailboxAuthorize`,
//! `MailboxDeliver`, `MailboxFetch`, and `MailboxBatchAck`).

use std::net::SocketAddr;
use std::time::Instant;

use bytes::Bytes;
use echo_net::wire_client::EchoWireClient;
use echo_proto::{CompressionAlgo, StreamType};
use serde::{Deserialize, Serialize};

/// Wire RPC request matching `crates/echo-server/src/server.rs::NodeRpcRequest` 1:1.
#[derive(Debug, Clone, Serialize, Deserialize)]
enum NodeRpcRequest {
    Ping { ts_ms: u64 },
    MailboxAuthorize {
        queue_id: Vec<u8>,
        capability_token: [u8; 32],
    },
    MailboxDeliver {
        queue_id: Vec<u8>,
        capability_token: [u8; 32],
        outer_ciphertext: Vec<u8>,
    },
    MailboxFetch {
        queue_id: Vec<u8>,
        after_seq: u64,
    },
    MailboxBatchAck {
        queue_id: Vec<u8>,
        up_to_seq: u64,
    },
}

/// Wire RPC response matching `crates/echo-server/src/server.rs::NodeRpcResponse` 1:1.
#[derive(Debug, Clone, Serialize, Deserialize)]
enum NodeRpcResponse {
    Pong { ts_ms: u64 },
    Ok,
    Delivered { mailbox_seq: u64 },
    Envelopes { items: Vec<(u64, Vec<u8>)> },
    Acked { purged: usize },
    Coordinates { coords: Vec<Vec<u8>> },
    Error { message: String },
}

/// Connection health DTO exposed to the frontend UI.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct NodeConnectionStatusDto {
    /// Whether the last live RPC to `echo-server` succeeded.
    pub connected: bool,
    /// Target `host:port` node address.
    pub address: String,
    /// Measured `EchoFrameV2` Ping/Pong RTT in milliseconds.
    pub rtt_ms: Option<u64>,
    /// Last error detail if disconnected.
    pub last_error: Option<String>,
    /// Total messages synced from `echo-server`.
    pub synced_count: u64,
}

impl Default for NodeConnectionStatusDto {
    fn default() -> Self {
        Self {
            connected: false,
            address: "127.0.0.1:7443".into(),
            rtt_ms: None,
            last_error: None,
            synced_count: 0,
        }
    }
}

/// Derives a deterministic 32-byte conversation capability token for Sealed-Sender mailbox auth.
pub fn conversation_capability_token(conversation_id: &str) -> [u8; 32] {
    let mut h = blake3::Hasher::new();
    h.update(b"ECHO-v2-DEMO-CAPABILITY");
    h.update(conversation_id.as_bytes());
    *h.finalize().as_bytes()
}

async fn resolve_addr(raw: &str) -> Result<SocketAddr, String> {
    let trimmed = raw.trim();
    if let Ok(addr) = trimmed.parse::<SocketAddr>() {
        return Ok(addr);
    }
    let mut addrs = tokio::net::lookup_host(trimmed)
        .await
        .map_err(|e| format!("无法解析节点地址 '{trimmed}': {e}"))?;
    addrs
        .next()
        .ok_or_else(|| format!("节点地址 '{trimmed}' 未解析到任何 IP"))
}

async fn send_rpc(client: &mut EchoWireClient, req: &NodeRpcRequest) -> Result<NodeRpcResponse, String> {
    let payload = serde_json::to_vec(req).map_err(|e| format!("序列化 RPC 失败: {e}"))?;
    client
        .send_frame(StreamType::Control, CompressionAlgo::Zstd, Bytes::from(payload))
        .await
        .map_err(|e| format!("发送 EchoFrameV2 失败: {e}"))?;
    let frame = client
        .recv_frame()
        .await
        .map_err(|e| format!("接收 EchoFrameV2 失败: {e}"))?;
    serde_json::from_slice::<NodeRpcResponse>(&frame.payload)
        .map_err(|e| format!("解析服务端响应失败: {e}"))
}

/// Connects to `address`, runs a live `EchoFrameV2` `Ping/Pong` measuring RTT, and authorizes
/// the given conversation mailbox queues on `echo-server`.
pub async fn connect_and_ping_node(
    address: &str,
    queue_ids: &[String],
) -> Result<u64, String> {
    let addr = resolve_addr(address).await?;
    let t0 = Instant::now();
    let mut client = EchoWireClient::connect(addr)
        .await
        .map_err(|e| format!("连接节点 {addr} 失败（请确认 echo-server 已启动）: {e}"))?;

    let resp = send_rpc(&mut client, &NodeRpcRequest::Ping { ts_ms: 42 }).await?;
    match resp {
        NodeRpcResponse::Pong { ts_ms: 42 } => {}
        NodeRpcResponse::Error { message } => return Err(message),
        _ => return Err("服务端返回了非预期的 Ping 响应".into()),
    }
    let rtt_ms = t0.elapsed().as_millis() as u64;

    for q in queue_ids {
        let cap = conversation_capability_token(q);
        let _ = send_rpc(
            &mut client,
            &NodeRpcRequest::MailboxAuthorize {
                queue_id: q.as_bytes().to_vec(),
                capability_token: cap,
            },
        )
        .await?;
    }

    Ok(rtt_ms)
}

/// Delivers a serialized message envelope to `echo-server`'s Sealed-Sender mailbox.
pub async fn deliver_to_node_mailbox(
    address: &str,
    conversation_id: &str,
    payload: Vec<u8>,
) -> Result<u64, String> {
    let addr = resolve_addr(address).await?;
    let mut client = EchoWireClient::connect(addr)
        .await
        .map_err(|e| format!("连接节点失败: {e}"))?;
    let cap = conversation_capability_token(conversation_id);
    // Ensure queue capability is authorized even if server restarted.
    let _ = send_rpc(
        &mut client,
        &NodeRpcRequest::MailboxAuthorize {
            queue_id: conversation_id.as_bytes().to_vec(),
            capability_token: cap,
        },
    )
    .await?;

    match send_rpc(
        &mut client,
        &NodeRpcRequest::MailboxDeliver {
            queue_id: conversation_id.as_bytes().to_vec(),
            capability_token: cap,
            outer_ciphertext: payload,
        },
    )
    .await?
    {
        NodeRpcResponse::Delivered { mailbox_seq } => Ok(mailbox_seq),
        NodeRpcResponse::Error { message } => Err(message),
        _ => Err("服务端返回了非预期的投递响应".into()),
    }
}

/// Fetches envelopes with `mailbox_seq > after_seq` from `echo-server`.
pub async fn fetch_from_node_mailbox(
    address: &str,
    conversation_id: &str,
    after_seq: u64,
) -> Result<Vec<(u64, Vec<u8>)>, String> {
    let addr = resolve_addr(address).await?;
    let mut client = EchoWireClient::connect(addr)
        .await
        .map_err(|e| format!("连接节点失败: {e}"))?;
    match send_rpc(
        &mut client,
        &NodeRpcRequest::MailboxFetch {
            queue_id: conversation_id.as_bytes().to_vec(),
            after_seq,
        },
    )
    .await?
    {
        NodeRpcResponse::Envelopes { items } => Ok(items),
        NodeRpcResponse::Error { message } => Err(message),
        _ => Err("服务端返回了非预期的拉取响应".into()),
    }
}
