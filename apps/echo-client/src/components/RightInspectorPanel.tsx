import React, { useState } from "react";
import { CRYPTO_PRESETS } from "../ipc/adapter";
import type {
  ConversationSummary,
  CryptoPresetId,
  CryptoSuiteInfo,
} from "../types/echo";

interface RightInspectorPanelProps {
  onClose: () => void;
  conversation: ConversationSummary;
  onUpdateSuite: (suite: CryptoSuiteInfo, dualSignedApproved: boolean) => Promise<string | null>;
  onUpdateConversationSettings: (patch: {
    ipShieldEnabled?: boolean;
    defaultDisappearSecs?: number;
  }) => Promise<void>;
}

/**
 * Right sidebar strictly scoped to **per-conversation** details and overrides
 * (identity fingerprint, per-chat Hybrid PQC policy, per-chat IP-Shield, disappearing timer).
 * Account/device/network/power settings live in `GlobalSettingsModal`.
 */
export const RightInspectorPanel: React.FC<RightInspectorPanelProps> = ({
  onClose,
  conversation,
  onUpdateSuite,
  onUpdateConversationSettings,
}) => {
  const [downgradeError, setDowngradeError] = useState<string | null>(null);
  const [dualSignApproved, setDualSignApproved] = useState(false);

  const handleSelectPreset = async (preset: Exclude<CryptoPresetId, "CustomMixSpec">) => {
    setDowngradeError(null);
    const err = await onUpdateSuite(CRYPTO_PRESETS[preset], dualSignApproved);
    if (err) {
      setDowngradeError(err);
    } else {
      setDualSignApproved(false);
    }
  };

  return (
    <aside className="echo-inspector" aria-label="Conversation Details">
      <div className="field-row">
        <strong style={{ fontSize: 14 }}>会话详情与专属安全</strong>
        <button className="btn-secondary" onClick={onClose}>
          ✕
        </button>
      </div>

      <div className="panel-card">
        <h4>🔑 身份与混合密钥指纹</h4>
        <div className="panel-muted">
          <div>对象：{conversation.title}</div>
          <div>
            链路：
            {conversation.linkMode === "p2p_direct" ? "⚡ QUIC P2P 直连" : "🔀 零信任盲中继"}
          </div>
          <div>指纹：{conversation.peerFingerprint}</div>
          {conversation.groupTopology && (
            <div>
              群拓扑：{conversation.groupTopology}（{conversation.memberCount} 台在线设备）
            </div>
          )}
        </div>
      </div>

      <div className="panel-card">
        <h4>🛡️ 本会话抗量子混搭套件</h4>
        <div className="panel-muted">
          <div>当前预设：{conversation.suite.preset}</div>
          <div>KEM：{conversation.suite.kem}</div>
          <div>签名：{conversation.suite.sig}</div>
          <div>AEAD：{conversation.suite.aead}</div>
          <div>KDF：{conversation.suite.kdf}</div>
        </div>

        <label className="field-row" style={{ marginTop: 4 }}>
          <span>双方双重签名确认降级</span>
          <input
            type="checkbox"
            checked={dualSignApproved}
            onChange={(e) => setDualSignApproved(e.target.checked)}
          />
        </label>

        {(
          [
            "Echo-Balanced",
            "Echo-Fortress",
            "Echo-Heterogeneous",
            "Echo-Compact",
          ] as const
        ).map((preset) => (
          <button
            key={preset}
            className={
              conversation.suite.preset === preset ? "btn-primary" : "btn-secondary"
            }
            onClick={() => void handleSelectPreset(preset)}
          >
            {preset} (L{CRYPTO_PRESETS[preset].securityLevel})
          </button>
        ))}

        {downgradeError && (
          <div style={{ color: "var(--echo-accent-danger)", fontSize: 12 }}>
            {downgradeError}
          </div>
        )}
      </div>

      <div className="panel-card">
        <h4>🕵️ 本会话专属隐私策略</h4>
        <label className="field-row">
          <span>本会话 IP 隐私护盾 (强制盲中继)</span>
          <input
            type="checkbox"
            checked={conversation.ipShieldEnabled}
            onChange={(e) =>
              void onUpdateConversationSettings({ ipShieldEnabled: e.target.checked })
            }
          />
        </label>

        <label className="field-row">
          <span>本会话默认阅后即焚</span>
          <select
            value={conversation.defaultDisappearSecs}
            onChange={(e) =>
              void onUpdateConversationSettings({
                defaultDisappearSecs: Number(e.target.value),
              })
            }
            style={{
              padding: "4px 8px",
              borderRadius: 6,
              background: "var(--echo-surface-bg-primary)",
              color: "var(--echo-text-primary)",
              border: "1px solid var(--echo-border-subtle)",
            }}
          >
            <option value={0}>关闭（永久）</option>
            <option value={30}>30 秒</option>
            <option value={300}>5 分钟</option>
            <option value={3600}>1 小时</option>
          </select>
        </label>
      </div>
    </aside>
  );
};
