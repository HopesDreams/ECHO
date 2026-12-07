import { DAYLIGHT_PAPER_THEME } from "../theme/themeEngine";
import type {
  AccountSummary,
  ActiveDevice,
  ChatMessage,
  ConversationSummary,
  CryptoPresetId,
  CryptoSuiteInfo,
  NetworkPowerSettings,
  NodeConnectionStatus,
} from "../types/echo";

export const CRYPTO_PRESETS: Record<Exclude<CryptoPresetId, "CustomMixSpec">, CryptoSuiteInfo> = {
  "Echo-Balanced": {
    preset: "Echo-Balanced",
    kem: "X25519 + ML-KEM-768",
    sig: "Ed25519 + ML-DSA-65",
    aead: "XChaCha20-Poly1305",
    kdf: "HKDF-BLAKE3",
    securityLevel: 2,
  },
  "Echo-Fortress": {
    preset: "Echo-Fortress",
    kem: "X448 + ML-KEM-1024",
    sig: "Ed448 + ML-DSA-87",
    aead: "AES-256-GCM ∘ XChaCha20-Poly1305",
    kdf: "HKDF-SHA3-512",
    securityLevel: 3,
  },
  "Echo-Heterogeneous": {
    preset: "Echo-Heterogeneous",
    kem: "X25519 + HQC-192 / McEliece",
    sig: "Ed25519 + SLH-DSA-SHAKE-192f",
    aead: "AES-256-GCM ∘ XChaCha20-Poly1305",
    kdf: "SHAKE256",
    securityLevel: 3,
  },
  "Echo-Compact": {
    preset: "Echo-Compact",
    kem: "X25519 + ML-KEM-512",
    sig: "Ed25519 + ML-DSA-44",
    aead: "ChaCha20-Poly1305",
    kdf: "HKDF-BLAKE3",
    securityLevel: 1,
  },
};

export interface EchoIpcAdapter {
  listAccounts(): Promise<AccountSummary[]>;
  listConversations(accountId: string): Promise<ConversationSummary[]>;
  listMessages(conversationId: string): Promise<ChatMessage[]>;
  searchMessagesFts(accountId: string, query: string): Promise<ChatMessage[]>;
  sendMessage(
    conversationId: string,
    body: string,
    disappearAfterSecs?: number
  ): Promise<ChatMessage>;
  updateConversationSuite(
    conversationId: string,
    nextSuite: CryptoSuiteInfo,
    dualSignedApproved: boolean
  ): Promise<{ ok: true; alertMessage?: ChatMessage } | { ok: false; error: string }>;
  updateConversationSettings(
    conversationId: string,
    patch: { ipShieldEnabled?: boolean; defaultDisappearSecs?: number }
  ): Promise<ConversationSummary | null>;
  listActiveDevices(accountId: string): Promise<ActiveDevice[]>;
  revokeDevice(accountId: string, deviceId: string): Promise<void>;
  getQrPairingSas(): Promise<{ pairId: string; sasEmojis: [string, string, string, string] }>;
  getNetworkSettings(): Promise<NetworkPowerSettings>;
  saveNetworkSettings(next: NetworkPowerSettings): Promise<NetworkPowerSettings>;
  connectNode(address: string): Promise<NodeConnectionStatus>;
  getNodeStatus(): Promise<NodeConnectionStatus>;
  syncMailbox(conversationId: string): Promise<ChatMessage[]>;
}

/**
 * In-memory Mock IPC Adapter (zero localStorage, zero external network requests)
 * mirroring `echo-core` + `libecho_crypto` + `libecho_storage` + `libecho_net` behavior.
 */
export class MockIpcAdapter implements EchoIpcAdapter {
  private accounts: AccountSummary[] = [
    {
      accountId: "alice@echo.example",
      displayName: "Alice",
      avatarInitials: "AL",
      deviceId: "dev-linux-01",
      online: true,
    },
    {
      accountId: "alice.work@corp.echo",
      displayName: "Alice (Work)",
      avatarInitials: "AW",
      deviceId: "dev-linux-02",
      online: true,
    },
  ];

