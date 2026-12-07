//! Real async `EchoFrameV2` network listener serving Sealed-Sender offline mailbox
//! and `--public-rendezvous` stateless hole-punching over `tokio::net::TcpListener`.

use std::net::SocketAddr;
use std::sync::Arc;

use bytes::Bytes;
use echo_proto::{
    CompressionAlgo, EchoFrameV2, StreamType, FRAME_HEADER_LEN, MAX_CONTROL_FRAME_BYTES,
};
use serde::{Deserialize, Serialize};
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::Mutex;
use tracing::{debug, info, warn};

use crate::auth::ServerError;
use crate::mailbox::OfflineMailbox;
use crate::rendezvous::PublicRendezvousRelay;

/// Wire RPC request carried inside `EchoFrameV2::payload`.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub enum NodeRpcRequest {
    /// Keepalive ping carrying client monotonic timestamp.
    Ping {
        /// Client timestamp in ms.
        ts_ms: u64,
    },
    /// Authorize a blinded `DeliveryCapability` token for `queue_id`.
    MailboxAuthorize {
        /// Recipient sub-queue identifier.
        queue_id: Vec<u8>,
        /// 32-byte blinded capability token.
        capability_token: [u8; 32],
    },
    /// Deliver a sealed-sender encrypted envelope.
    MailboxDeliver {
        /// Recipient sub-queue identifier.
        queue_id: Vec<u8>,
        /// 32-byte blinded capability token.
        capability_token: [u8; 32],
        /// Opaque E2EE ciphertext.
        outer_ciphertext: Vec<u8>,
    },
    /// Fetch envelopes with `mailbox_seq > after_seq`.
    MailboxFetch {
        /// Recipient sub-queue identifier.
        queue_id: Vec<u8>,
        /// Last acknowledged cursor.
        after_seq: u64,
    },
    /// Permanently purge envelopes with `mailbox_seq <= up_to_seq`.
    MailboxBatchAck {
        /// Recipient sub-queue identifier.
        queue_id: Vec<u8>,
        /// Highest delivered sequence number.
        up_to_seq: u64,
    },
    /// Post an encrypted hole-punching coordinate packet (`--public-rendezvous`).
    RendezvousPost {
        /// Ephemeral rendezvous pair token.
        pair_token: [u8; 32],
        /// Encrypted coordinate payload (`<= 2 KiB`).
        encrypted_coord: Vec<u8>,
    },
    /// Take and immediately destroy ephemeral rendezvous coordinates.
    RendezvousTake {
        /// Ephemeral rendezvous pair token.
        pair_token: [u8; 32],
    },
}

/// Wire RPC response carried inside `EchoFrameV2::payload`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub enum NodeRpcResponse {
    /// Keepalive pong.
    Pong {
        /// Echoed client timestamp in ms.
        ts_ms: u64,
    },
    /// Generic success.
    Ok,
    /// Sealed delivery accepted with monotonic `mailbox_seq`.
    Delivered {
        /// Assigned monotonic sequence cursor.
        mailbox_seq: u64,
    },
    /// Fetched offline envelopes `(mailbox_seq, outer_ciphertext)`.
    Envelopes {
        /// Ordered envelopes awaiting `BatchAck`.
        items: Vec<(u64, Vec<u8>)>,
    },
    /// Number of envelopes purged by `BatchAck`.
    Acked {
        /// Purged envelope count.
        purged: usize,
    },
    /// Consumed rendezvous coordinates.
    Coordinates {
        /// Encrypted coordinate packets.
        coords: Vec<Vec<u8>>,
    },
    /// Error response.
    Error {
        /// Human-readable error detail.
        message: String,
    },
}

/// Shared runtime state for `echo-server`.
#[derive(Debug)]
pub struct NodeServerState {
    /// Whether running in stateless `--public-rendezvous` mode only.
    pub public_rendezvous_only: bool,
    /// Sealed-Sender offline mailbox.
    pub mailbox: Mutex<OfflineMailbox>,
    /// Stateless hole-punching coordinate relay.
    pub rendezvous: Mutex<PublicRendezvousRelay>,
}

impl NodeServerState {
    /// Creates a new shared server state.
    pub fn new(public_rendezvous_only: bool) -> Arc<Self> {
        Arc::new(Self {
            public_rendezvous_only,
            mailbox: Mutex::new(OfflineMailbox::new(32)),
            rendezvous: Mutex::new(PublicRendezvousRelay::default()),
        })
    }
}

/// Binds a real async `TcpListener` on `addr` and serves `EchoFrameV2` RPC streams.
pub async fn bind_node_server(
    addr: SocketAddr,
    public_rendezvous_only: bool,
) -> Result<(SocketAddr, tokio::task::JoinHandle<()>), ServerError> {
    let listener = TcpListener::bind(addr)
        .await
        .map_err(|e| ServerError::InvalidRequest(format!("bind {addr} failed: {e}")))?;
    let local_addr = listener
        .local_addr()
        .map_err(|e| ServerError::InvalidRequest(format!("local_addr failed: {e}")))?;
    let state = NodeServerState::new(public_rendezvous_only);

    info!("echo-server listening on {local_addr} (public_rendezvous_only={public_rendezvous_only})");

    let handle = tokio::spawn(async move {
        loop {
            match listener.accept().await {
                Ok((stream, peer)) => {
                    let st = Arc::clone(&state);
                    tokio::spawn(async move {
                        if let Err(e) = handle_connection(stream, st).await {
                            debug!("connection {peer} closed: {e}");
                        }
                    });
                }
                Err(e) => {
                    warn!("accept error: {e}");
                    break;
                }
            }
        }
    });

    Ok((local_addr, handle))
}

