//! End-to-End Multi-Device P2P, QR Pairing Migration, Sesame Fan-out, DynamicLibLoader
//! Integrity Verification, and `echo-media://` Range Streaming Integration Test (`WP-2B/3A`).

use std::collections::HashMap;
use std::fs;

use echo_core::{
    approve_qr_pairing, complete_qr_pairing, create_qr_pairing_offer, serve_media_uri,
    AccountSession, DynamicLibKind, DynamicLibLoader, LibManifestEntry, MultiAccountManager,
};
use echo_crypto::policy::ResolvedSuite;
use echo_proto::models::CryptoPreset;
use echo_storage::StoredMessage;
use tempfile::tempdir;

#[test]
fn e2e_dynamic_lib_loader_integrity_and_lazy_policy() {
    let dir = tempdir().ok();
    assert!(dir.is_some());
    let Some(dir) = dir else { return };

    // Create 5 simulated dynamic library binaries in the canonical app lib directory.
    let files = [
        (DynamicLibKind::Crypto, "libecho_crypto.so", b"crypto-bin".as_slice()),
        (DynamicLibKind::Storage, "libecho_storage.so", b"storage-bin".as_slice()),
        (DynamicLibKind::Net, "libecho_net.so", b"net-bin".as_slice()),
        (DynamicLibKind::Av, "libecho_av.so", b"av-bin".as_slice()),
        (DynamicLibKind::WasmRuntime, "libecho_wasm_runtime.so", b"wasm-bin".as_slice()),
    ];

    let mut manifest = HashMap::new();
    for (kind, name, content) in files {
        let p = dir.path().join(name);
        assert!(fs::write(&p, content).is_ok());
        let hash = DynamicLibLoader::hash_file_blake3(&p).ok();
        assert!(hash.is_some());
        if let Some(blake3_hex) = hash {
            manifest.insert(
                kind,
                LibManifestEntry {
                    filename: name.to_owned(),
                    blake3_hex,
                },
            );
        }
    }

    let loader_res = DynamicLibLoader::new(dir.path(), manifest.clone());
    assert!(loader_res.is_ok());
    let Ok(mut loader) = loader_res else { return };

    // Startup loads ONLY Crypto, Storage, Net; Av & WasmRuntime MUST remain unloaded!
    assert!(loader.load_startup_libs().is_ok());
    assert!(loader.is_loaded(DynamicLibKind::Crypto));
    assert!(loader.is_loaded(DynamicLibKind::Storage));
    assert!(loader.is_loaded(DynamicLibKind::Net));
    assert!(!loader.is_loaded(DynamicLibKind::Av));
    assert!(!loader.is_loaded(DynamicLibKind::WasmRuntime));

    // Tampering with libecho_av.so MUST fail BLAKE3 verification on lazy load
    assert!(fs::write(dir.path().join("libecho_av.so"), b"TAMPERED-AV-BIN").is_ok());
    assert!(loader.verify_and_load(DynamicLibKind::Av).is_err());
    assert!(!loader.is_loaded(DynamicLibKind::Av));

    // Valid lazy load of WasmRuntime succeeds
    assert!(loader.verify_and_load(DynamicLibKind::WasmRuntime).is_ok());
    assert!(loader.is_loaded(DynamicLibKind::WasmRuntime));
}