  private conversations: ConversationSummary[] = [
    {
      id: "conv-saved",
      accountId: "alice@echo.example",
      title: "收藏夹 / Saved Messages",
      kind: "saved",
      pinned: true,
      unreadCount: 0,
      lastMessagePreview: "P2P 自同步备忘与跨端文件直传",
      lastTimestamp: "16:20",
      linkMode: "p2p_direct",
      suite: CRYPTO_PRESETS["Echo-Fortress"],
      ipShieldEnabled: false,
      defaultDisappearSecs: 0,
      peerFingerprint: "9F4A·C12E·7B88·30D1",
    },
    {
      id: "conv-bob",
      accountId: "alice@echo.example",
      title: "Bob (bob@echo.example)",
      kind: "direct",
      pinned: true,
      unreadCount: 2,
      lastMessagePreview: "给你发了一个 Daylight Paper 主题包，点开试试！",
      lastTimestamp: "16:28",
      linkMode: "p2p_direct",
      suite: CRYPTO_PRESETS["Echo-Balanced"],
      ipShieldEnabled: false,
      defaultDisappearSecs: 0,
      peerFingerprint: "B219·44E0·88F1·6A9C",
    },
    {
      id: "conv-pqc-group",
      accountId: "alice@echo.example",
      title: "ECHO v2 核心开发群",
      kind: "group",
      pinned: false,
      unreadCount: 5,
      lastMessagePreview: "PQ-MLS Epoch 12 密钥轮换完成",
      lastTimestamp: "16:15",
      linkMode: "peer_blind_relay",
      suite: CRYPTO_PRESETS["Echo-Balanced"],
      ipShieldEnabled: true,
      defaultDisappearSecs: 0,
      peerFingerprint: "MLS-E12·7E01·AA43",
      memberCount: 24,
      groupTopology: "P2pGossipSub",
    },
    {
      id: "conv-work-ops",
      accountId: "alice.work@corp.echo",
      title: "Security Ops",
      kind: "group",
      pinned: true,
      unreadCount: 1,
      lastMessagePreview: "All nodes verified with Echo-Fortress",
      lastTimestamp: "15:40",
      linkMode: "p2p_direct",
      suite: CRYPTO_PRESETS["Echo-Fortress"],
      ipShieldEnabled: false,
      defaultDisappearSecs: 300,
      peerFingerprint: "MLS-E04·11C9·FF82",
      memberCount: 6,
      groupTopology: "FullMesh",
    },
  ];

  private messages: Record<string, ChatMessage[]> = {
    "conv-saved": [
      {
        id: "m-s1",
        conversationId: "conv-saved",
        senderId: "alice@echo.example",
        senderName: "Alice",
        outgoing: true,
        timestamp: "16:20",
        body: "Saved Messages：支持 Linux PC 与 Android 手机 P2P 直传文件与剪贴板笔记。",
        status: "read",
      },
    ],
    "conv-bob": [
      {
        id: "m-b1",
        conversationId: "conv-bob",
        senderId: "bob@echo.example",
        senderName: "Bob",
        outgoing: false,
        timestamp: "16:25",
        body: "PQXDH + SPQR 三重棘轮直连已打通，当前延迟 14ms！",
        status: "read",
      },
      {
        id: "m-b2",
        conversationId: "conv-bob",
        senderId: "bob@echo.example",
        senderName: "Bob",
        outgoing: false,
        timestamp: "16:28",
        body: "给你发了一个 Daylight Paper 主题包，点开即可零重渲染热切换：",
        status: "delivered",
        themeAttachment: DAYLIGHT_PAPER_THEME,
      },
    ],
    "conv-pqc-group": [
      {
        id: "m-g1",
        conversationId: "conv-pqc-group",
        senderId: "charlie@echo.example",
        senderName: "Charlie",
        outgoing: false,
        timestamp: "16:15",
        body: "PQ-MLS Epoch 12 密钥轮换完成，群内 24 台设备已切换至 GossipSub (D=6)。",
        status: "read",
      },
    ],
    "conv-work-ops": [
      {
        id: "m-w1",
        conversationId: "conv-work-ops",
        senderId: "ops@corp.echo",
        senderName: "Ops Lead",
        outgoing: false,
        timestamp: "15:40",
        body: "All nodes verified with Echo-Fortress (ML-KEM-1024 + Cascaded AEAD).",
        status: "read",
      },
    ],
  };

