//! Real `quinn` QUIC (TLS 1.3) P2P endpoint carrying multiplexed `EchoFrameV2` streams
//! with peer-certificate BLAKE3 fingerprint pinning (no WebPKI CA dependency for P2P).

use std::net::SocketAddr;
use std::sync::Arc;

use bytes::Bytes;
use echo_proto::{
    CompressionAlgo, EchoFrameV2, StreamType, FRAME_HEADER_LEN, MAX_CONTROL_FRAME_BYTES,
};
use quinn::crypto::rustls::{QuicClientConfig, QuicServerConfig};
use quinn::{ClientConfig, Endpoint, RecvStream, SendStream, ServerConfig, TransportConfig};
use rustls::client::danger::{HandshakeSignatureValid, ServerCertVerified, ServerCertVerifier};
use rustls::pki_types::{CertificateDer, PrivateKeyDer, ServerName, UnixTime};
use rustls::{DigitallySignedStruct, SignatureScheme};
use subtle::ConstantTimeEq;

use crate::error::NetError;

/// ALPN protocol identifier for ECHO v2 QUIC streams.
pub const ECHO_QUIC_ALPN: &[u8] = b"echo-v2";

/// Peer-to-peer TLS 1.3 verifier that pins the remote peer's exact certificate `BLAKE3` digest
/// (exchanged out-of-band via PQXDH / QR / `DCUtR` signed coordinates) in constant time.
#[derive(Debug)]
struct PinnedCertVerifier {
    expected_blake3: [u8; 32],
    provider: Arc<rustls::crypto::CryptoProvider>,
}

