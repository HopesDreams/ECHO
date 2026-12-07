import React, { useEffect, useMemo, useRef, useState } from "react";
import { useVirtualizer } from "@tanstack/react-virtual";
import { type EchoIpcAdapter } from "./ipc/adapter";
import { createDefaultIpcAdapter } from "./ipc/tauriAdapter";
import {
  applyEchoTheme,
  DAYLIGHT_PAPER_THEME,
  MIDNIGHT_OUROBOROS_THEME,
  validateEchoTheme,
} from "./theme/themeEngine";
import { RightInspectorPanel } from "./components/RightInspectorPanel";
import { GlobalSettingsModal } from "./components/GlobalSettingsModal";
import type {
  AccountSummary,
  ActiveDevice,
  ChatMessage,
  ConversationSummary,
  CryptoSuiteInfo,
  EchoThemeV2,
  FolderId,
  NetworkPowerSettings,
  NodeConnectionStatus,
} from "./types/echo";

const defaultAdapter = createDefaultIpcAdapter();

interface AppProps {
  adapter?: EchoIpcAdapter;
}

export const App: React.FC<AppProps> = ({ adapter = defaultAdapter }) => {
  const [accounts, setAccounts] = useState<AccountSummary[]>([]);
  const [activeAccountId, setActiveAccountId] = useState<string>("");
  const [folder, setFolder] = useState<FolderId>("all");
  const [conversations, setConversations] = useState<ConversationSummary[]>([]);
  const [activeConvId, setActiveConvId] = useState<string>("");
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [searchQuery, setSearchQuery] = useState("");
  const [searchHits, setSearchHits] = useState<ChatMessage[] | null>(null);
  const [draft, setDraft] = useState("");
  const [disappearSecs, setDisappearSecs] = useState<number>(0);

  // Right sidebar is strictly per-conversation; Global Settings is a dedicated modal.
  const [inspectorOpen, setInspectorOpen] = useState(true);
  const [globalSettingsOpen, setGlobalSettingsOpen] = useState(false);

  const [devices, setDevices] = useState<ActiveDevice[]>([]);
  const [sasEmojis, setSasEmojis] = useState<[string, string, string, string]>([
    "🦊",
    "🛡️",
    "⚡",
    "💎",
  ]);
  const [netSettings, setNetSettings] = useState<NetworkPowerSettings | null>(null);
  const [nodeStatus, setNodeStatus] = useState<NodeConnectionStatus>({
    connected: false,
    address: "127.0.0.1:7443",
    rttMs: null,
    lastError: null,
    syncedCount: 0,
  });
  const [activeTheme, setActiveTheme] = useState<EchoThemeV2>(MIDNIGHT_OUROBOROS_THEME);
  const [mobileShowStage, setMobileShowStage] = useState(false);

  const msgScrollRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    void (async () => {
      const accs = await adapter.listAccounts();
      setAccounts(accs);
      if (accs.length > 0) {
        setActiveAccountId(accs[0].accountId);
      }
      const sas = await adapter.getQrPairingSas();
      setSasEmojis(sas.sasEmojis);
      const net = await adapter.getNetworkSettings();
      setNetSettings(net);
      const st = await adapter.getNodeStatus();
      setNodeStatus(st);
    })();
  }, [adapter]);

  useEffect(() => {
    if (!activeAccountId) return;
    void (async () => {
      const convs = await adapter.listConversations(activeAccountId);
      setConversations(convs);
      setActiveConvId(convs[0]?.id ?? "");
      const devs = await adapter.listActiveDevices(activeAccountId);
      setDevices(devs);
      setSearchQuery("");
      setSearchHits(null);
    })();
  }, [adapter, activeAccountId]);

  useEffect(() => {
    if (!activeConvId) {
      setMessages([]);
      return;
    }
    void (async () => {
      const list = await adapter.listMessages(activeConvId);
      setMessages(list);
    })();
  }, [adapter, activeConvId]);

  useEffect(() => {
    if (!activeAccountId || !searchQuery.trim()) {
      setSearchHits(null);
      return;
    }
    void (async () => {
      const hits = await adapter.searchMessagesFts(activeAccountId, searchQuery);
      setSearchHits(hits);
    })();
  }, [adapter, activeAccountId, searchQuery]);

  const filteredConversations = useMemo(() => {
    return conversations.filter((c) => {
      if (folder === "unread") return c.unreadCount > 0;
      if (folder === "direct") return c.kind === "direct";
      if (folder === "groups") return c.kind === "group";
      if (folder === "saved") return c.kind === "saved";
      return true;
    });
  }, [conversations, folder]);

  const activeConversation = useMemo(
    () => conversations.find((c) => c.id === activeConvId) ?? null,
    [conversations, activeConvId]
  );

  // Sync composer disappearing default when switching conversations
  useEffect(() => {
    if (activeConversation) {
      setDisappearSecs(activeConversation.defaultDisappearSecs);
    }
  }, [activeConversation]);

  const rowVirtualizer = useVirtualizer({
    count: messages.length,
    getScrollElement: () => msgScrollRef.current,
    estimateSize: () => 84,
    overscan: 6,
  });

  const handleSend = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!activeConvId || !draft.trim()) return;
    const sent = await adapter.sendMessage(
      activeConvId,
      draft,
      disappearSecs > 0 ? disappearSecs : undefined
    );
    setMessages((prev) => [...prev, sent]);
    setDraft("");
    const convs = await adapter.listConversations(activeAccountId);
    setConversations(convs);
  };

  const handleSelectTheme = (theme: EchoThemeV2) => {
    const check = validateEchoTheme(theme);
    if (check.ok) {
      applyEchoTheme(check.theme);
      setActiveTheme(check.theme);
    }
  };

  const handleToggleDayNight = () => {
    handleSelectTheme(
      activeTheme.appearance === "dark" ? DAYLIGHT_PAPER_THEME : MIDNIGHT_OUROBOROS_THEME
    );
  };

  const handleUpdateSuite = async (
    nextSuite: CryptoSuiteInfo,
    dualSignedApproved: boolean
  ): Promise<string | null> => {
    if (!activeConvId) return "No active conversation";
    const res = await adapter.updateConversationSuite(
      activeConvId,
      nextSuite,
      dualSignedApproved
    );
    if (!res.ok) return res.error;
    const convs = await adapter.listConversations(activeAccountId);
    setConversations(convs);
    if (res.alertMessage) {
      setMessages((prev) => [...prev, res.alertMessage!]);
    }
    return null;
  };

  const handleUpdateConversationSettings = async (patch: {
    ipShieldEnabled?: boolean;
    defaultDisappearSecs?: number;
  }) => {
    if (!activeConvId) return;
    await adapter.updateConversationSettings(activeConvId, patch);
    setConversations(await adapter.listConversations(activeAccountId));
  };

  const handleRevokeDevice = async (deviceId: string) => {
    await adapter.revokeDevice(activeAccountId, deviceId);
    setDevices(await adapter.listActiveDevices(activeAccountId));
  };

  // Auto-sync offline mailbox every 2 seconds while connected to a live `echo-server`
  useEffect(() => {
    if (!nodeStatus.connected || !activeConvId) return;
    const timer = window.setInterval(() => {
      void (async () => {
        const updated = await adapter.syncMailbox(activeConvId);
        setMessages(updated);
        const st = await adapter.getNodeStatus();
        setNodeStatus(st);
        const convs = await adapter.listConversations(activeAccountId);
        setConversations(convs);
      })();
    }, 2000);
    return () => window.clearInterval(timer);
  }, [adapter, nodeStatus.connected, activeConvId, activeAccountId]);

  const handleConnectNode = async (address: string) => {
    const st = await adapter.connectNode(address);
    setNodeStatus(st);
    if (st.connected && activeConvId) {
      const updated = await adapter.syncMailbox(activeConvId);
      setMessages(updated);
    }
  };

  const handleSaveNetwork = async (next: NetworkPowerSettings) => {
    const saved = await adapter.saveNetworkSettings(next);
    setNetSettings(saved);
  };

  return (
    <div className="echo-shell">
      {/* 1. Far-left Account & Folder Rail */}
      <nav className="echo-rail" aria-label="Accounts and Folders">
        {accounts.map((acc) => (
          <button
            key={acc.accountId}
            title={acc.accountId}
            className={`rail-avatar ${acc.accountId === activeAccountId ? "active" : ""}`}
            onClick={() => setActiveAccountId(acc.accountId)}
          >
            {acc.avatarInitials}
          </button>
        ))}

        <div className="rail-divider" />

        {(
          [
            ["all", "💬", "全部"],
            ["unread", "🔴", "未读"],
            ["direct", "👤", "私聊"],
            ["groups", "👥", "群组"],
            ["saved", "🔖", "收藏"],
          ] as const
        ).map(([id, icon, label]) => (
          <button
            key={id}
            className={`rail-btn ${folder === id ? "active" : ""}`}
            onClick={() => setFolder(id)}
          >
            <span>{icon}</span>
            <span>{label}</span>
          </button>
        ))}

        <div className="rail-spacer" />

        <button className="rail-btn" onClick={handleToggleDayNight} title="日夜主题热切换">
          <span>{activeTheme.appearance === "dark" ? "☀️" : "🌙"}</span>
          <span>主题</span>
        </button>
        <button
          className="rail-btn"
          onClick={() => setGlobalSettingsOpen(true)}
          title="全局设置（设备、组网/电源、外观）"
        >
          <span>⚙️</span>
          <span>全局设置</span>
        </button>
      </nav>

      {/* 2. Conversation List & FTS5 Encrypted Search */}
      <section className={`echo-sidebar ${mobileShowStage ? "mobile-hidden" : ""}`}>
        <div className="sidebar-search">
          <input
            type="search"
            placeholder="🔍 SQLCipher FTS5 密文全文检索..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
          />
        </div>

        <div className="conv-list">
          {searchHits ? (
            <>
              <div className="panel-muted" style={{ padding: "6px 10px" }}>
                FTS5 命中 {searchHits.length} 条本地加密消息
              </div>
              {searchHits.map((hit) => (
                <button
                  key={hit.id}
                  className="conv-item"
                  onClick={() => {
                    setActiveConvId(hit.conversationId);
                    setSearchQuery("");
                    setMobileShowStage(true);
                  }}
                >
                  <div className="conv-top">
                    <span className="conv-title">{hit.senderName}</span>
                    <span className="conv-meta">{hit.timestamp}</span>
                  </div>
                  <div className="conv-preview">{hit.body}</div>
                </button>
              ))}
            </>
          ) : (
            filteredConversations.map((conv) => (
              <button
                key={conv.id}
                className={`conv-item ${conv.id === activeConvId ? "active" : ""}`}
                onClick={() => {
                  setActiveConvId(conv.id);
                  setMobileShowStage(true);
                }}
              >
                <div className="conv-top">
                  <span className="conv-title">
                    {conv.pinned ? "📌 " : ""}
                    {conv.title}
                  </span>
                  <span className="conv-meta">
                    {conv.linkMode === "p2p_direct" ? "⚡" : "🔀"}
                    {conv.lastTimestamp}
                  </span>
                </div>
                <div className="conv-top">
                  <span className="conv-preview">{conv.lastMessagePreview}</span>
                  {conv.unreadCount > 0 && (
                    <span className="badge-unread">{conv.unreadCount}</span>
                  )}
                </div>
              </button>
            ))
          )}
        </div>
      </section>

      {/* 3. Main Chat Stage (Virtualized Bubble Stream) */}
      <main className={`echo-stage ${!mobileShowStage ? "mobile-hidden" : ""}`}>
        {activeConversation ? (
          <>
            <header className="stage-header">
              <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                <button
                  className="btn-secondary mobile-back-btn"
                  onClick={() => setMobileShowStage(false)}
                >
                  ←
                </button>
                <div className="stage-title-group">
                  <div className="stage-title">{activeConversation.title}</div>
                  <div className="stage-sub">
                    {activeConversation.linkMode === "p2p_direct"
                      ? "⚡ QUIC P2P 直连"
                      : "🔀 零信任盲中继"}
                    {activeConversation.groupTopology
                      ? ` · ${activeConversation.groupTopology} (${activeConversation.memberCount} 台设备)`
                      : ""}
                  </div>
                </div>
              </div>

              <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                <button
                  className="btn-secondary"
                  onClick={() => setGlobalSettingsOpen(true)}
                  title="配置并连接 echo-server 节点"
                >
                  {nodeStatus.connected
                    ? `🟢 节点 ${nodeStatus.rttMs ?? 0}ms`
                    : "⚪ 连接节点"}
                </button>
                <button
                  className="pqc-badge-btn"
                  onClick={() => setInspectorOpen((prev) => !prev)}
                  title="展开/收起本会话专属详情与安全配置"
                >
                  🛡️ {activeConversation.suite.preset} · {activeConversation.suite.kem}
                </button>
              </div>
            </header>

            <div className="message-viewport" ref={msgScrollRef}>
              <div
                style={{
                  height: `${rowVirtualizer.getTotalSize()}px`,
                  width: "100%",
                  position: "relative",
                }}
              >
                {rowVirtualizer.getVirtualItems().map((vItem) => {
                  const msg = messages[vItem.index];
                  if (!msg) return null;
                  return (
                    <div
                      key={msg.id}
                      ref={rowVirtualizer.measureElement}
                      data-index={vItem.index}
                      style={{
                        position: "absolute",
                        top: 0,
                        left: 0,
                        width: "100%",
                        transform: `translateY(${vItem.start}px)`,
                      }}
                    >
                      <div
                        className={`msg-row ${
                          msg.isSecurityAlert
                            ? "alert"
                            : msg.outgoing
                            ? "outgoing"
                            : ""
                        }`}
                      >
                        <div className="msg-bubble">
                          <div>{msg.body}</div>

                          {msg.pollCard && (
                            <div className="poll-card">
                              <strong>{msg.pollCard.question}</strong>
                              {msg.pollCard.options.map((opt) => (
                                <button key={opt} className="poll-option" type="button">
                                  ○ {opt}
                                </button>
                              ))}
                            </div>
                          )}

                          {msg.themeAttachment && (
                            <div className="theme-card">
                              <strong>🎨 {msg.themeAttachment.name}.echotheme.json</strong>
                              <span className="panel-muted">
                                作者：{msg.themeAttachment.author} · 零重渲染语义主题
                              </span>
                              <button
                                type="button"
                                className="btn-primary"
                                onClick={() => handleSelectTheme(msg.themeAttachment!)}
                              >
                                一键热切换预览
                              </button>
                            </div>
                          )}

                          {!msg.isSecurityAlert && (
                            <div className="msg-footer">
                              {msg.disappearAfterSecs ? (
                                <span>🔥 {msg.disappearAfterSecs}s 阅后即焚</span>
                              ) : null}
                              <span>{msg.timestamp}</span>
                              {msg.outgoing && (
                                <span>{msg.status === "read" ? "✓✓" : "✓"}</span>
                              )}
                            </div>
                          )}
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>

            <form className="composer" onSubmit={(e) => void handleSend(e)}>
              <select
                aria-label="阅后即焚定时"
                value={disappearSecs}
                onChange={(e) => setDisappearSecs(Number(e.target.value))}
              >
                <option value={0}>永久</option>
                <option value={30}>🔥 30s</option>
                <option value={300}>🔥 5m</option>
              </select>
              <input
                type="text"
                placeholder="输入端到端加密消息，或试试 /poll 晚餐吃什么 | 火锅 | 烧烤"
                value={draft}
                onChange={(e) => setDraft(e.target.value)}
              />
              <button type="submit" className="btn-primary">
                发送
              </button>
            </form>
          </>
        ) : (
          <div style={{ margin: "auto", color: "var(--echo-text-secondary)" }}>
            请选择一个加密会话
          </div>
        )}
      </main>

      {/* 4. Right Sidebar — Strictly Per-Conversation Settings Only */}
      {inspectorOpen && activeConversation && (
        <RightInspectorPanel
          onClose={() => setInspectorOpen(false)}
          conversation={activeConversation}
          onUpdateSuite={handleUpdateSuite}
          onUpdateConversationSettings={handleUpdateConversationSettings}
        />
      )}

      {/* 5. Global Settings Modal — Account/Devices, Network/Power/Mesh, Global PQC & Theme */}
      {netSettings && (
        <GlobalSettingsModal
          open={globalSettingsOpen}
          onClose={() => setGlobalSettingsOpen(false)}
          activeAccountId={activeAccountId}
          devices={devices}
          sasEmojis={sasEmojis}
          networkSettings={netSettings}
          nodeStatus={nodeStatus}
          activeTheme={activeTheme}
          onRevokeDevice={handleRevokeDevice}
          onSaveNetwork={handleSaveNetwork}
          onConnectNode={handleConnectNode}
          onSelectTheme={handleSelectTheme}
        />
      )}
    </div>
  );
};

export default App;
