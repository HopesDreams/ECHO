import React, { useState } from "react";
import { DAYLIGHT_PAPER_THEME, MIDNIGHT_OUROBOROS_THEME } from "../theme/themeEngine";
import type {
  ActiveDevice,
  CryptoPresetId,
  EchoThemeV2,
  MobilePowerMeshPolicy,
  NetworkPowerSettings,
  NodeConnectionStatus,
} from "../types/echo";

export type GlobalSettingsTab = "devices" | "network" | "appearance";

interface GlobalSettingsModalProps {
  open: boolean;
  onClose: () => void;
  activeAccountId: string;
  devices: ActiveDevice[];
  sasEmojis: [string, string, string, string];
  networkSettings: NetworkPowerSettings;
  nodeStatus: NodeConnectionStatus;
  activeTheme: EchoThemeV2;
  onRevokeDevice: (deviceId: string) => Promise<void>;
  onSaveNetwork: (next: NetworkPowerSettings) => Promise<void>;
  onConnectNode: (address: string) => Promise<void>;
  onSelectTheme: (theme: EchoThemeV2) => void;
}

/**
 * Global Settings modal for account-wide & application-wide preferences:
 * - Active devices, QR pairing SAS & remote revocation
 * - 4-tier `MobilePowerMeshPolicy`, NAT heartbeat coalescing, global IP-Shield, Tier 3 Public DHT & Uncapped Override
 * - Global default PQC preset & `.echotheme.json` theme switcher
 */