impl ServerCertVerifier for PinnedCertVerifier {
    fn verify_server_cert(
        &self,
        end_entity: &CertificateDer<'_>,
        _intermediates: &[CertificateDer<'_>],
        _server_name: &ServerName<'_>,
        _ocsp_response: &[u8],
        _now: UnixTime,
    ) -> Result<ServerCertVerified, rustls::Error> {
        let actual = *blake3::hash(end_entity.as_ref()).as_bytes();
        if bool::from(actual.ct_eq(&self.expected_blake3)) {
            Ok(ServerCertVerified::assertion())
        } else {
            Err(rustls::Error::General(
                "ECHO v2 QUIC peer certificate BLAKE3 pin mismatch".into(),
            ))
        }
    }

    fn verify_tls12_signature(
        &self,
        message: &[u8],
        cert: &CertificateDer<'_>,
        dss: &DigitallySignedStruct,
    ) -> Result<HandshakeSignatureValid, rustls::Error> {
        rustls::crypto::verify_tls12_signature(
            message,
            cert,
            dss,
            &self.provider.signature_verification_algorithms,
        )
    }

    fn verify_tls13_signature(
        &self,
        message: &[u8],
        cert: &CertificateDer<'_>,
        dss: &DigitallySignedStruct,
    ) -> Result<HandshakeSignatureValid, rustls::Error> {
        rustls::crypto::verify_tls13_signature(
            message,
            cert,
            dss,
            &self.provider.signature_verification_algorithms,
        )
    }

    fn supported_verify_schemes(&self) -> Vec<SignatureScheme> {
        self.provider
            .signature_verification_algorithms
            .supported_schemes()
    }
}

/// Binds a real `quinn` QUIC TLS 1.3 server endpoint on `addr` using the provided DER cert + key.
pub fn bind_quic_server(
    addr: SocketAddr,
    cert_der: CertificateDer<'static>,
    key_der: PrivateKeyDer<'static>,
) -> Result<Endpoint, NetError> {
    // Inner E2EE layer runs full Hybrid PQC (ML-KEM + SPQR); ring provides fast portable TLS 1.3.
    #[allow(deprecated)]
    let provider = Arc::new(rustls::crypto::ring::default_provider());
    let mut tls_cfg = rustls::ServerConfig::builder_with_provider(provider)
        .with_protocol_versions(&[&rustls::version::TLS13])
        .map_err(|e| NetError::InvalidArg(format!("tls13 server builder: {e}")))?
        .with_no_client_auth()
        .with_single_cert(vec![cert_der], key_der)
        .map_err(|e| NetError::InvalidArg(format!("invalid server cert/key: {e}")))?;
    tls_cfg.alpn_protocols = vec![ECHO_QUIC_ALPN.to_vec()];

    let quic_crypto = QuicServerConfig::try_from(tls_cfg)
        .map_err(|e| NetError::InvalidArg(format!("quinn server config: {e}")))?;
    let mut server_cfg = ServerConfig::with_crypto(Arc::new(quic_crypto));
    let mut transport = TransportConfig::default();
    transport.keep_alive_interval(Some(std::time::Duration::from_secs(15)));
    server_cfg.transport_config(Arc::new(transport));

    Endpoint::server(server_cfg, addr)
        .map_err(|e| NetError::Unreachable(format!("bind quic server {addr}: {e}")))
}

/// Creates a real `quinn` QUIC TLS 1.3 client endpoint pinned to `expected_peer_cert_blake3`.
pub fn create_pinned_quic_client(
    bind_addr: SocketAddr,
    expected_peer_cert_blake3: [u8; 32],
) -> Result<Endpoint, NetError> {
    // Inner E2EE layer runs full Hybrid PQC (ML-KEM + SPQR); ring provides fast portable TLS 1.3.
    #[allow(deprecated)]
    let provider = Arc::new(rustls::crypto::ring::default_provider());
    let verifier = Arc::new(PinnedCertVerifier {
        expected_blake3: expected_peer_cert_blake3,
        provider: Arc::clone(&provider),
    });

    let mut tls_cfg = rustls::ClientConfig::builder_with_provider(provider)
        .with_protocol_versions(&[&rustls::version::TLS13])
        .map_err(|e| NetError::InvalidArg(format!("tls13 client builder: {e}")))?
        .dangerous()
        .with_custom_certificate_verifier(verifier)
        .with_no_client_auth();
    tls_cfg.alpn_protocols = vec![ECHO_QUIC_ALPN.to_vec()];

    let quic_crypto = QuicClientConfig::try_from(tls_cfg)
        .map_err(|e| NetError::InvalidArg(format!("quinn client config: {e}")))?;
    let mut client_cfg = ClientConfig::new(Arc::new(quic_crypto));
    let mut transport = TransportConfig::default();
    transport.keep_alive_interval(Some(std::time::Duration::from_secs(15)));
    client_cfg.transport_config(Arc::new(transport));

    let mut endpoint = Endpoint::client(bind_addr)
        .map_err(|e| NetError::Unreachable(format!("bind quic client {bind_addr}: {e}")))?;
    endpoint.set_default_client_config(client_cfg);
    Ok(endpoint)
}

/// Writes an [`EchoFrameV2`] onto a QUIC [`SendStream`].
pub async fn quic_write_frame(
    send: &mut SendStream,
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
    send.write_all(&wire)
        .await
        .map_err(|e| NetError::Unreachable(format!("quic write: {e}")))
}

/// Reads and decodes an [`EchoFrameV2`] from a QUIC [`RecvStream`] with pre-allocation length check.
pub async fn quic_read_frame(recv: &mut RecvStream) -> Result<EchoFrameV2, NetError> {
    let mut header = [0u8; FRAME_HEADER_LEN];
    recv.read_exact(&mut header)
        .await
        .map_err(|e| NetError::Unreachable(format!("quic read header: {e}")))?;
    let payload_len = u32::from_be_bytes([header[5], header[6], header[7], header[8]]) as usize;
    if payload_len > MAX_CONTROL_FRAME_BYTES {
        return Err(NetError::QuotaExceeded(format!(
            "quic frame {payload_len} exceeds {MAX_CONTROL_FRAME_BYTES}"
        )));
    }
    let mut buf = vec![0u8; FRAME_HEADER_LEN + payload_len];
    buf[..FRAME_HEADER_LEN].copy_from_slice(&header);
    recv.read_exact(&mut buf[FRAME_HEADER_LEN..])
        .await
        .map_err(|e| NetError::Unreachable(format!("quic read payload: {e}")))?;
    let (frame, _) = EchoFrameV2::decode(&buf)?;
    Ok(frame)
}
