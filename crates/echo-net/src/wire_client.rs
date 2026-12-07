//! Async `EchoFrameV2` wire client for connecting to `echo-server` or fallback TLS/TCP relays.

use std::net::SocketAddr;

use bytes::Bytes;
use echo_proto::{
    CompressionAlgo, EchoFrameV2, StreamType, FRAME_HEADER_LEN, MAX_CONTROL_FRAME_BYTES,
};
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpStream;

use crate::error::NetError;

/// Async client sending and receiving bounded `EchoFrameV2` frames over a stream transport.
#[derive(Debug)]
pub struct EchoWireClient {
    stream: TcpStream,
}

impl EchoWireClient {
    /// Connects to a remote `echo-server` or relay endpoint at `addr`.
    pub async fn connect(addr: SocketAddr) -> Result<Self, NetError> {
        let stream = TcpStream::connect(addr)
            .await
            .map_err(|e| NetError::Unreachable(format!("connect {addr} failed: {e}")))?;
        Ok(Self { stream })
    }

    /// Encodes and writes an [`EchoFrameV2`] to the socket.
    pub async fn send_frame(
        &mut self,
        stream_type: StreamType,
        compression: CompressionAlgo,
        payload: Bytes,
    ) -> Result<(), NetError> {
        let wire = EchoFrameV2 {
            stream_type,
            compression,
            fragmented: false,
            payload,
        }
        .encode()?;
        self.stream
            .write_all(&wire)
            .await
            .map_err(|e| NetError::Unreachable(format!("write frame failed: {e}")))
    }

    /// Reads and decodes the next [`EchoFrameV2`] enforcing frame length caps before allocation.
    pub async fn recv_frame(&mut self) -> Result<EchoFrameV2, NetError> {
        let mut header = [0u8; FRAME_HEADER_LEN];
        self.stream
            .read_exact(&mut header)
            .await
            .map_err(|e| NetError::Unreachable(format!("read header failed: {e}")))?;
        let payload_len = u32::from_be_bytes([header[5], header[6], header[7], header[8]]) as usize;
        if payload_len > MAX_CONTROL_FRAME_BYTES {
            return Err(NetError::QuotaExceeded(format!(
                "inbound frame {payload_len} exceeds {MAX_CONTROL_FRAME_BYTES}"
            )));
        }
        let mut buf = vec![0u8; FRAME_HEADER_LEN + payload_len];
        buf[..FRAME_HEADER_LEN].copy_from_slice(&header);
        self.stream
            .read_exact(&mut buf[FRAME_HEADER_LEN..])
            .await
            .map_err(|e| NetError::Unreachable(format!("read payload failed: {e}")))?;
        let (frame, _) = EchoFrameV2::decode(&buf)?;
        Ok(frame)
    }
}