#[test]
fn e2e_multidevice_qr_pairing_sesame_fanout_and_media_range() {
    let dir = tempdir().ok();
    assert!(dir.is_some());
    let Some(dir) = dir else { return };

    let suite = ResolvedSuite::from_preset(CryptoPreset::EchoBalanced).ok();
    assert!(suite.is_some());
    let Some(suite) = suite else { return };

    // 1. Alice@Android, Alice@Linux (new device), and Bob@Desktop initialize isolated vaults
    let alice_phone_res = AccountSession::open_new(
        "alice@node.echo",
        suite,
        dir.path().join("alice_phone"),
        &[0x11u8; 32],
    );
    let alice_linux_res = AccountSession::open_new(
        "alice@node.echo",
        suite,
        dir.path().join("alice_linux"),
        &[0x22u8; 32],
    );
    let bob_desktop_res = AccountSession::open_new(
        "bob@node.echo",
        suite,
        dir.path().join("bob_desktop"),
        &[0x33u8; 32],
    );
    assert!(alice_phone_res.is_ok() && alice_linux_res.is_ok() && bob_desktop_res.is_ok());
    let (Ok(mut alice_phone), Ok(mut alice_linux), Ok(mut bob_desktop)) =
        (alice_phone_res, alice_linux_res, bob_desktop_res)
    else {
        return;
    };

    // Seed pre-existing history on Alice@Android
    let old_msg = StoredMessage {
        msg_id: "hist-001".into(),
        conversation_id: "saved-messages".into(),
        sender_uid: "alice@node.echo".into(),
        sender_device_id: alice_phone.device_id.clone(),
        sent_at_ms: 1000,
        body: "Saved note before pairing Linux PC".into(),
        expires_at_ms: None,
    };
    assert_eq!(alice_phone.vault.insert_message(old_msg.clone()).ok(), Some(true));

    // 2. QR-Code cross-device pairing + 4-Emoji SAS match + encrypted history migration
    let offer_res = create_qr_pairing_offer("node.echo", &suite);
    assert!(offer_res.is_ok());
    let Ok((offer, eph_kp)) = offer_res else { return };

    let approve_res = approve_qr_pairing(
        "alice@node.echo",
        &alice_linux.device_id,
        &suite,
        &alice_phone.root_sig_kp,
        &offer,
        &[old_msg],
    );
    assert!(approve_res.is_ok());
    let Ok((transfer, sas_old)) = approve_res else { return };

    let complete_res = complete_qr_pairing(
        "alice@node.echo",
        &suite,
        &alice_phone.root_sig_kp.public,
        &eph_kp,
        &transfer,
    );
    assert!(complete_res.is_ok());
    let Ok((migrated_history, sas_new)) = complete_res else { return };

    // Both devices MUST display the exact same 4-Emoji SAS code!
    assert_eq!(sas_old, sas_new);
    assert_eq!(migrated_history.len(), 1);
    assert_eq!(
        alice_linux.vault.insert_messages_batch(migrated_history).ok(),
        Some(1)
    );

    // 3. Sesame Multi-Device Fan-out: Alice@Android -> Bob@Desktop + self-sync Alice@Linux
    let alice_phone_addr = alice_phone.local_address();
    let alice_linux_addr = alice_linux.local_address();
    let bob_desktop_addr = bob_desktop.local_address();

    alice_phone.register_target_bundle(bob_desktop_addr.clone(), bob_desktop.prekey_bundle.clone());
    alice_phone.register_target_bundle(alice_linux_addr.clone(), alice_linux.prekey_bundle.clone());

    let send_res = alice_phone.send_sesame_message(
        "conv-alice-bob",
        &[bob_desktop_addr.clone(), alice_linux_addr.clone()],
        "Hello Bob from Alice's phone with PQC Sesame fan-out!",
        2000,
        None,
    );
    assert!(send_res.is_ok());
    let Ok((plain_sent, envelopes)) = send_res else { return };
    assert_eq!(envelopes.len(), 2);

    // Deliver fan-out envelopes to Bob@Desktop and Alice@Linux
    let bob_recv = bob_desktop.receive_sesame_envelope(&alice_phone_addr, "conv-alice-bob", &envelopes[0]);
    let linux_recv = alice_linux.receive_sesame_envelope(&alice_phone_addr, "conv-alice-bob", &envelopes[1]);
    assert_eq!(bob_recv.ok(), Some(plain_sent.clone()));
    assert_eq!(linux_recv.ok(), Some(plain_sent));

    // Verify FTS5 local encrypted search works on all three devices
    assert_eq!(bob_desktop.vault.search_fts("Sesame", 5).ok().map(|v| v.len()), Some(1));
    assert_eq!(alice_linux.vault.search_fts("Sesame", 5).ok().map(|v| v.len()), Some(1));

    // 4. `echo-media://chunk/<id>` streaming Range protocol (zero Base64)
    let media_bytes = b"ECHO-v2-HIGH-RES-IMAGE-STREAM-BYTES-0123456789";
    let chunk_id = alice_phone.chunk_store.put_chunk(media_bytes).ok();
    assert!(chunk_id.is_some());
    if let Some(id) = chunk_id {
        let uri = format!("echo-media://chunk/{id}");
        let range_resp = serve_media_uri(&alice_phone.chunk_store, &uri, Some("bytes=8-15")).ok();
        assert!(range_resp.is_some());
        if let Some(resp) = range_resp {
            assert_eq!(resp.status_code, 206);
            assert_eq!(resp.body, b"HIGH-RES");
        }
    }

    // 5. MultiAccountManager switching
    let mut mgr = MultiAccountManager::default();
    mgr.add_account(alice_phone);
    mgr.add_account(bob_desktop);
    assert_eq!(mgr.active_account_id(), Some("alice@node.echo"));
    assert!(mgr.switch_active("bob@node.echo").is_ok());
    assert_eq!(mgr.active_account_id(), Some("bob@node.echo"));
}