  private devices: Record<string, ActiveDevice[]> = {
    "alice@echo.example": [
      {
        deviceId: "dev-linux-01",
        name: "Arch Linux Workstation",
        platform: "linux",
        linkMode: "p2p_direct",
        fingerprint: "9F4A·C12E·7B88·30D1",
        firstSeen: "2026-12-01",
        current: true,
      },
      {
        deviceId: "dev-android-09",
        name: "Pixel 9 Pro (Android)",
        platform: "android",
        linkMode: "p2p_direct",
        fingerprint: "3A11·E8F2·550C·91A4",
        firstSeen: "2026-12-03",
        current: false,
      },
      {
        deviceId: "dev-win-04",
        name: "Windows 11 Laptop",
        platform: "windows",
        linkMode: "peer_blind_relay",
        fingerprint: "7C02·B44D·1E90·4F22",
        firstSeen: "2026-12-05",
        current: false,
      },
    ],
    "alice.work@corp.echo": [
      {
        deviceId: "dev-linux-02",
        name: "Arch Linux Workstation",
        platform: "linux",
        linkMode: "p2p_direct",
        fingerprint: "4D88·20A1·CC19·8B07",
        firstSeen: "2026-12-02",
        current: true,
      },
    ],
  };

  private netSettings: NetworkPowerSettings = {
    defaultGlobalPreset: "Echo-Balanced",
    powerPolicy: "Smart",
    heartbeatMode: "adaptive",
    manualHeartbeatSecs: 15,
    coalescingEnabled: true,
    ipShieldGlobal: false,
    publicDhtOptInPunch: false,
    publicDhtOptInRelay: false,
    skipWarmupGate: false,
    natGuardMaxSlots: 192,
    uncappedOverride: false,
  };

  private nodeStatus: NodeConnectionStatus = {
    connected: false,
    address: "127.0.0.1:7443",
    rttMs: null,
    lastError: null,
    syncedCount: 0,
  };

  async listAccounts(): Promise<AccountSummary[]> {
    return [...this.accounts];
  }

  async listConversations(accountId: string): Promise<ConversationSummary[]> {
    return this.conversations.filter((c) => c.accountId === accountId);
  }

  async listMessages(conversationId: string): Promise<ChatMessage[]> {
    return [...(this.messages[conversationId] ?? [])];
  }

  async searchMessagesFts(accountId: string, query: string): Promise<ChatMessage[]> {
    const q = query.trim().toLowerCase();
    if (!q) return [];
    const allowedConvs = new Set(
      this.conversations.filter((c) => c.accountId === accountId).map((c) => c.id)
    );
    const hits: ChatMessage[] = [];
    for (const [cid, list] of Object.entries(this.messages)) {
      if (!allowedConvs.has(cid)) continue;
      for (const msg of list) {
        if (msg.body.toLowerCase().includes(q)) {
          hits.push(msg);
        }
      }
    }
    return hits;
  }

  async sendMessage(
    conversationId: string,
    body: string,
    disappearAfterSecs?: number
  ): Promise<ChatMessage> {
    const trimmed = body.trim();
    const now = new Date();
    const ts = `${String(now.getHours()).padStart(2, "0")}:${String(now.getMinutes()).padStart(2, "0")}`;

    let pollCard: ChatMessage["pollCard"];
    if (trimmed.startsWith("/poll ")) {
      const parts = trimmed
        .slice(6)
        .split("|")
        .map((s) => s.trim())
        .filter(Boolean);
      if (parts.length >= 3) {
        pollCard = {
          card_type: "org.echo.card.poll.v1",
          question: parts[0],
          options: parts.slice(1),
          votes: parts.slice(1).map(() => 0),
        };
      }
    }

    const msg: ChatMessage = {
      id: `m-${Date.now()}-${Math.random().toString(16).slice(2, 6)}`,
      conversationId,
      senderId: "local",
      senderName: "You",
      outgoing: true,
      timestamp: ts,
      body: pollCard ? `📊 WASM 沙箱投票：${pollCard.question}` : trimmed,
      status: "delivered",
      disappearAfterSecs,
      pollCard,
    };

    if (!this.messages[conversationId]) {
      this.messages[conversationId] = [];
    }
    this.messages[conversationId].push(msg);

    const conv = this.conversations.find((c) => c.id === conversationId);
    if (conv) {
      conv.lastMessagePreview = msg.body;
      conv.lastTimestamp = ts;
    }

    return msg;
  }

