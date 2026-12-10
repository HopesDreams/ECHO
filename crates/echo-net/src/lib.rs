//! `libecho_net` — QUIC 4-level priority framing, NAT keepalive heartbeat coalescing,
//! STUN/`DCUtR`/blind relay, 4-tier `MobilePowerMeshPolicy`, and v2.1 Adaptive Overlay Routing
//! (WP-1C + WP-9A..WP-9D).

#![deny(unsafe_op_in_unsafe_fn)]
#![warn(missing_docs)]

pub mod error;
pub mod ffi;
pub mod heartbeat;
pub mod mesh;
pub mod policy;
pub mod quic;
pub mod route;
pub mod stun;
pub mod transport;
pub mod wire_client;

pub use error::NetError;
pub use ffi::NET_CAPABILITIES;

#[cfg(test)]
mod tests {
    use std::time::Duration;

    use bytes::Bytes;
    use echo_ffi_abi::{EchoByteView, EchoOwnedBytes, EchoStatus};
    use echo_proto::{CompressionAlgo, EchoFrameV2, StreamType};

    use crate::heartbeat::{HeartbeatIntervalMode, HeartbeatScheduler};
    use crate::mesh::{
        plan_connection_route, select_group_topology, CircuitRelayV2, DcutrIntroducer,
        GroupMemberProfile, GroupTopology, NatType, PlannedRoute, RoutePlanInput,
    };
    use crate::policy::{
        DeviceClass, MobilePowerMeshPolicy, NatTableGuardConfig, PowerRuntimeState,
        PublicDhtAdmissionConfig,
    };
    use crate::transport::{PriorityFrameQueue, StreamPriority};

    #[test]
    fn heartbeat_coalescing_and_missed_ack_repunch() {
        let mut sched = HeartbeatScheduler::new(
            HeartbeatIntervalMode::ManualForced { interval_secs: 15 },
            1_000,
        );
        sched.register_hole("peer-b", 1_000);
        sched.register_hole("peer-a", 1_000);

        // Before 16_000ms nothing fires
        let (batch, repunch) = sched.poll_slot(10_000, 0);
        assert!(batch.is_none() && repunch.is_empty());

        // At 16_000ms BOTH holes coalesce into a single radio burst!
        let (batch, repunch) = sched.poll_slot(16_000, 200);
        assert!(repunch.is_empty());
        assert_eq!(
            batch.as_ref().map(|b| b.peer_ids.as_slice()),
            Some(&["peer-a".to_owned(), "peer-b".to_owned()][..])
        );

        // peer-a ACKs, peer-b drops 2 consecutive heartbeats -> triggers re-punch for peer-b only
        sched.record_ack("peer-a");
        let _ = sched.poll_slot(32_000, 0);
        sched.record_ack("peer-a");
        let (batch3, repunch3) = sched.poll_slot(48_000, 0);
        assert_eq!(repunch3, vec!["peer-b".to_owned()]);
        assert_eq!(
            batch3.as_ref().map(|b| b.peer_ids.as_slice()),
            Some(&["peer-a".to_owned()][..])
        );
    }

    #[test]
    fn symmetric_nat_and_ip_shield_fallback_to_blind_relay() {
        // Dual symmetric NAT with peer relay -> PeerBlindRelay
        let r1 = plan_connection_route(RoutePlanInput {
            same_lan: false,
            ip_shield_enabled: false,
            local_nat: NatType::Symmetric,
            remote_nat: NatType::Symmetric,
            has_dcutr_introducer: true,
            has_peer_blind_relay: true,
        });
        assert_eq!(r1, PlannedRoute::PeerBlindRelay);

        // Dual symmetric NAT without peer relay -> HomeNode fallback
        let r2 = plan_connection_route(RoutePlanInput {
            same_lan: false,
            ip_shield_enabled: false,
            local_nat: NatType::Symmetric,
            remote_nat: NatType::Symmetric,
            has_dcutr_introducer: false,
            has_peer_blind_relay: false,
        });
        assert_eq!(r2, PlannedRoute::HomeNodeOrPublicRelayFallback);

        // IP-Shield forces relay even on same LAN
        let r3 = plan_connection_route(RoutePlanInput {
            same_lan: true,
            ip_shield_enabled: true,
            local_nat: NatType::PublicOrIpv6,
            remote_nat: NatType::PublicOrIpv6,
            has_dcutr_introducer: true,
            has_peer_blind_relay: true,
        });
        assert_eq!(r3, PlannedRoute::PeerBlindRelay);
    }

