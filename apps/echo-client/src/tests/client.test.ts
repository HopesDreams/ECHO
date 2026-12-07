import { describe, expect, it } from "vitest";
import { CRYPTO_PRESETS, MockIpcAdapter } from "../ipc/adapter";
import {
  DAYLIGHT_PAPER_THEME,
  MIDNIGHT_OUROBOROS_THEME,
  tokenKeyToCssVar,
  validateEchoTheme,
} from "../theme/themeEngine";

describe("ECHO v2 Declarative Theme Engine (.echotheme.json)", () => {
  it("validates built-in themes and maps semantic tokens to CSS variables", () => {
    expect(validateEchoTheme(MIDNIGHT_OUROBOROS_THEME).ok).toBe(true);
    expect(validateEchoTheme(DAYLIGHT_PAPER_THEME).ok).toBe(true);
    expect(tokenKeyToCssVar("surface.bgPrimary")).toBe("--echo-surface-bg-primary");
    expect(tokenKeyToCssVar("accent.pqcBadge")).toBe("--echo-accent-pqc-badge");
  });

  it("rejects unsafe CSS tokens containing url(), expression(), or script tags", () => {
    const malicious = {
      ...MIDNIGHT_OUROBOROS_THEME,
      tokens: {
        ...MIDNIGHT_OUROBOROS_THEME.tokens,
        "surface.bgPrimary": "url(https://evil.example/exfil.png)",
      },
    };
    const res = validateEchoTheme(malicious);
    expect(res.ok).toBe(false);
  });
});

describe("ECHO v2 MockIpcAdapter (Multi-Account, PQC Anti-Downgrade, FTS5, Devices, Power/Mesh)", () => {
  it("supports multi-account listing, FTS5 search, and /poll slash command card", async () => {
    const ipc = new MockIpcAdapter();
    const accounts = await ipc.listAccounts();
    expect(accounts.length).toBe(2);

    const hits = await ipc.searchMessagesFts("alice@echo.example", "PQ-MLS");
    expect(hits.length).toBe(1);

    const pollMsg = await ipc.sendMessage("conv-bob", "/poll 晚餐吃什么 | 火锅 | 烧烤", 30);
    expect(pollMsg.pollCard?.card_type).toBe("org.echo.card.poll.v1");
    expect(pollMsg.pollCard?.options).toEqual(["火锅", "烧烤"]);
    expect(pollMsg.disappearAfterSecs).toBe(30);
  });

  it("enforces anti-downgrade guard and inserts red security alert when dual-signed", async () => {
    const ipc = new MockIpcAdapter();
    // conv-bob starts at Echo-Balanced (L2); downgrading to Echo-Compact (L1) without dual-sign fails
    const denied = await ipc.updateConversationSuite(
      "conv-bob",
      CRYPTO_PRESETS["Echo-Compact"],
      false
    );
    expect(denied.ok).toBe(false);

    // Dual-signed downgrade succeeds and appends an immutable security alert event
    const allowed = await ipc.updateConversationSuite(
      "conv-bob",
      CRYPTO_PRESETS["Echo-Compact"],
      true
    );
    expect(allowed.ok).toBe(true);
    if (allowed.ok) {
      expect(allowed.alertMessage?.isSecurityAlert).toBe(true);
    }
  });

  it("revokes non-current devices and persists 4-tier power & uncapped NAT override settings", async () => {
    const ipc = new MockIpcAdapter();
    const before = await ipc.listActiveDevices("alice@echo.example");
    expect(before.length).toBe(3);

    await ipc.revokeDevice("alice@echo.example", "dev-win-04");
    const after = await ipc.listActiveDevices("alice@echo.example");
    expect(after.length).toBe(2);
    expect(after.some((d) => d.deviceId === "dev-win-04")).toBe(false);

    const net = await ipc.getNetworkSettings();
    const updated = await ipc.saveNetworkSettings({
      ...net,
      powerPolicy: "FullMeshNode",
      heartbeatMode: "manual",
      manualHeartbeatSecs: 10,
      uncappedOverride: true,
    });
    expect(updated.powerPolicy).toBe("FullMeshNode");
    expect(updated.manualHeartbeatSecs).toBe(10);
    expect(updated.uncappedOverride).toBe(true);

    // Per-conversation IP-Shield & disappearing timer override
    const patched = await ipc.updateConversationSettings("conv-bob", {
      ipShieldEnabled: true,
      defaultDisappearSecs: 300,
    });
    expect(patched?.ipShieldEnabled).toBe(true);
    expect(patched?.linkMode).toBe("peer_blind_relay");
    expect(patched?.defaultDisappearSecs).toBe(300);
  });
});