  async updateConversationSuite(
    conversationId: string,
    nextSuite: CryptoSuiteInfo,
    dualSignedApproved: boolean
  ): Promise<{ ok: true; alertMessage?: ChatMessage } | { ok: false; error: string }> {
    const conv = this.conversations.find((c) => c.id === conversationId);
    if (!conv) {
      return { ok: false, error: "Conversation not found" };
    }
    const isDowngrade = nextSuite.securityLevel < conv.suite.securityLevel;
    if (isDowngrade && !dualSignedApproved) {
      return {
        ok: false,
        error: `拒绝降级：从 ${conv.suite.preset} (L${conv.suite.securityLevel}) 降至 ${nextSuite.preset} (L${nextSuite.securityLevel}) 必须经双方设备双重签名确认`,
      };
    }

    const prevPreset = conv.suite.preset;
    conv.suite = nextSuite;

    let alertMessage: ChatMessage | undefined;
    if (isDowngrade) {
      alertMessage = {
        id: `alert-${Date.now()}`,
        conversationId,
        senderId: "system",
        senderName: "Security Guard",
        outgoing: false,
        timestamp: "刚刚",
        body: `⚠️ 安全降级告警：本会话加密策略已由 ${prevPreset} 变更为 ${nextSuite.preset}（双方已双重签名确认）。`,
        status: "read",
        isSecurityAlert: true,
      };
      this.messages[conversationId] = [...(this.messages[conversationId] ?? []), alertMessage];
    }

    return { ok: true, alertMessage };
  }

  async updateConversationSettings(
    conversationId: string,
    patch: { ipShieldEnabled?: boolean; defaultDisappearSecs?: number }
  ): Promise<ConversationSummary | null> {
    const conv = this.conversations.find((c) => c.id === conversationId);
    if (!conv) return null;
    if (patch.ipShieldEnabled !== undefined) {
      conv.ipShieldEnabled = patch.ipShieldEnabled;
      conv.linkMode = patch.ipShieldEnabled ? "peer_blind_relay" : "p2p_direct";
    }
    if (patch.defaultDisappearSecs !== undefined) {
      conv.defaultDisappearSecs = patch.defaultDisappearSecs;
    }
    return { ...conv };
  }

  async listActiveDevices(accountId: string): Promise<ActiveDevice[]> {
    return [...(this.devices[accountId] ?? [])];
  }

  async revokeDevice(accountId: string, deviceId: string): Promise<void> {
    const list = this.devices[accountId];
    if (!list) return;
    this.devices[accountId] = list.filter((d) => d.deviceId !== deviceId || d.current);
  }

  async getQrPairingSas(): Promise<{ pairId: string; sasEmojis: [string, string, string, string] }> {
    return {
      pairId: "pair-v7-9f3a8c",
      sasEmojis: ["🦊", "🛡️", "⚡", "💎"],
    };
  }

  async getNetworkSettings(): Promise<NetworkPowerSettings> {
    return { ...this.netSettings };
  }

  async saveNetworkSettings(next: NetworkPowerSettings): Promise<NetworkPowerSettings> {
    this.netSettings = { ...next };
    return { ...this.netSettings };
  }

  async connectNode(address: string): Promise<NodeConnectionStatus> {
    this.nodeStatus = {
      connected: true,
      address: address.trim(),
      rttMs: 1,
      lastError: null,
      syncedCount: this.nodeStatus.syncedCount,
    };
    return { ...this.nodeStatus };
  }

  async getNodeStatus(): Promise<NodeConnectionStatus> {
    return { ...this.nodeStatus };
  }

  async syncMailbox(conversationId: string): Promise<ChatMessage[]> {
    return [...(this.messages[conversationId] ?? [])];
  }
}
