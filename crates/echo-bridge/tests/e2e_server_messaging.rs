//! End-to-end production test verifying two independent `ProductionEngine` clients
//! communicating with full Post-Quantum Hybrid E2EE (`N`-way KEM + `m`-of-`m` SIG +
//! `q`-way KDF + `p`-layer cascaded AEAD) through a real async `echo-server` TCP node.

#![forbid(unsafe_code)]

use std::net::SocketAddr;

use echo_bridge::node_client::{NodeRpcClient, WireNodeRpcRequest, WireNodeRpcResponse};
use echo_bridge::ProductionEngine;
use echo_server::server::bind_node_server;
use tempfile::TempDir;

#[tokio::test(flavor = "multi_thread", worker_threads = 2)]
async fn e2e_alice_bob_pqc_messaging_and_restart_via_real_echo_server() {
    let parsed: Result<SocketAddr, _> = "127.0.0.1:0".parse();
    assert!(parsed.is_ok());
    let Ok(bind_addr) = parsed else { return };

    let bound = bind_node_server(bind_addr, false).await;
    assert!(bound.is_ok());
    let Ok((server_addr, server_handle)) = bound else {
        return;
    };
    let node_host = server_addr.to_string();

    // First verify raw Ping over EchoFrameV2 works cleanly
    let ping_resp = NodeRpcClient::call(&node_host, &WireNodeRpcRequest::Ping { ts_ms: 42 });
    assert_eq!(ping_resp.ok(), Some(WireNodeRpcResponse::Pong { ts_ms: 42 }));

    let alice_dir = TempDir::new();
    let bob_dir = TempDir::new();
    assert!(alice_dir.is_ok() && bob_dir.is_ok());
    let (Ok(alice_dir), Ok(bob_dir)) = (alice_dir, bob_dir) else {
        return;
    };

    let alice_path = alice_dir.path().to_path_buf();
    let bob_path = bob_dir.path().to_path_buf();

    let join = tokio::task::spawn_blocking(move || {
        let alice_open = ProductionEngine::open(&alice_path);
        let bob_open = ProductionEngine::open(&bob_path);
        assert!(alice_open.is_ok() && bob_open.is_ok());
        let (Ok(mut alice), Ok(mut bob)) = (alice_open, bob_open) else {
            return;
        };

        // 1. Register Alice & Bob against the live echo-server
        let reg_alice = serde_json::json!({
            "op": "register_account",
            "username": "alice",
            "node_host": node_host,
            "password": "AliceStrongPassword!2026"
        });
        let alice_raw = alice.handle_json(&reg_alice.to_string());
        assert!(alice_raw.is_ok(), "alice reg failed: {:?}", alice_raw.err());
        let Ok(alice_raw) = alice_raw else { return };
        let alice_res: serde_json::Value = serde_json::from_str(&alice_raw).unwrap_or_default();
        let alice_id = alice_res["account"]["account_id"]
            .as_str()
            .unwrap_or("")
            .to_owned();
        assert!(!alice_id.is_empty());

        let reg_bob = serde_json::json!({
            "op": "register_account",
            "username": "bob",
            "node_host": node_host,
            "password": "BobStrongPassword!2026"
        });
        let bob_raw = bob.handle_json(&reg_bob.to_string());
        assert!(bob_raw.is_ok(), "bob reg failed: {:?}", bob_raw.err());
        let Ok(bob_raw) = bob_raw else { return };
        let bob_res: serde_json::Value = serde_json::from_str(&bob_raw).unwrap_or_default();
        let bob_id = bob_res["account"]["account_id"]
            .as_str()
            .unwrap_or("")
            .to_owned();
        assert!(!bob_id.is_empty());

        // 2. Alice creates a DM conversation with Bob and sends a PQC E2EE message
        let create_conv = serde_json::json!({
            "op": "create_conversation",
            "account_id": alice_id,
            "peer_id": bob_id,
            "title": "Bob",
            "is_group": false
        });
        let conv_raw = alice.handle_json(&create_conv.to_string());
        assert!(conv_raw.is_ok());
        let Ok(conv_raw) = conv_raw else { return };
        let conv_res: serde_json::Value = serde_json::from_str(&conv_raw).unwrap_or_default();
        let alice_conv_id = conv_res["id"].as_str().unwrap_or("").to_owned();
        assert!(!alice_conv_id.is_empty());

        let send_req = serde_json::json!({
            "op": "send_text",
            "account_id": alice_id,
            "conversation_id": alice_conv_id,
            "text": "Hello Bob via ML-KEM-768 + X25519 + echo-server!"
        });
        let sent_raw = alice.handle_json(&send_req.to_string());
        assert!(sent_raw.is_ok(), "alice send failed: {:?}", sent_raw.err());
        let Ok(sent_raw) = sent_raw else { return };
        let sent: serde_json::Value = serde_json::from_str(&sent_raw).unwrap_or_default();
        assert_eq!(sent["delivered"], serde_json::json!(true));

        // 3. Bob syncs from echo-server and decrypts Alice's message
        let sync_bob = serde_json::json!({
            "op": "sync_messages",
            "account_id": bob_id
        });
        let sync_raw = bob.handle_json(&sync_bob.to_string());
        assert!(sync_raw.is_ok(), "bob sync failed: {:?}", sync_raw.err());
        let Ok(sync_raw) = sync_raw else { return };
        let sync_res: serde_json::Value = serde_json::from_str(&sync_raw).unwrap_or_default();
        assert_eq!(sync_res["new_messages"], serde_json::json!(1));

        // Verify Bob auto-created a conversation with Alice and persisted plaintext in SQLCipher
        let bob_convs_raw = bob.handle_json(
            &serde_json::json!({
                "op": "list_conversations",
                "account_id": bob_id
            })
            .to_string(),
        );
        assert!(bob_convs_raw.is_ok());
        let Ok(bob_convs_raw) = bob_convs_raw else {
            return;
        };
        let bob_convs: Vec<serde_json::Value> =
            serde_json::from_str(&bob_convs_raw).unwrap_or_default();
        let bob_dm = bob_convs
            .iter()
            .find(|c| c["title"].as_str() == Some(alice_id.as_str()));
        assert!(bob_dm.is_some());
        let Some(bob_dm) = bob_dm else { return };
        let bob_conv_id = bob_dm["id"].as_str().unwrap_or("").to_owned();

        let bob_msgs_raw = bob.handle_json(
            &serde_json::json!({
                "op": "list_messages",
                "account_id": bob_id,
                "conversation_id": bob_conv_id
            })
            .to_string(),
        );
        assert!(bob_msgs_raw.is_ok());
        let Ok(bob_msgs_raw) = bob_msgs_raw else {
            return;
        };
        let bob_msgs: Vec<serde_json::Value> =
            serde_json::from_str(&bob_msgs_raw).unwrap_or_default();
        assert_eq!(bob_msgs.len(), 1);
        assert_eq!(
            bob_msgs[0]["body"].as_str(),
            Some("Hello Bob via ML-KEM-768 + X25519 + echo-server!")
        );

        // 4. Bob replies to Alice, and Alice receives it via echo-server
        let bob_reply = serde_json::json!({
            "op": "send_text",
            "account_id": bob_id,
            "conversation_id": bob_conv_id,
            "text": "Received loud and clear, Alice!"
        });
        assert!(bob.handle_json(&bob_reply.to_string()).is_ok());

        let sync_alice_raw = alice.handle_json(
            &serde_json::json!({
                "op": "sync_messages",
                "account_id": alice_id
            })
            .to_string(),
        );
        assert!(sync_alice_raw.is_ok());
        let Ok(sync_alice_raw) = sync_alice_raw else {
            return;
        };
        let sync_alice_res: serde_json::Value =
            serde_json::from_str(&sync_alice_raw).unwrap_or_default();
        assert_eq!(sync_alice_res["new_messages"], serde_json::json!(1));

        // 5. Simulate Bob restarting completely and unlocking via OPAQUE;
        //    persisted encrypted ComponentKeyPool must still decrypt offline messages!
        drop(bob);
        let send_after_restart = serde_json::json!({
            "op": "send_text",
            "account_id": alice_id,
            "conversation_id": alice_conv_id,
            "text": "Message sent while Bob was offline!"
        });
        assert!(alice.handle_json(&send_after_restart.to_string()).is_ok());

        let bob_reopened = ProductionEngine::open(&bob_path);
        assert!(bob_reopened.is_ok());
        let Ok(mut bob_restarted) = bob_reopened else {
            return;
        };
        assert!(bob_restarted
            .handle_json(
                &serde_json::json!({
                    "op": "login_opaque",
                    "account_id": bob_id,
                    "password": "BobStrongPassword!2026"
                })
                .to_string(),
            )
            .is_ok());

        let bob_sync2_raw = bob_restarted.handle_json(&sync_bob.to_string());
        assert!(bob_sync2_raw.is_ok());
        let Ok(bob_sync2_raw) = bob_sync2_raw else {
            return;
        };
        let bob_sync2: serde_json::Value =
            serde_json::from_str(&bob_sync2_raw).unwrap_or_default();
        assert_eq!(bob_sync2["new_messages"], serde_json::json!(1));

        let bob_msgs2_raw = bob_restarted.handle_json(
            &serde_json::json!({
                "op": "list_messages",
                "account_id": bob_id,
                "conversation_id": bob_conv_id
            })
            .to_string(),
        );
        assert!(bob_msgs2_raw.is_ok());
        let Ok(bob_msgs2_raw) = bob_msgs2_raw else {
            return;
        };
        let bob_msgs2: Vec<serde_json::Value> =
            serde_json::from_str(&bob_msgs2_raw).unwrap_or_default();
        assert_eq!(bob_msgs2.len(), 3);
        assert_eq!(
            bob_msgs2[2]["body"].as_str(),
            Some("Message sent while Bob was offline!")
        );
    })
    .await;
    assert!(join.is_ok());
    server_handle.abort();
}
