import type { EchoThemeV2 } from "../types/echo";

export const MIDNIGHT_OUROBOROS_THEME: EchoThemeV2 = {
  schemaVersion: 2,
  id: "org.echo.midnight-ouroboros",
  name: "Midnight Ouroboros",
  author: "ECHO Core",
  appearance: "dark",
  tokens: {
    "surface.bgPrimary": "#0e1621",
    "surface.bgSidebar": "#17212b",
    "surface.bgRail": "#0b1119",
    "surface.bgElevated": "#1f2c3a",
    "surface.glassBlurPx": 16,
    "text.primary": "#f5f7fa",
    "text.secondary": "#8b9bb4",
    "accent.primary": "#4ea4f6",
    "accent.pqcBadge": "#38d9a9",
    "accent.danger": "#ff6b6b",
    "bubble.outgoingBg": "linear-gradient(135deg, #2b5278 0%, #244566 100%)",
    "bubble.incomingBg": "#182533",
    "bubble.radiusPx": 14,
    "border.subtle": "rgba(255, 255, 255, 0.08)",
  },
};

export const DAYLIGHT_PAPER_THEME: EchoThemeV2 = {
  schemaVersion: 2,
  id: "org.echo.daylight-paper",
  name: "Daylight Paper",
  author: "ECHO Core",
  appearance: "light",
  tokens: {
    "surface.bgPrimary": "#e7ebf0",
    "surface.bgSidebar": "#ffffff",
    "surface.bgRail": "#f2f5f8",
    "surface.bgElevated": "#f7f9fc",
    "surface.glassBlurPx": 12,
    "text.primary": "#16202a",
    "text.secondary": "#5c6f82",
    "accent.primary": "#2481cc",
    "accent.pqcBadge": "#0ca678",
    "accent.danger": "#e03131",
    "bubble.outgoingBg": "linear-gradient(135deg, #d7f0ff 0%, #c6e8ff 100%)",
    "bubble.incomingBg": "#ffffff",
    "bubble.radiusPx": 14,
    "border.subtle": "rgba(15, 23, 42, 0.1)",
  },
};

const FORBIDDEN_CSS_PATTERNS = [
  "url(",
  "expression(",
  "javascript:",
  "<script",
  "@import",
  "behavior:",
];

/**
 * Validates an untrusted `.echotheme.json` payload against schema v2 and strict CSS safety rules.
 */
export function validateEchoTheme(candidate: unknown): { ok: true; theme: EchoThemeV2 } | { ok: false; error: string } {
  if (!candidate || typeof candidate !== "object") {
    return { ok: false, error: "Theme payload must be a JSON object" };
  }
  const obj = candidate as Record<string, unknown>;
  if (obj.schemaVersion !== 2) {
    return { ok: false, error: "Only schemaVersion 2 is supported" };
  }
  if (typeof obj.id !== "string" || typeof obj.name !== "string" || typeof obj.author !== "string") {
    return { ok: false, error: "Missing required theme metadata (id, name, author)" };
  }
  if (obj.appearance !== "dark" && obj.appearance !== "light") {
    return { ok: false, error: "appearance must be 'dark' or 'light'" };
  }
  if (!obj.tokens || typeof obj.tokens !== "object" || Array.isArray(obj.tokens)) {
    return { ok: false, error: "tokens must be a key-value map" };
  }

  const tokens = obj.tokens as Record<string, unknown>;
  for (const [key, val] of Object.entries(tokens)) {
    if (!/^[a-zA-Z0-9._-]+$/.test(key)) {
      return { ok: false, error: `Invalid token key: ${key}` };
    }
    if (typeof val === "number") {
      if (!Number.isFinite(val)) {
        return { ok: false, error: `Non-finite numeric token: ${key}` };
      }
      continue;
    }
    if (typeof val !== "string") {
      return { ok: false, error: `Token '${key}' must be string or number` };
    }
    const lower = val.toLowerCase();
    for (const forbidden of FORBIDDEN_CSS_PATTERNS) {
      if (lower.includes(forbidden)) {
        return { ok: false, error: `Rejected unsafe CSS token '${key}': contains '${forbidden}'` };
      }
    }
  }

  return { ok: true, theme: candidate as EchoThemeV2 };
}

/**
 * Converts a dot/camel token key (e.g. `surface.bgPrimary`) to `--echo-surface-bg-primary`.
 */
export function tokenKeyToCssVar(key: string): string {
  const kebab = key
    .replace(/\./g, "-")
    .replace(/([a-z0-9])([A-Z])/g, "$1-$2")
    .toLowerCase();
  return `--echo-${kebab}`;
}

/**
 * Injects `.echotheme.json` tokens directly into `document.documentElement` CSS Custom Properties
 * for instant zero-React-rerender theme hot-switching.
 */
export function applyEchoTheme(theme: EchoThemeV2, target?: HTMLElement): void {
  const root = target ?? (typeof document !== "undefined" ? document.documentElement : null);
  if (!root) return;

  root.dataset.echoAppearance = theme.appearance;
  for (const [key, val] of Object.entries(theme.tokens)) {
    const cssVar = tokenKeyToCssVar(key);
    const cssVal = typeof val === "number" ? `${val}px` : val;
    root.style.setProperty(cssVar, cssVal);
  }
}
