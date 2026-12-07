export type CryptoPresetId =
  | "Echo-Balanced"
  | "Echo-Fortress"
  | "Echo-Heterogeneous"
  | "Echo-Compact"
  | "CustomMixSpec";

export interface CryptoSuiteInfo {
  preset: CryptoPresetId;
  kem: string;
  sig: string;
  aead: string;
  kdf: string;
  securityLevel: 1 | 2 | 3;
}

export type FolderId = "all" | "unread" | "direct" | "groups" | "saved";

export type LinkMode = "p2p_direct" | "peer_blind_relay" | "home_node_relay";

export interface AccountSummary {
  accountId: string; // uid@node_host
  displayName: string;
  avatarInitials: string;
  deviceId: string;
  online: boolean;
}

export interface ConversationSummary {
  id: string;
  accountId: string;
  title: string;
  kind: "direct" | "group" | "saved";
  pinned: boolean;
  unreadCount: number;
  lastMessagePreview: string;
  lastTimestamp: string;
  linkMode: LinkMode;
  suite: CryptoSuiteInfo;
  ipShieldEnabled: boolean;
  defaultDisappearSecs: number;
  peerFingerprint: string;
  memberCount?: number;
  groupTopology?: "FullMesh" | "P2pGossipSub" | "VirtualSuperPeerFallback";
}

export interface PollCardData {
  card_type: "org.echo.card.poll.v1";
  question: string;
  options: string[];
  votes?: number[];
}

export interface EchoThemeV2 {
  schemaVersion: 2;
  id: string;
  name: string;
  author: string;
  appearance: "dark" | "light";
  tokens: Record<string, string | number>;
}

export interface ChatMessage {
  id: string;
  conversationId: string;
  senderId: string;
  senderName: string;
  outgoing: boolean;
  timestamp: string;
  body: string;
  status: "sent" | "delivered" | "read";
  disappearAfterSecs?: number;
  pollCard?: PollCardData;
  themeAttachment?: EchoThemeV2;
  isSecurityAlert?: boolean;
}

export interface ActiveDevice {
  deviceId: string;
  name: string;
  platform: "linux" | "windows" | "android";
  linkMode: LinkMode;
  fingerprint: string;
  firstSeen: string;
  current: boolean;
}

export type MobilePowerMeshPolicy =
  | "Eco"
  | "Smart"
  | "AlwaysOnDirect"
  | "FullMeshNode";

export interface NetworkPowerSettings {
  defaultGlobalPreset: Exclude<CryptoPresetId, "CustomMixSpec">;
  powerPolicy: MobilePowerMeshPolicy;
  heartbeatMode: "adaptive" | "manual";
  manualHeartbeatSecs: number;
  coalescingEnabled: boolean;
  ipShieldGlobal: boolean;
  publicDhtOptInPunch: boolean;
  publicDhtOptInRelay: boolean;
  skipWarmupGate: boolean;
  natGuardMaxSlots: number;
  uncappedOverride: boolean;
}

export interface NodeConnectionStatus {
  connected: boolean;
  address: string;
  rttMs: number | null;
  lastError: string | null;
  syncedCount: number;
}