    #[test]
    fn four_tier_power_policy_and_nat_guard_override() {
        let locked_mobile = PowerRuntimeState {
            device: DeviceClass::Mobile,
            is_foreground: false,
            is_charging: false,
            on_wifi_or_ethernet: false,
        };

        let eco = MobilePowerMeshPolicy::Eco.evaluate(locked_mobile, false, false);
        assert!(!eco.keepalive_heartbeat && !eco.allow_dcutr_introducer && !eco.allow_blind_relay);

        let always_on = MobilePowerMeshPolicy::AlwaysOnDirect.evaluate(locked_mobile, false, false);
        assert!(
            always_on.keepalive_heartbeat
                && always_on.allow_dcutr_introducer
                && !always_on.allow_blind_relay
                && always_on.require_android_foreground_service
        );

        let full_mesh = MobilePowerMeshPolicy::FullMeshNode.evaluate(locked_mobile, false, true);
        assert!(full_mesh.allow_blind_relay && full_mesh.allow_gossip_trunk);

        // Tier 3 Public DHT uptime gate & Uncapped override
        let mut dht = PublicDhtAdmissionConfig {
            opt_in_public_punch: true,
            ..PublicDhtAdmissionConfig::default()
        };
        assert!(!dht.can_join_public_dht(true, Duration::from_secs(600)));
        assert!(dht.can_join_public_dht(true, Duration::from_secs(1200)));
        dht.skip_warmup_gate = true;
        assert!(dht.can_join_public_dht(true, Duration::from_secs(5)));

        let mut guard = NatTableGuardConfig {
            max_concurrent_slots: 1,
            ..NatTableGuardConfig::default()
        };
        assert!(!guard.allows_slot(1));
        guard.uncapped_override = true;
        assert!(guard.allows_slot(10_000));
    }

    #[test]
    fn dcutr_token_bucket_relay_not_exit_node_and_group_topology() {
        let mut dcutr = DcutrIntroducer::default();
        assert!(dcutr.authorize_intro("stranger", 512, 100).is_err());
        dcutr.allow_acquaintance("friend-1");
        assert!(dcutr.authorize_intro("friend-1", 4096, 100).is_err());
        for _ in 0..10 {
            assert!(dcutr.authorize_intro("friend-1", 1024, 100).is_ok());
        }
        assert!(dcutr.authorize_intro("friend-1", 1024, 100).is_err());

        // Circuit Relay v2 Not-an-Exit-Node check
        let mut relay = CircuitRelayV2::new(NatTableGuardConfig::default());
        let token = CircuitRelayV2::compute_blinded_token(&[0x55u8; 32], b"nonce-1");
        assert!(relay.reserve_circuit(token, "c1").is_ok());
        assert!(relay.validate_relay_frame(&token, b"GET / HTTP/1.1").is_err());
        assert!(relay.validate_relay_frame(&token, &[0xEC, 0x4F, 0x02]).is_ok());
        relay.begin_graceful_drain();
        assert!(relay.reserve_circuit([0xAAu8; 32], "c2").is_err());

        // Group topology: pure-mobile 10-member group mounts VirtualSuperPeerFallback
        let mobile_members = vec![
            GroupMemberProfile {
                device: DeviceClass::Mobile,
                policy: MobilePowerMeshPolicy::Smart,
                publicly_reachable: false,
            };
            10
        ];
        assert_eq!(
            select_group_topology(&mobile_members),
            GroupTopology::VirtualSuperPeerFallback { mobile_degree: 2 }
        );
        let mut with_full_mesh = mobile_members;
        with_full_mesh[0].policy = MobilePowerMeshPolicy::FullMeshNode;
        assert_eq!(
            select_group_topology(&with_full_mesh),
            GroupTopology::P2pGossipSub { mesh_degree: 6 }
        );
    }

