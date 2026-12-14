//! End-to-End Group PQ-MLS + Adaptive Full-Mesh/GossipSub/VirtualSuperPeer + 1 MiB BLAKE3 Merkle
//! Chunked File Breakpoint Resume Integration Test (`WP-4`).

use echo_core::files::{prepare_chunked_file, ChunkedFileReceiver};
use echo_crypto::combiner::hybrid_sig_keygen;
use echo_crypto::enclave::csprng_bytes_32;
use echo_crypto::mls::{MlsMemberLeaf, PqMlsGroup};
use echo_crypto::policy::ResolvedSuite;
use echo_net::mesh::{select_group_topology, GroupMemberProfile, GroupTopology};
use echo_net::policy::{DeviceClass, MobilePowerMeshPolicy};
use echo_proto::models::CryptoPreset;

#[test]
fn e2e_group_pq_mls_pcs_and_adaptive_gossipsub_and_chunked_files() {
    let suite = ResolvedSuite::from_preset(CryptoPreset::EchoBalanced).ok();
    assert!(suite.is_some());
    let Some(suite) = suite else { return };

    // 1. Create founding 3-member PQ-MLS group: Alice(0), Bob(1), Charlie(2)
    let alice_kp = hybrid_sig_keygen(suite.pq_sig).ok();
    let bob_kp = hybrid_sig_keygen(suite.pq_sig).ok();
    let charlie_kp = hybrid_sig_keygen(suite.pq_sig).ok();
    let init_secret = csprng_bytes_32().ok();
    assert!(alice_kp.is_some() && bob_kp.is_some() && charlie_kp.is_some() && init_secret.is_some());
    let (Some(alice_kp), Some(bob_kp), Some(charlie_kp), Some(init_secret)) =
        (alice_kp, bob_kp, charlie_kp, init_secret)
    else {
        return;
    };

    let roster = vec![
        MlsMemberLeaf {
            leaf_index: 0,
            account_id: "alice@node.echo".into(),
            sig_pk: alice_kp.public.clone(),
        },
        MlsMemberLeaf {
            leaf_index: 1,
            account_id: "bob@node.echo".into(),
            sig_pk: bob_kp.public.clone(),
        },
        MlsMemberLeaf {
            leaf_index: 2,
            account_id: "charlie@node.echo".into(),
            sig_pk: charlie_kp.public.clone(),
        },
    ];

    let alice_g = PqMlsGroup::create("grp-core", suite, 0, roster.clone(), init_secret.clone()).ok();
    let bob_g = PqMlsGroup::create("grp-core", suite, 1, roster.clone(), init_secret.clone()).ok();
    let charlie_g = PqMlsGroup::create("grp-core", suite, 2, roster, init_secret).ok();
    assert!(alice_g.is_some() && bob_g.is_some() && charlie_g.is_some());
    let (Some(mut alice_g), Some(mut bob_g), Some(mut charlie_g)) = (alice_g, bob_g, charlie_g) else {
        return;
    };

    // Epoch 0: Alice sends a group message -> Bob & Charlie both decrypt; replay rejected!
    let msg0 = alice_g.encrypt_message(&alice_kp, b"Welcome to ECHO v2 PQ-MLS!").ok();
    assert!(msg0.is_some());
    if let Some(m) = msg0 {
        assert_eq!(bob_g.decrypt_message(&m).ok().as_deref(), Some(b"Welcome to ECHO v2 PQ-MLS!".as_slice()));
        assert_eq!(charlie_g.decrypt_message(&m).ok().as_deref(), Some(b"Welcome to ECHO v2 PQ-MLS!".as_slice()));
        assert!(matches!(bob_g.decrypt_message(&m), Err(echo_crypto::CryptoError::ReplayDetected)));
    }

    // 2. Alice removes Charlie (leaf 2) -> Epoch 1 PCS rotation!
    let commit = alice_g.commit_roster_change(&alice_kp, None, Some(2)).ok();
    assert!(commit.is_some());
    let Some(commit) = commit else { return };
    assert_eq!(alice_g.epoch(), 1);
    assert!(bob_g.apply_commit(&commit).is_ok());
    // Removed member Charlie CANNOT apply the commit
    assert!(charlie_g.apply_commit(&commit).is_err());

    // Epoch 1 message: Bob decrypts cleanly, Charlie is locked out!
    let msg1 = alice_g.encrypt_message(&alice_kp, b"Secret after Charlie left").ok();
    assert!(msg1.is_some());
    if let Some(m) = msg1 {
        assert_eq!(bob_g.decrypt_message(&m).ok().as_deref(), Some(b"Secret after Charlie left".as_slice()));
        assert!(charlie_g.decrypt_message(&m).is_err());
    }

    // 3. Adaptive group topology: 3 members -> FullMesh; 10 pure-mobile -> VirtualSuperPeer
    let small = vec![
        GroupMemberProfile {
            device: DeviceClass::Mobile,
            policy: MobilePowerMeshPolicy::Smart,
            publicly_reachable: false,
        };
        3
    ];
    assert_eq!(select_group_topology(&small), GroupTopology::FullMesh);

    let large_mobile = vec![
        GroupMemberProfile {
            device: DeviceClass::Mobile,
            policy: MobilePowerMeshPolicy::Smart,
            publicly_reachable: false,
        };
        10
    ];
    assert_eq!(
        select_group_topology(&large_mobile),
        GroupTopology::VirtualSuperPeerFallback { mobile_degree: 2 }
    );

    // 4. Chunked BLAKE3 Merkle encrypted file transfer with simulated interrupted resume
    let original_data: Vec<u8> = (0..10_000usize).map(|i| (i % 251) as u8).collect();
    let prep = prepare_chunked_file("quantum_whitepaper.pdf", &original_data, 2048, Some(vec![7u8; 32])).ok();
    assert!(prep.is_some());
    let Some((manifest, file_key, chunks)) = prep else { return };
    assert_eq!(chunks.len(), 5);

    let recv = ChunkedFileReceiver::new(manifest, file_key).ok();
    assert!(recv.is_some());
    let Some(mut recv) = recv else { return };

    // Receive chunks 0, 2, 4 first (simulating network drop on chunks 1 & 3)
    assert!(recv.accept_chunk(&chunks[0]).is_ok());
    assert!(recv.accept_chunk(&chunks[2]).is_ok());
    assert!(recv.accept_chunk(&chunks[4]).is_ok());
    assert_eq!(recv.missing_chunks(), vec![1, 3]);
    assert!(recv.finalize_file().is_err());

    // Resume missing chunks 1 & 3 -> verified reassembly matches original byte-for-byte!
    assert!(recv.accept_chunk(&chunks[1]).is_ok());
    assert!(recv.accept_chunk(&chunks[3]).is_ok());
    assert!(recv.missing_chunks().is_empty());
    assert_eq!(recv.finalize_file().ok().as_deref(), Some(original_data.as_slice()));
}