async fn handle_connection(
    mut stream: TcpStream,
    state: Arc<NodeServerState>,
) -> Result<(), ServerError> {
    let mut header = [0u8; FRAME_HEADER_LEN];
    loop {
        match stream.read_exact(&mut header).await {
            Ok(_) => {}
            Err(e) if e.kind() == std::io::ErrorKind::UnexpectedEof => return Ok(()),
            Err(e) => return Err(ServerError::InvalidRequest(format!("read header: {e}"))),
        }

        let payload_len = u32::from_be_bytes([header[5], header[6], header[7], header[8]]) as usize;
        if payload_len > MAX_CONTROL_FRAME_BYTES {
            return Err(ServerError::QuotaExceeded(format!(
                "frame payload {payload_len} exceeds {MAX_CONTROL_FRAME_BYTES}"
            )));
        }

        let mut frame_buf = vec![0u8; FRAME_HEADER_LEN + payload_len];
        frame_buf[..FRAME_HEADER_LEN].copy_from_slice(&header);
        stream
            .read_exact(&mut frame_buf[FRAME_HEADER_LEN..])
            .await
            .map_err(|e| ServerError::InvalidRequest(format!("read payload: {e}")))?;

        let (frame, _) = EchoFrameV2::decode(&frame_buf)
            .map_err(|e| ServerError::InvalidRequest(format!("decode frame: {e}")))?;
        let req: NodeRpcRequest = serde_json::from_slice(&frame.payload)
            .map_err(|e| ServerError::InvalidRequest(format!("decode rpc: {e}")))?;

        let resp = dispatch_rpc(req, &state).await;
        let resp_bytes = serde_json::to_vec(&resp)
            .map_err(|e| ServerError::InvalidRequest(format!("encode rpc: {e}")))?;
        let out_frame = EchoFrameV2 {
            stream_type: StreamType::Control,
            compression: CompressionAlgo::Zstd,
            fragmented: false,
            payload: Bytes::from(resp_bytes),
        }
        .encode()
        .map_err(|e| ServerError::InvalidRequest(format!("encode frame: {e}")))?;

        stream
            .write_all(&out_frame)
            .await
            .map_err(|e| ServerError::InvalidRequest(format!("write frame: {e}")))?;
    }
}

async fn dispatch_rpc(req: NodeRpcRequest, state: &NodeServerState) -> NodeRpcResponse {
    match req {
        NodeRpcRequest::Ping { ts_ms } => NodeRpcResponse::Pong { ts_ms },
        NodeRpcRequest::RendezvousPost {
            pair_token,
            encrypted_coord,
        } => {
            let mut r = state.rendezvous.lock().await;
            match r.post_coordinate(pair_token, encrypted_coord) {
                Ok(()) => NodeRpcResponse::Ok,
                Err(e) => NodeRpcResponse::Error {
                    message: e.to_string(),
                },
            }
        }
        NodeRpcRequest::RendezvousTake { pair_token } => {
            let mut r = state.rendezvous.lock().await;
            NodeRpcResponse::Coordinates {
                coords: r.take_coordinates(&pair_token),
            }
        }
        other => {
            if state.public_rendezvous_only {
                return NodeRpcResponse::Error {
                    message: "node is running in --public-rendezvous stateless mode only".into(),
                };
            }
            match other {
                NodeRpcRequest::MailboxAuthorize {
                    queue_id,
                    capability_token,
                } => {
                    let mut m = state.mailbox.lock().await;
                    m.authorize_capability(&queue_id, capability_token);
                    NodeRpcResponse::Ok
                }
                NodeRpcRequest::MailboxDeliver {
                    queue_id,
                    capability_token,
                    outer_ciphertext,
                } => {
                    let mut m = state.mailbox.lock().await;
                    match m.deliver_sealed(&queue_id, &capability_token, outer_ciphertext) {
                        Ok(mailbox_seq) => NodeRpcResponse::Delivered { mailbox_seq },
                        Err(e) => NodeRpcResponse::Error {
                            message: e.to_string(),
                        },
                    }
                }
                NodeRpcRequest::MailboxFetch {
                    queue_id,
                    after_seq,
                } => {
                    let m = state.mailbox.lock().await;
                    let items = m
                        .fetch_since(&queue_id, after_seq)
                        .into_iter()
                        .map(|e| (e.mailbox_seq, e.outer_ciphertext))
                        .collect();
                    NodeRpcResponse::Envelopes { items }
                }
                NodeRpcRequest::MailboxBatchAck {
                    queue_id,
                    up_to_seq,
                } => {
                    let mut m = state.mailbox.lock().await;
                    let purged = m.batch_ack(&queue_id, up_to_seq);
                    NodeRpcResponse::Acked { purged }
                }
                NodeRpcRequest::Ping { .. }
                | NodeRpcRequest::RendezvousPost { .. }
                | NodeRpcRequest::RendezvousTake { .. } => NodeRpcResponse::Ok,
            }
        }
    }
}
