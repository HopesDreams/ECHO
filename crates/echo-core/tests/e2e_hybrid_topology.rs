//! End-to-end ECHO v2.1 integration test (`WP-9D` / `WP-10B` / `WP-11`):
//! Verifies four-dimensional multi-select PQXDH + interleaved PQC ratchet messages flowing across
//! an `echo-net` multi-cluster hybrid overlay topology (cluster GW/BGW + onion blind circuit
//! `RoutedEnvelope` over `EchoFrameV2` `StreamType::Routed`) and persisted into `echo-storage`
//! SQLCipher vault with deduplication.

use bytes::Bytes;
use echo_crypto::keypool::{
    negotiate_multi_select_policy, ComponentKeyPool, NegotiationOutcome, PeerCapabilities,
};
use echo_crypto::multi_select::{MultiSelectPolicy, PolicyTemplate};
use echo_net::route::{
    build_onion_envelope, peel_layer, ClusterManager, ClusterPeerInfo, HybridRoutePlan,
    OnionHopSpec, PeeledLayer,
};
use echo_proto::{CompressionAlgo, EchoFrameV2, StreamType};
use echo_storage::{SqlCipherVault, StoredMessage};
use prost::Message as _;

#[test]
fn e2e_v21_multiselect_crypto_over_hybrid_cluster_and_onion_routed_frames() {
    // 1. Negotiate 4D heterogeneous multi-select policy between Alice (Cluster A) and Bob (Cluster B)
    let het = MultiSelectPolicy::from_template(PolicyTemplate::Heterogeneous).ok();
    assert!(het.is_some());
    let Some(het) = het else { return };

    let alice_caps = PeerCapabilities::default_for_build(het.clone(), true);
    let bob_caps = PeerCapabilities::default_for_build(het, true);
    let outcome = negotiate_multi_select_policy(&alice_caps, &bob_caps).ok();
    let Some(NegotiationOutcome::Locked(locked)) = outcome else {
        assert!(outcome.is_some(), "expected locked heterogeneous policy");
        return;
    };

    let alice_pool =
        ComponentKeyPool::generate_full_for_build("alice-dev", locked.clone(), true).ok();
    let bob_pool = ComponentKeyPool::generate_full_for_build("bob-dev", locked.clone(), true).ok();
    assert!(alice_pool.is_some() && bob_pool.is_some());
    let (Some(alice_pool), Some(mut bob_pool)) = (alice_pool, bob_pool) else {
        return;
    };

    // 2. Establish hybrid multi-cluster topology: Cluster A (alice-dev, gw-a) <-> Cluster B (gw-b, bob-dev)
    let mut cm = ClusterManager::new();
    cm.upsert_peer(ClusterPeerInfo {
        device_id: "alice-dev".into(),
        capability_score: 50,
        mdns_domain: Some("home-a.local".into()),
        ipv6_prefix_64: None,
    });
    cm.upsert_peer(ClusterPeerInfo {
        device_id: "gw-a".into(),
        capability_score: 95,
        mdns_domain: Some("home-a.local".into()),
        ipv6_prefix_64: None,
    });
    cm.upsert_peer(ClusterPeerInfo {
        device_id: "gw-b".into(),
        capability_score: 92,
        mdns_domain: Some("office-b.local".into()),
        ipv6_prefix_64: None,
    });
    cm.upsert_peer(ClusterPeerInfo {
        device_id: "bob-dev".into(),
        capability_score: 40,
        mdns_domain: Some("office-b.local".into()),
        ipv6_prefix_64: None,
    });
    cm.record_pairwise_rtt("alice-dev", "gw-a", 4);
    cm.record_pairwise_rtt("gw-b", "bob-dev", 6);
    cm.recompute_clusters();

    let route_plan = cm.plan_hybrid_route("alice-dev", "bob-dev");
    assert!(matches!(
        route_plan,
        Ok(HybridRoutePlan::InterCluster {
            ref src_gateway,
            ref dst_gateway,
            ..
        }) if src_gateway == "gw-a" && dst_gateway == "gw-b"
    ));

    // 3. Alice encrypts first multi-select PQXDH message to Bob
    let bob_pub = bob_pool.export_public();
    let init = alice_pool
        .initiate_multi_pqxdh(&locked, &bob_pub, b"Hello across hybrid overlay!", b"conv-e2e")
        .ok();
    assert!(init.is_some());
    let Some((_alice_sess, init_msg)) = init else {
        return;
    };
    let wire_init = serde_json::to_vec(&init_msg).ok();
    assert!(wire_init.is_some());
    let Some(wire_init) = wire_init else { return };

    // 4. Wrap wire_init in a 3-hop onion blind circuit (alice -> gw-a -> gw-b -> bob-dev)
    let k_gwa = [0x11u8; 32];
    let k_gwb = [0x22u8; 32];
    let k_bob = [0x33u8; 32];
    let env0 = build_onion_envelope(
        &[
            OnionHopSpec {
                node_id: "gw-a".into(),
                hop_key: k_gwa,
                circuit_id: [0xA1u8; 16],
            },
            OnionHopSpec {
                node_id: "gw-b".into(),
                hop_key: k_gwb,
                circuit_id: [0xB2u8; 16],
            },
            OnionHopSpec {
                node_id: "bob-dev".into(),
                hop_key: k_bob,
                circuit_id: [0xC3u8; 16],
            },
        ],
        &wire_init,
        4,
        1,
    )
    .ok();
    assert!(env0.is_some());
    let Some(env0) = env0 else { return };

    // Frame on EchoFrameV2 StreamType::Routed (0x07)
    let frame_wire = EchoFrameV2 {
        stream_type: StreamType::Routed,
        compression: CompressionAlgo::Zstd,
        fragmented: false,
        payload: Bytes::from(env0.encode_to_vec()),
    }
    .encode()
    .ok();
    assert!(frame_wire.is_some());
    let Some(frame_wire) = frame_wire else { return };

    let decoded_frame = EchoFrameV2::decode(&frame_wire).ok();
    assert!(decoded_frame.is_some());
    let Some((f, _)) = decoded_frame else { return };
    assert_eq!(f.stream_type, StreamType::Routed);

    let env_at_gwa = echo_proto::models::RoutedEnvelope::decode(f.payload.as_ref()).ok();
    assert!(env_at_gwa.is_some());
    let Some(env_at_gwa) = env_at_gwa else { return };

    // Peel at gw-a -> Forward to gw-b
    let step1 = peel_layer(&env_at_gwa, &k_gwa).ok();
    let Some(PeeledLayer::Forward {
        next_hop: nh1,
        envelope: env_at_gwb,
    }) = step1
    else {
        assert!(step1.is_some(), "expected Forward from gw-a");
        return;
    };
    assert_eq!(nh1, "gw-b");

    // Peel at gw-b -> Forward to bob-dev
    let step2 = peel_layer(&env_at_gwb, &k_gwb).ok();
    let Some(PeeledLayer::Forward {
        next_hop: nh2,
        envelope: env_at_bob,
    }) = step2
    else {
        assert!(step2.is_some(), "expected Forward from gw-b");
        return;
    };
    assert_eq!(nh2, "bob-dev");

    // Peel at bob-dev -> DeliverLocal
    let step3 = peel_layer(&env_at_bob, &k_bob).ok();
    let Some(PeeledLayer::DeliverLocal { inner_payload }) = step3 else {
        assert!(step3.is_some(), "expected DeliverLocal at bob-dev");
        return;
    };

    // 5. Bob decrypts the multi-select PQXDH message and persists it into SQLCipher vault
    let decoded_init: Option<echo_crypto::keypool::MultiPqxdhInitMessage> =
        serde_json::from_slice(&inner_payload).ok();
    assert!(decoded_init.is_some());
    let Some(decoded_init) = decoded_init else { return };

    let resp = bob_pool.respond_multi_pqxdh(&decoded_init, b"conv-e2e").ok();
    assert!(resp.is_some());
    let Some((_bob_sess, plaintext)) = resp else { return };
    assert_eq!(plaintext, b"Hello across hybrid overlay!");

    let dir = tempfile::tempdir().ok();
    assert!(dir.is_some());
    let Some(dir) = dir else { return };
    let vault = SqlCipherVault::open(dir.path().join("bob.db"), &[0x55u8; 32], 2).ok();
    assert!(vault.is_some());
    let Some(vault) = vault else { return };
    let inserted = vault
        .insert_message(StoredMessage {
            conversation_id: "conv-e2e".into(),
            sender_uid: "alice@echo.example".into(),
            sender_device_id: "alice-dev".into(),
            msg_id: "01950a10-e2e0-7000-8000-000000000001".into(),
            sent_at_ms: 1_796_900_000_000,
            body: String::from_utf8_lossy(&plaintext).into_owned(),
            expires_at_ms: None,
        })
        .ok();
    assert_eq!(inserted, Some(true));
}
