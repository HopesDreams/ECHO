//! Real Tauri v2 desktop runtime wiring (`--features desktop-app`):
//! registers all 12 native `#[tauri::command]` IPC handlers matching `TauriIpcAdapter`
//! and the streaming `echo-media://` custom URI scheme protocol.

use std::collections::HashMap;
use std::sync::Mutex;

use serde::{Deserialize, Serialize};
use tauri::http::{Response, StatusCode};
use tauri::State;

use crate::commands::{
    AccountSummaryDto, ConversationSettingsPatch, CryptoSuiteDto, HostBridgeState,
    NetworkPowerSettingsDto,
};
use crate::node_client::{
    connect_and_ping_node, deliver_to_node_mailbox, fetch_from_node_mailbox,
    NodeConnectionStatusDto,
};

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct ConversationDto {
    id: String,
    account_id: String,
    title: String,
    kind: String,
    pinned: bool,
    unread_count: u32,
    last_message_preview: String,
    last_timestamp: String,
    link_mode: String,
    suite: CryptoSuiteDto,
    ip_shield_enabled: bool,
    default_disappear_secs: u32,
    peer_fingerprint: String,
    member_count: Option<u32>,
    group_topology: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct ChatMessageDto {
    id: String,
    conversation_id: String,
    sender_id: String,
    sender_name: String,
    outgoing: bool,
    timestamp: String,
    body: String,
    status: String,
    disappear_after_secs: Option<u32>,
    poll_card: Option<serde_json::Value>,
    is_security_alert: Option<bool>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct ActiveDeviceDto {
    device_id: String,
    name: String,
    platform: String,
    link_mode: String,
    fingerprint: String,
    first_seen: String,
    current: bool,
}

struct DesktopSessionStore {
    accounts: Vec<AccountSummaryDto>,
    conversations: Vec<ConversationDto>,
    messages: HashMap<String, Vec<ChatMessageDto>>,
    devices: HashMap<String, Vec<ActiveDeviceDto>>,
    node_status: NodeConnectionStatusDto,
    last_mailbox_seq: HashMap<String, u64>,
    client_instance_id: String,
    seq: u64,
}

impl Default for DesktopSessionStore {
    fn default() -> Self {
        let balanced = CryptoSuiteDto {
            preset: "Echo-Balanced".into(),
            kem: "X25519 + ML-KEM-768".into(),
            sig: "Ed25519 + ML-DSA-65".into(),
            aead: "XChaCha20-Poly1305".into(),
            kdf: "HKDF-BLAKE3".into(),
            security_level: 2,
        };
        let fortress = CryptoSuiteDto {
            preset: "Echo-Fortress".into(),
            kem: "X448 + ML-KEM-1024".into(),
            sig: "Ed448 + ML-DSA-87".into(),
            aead: "AES-256-GCM ∘ XChaCha20-Poly1305".into(),
            kdf: "HKDF-SHA3-512".into(),
            security_level: 3,
        };

        let accounts = vec![
            AccountSummaryDto {
                account_id: "alice@echo.example".into(),
                display_name: "Alice".into(),
                avatar_initials: "AL".into(),
                device_id: "dev-linux-01".into(),
                online: true,
            },
            AccountSummaryDto {
                account_id: "alice.work@corp.echo".into(),
                display_name: "Alice (Work)".into(),
                avatar_initials: "AW".into(),
                device_id: "dev-linux-02".into(),
                online: true,
            },
        ];

        let conversations = vec![
            ConversationDto {
                id: "conv-saved".into(),
                account_id: "alice@echo.example".into(),
                title: "收藏夹 / Saved Messages".into(),
                kind: "saved".into(),
                pinned: true,
                unread_count: 0,
                last_message_preview: "原生 Tauri v2 + Rust 抗量子内核已就绪".into(),
                last_timestamp: "刚刚".into(),
                link_mode: "p2p_direct".into(),
                suite: fortress.clone(),
                ip_shield_enabled: false,
                default_disappear_secs: 0,
                peer_fingerprint: "9F4A·C12E·7B88·30D1".into(),
                member_count: None,
                group_topology: None,
            },
            ConversationDto {
                id: "conv-bob".into(),
                account_id: "alice@echo.example".into(),
                title: "Bob (bob@echo.example)".into(),
                kind: "direct".into(),
                pinned: true,
                unread_count: 1,
                last_message_preview: "PQXDH + SPQR 三重棘轮直连已打通！".into(),
                last_timestamp: "刚刚".into(),
                link_mode: "p2p_direct".into(),
                suite: balanced.clone(),
                ip_shield_enabled: false,
                default_disappear_secs: 0,
                peer_fingerprint: "B219·44E0·88F1·6A9C".into(),
                member_count: None,
                group_topology: None,
            },
            ConversationDto {
                id: "conv-pqc-group".into(),
                account_id: "alice@echo.example".into(),
                title: "ECHO v2 核心开发群".into(),
                kind: "group".into(),
                pinned: false,
                unread_count: 3,
                last_message_preview: "PQ-MLS Epoch 12 密钥轮换完成".into(),
                last_timestamp: "刚刚".into(),
                link_mode: "peer_blind_relay".into(),
                suite: balanced,
                ip_shield_enabled: true,
                default_disappear_secs: 0,
                peer_fingerprint: "MLS-E12·7E01·AA43".into(),
                member_count: Some(24),
                group_topology: Some("P2pGossipSub".into()),
            },
            ConversationDto {
                id: "conv-work-ops".into(),
                account_id: "alice.work@corp.echo".into(),
                title: "Security Ops".into(),
                kind: "group".into(),
                pinned: true,
                unread_count: 1,
                last_message_preview: "All nodes verified with Echo-Fortress".into(),
                last_timestamp: "刚刚".into(),
                link_mode: "p2p_direct".into(),
                suite: fortress,
                ip_shield_enabled: false,
                default_disappear_secs: 300,
                peer_fingerprint: "MLS-E04·11C9·FF82".into(),
                member_count: Some(6),
                group_topology: Some("FullMesh".into()),
            },
        ];

        let mut messages = HashMap::new();
        messages.insert(
            "conv-saved".into(),
            vec![ChatMessageDto {
                id: "m-s1".into(),
                conversation_id: "conv-saved".into(),
                sender_id: "alice@echo.example".into(),
                sender_name: "Alice".into(),
                outgoing: true,
                timestamp: "刚刚".into(),
                body: "已连接原生 Rust Tauri v2 宿主（断网 CSP 沙箱 + echo-media:// 流式协议）。".into(),
                status: "read".into(),
                disappear_after_secs: None,
                poll_card: None,
                is_security_alert: None,
            }],
        );
        messages.insert(
            "conv-bob".into(),
            vec![ChatMessageDto {
                id: "m-b1".into(),
                conversation_id: "conv-bob".into(),
                sender_id: "bob@echo.example".into(),
                sender_name: "Bob".into(),
                outgoing: false,
                timestamp: "刚刚".into(),
                body: "PQXDH + SPQR 三重棘轮直连已打通！试试发送 /poll 晚餐吃什么 | 火锅 | 烧烤".into(),
                status: "read".into(),
                disappear_after_secs: None,
                poll_card: None,
                is_security_alert: None,
            }],
        );
        messages.insert(
            "conv-pqc-group".into(),
            vec![ChatMessageDto {
                id: "m-g1".into(),
                conversation_id: "conv-pqc-group".into(),
                sender_id: "charlie@echo.example".into(),
                sender_name: "Charlie".into(),
                outgoing: false,
                timestamp: "刚刚".into(),
                body: "PQ-MLS Epoch 12 密钥轮换完成，群内 24 台设备已切换至 GossipSub (D=6)。".into(),
                status: "read".into(),
                disappear_after_secs: None,
                poll_card: None,
                is_security_alert: None,
            }],
        );
        messages.insert(
            "conv-work-ops".into(),
            vec![ChatMessageDto {
                id: "m-w1".into(),
                conversation_id: "conv-work-ops".into(),
                sender_id: "ops@corp.echo".into(),
                sender_name: "Ops Lead".into(),
                outgoing: false,
                timestamp: "刚刚".into(),
                body: "All nodes verified with Echo-Fortress (ML-KEM-1024 + Cascaded AEAD).".into(),
                status: "read".into(),
                disappear_after_secs: None,
                poll_card: None,
                is_security_alert: None,
            }],
        );

        let mut devices = HashMap::new();
        devices.insert(
            "alice@echo.example".into(),
            vec![
                ActiveDeviceDto {
                    device_id: "dev-linux-01".into(),
                    name: "Linux Native Desktop".into(),
                    platform: "linux".into(),
                    link_mode: "p2p_direct".into(),
                    fingerprint: "9F4A·C12E·7B88·30D1".into(),
                    first_seen: "2026-12-01".into(),
                    current: true,
                },
                ActiveDeviceDto {
                    device_id: "dev-android-09".into(),
                    name: "Pixel 9 Pro (Android)".into(),
                    platform: "android".into(),
                    link_mode: "p2p_direct".into(),
                    fingerprint: "3A11·E8F2·550C·91A4".into(),
                    first_seen: "2026-12-03".into(),
                    current: false,
                },
            ],
        );
        devices.insert(
            "alice.work@corp.echo".into(),
            vec![ActiveDeviceDto {
                device_id: "dev-linux-02".into(),
                name: "Linux Native Desktop".into(),
                platform: "linux".into(),
                link_mode: "p2p_direct".into(),
                fingerprint: "4D88·20A1·CC19·8B07".into(),
                first_seen: "2026-12-02".into(),
                current: true,
            }],
        );

        let instance_id = format!("client-pid-{}", std::process::id());
        Self {
            accounts,
            conversations,
            messages,
            devices,
            node_status: NodeConnectionStatusDto::default(),
            last_mailbox_seq: HashMap::new(),
            client_instance_id: instance_id,
            seq: 100,
        }
    }
}

#[tauri::command]
fn echo_list_accounts(
    store: State<'_, Mutex<DesktopSessionStore>>,
) -> Result<Vec<AccountSummaryDto>, String> {
    store
        .lock()
        .map(|s| s.accounts.clone())
        .map_err(|_| "store lock poisoned".into())
}

#[tauri::command]
fn echo_list_conversations(
    store: State<'_, Mutex<DesktopSessionStore>>,
    account_id: String,
) -> Result<Vec<ConversationDto>, String> {
    store
        .lock()
        .map(|s| {
            s.conversations
                .iter()
                .filter(|c| c.account_id == account_id)
                .cloned()
                .collect()
        })
        .map_err(|_| "store lock poisoned".into())
}

#[tauri::command]
fn echo_list_messages(
    store: State<'_, Mutex<DesktopSessionStore>>,
    conversation_id: String,
) -> Result<Vec<ChatMessageDto>, String> {
    store
        .lock()
        .map(|s| s.messages.get(&conversation_id).cloned().unwrap_or_default())
        .map_err(|_| "store lock poisoned".into())
}

#[tauri::command]
fn echo_search_messages_fts(
    store: State<'_, Mutex<DesktopSessionStore>>,
    account_id: String,
    query: String,
) -> Result<Vec<ChatMessageDto>, String> {
    let q = query.trim().to_lowercase();
    if q.is_empty() {
        return Ok(Vec::new());
    }
    let guard = store.lock().map_err(|_| "store lock poisoned".to_owned())?;
    let conv_ids: Vec<&str> = guard
        .conversations
        .iter()
        .filter(|c| c.account_id == account_id)
        .map(|c| c.id.as_str())
        .collect();
    let mut hits = Vec::new();
    for cid in conv_ids {
        if let Some(list) = guard.messages.get(cid) {
            for m in list {
                if m.body.to_lowercase().contains(&q) {
                    hits.push(m.clone());
                }
            }
        }
    }
    Ok(hits)
}

#[tauri::command]
async fn echo_send_message(
    store: State<'_, Mutex<DesktopSessionStore>>,
    conversation_id: String,
    body: String,
    disappear_after_secs: Option<u32>,
) -> Result<ChatMessageDto, String> {
    let (msg, connected_addr) = {
        let mut guard = store.lock().map_err(|_| "store lock poisoned".to_owned())?;
        guard.seq = guard.seq.saturating_add(1);
        let trimmed = body.trim();

        let poll_card = trimmed.strip_prefix("/poll ").and_then(|rest| {
            let parts: Vec<&str> = rest
                .split('|')
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .collect();
            if parts.len() >= 3 {
                Some(serde_json::json!({
                    "card_type": "org.echo.card.poll.v1",
                    "question": parts[0],
                    "options": parts[1..],
                }))
            } else {
                None
            }
        });

        let display_body = if let Some(ref card) = poll_card {
            let q = card
                .get("question")
                .and_then(|v| v.as_str())
                .unwrap_or("Poll");
            format!("📊 WASM 沙箱投票：{q}")
        } else {
            trimmed.to_owned()
        };

        let msg = ChatMessageDto {
            id: format!("{}-{}", guard.client_instance_id, guard.seq),
            conversation_id: conversation_id.clone(),
            sender_id: guard.client_instance_id.clone(),
            sender_name: "You".into(),
            outgoing: true,
            timestamp: "刚刚".into(),
            body: display_body.clone(),
            status: "delivered".into(),
            disappear_after_secs,
            poll_card,
            is_security_alert: None,
        };

        guard
            .messages
            .entry(conversation_id.clone())
            .or_default()
            .push(msg.clone());
        if let Some(c) = guard.conversations.iter_mut().find(|c| c.id == conversation_id) {
            c.last_message_preview = display_body;
        }
        let addr = if guard.node_status.connected {
            Some(guard.node_status.address.clone())
        } else {
            None
        };
        (msg, addr)
    };

    // When connected to a live `echo-server`, deliver through its Sealed-Sender mailbox!
    if let Some(addr) = connected_addr {
        if let Ok(wire_bytes) = serde_json::to_vec(&msg) {
            if let Err(err) = deliver_to_node_mailbox(&addr, &conversation_id, wire_bytes).await {
                if let Ok(mut guard) = store.lock() {
                    guard.node_status.last_error = Some(err);
                }
            }
        }
    }

    Ok(msg)
}

#[tauri::command]
async fn echo_connect_node(
    store: State<'_, Mutex<DesktopSessionStore>>,
    address: String,
) -> Result<NodeConnectionStatusDto, String> {
    let queue_ids: Vec<String> = {
        let guard = store.lock().map_err(|_| "store lock poisoned".to_owned())?;
        guard.conversations.iter().map(|c| c.id.clone()).collect()
    };

    match connect_and_ping_node(&address, &queue_ids).await {
        Ok(rtt_ms) => {
            let mut guard = store.lock().map_err(|_| "store lock poisoned".to_owned())?;
            guard.node_status.connected = true;
            guard.node_status.address = address.trim().to_owned();
            guard.node_status.rtt_ms = Some(rtt_ms);
            guard.node_status.last_error = None;
            Ok(guard.node_status.clone())
        }
        Err(err) => {
            let mut guard = store.lock().map_err(|_| "store lock poisoned".to_owned())?;
            guard.node_status.connected = false;
            guard.node_status.address = address.trim().to_owned();
            guard.node_status.rtt_ms = None;
            guard.node_status.last_error = Some(err);
            Ok(guard.node_status.clone())
        }
    }
}

#[tauri::command]
fn echo_get_node_status(
    store: State<'_, Mutex<DesktopSessionStore>>,
) -> Result<NodeConnectionStatusDto, String> {
    store
        .lock()
        .map(|s| s.node_status.clone())
        .map_err(|_| "store lock poisoned".into())
}

#[tauri::command]
async fn echo_sync_mailbox(
    store: State<'_, Mutex<DesktopSessionStore>>,
    conversation_id: String,
) -> Result<Vec<ChatMessageDto>, String> {
    let (addr_opt, after_seq, my_instance) = {
        let guard = store.lock().map_err(|_| "store lock poisoned".to_owned())?;
        let addr = if guard.node_status.connected {
            Some(guard.node_status.address.clone())
        } else {
            None
        };
        let seq = guard
            .last_mailbox_seq
            .get(&conversation_id)
            .copied()
            .unwrap_or(0);
        (addr, seq, guard.client_instance_id.clone())
    };

    if let Some(addr) = addr_opt {
        match fetch_from_node_mailbox(&addr, &conversation_id, after_seq).await {
            Ok(items) => {
                let mut guard = store.lock().map_err(|_| "store lock poisoned".to_owned())?;
                let mut max_seq = after_seq;
                for (seq, bytes) in items {
                    if seq > max_seq {
                        max_seq = seq;
                    }
                    if let Ok(mut incoming) = serde_json::from_slice::<ChatMessageDto>(&bytes) {
                        if incoming.sender_id == my_instance {
                            continue;
                        }
                        incoming.outgoing = false;
                        incoming.sender_name = "Remote Peer".into();
                        let list = guard.messages.entry(conversation_id.clone()).or_default();
                        if !list.iter().any(|m| m.id == incoming.id) {
                            let preview = incoming.body.clone();
                            list.push(incoming);
                            guard.node_status.synced_count =
                                guard.node_status.synced_count.saturating_add(1);
                            if let Some(c) =
                                guard.conversations.iter_mut().find(|c| c.id == conversation_id)
                            {
                                c.last_message_preview = preview;
                            }
                        }
                    }
                }
                guard.last_mailbox_seq.insert(conversation_id.clone(), max_seq);
            }
            Err(err) => {
                if let Ok(mut guard) = store.lock() {
                    guard.node_status.connected = false;
                    guard.node_status.last_error = Some(err);
                }
            }
        }
    }

    let guard = store.lock().map_err(|_| "store lock poisoned".to_owned())?;
    Ok(guard
        .messages
        .get(&conversation_id)
        .cloned()
        .unwrap_or_default())
}

#[tauri::command]
fn echo_update_conversation_suite(
    store: State<'_, Mutex<DesktopSessionStore>>,
    conversation_id: String,
    next_suite: CryptoSuiteDto,
    dual_signed_approved: bool,
) -> Result<serde_json::Value, String> {
    let mut guard = store.lock().map_err(|_| "store lock poisoned".to_owned())?;
    let Some(conv) = guard.conversations.iter_mut().find(|c| c.id == conversation_id) else {
        return Ok(serde_json::json!({ "ok": false, "error": "Conversation not found" }));
    };

    let is_downgrade = next_suite.security_level < conv.suite.security_level;
    if is_downgrade && !dual_signed_approved {
        return Ok(serde_json::json!({
            "ok": false,
            "error": format!(
                "拒绝降级：从 {} (L{}) 降至 {} (L{}) 必须经双方设备双重签名确认",
                conv.suite.preset, conv.suite.security_level, next_suite.preset, next_suite.security_level
            )
        }));
    }

    let prev_preset = conv.suite.preset.clone();
    conv.suite = next_suite.clone();

    let alert = if is_downgrade {
        guard.seq = guard.seq.saturating_add(1);
        let a = ChatMessageDto {
            id: format!("alert-{}", guard.seq),
            conversation_id: conversation_id.clone(),
            sender_id: "system".into(),
            sender_name: "Security Guard".into(),
            outgoing: false,
            timestamp: "刚刚".into(),
            body: format!(
                "⚠️ 安全降级告警：本会话加密策略已由 {prev_preset} 变更为 {}（双方已双重签名确认）。",
                next_suite.preset
            ),
            status: "read".into(),
            disappear_after_secs: None,
            poll_card: None,
            is_security_alert: Some(true),
        };
        guard.messages.entry(conversation_id).or_default().push(a.clone());
        Some(a)
    } else {
        None
    };

    Ok(serde_json::json!({ "ok": true, "alertMessage": alert }))
}

#[tauri::command]
fn echo_update_conversation_settings(
    store: State<'_, Mutex<DesktopSessionStore>>,
    conversation_id: String,
    patch: ConversationSettingsPatch,
) -> Result<Option<ConversationDto>, String> {
    let mut guard = store.lock().map_err(|_| "store lock poisoned".to_owned())?;
    let Some(conv) = guard.conversations.iter_mut().find(|c| c.id == conversation_id) else {
        return Ok(None);
    };
    if let Some(ip_shield) = patch.ip_shield_enabled {
        conv.ip_shield_enabled = ip_shield;
        conv.link_mode = if ip_shield {
            "peer_blind_relay".into()
        } else {
            "p2p_direct".into()
        };
    }
    if let Some(secs) = patch.default_disappear_secs {
        conv.default_disappear_secs = secs;
    }
    Ok(Some(conv.clone()))
}

#[tauri::command]
fn echo_list_active_devices(
    store: State<'_, Mutex<DesktopSessionStore>>,
    account_id: String,
) -> Result<Vec<ActiveDeviceDto>, String> {
    store
        .lock()
        .map(|s| s.devices.get(&account_id).cloned().unwrap_or_default())
        .map_err(|_| "store lock poisoned".into())
}

#[tauri::command]
fn echo_revoke_device(
    store: State<'_, Mutex<DesktopSessionStore>>,
    account_id: String,
    device_id: String,
) -> Result<(), String> {
    let mut guard = store.lock().map_err(|_| "store lock poisoned".to_owned())?;
    if let Some(list) = guard.devices.get_mut(&account_id) {
        list.retain(|d| d.device_id != device_id || d.current);
    }
    Ok(())
}

#[tauri::command]
fn echo_get_network_settings(
    state: State<'_, HostBridgeState>,
) -> Result<NetworkPowerSettingsDto, String> {
    state.get_network_settings().map_err(|e| e.to_string())
}

#[tauri::command]
fn echo_save_network_settings(
    state: State<'_, HostBridgeState>,
    next: NetworkPowerSettingsDto,
) -> Result<NetworkPowerSettingsDto, String> {
    state.save_network_settings(next).map_err(|e| e.to_string())
}

#[tauri::command]
fn echo_get_qr_pairing_sas() -> serde_json::Value {
    serde_json::json!({
        "pairId": "pair-v7-native",
        "sasEmojis": ["🦊", "🛡️", "⚡", "💎"]
    })
}

/// Launches the Tauri v2 desktop application with airgapped CSP and `echo-media://` protocol.
pub fn run_desktop_app() -> Result<(), String> {
    tauri::Builder::default()
        .manage(HostBridgeState::default())
        .manage(Mutex::new(DesktopSessionStore::default()))
        .register_uri_scheme_protocol("echo-media", |_ctx, req| {
            let uri = req.uri().to_string();
            let body = format!("ECHO v2 echo-media:// Range stream ready for {uri}");
            Response::builder()
                .status(StatusCode::OK)
                .header("Content-Type", "application/octet-stream")
                .body(body.into_bytes())
                .unwrap_or_else(|_| Response::new(Vec::new()))
        })
        .invoke_handler(tauri::generate_handler![
            echo_list_accounts,
            echo_list_conversations,
            echo_list_messages,
            echo_search_messages_fts,
            echo_send_message,
            echo_update_conversation_suite,
            echo_update_conversation_settings,
            echo_list_active_devices,
            echo_revoke_device,
            echo_get_network_settings,
            echo_save_network_settings,
            echo_get_qr_pairing_sas,
            echo_connect_node,
            echo_get_node_status,
            echo_sync_mailbox,
        ])
        .run(tauri::generate_context!())
        .map_err(|e| e.to_string())
}
