//! `echo-server` — Self-hosted / federated ECHO v2 node & `--public-rendezvous` coordinator (WP-2A).

#![forbid(unsafe_code)]

pub mod auth;
pub mod mailbox;
pub mod rendezvous;

use tracing::info;

#[tokio::main]
async fn main() {
    tracing_subscriber::fmt()
        .with_env_filter(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| tracing_subscriber::EnvFilter::new("info")),
        )
        .init();

    let public_rendezvous = std::env::args().any(|arg| arg == "--public-rendezvous");
    if public_rendezvous {
        info!("echo-server ready in --public-rendezvous stateless hole-punching mode");
    } else {
        info!("echo-server ready in full federated node mode (OPAQUE + PreKey + Sealed-Sender Mailbox)");
    }
}

#[cfg(test)]
mod tests {
    use echo_crypto::combiner::{hybrid_sig_keygen, hybrid_sig_sign};
    use echo_crypto::opaque::{opaque_client_finish, opaque_client_start, opaque_register};
    use echo_crypto::policy::ResolvedSuite;
    use echo_crypto::ratchet::generate_prekey_bundle;
    use echo_proto::models::CryptoPreset;

    use crate::auth::{AuthDirectory, EphemeralEmailOtpStore};
    use crate::mailbox::OfflineMailbox;
    use crate::rendezvous::PublicRendezvousRelay;

    #[test]
    fn sealed_sender_mailbox_auth_idempotency_and_batch_ack_purge() {
        let mut mbox = OfflineMailbox::new(2);
        let queue = b"bob-device-queue-1";
        let good_cap = [0xAAu8; 32];
        let bad_cap = [0xBBu8; 32];

        // 1. Missing/unauthorized capability MUST be rejected
        assert!(mbox.deliver_sealed(queue, &bad_cap, b"ct-1".to_vec()).is_err());

        mbox.authorize_capability(queue, good_cap);
        assert!(mbox.deliver_sealed(queue, &bad_cap, b"ct-1".to_vec()).is_err());

        // 2. Duplicate retry MUST be idempotent (same seq, no duplicate stored)
        let seq1 = mbox.deliver_sealed(queue, &good_cap, b"ct-1".to_vec()).ok();
        let seq1_retry = mbox.deliver_sealed(queue, &good_cap, b"ct-1".to_vec()).ok();
        assert_eq!(seq1, Some(1));
        assert_eq!(seq1_retry, Some(1));
        assert_eq!(mbox.fetch_since(queue, 0).len(), 1);

        let seq2 = mbox.deliver_sealed(queue, &good_cap, b"ct-2".to_vec()).ok();
        assert_eq!(seq2, Some(2));
        assert_eq!(mbox.fetch_since(queue, 0).len(), 2);

        // 3. BatchAck permanently destroys delivered envelopes
        assert_eq!(mbox.batch_ack(queue, 1), 1);
        let remaining = mbox.fetch_since(queue, 0);
        assert_eq!(remaining.len(), 1);
        assert_eq!(remaining[0].mailbox_seq, 2);

        // 4. Revoked capability is immediately rejected
        mbox.revoke_capability(queue, &good_cap);
        assert!(mbox.deliver_sealed(queue, &good_cap, b"ct-3".to_vec()).is_err());

        // 5. StrangerRequestBox enforces isolated quota
        assert!(mbox.deliver_stranger_request(queue, b"hi-1".to_vec()).is_ok());
        assert!(mbox.deliver_stranger_request(queue, b"hi-2".to_vec()).is_ok());
        assert!(mbox.deliver_stranger_request(queue, b"hi-3".to_vec()).is_err());
    }

    #[test]
    fn zero_retention_email_otp_and_opaque_device_revocation() {
        // 1. Zero-retention OTP verifies once and self-destructs immediately
        let otp_res = EphemeralEmailOtpStore::new();
        assert!(otp_res.is_ok());
        let Ok(mut otp) = otp_res else { return };
        otp.issue_otp("Alice@Example.com", "849201", 10_000);
        assert!(otp.verify_and_destroy("alice@example.com", "000000", 11_000).is_err());
        let ticket = otp.verify_and_destroy("alice@example.com", "849201", 11_000).ok();
        assert!(ticket.is_some());
        // Replay MUST fail because entry was immediately destroyed
        assert!(otp.verify_and_destroy("alice@example.com", "849201", 11_001).is_err());
        if let Some(t) = ticket {
            assert!(otp.consume_ticket(&t).is_ok());
            assert!(otp.consume_ticket(&t).is_err());
        }

        // 2. OPAQUE registration + login + root-signed device registration & revocation
        let suite = ResolvedSuite::from_preset(CryptoPreset::EchoBalanced).ok();
        assert!(suite.is_some());
        let Some(suite) = suite else { return };
        let root_kp = hybrid_sig_keygen(suite.pq_sig).ok();
        assert!(root_kp.is_some());
        let Some(root_kp) = root_kp else { return };

        let record = opaque_register("alice@node.echo", b"strong-pass", 4096, 1, 1).ok();
        assert!(record.is_some());
        let Some(record) = record else { return };

        let mut dir = AuthDirectory::default();
        assert!(dir
            .register_account("alice@node.echo", record, root_kp.public.clone(), suite)
            .is_ok());

        let start = opaque_client_start("alice@node.echo").ok();
        assert!(start.is_some());
        let Some((c_state, start_msg)) = start else { return };
        let chal = dir.login_challenge(&start_msg).ok();
        assert!(chal.is_some());
        let Some(chal) = chal else { return };
        let fin = opaque_client_finish(c_state, b"strong-pass", &chal).ok();
        assert!(fin.is_some());
        let Some((fin_msg, c_sk)) = fin else { return };
        let s_sk = dir.login_verify("alice@node.echo", &fin_msg).ok();
        assert!(s_sk.is_some());
        if let Some(s_sk) = s_sk {
            assert_eq!(c_sk.as_bytes(), s_sk.as_bytes());
        }

        // Device cert & revocation
        let bundle = generate_prekey_bundle(suite).ok().map(|(b, _)| b);
        assert!(bundle.is_some());
        let Some(bundle) = bundle else { return };
        let cert_sig = hybrid_sig_sign(
            &suite,
            &root_kp,
            b"device-cert",
            b"ECHO-v2-DEV-CERT|alice@node.echo|dev-phone",
        )
        .ok();
        assert!(cert_sig.is_some());
        if let Some(sig) = cert_sig {
            assert!(dir
                .register_device("alice@node.echo", "dev-phone", bundle.clone(), &sig)
                .is_ok());
        }

        let rev_sig = hybrid_sig_sign(
            &suite,
            &root_kp,
            b"device-revoke",
            b"ECHO-v2-DEV-REVOKE|alice@node.echo|dev-phone",
        )
        .ok();
        assert!(rev_sig.is_some());
        if let Some(sig) = rev_sig {
            assert!(dir.revoke_device("alice@node.echo", "dev-phone", &sig).is_ok());
            // Re-registering revoked device MUST fail
            assert!(dir
                .register_device("alice@node.echo", "dev-phone", bundle, &sig)
                .is_err());
        }
    }

    #[test]
    fn public_rendezvous_stateless_coord_limit() {
        let mut relay = PublicRendezvousRelay::default();
        let pair = [0x33u8; 32];
        assert!(relay.post_coordinate(pair, vec![0u8; 4096]).is_err());
        assert!(relay.post_coordinate(pair, b"enc-coord-1".to_vec()).is_ok());
        assert_eq!(relay.take_coordinates(&pair).len(), 1);
        assert!(relay.take_coordinates(&pair).is_empty());
    }
}