    #[test]
    fn quic_priority_queue_and_ffi_route_plan() {
        let mut q = PriorityFrameQueue::default();
        let file_frame = EchoFrameV2 {
            stream_type: StreamType::FileChunk,
            compression: CompressionAlgo::None,
            fragmented: false,
            payload: Bytes::from_static(b"chunk-bytes"),
        };
        let call_frame = EchoFrameV2 {
            stream_type: StreamType::CallSignaling,
            compression: CompressionAlgo::None,
            fragmented: false,
            payload: Bytes::from_static(b"sframe-signal"),
        };
        let chat_frame = EchoFrameV2 {
            stream_type: StreamType::Chat,
            compression: CompressionAlgo::None,
            fragmented: false,
            payload: Bytes::from_static(b"hi"),
        };
        assert!(q.enqueue(&file_frame).is_ok());
        assert!(q.enqueue(&chat_frame).is_ok());
        assert!(q.enqueue(&call_frame).is_ok());

        // Dequeue order MUST strictly be P0 -> P1 -> P3
        assert_eq!(q.dequeue().map(|(p, _)| p), Some(StreamPriority::P0RealtimeControl));
        assert_eq!(q.dequeue().map(|(p, _)| p), Some(StreamPriority::P1ChatAndAck));
        assert_eq!(q.dequeue().map(|(p, _)| p), Some(StreamPriority::P3FileChunk));

        // FFI route plan roundtrip
        let input = serde_json::to_vec(&RoutePlanInput {
            same_lan: true,
            ip_shield_enabled: false,
            local_nat: NatType::RestrictedCone,
            remote_nat: NatType::RestrictedCone,
            has_dcutr_introducer: false,
            has_peer_blind_relay: false,
        })
        .ok();
        assert!(input.is_some());
        if let Some(in_json) = input {
            let mut out = EchoOwnedBytes::EMPTY;
            // SAFETY: Valid local pointer and view.
            let st = unsafe {
                crate::ffi::echo_net_plan_route(EchoByteView::from_slice(&in_json), &mut out)
            };
            assert_eq!(st, EchoStatus::Ok);
            assert!(!out.as_slice().is_empty());
        }
    }

    #[tokio::test]
    async fn live_udp_stun_reflection_ipv4() {
        use tokio::net::UdpSocket;

        use crate::stun::{encode_stun_binding_response, probe_stun_udp};

        let srv = UdpSocket::bind("127.0.0.1:0").await.ok();
        let cli = UdpSocket::bind("127.0.0.1:0").await.ok();
        assert!(srv.is_some() && cli.is_some());
        let (Some(srv), Some(cli)) = (srv, cli) else { return };
        let Ok(srv_addr) = srv.local_addr() else { return };
        let Ok(cli_addr) = cli.local_addr() else { return };

        let responder = tokio::spawn(async move {
            let mut buf = [0u8; 64];
            if let Ok((n, peer)) = srv.recv_from(&mut buf).await {
                if n >= 20 {
                    let mut tx_id = [0u8; 12];
                    tx_id.copy_from_slice(&buf[8..20]);
                    let resp = encode_stun_binding_response(tx_id, peer);
                    let _ = srv.send_to(&resp, peer).await;
                }
            }
        });

        let reflected = probe_stun_udp(&cli, srv_addr, [0x42u8; 12]).await.ok();
        assert_eq!(reflected, Some(cli_addr));
        let _ = responder.await;
    }
}