export const GlobalSettingsModal: React.FC<GlobalSettingsModalProps> = ({
  open,
  onClose,
  activeAccountId,
  devices,
  sasEmojis,
  networkSettings,
  nodeStatus,
  activeTheme,
  onRevokeDevice,
  onSaveNetwork,
  onConnectNode,
  onSelectTheme,
}) => {
  const [tab, setTab] = useState<GlobalSettingsTab>("network");
  const [nodeInput, setNodeInput] = useState(nodeStatus.address || "127.0.0.1:7443");
  const [connecting, setConnecting] = useState(false);

  if (!open) return null;

  const handleConnect = async (e: React.FormEvent) => {
    e.preventDefault();
    setConnecting(true);
    try {
      await onConnectNode(nodeInput);
    } finally {
      setConnecting(false);
    }
  };

  return (
    <div className="modal-backdrop" role="dialog" aria-modal="true" aria-label="全局设置">
      <div className="modal-sheet">
        <div className="modal-header">
          <strong>⚙️ 全局设置 · {activeAccountId}</strong>
          <button className="btn-secondary" onClick={onClose}>
            ✕
          </button>
        </div>

        <div className="modal-body">
          <nav className="modal-nav">
            <button
              className={tab === "network" ? "btn-primary" : "btn-secondary"}
              onClick={() => setTab("network")}
            >
              🌐 组网与电源策略
            </button>
            <button
              className={tab === "devices" ? "btn-primary" : "btn-secondary"}
              onClick={() => setTab("devices")}
            >
              📱 活跃设备与扫码
            </button>
            <button
              className={tab === "appearance" ? "btn-primary" : "btn-secondary"}
              onClick={() => setTab("appearance")}
            >
              🎨 主题与全局加密
            </button>
          </nav>

          <div className="modal-content">
            {tab === "network" && (
              <>
                <div className="panel-card">
                  <h4>🖥️ 归属节点服务器连接（echo-server）</h4>
                  <form className="field-row" onSubmit={(e) => void handleConnect(e)}>
                    <input
                      type="text"
                      value={nodeInput}
                      onChange={(e) => setNodeInput(e.target.value)}
                      placeholder="例如 127.0.0.1:7443 或 node.example.org:7443"
                      style={{
                        flex: 1,
                        padding: "7px 10px",
                        borderRadius: 8,
                        background: "var(--echo-surface-bg-primary)",
                        color: "var(--echo-text-primary)",
                        border: "1px solid var(--echo-border-subtle)",
                      }}
                    />
                    <button type="submit" className="btn-primary" disabled={connecting}>
                      {connecting ? "连接中..." : "连接 / 测速"}
                    </button>
                  </form>
                  <div className="panel-muted">
                    {nodeStatus.connected ? (
                      <span style={{ color: "var(--echo-accent-pqc-badge)" }}>
                        🟢 已连接 {nodeStatus.address}（EchoFrameV2 RTT: {nodeStatus.rttMs ?? 0} ms · 已同步 {nodeStatus.syncedCount} 条）
                      </span>
                    ) : (
                      <span>⚪ 未连接节点（本地离线模式）</span>
                    )}
                  </div>
                  {nodeStatus.lastError && (
                    <div style={{ color: "var(--echo-accent-danger)", fontSize: 12 }}>
                      {nodeStatus.lastError}
                    </div>
                  )}
                </div>

                <div className="panel-card">
                  <h4>🔋 四档电源与 Mesh 协作策略</h4>
                  <select
                    value={networkSettings.powerPolicy}
                    onChange={(e) =>
                      void onSaveNetwork({
                        ...networkSettings,
                        powerPolicy: e.target.value as MobilePowerMeshPolicy,
                      })
                    }
                    style={{
                      padding: 8,
                      borderRadius: 8,
                      background: "var(--echo-surface-bg-primary)",
                      color: "var(--echo-text-primary)",
                      border: "1px solid var(--echo-border-subtle)",
                    }}
                  >
                    <option value="Eco">Eco（极致省电 · 纯叶子）</option>
                    <option value="Smart">Smart（智能均衡 · 默认）</option>
                    <option value="AlwaysOnDirect">Always-On Direct（后台常驻心跳保活）</option>
                    <option value="FullMeshNode">Full Mesh Node（解除叶子限制 · 全功能节点）</option>
                  </select>
                </div>

                <div className="panel-card">
                  <h4>💓 NAT 定时保活心跳与基带对齐</h4>
                  <label className="field-row">
                    <span>自适应探测 / 手动强制周期</span>
                    <select
                      value={networkSettings.heartbeatMode}
                      onChange={(e) =>
                        void onSaveNetwork({
                          ...networkSettings,
                          heartbeatMode: e.target.value as "adaptive" | "manual",
                        })
                      }
                    >
                      <option value="adaptive">自适应 (蜂窝15s / Wi-Fi 25s)</option>
                      <option value="manual">手动强制周期</option>
                    </select>
                  </label>
                  {networkSettings.heartbeatMode === "manual" && (
                    <label className="field-row">
                      <span>保活周期 (秒)</span>
                      <input
                        type="number"
                        min={5}
                        max={120}
                        value={networkSettings.manualHeartbeatSecs}
                        onChange={(e) =>
                          void onSaveNetwork({
                            ...networkSettings,
                            manualHeartbeatSecs: Math.max(5, Number(e.target.value) || 15),
                          })
                        }
                        style={{ width: 72, padding: 4 }}
                      />
                    </label>
                  )}
                  <label className="field-row">
                    <span>基带时间槽对齐突发 (Coalescing)</span>
                    <input
                      type="checkbox"
                      checked={networkSettings.coalescingEnabled}
                      onChange={(e) =>
                        void onSaveNetwork({
                          ...networkSettings,
                          coalescingEnabled: e.target.checked,
                        })
                      }
                    />
                  </label>
                  <label className="field-row">
                    <span>全局 IP 隐私护盾 (对陌生人/大群默认隐藏真实IP)</span>
                    <input
                      type="checkbox"
                      checked={networkSettings.ipShieldGlobal}
                      onChange={(e) =>
                        void onSaveNetwork({
                          ...networkSettings,
                          ipShieldGlobal: e.target.checked,
                        })
                      }
                    />
                  </label>
                </div>

                <div className="panel-card">
                  <h4>🌐 第 3 层公共 DHT 志愿协作与连接表放宽</h4>
                  <label className="field-row">
                    <span>自愿加入全网公共打洞 (Opt-in)</span>
                    <input
                      type="checkbox"
                      checked={networkSettings.publicDhtOptInPunch}
                      onChange={(e) =>
                        void onSaveNetwork({
                          ...networkSettings,
                          publicDhtOptInPunch: e.target.checked,
                        })
                      }
                    />
                  </label>
                  <label className="field-row">
                    <span>自愿开放公共盲中继 (仅内部加密帧，非出口节点)</span>
                    <input
                      type="checkbox"
                      checked={networkSettings.publicDhtOptInRelay}
                      onChange={(e) =>
                        void onSaveNetwork({
                          ...networkSettings,
                          publicDhtOptInRelay: e.target.checked,
                        })
                      }
                    />
                  </label>
                  <label className="field-row">
                    <span>跳过 20 分钟稳定度预热 (常驻公网主机)</span>
                    <input
                      type="checkbox"
                      checked={networkSettings.skipWarmupGate}
                      onChange={(e) =>
                        void onSaveNetwork({
                          ...networkSettings,
                          skipWarmupGate: e.target.checked,
                        })
                      }
                    />
                  </label>
                  <label className="field-row">
                    <span>Uncapped / Power-User Override (取消连接与带宽软件上限)</span>
                    <input
                      type="checkbox"
                      checked={networkSettings.uncappedOverride}
                      onChange={(e) =>
                        void onSaveNetwork({
                          ...networkSettings,
                          uncappedOverride: e.target.checked,
                        })
                      }
                    />
                  </label>
                </div>
              </>
            )}

            {tab === "devices" && (
              <>
                <div className="panel-card">
                  <h4>📱 扫码配对 4-Emoji 安全核验码</h4>
                  <div className="sas-strip">{sasEmojis.join(" ")}</div>
                  <div className="panel-muted">
                    使用已登录设备扫描新设备二维码建立 X25519+ML-KEM-768 通道，核对 4 枚表情一致后即签发 DeviceCertificate 并 P2P 加密迁移历史记录。
                  </div>
                </div>

                <div className="panel-card">
                  <h4>活跃设备会话（{devices.length}）</h4>
                  {devices.map((dev) => (
                    <div
                      key={dev.deviceId}
                      style={{
                        padding: "8px 0",
                        borderBottom: "1px solid var(--echo-border-subtle)",
                        display: "flex",
                        flexDirection: "column",
                        gap: 4,
                      }}
                    >
                      <div className="field-row">
                        <strong>
                          {dev.name} {dev.current ? "(本机)" : ""}
                        </strong>
                        {!dev.current && (
                          <button
                            className="btn-danger"
                            onClick={() => void onRevokeDevice(dev.deviceId)}
                          >
                            远程吊销
                          </button>
                        )}
                      </div>
                      <div className="panel-muted">
                        {dev.platform.toUpperCase()} ·{" "}
                        {dev.linkMode === "p2p_direct" ? "⚡ P2P直连" : "🔀 盲中继"} ·{" "}
                        {dev.fingerprint}
                      </div>
                    </div>
                  ))}
                </div>
              </>
            )}

            {tab === "appearance" && (
              <>
                <div className="panel-card">
                  <h4>🛡️ 新会话全局默认抗量子套件</h4>
                  <select
                    value={networkSettings.defaultGlobalPreset}
                    onChange={(e) =>
                      void onSaveNetwork({
                        ...networkSettings,
                        defaultGlobalPreset: e.target.value as Exclude<
                          CryptoPresetId,
                          "CustomMixSpec"
                        >,
                      })
                    }
                    style={{
                      padding: 8,
                      borderRadius: 8,
                      background: "var(--echo-surface-bg-primary)",
                      color: "var(--echo-text-primary)",
                      border: "1px solid var(--echo-border-subtle)",
                    }}
                  >
                    <option value="Echo-Balanced">Echo-Balanced（默认 · X25519+ML-KEM-768）</option>
                    <option value="Echo-Fortress">Echo-Fortress（高强 · ML-KEM-1024 + 双层串联 AEAD）</option>
                    <option value="Echo-Heterogeneous">Echo-Heterogeneous（异构保守 · HQC/McEliece + SLH-DSA）</option>
                    <option value="Echo-Compact">Echo-Compact（弱网极速 · ML-KEM-512）</option>
                  </select>
                </div>

                <div className="panel-card">
                  <h4>🎨 声明式语义主题包（.echotheme.json）</h4>
                  <div className="field-row">
                    <button
                      className={
                        activeTheme.id === MIDNIGHT_OUROBOROS_THEME.id
                          ? "btn-primary"
                          : "btn-secondary"
                      }
                      onClick={() => onSelectTheme(MIDNIGHT_OUROBOROS_THEME)}
                    >
                      🌙 Midnight Ouroboros
                    </button>
                    <button
                      className={
                        activeTheme.id === DAYLIGHT_PAPER_THEME.id
                          ? "btn-primary"
                          : "btn-secondary"
                      }
                      onClick={() => onSelectTheme(DAYLIGHT_PAPER_THEME)}
                    >
                      ☀️ Daylight Paper
                    </button>
                  </div>
                </div>
              </>
            )}
          </div>
        </div>
      </div>
    </div>
  );
};
