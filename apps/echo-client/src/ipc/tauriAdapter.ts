import { invoke } from "@tauri-apps/api/core";
import { MockIpcAdapter, type EchoIpcAdapter } from "./adapter";
import type {
  AccountSummary,
  ActiveDevice,
  ChatMessage,
  ConversationSummary,
  CryptoSuiteInfo,
  NetworkPowerSettings,
  NodeConnectionStatus,
} from "../types/echo";

/**
 * Production Tauri v2 IPC adapter forwarding all UI commands to `apps/echo-client/src-tauri`
 * over type-safe local IPC (`connect-src 'ipc:' http://ipc.localhost`).
 */
export class TauriIpcAdapter implements EchoIpcAdapter {
  async listAccounts(): Promise<AccountSummary[]> {
    return invoke<AccountSummary[]>("echo_list_accounts");
  }

  async listConversations(accountId: string): Promise<ConversationSummary[]> {
    return invoke<ConversationSummary[]>("echo_list_conversations", { accountId });
  }

  async listMessages(conversationId: string): Promise<ChatMessage[]> {
    return invoke<ChatMessage[]>("echo_list_messages", { conversationId });
  }

  async searchMessagesFts(accountId: string, query: string): Promise<ChatMessage[]> {
    return invoke<ChatMessage[]>("echo_search_messages_fts", { accountId, query });
  }

  async sendMessage(
    conversationId: string,
    body: string,
    disappearAfterSecs?: number
  ): Promise<ChatMessage> {
    return invoke<ChatMessage>("echo_send_message", {
      conversationId,
      body,
      disappearAfterSecs: disappearAfterSecs ?? null,
    });
  }

  async updateConversationSuite(
    conversationId: string,
    nextSuite: CryptoSuiteInfo,
    dualSignedApproved: boolean
  ): Promise<{ ok: true; alertMessage?: ChatMessage } | { ok: false; error: string }> {
    return invoke("echo_update_conversation_suite", {
      conversationId,
      nextSuite,
      dualSignedApproved,
    });
  }

  async updateConversationSettings(
    conversationId: string,
    patch: { ipShieldEnabled?: boolean; defaultDisappearSecs?: number }
  ): Promise<ConversationSummary | null> {
    return invoke<ConversationSummary | null>("echo_update_conversation_settings", {
      conversationId,
      patch,
    });
  }

  async listActiveDevices(accountId: string): Promise<ActiveDevice[]> {
    return invoke<ActiveDevice[]>("echo_list_active_devices", { accountId });
  }

  async revokeDevice(accountId: string, deviceId: string): Promise<void> {
    await invoke<void>("echo_revoke_device", { accountId, deviceId });
  }

  async getQrPairingSas(): Promise<{ pairId: string; sasEmojis: [string, string, string, string] }> {
    return invoke("echo_get_qr_pairing_sas");
  }

  async getNetworkSettings(): Promise<NetworkPowerSettings> {
    return invoke<NetworkPowerSettings>("echo_get_network_settings");
  }

  async saveNetworkSettings(next: NetworkPowerSettings): Promise<NetworkPowerSettings> {
    return invoke<NetworkPowerSettings>("echo_save_network_settings", { next });
  }

  async connectNode(address: string): Promise<NodeConnectionStatus> {
    return invoke<NodeConnectionStatus>("echo_connect_node", { address });
  }

  async getNodeStatus(): Promise<NodeConnectionStatus> {
    return invoke<NodeConnectionStatus>("echo_get_node_status");
  }

  async syncMailbox(conversationId: string): Promise<ChatMessage[]> {
    return invoke<ChatMessage[]>("echo_sync_mailbox", { conversationId });
  }
}

/**
 * Automatically selects `TauriIpcAdapter` when running inside the Tauri v2 native WebView,
 * or `MockIpcAdapter` during browser `vite dev` / Vitest runs.
 */
export function createDefaultIpcAdapter(): EchoIpcAdapter {
  const isTauri =
    typeof window !== "undefined" &&
    "__TAURI_INTERNALS__" in (window as unknown as Record<string, unknown>);
  return isTauri ? new TauriIpcAdapter() : new MockIpcAdapter();
}
