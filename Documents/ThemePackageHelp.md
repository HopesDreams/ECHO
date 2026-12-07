# ECHO v2 主题包（`.echotheme.json`）与 WASM 模组开发指南

本文档替代旧版强绑定 Qt QML 控件 `id` 的 XML 主题规范，定义 **ECHO v2** 的声明式语义化主题包格式与基于 `wasmtime` 组件模型（WIT）的权限沙箱模组开发规范。

---

## 1. 声明式主题包 v2（`.echotheme.json`）

### 1.1 设计原则
- **零代码、零 React 重渲染**：主题包仅包含声明式语义 Token，客户端加载时直接将 Token 注入根元素 CSS Custom Properties（`--echo-*`），瞬间完成日/夜与自定义主题热切换。
- **聊天内一键预览**：用户可在聊天窗口中直接发送 `.echotheme.json` 文件，接收方点击即可实时预览并一键应用，无需重启客户端。
- **安全校验**：主题解析器严格校验 JSON Schema 与合法 CSS 色彩/渐变语法，拒绝任何 `url(...)` 外链请求、`expression(...)` 或脚本注入。

### 1.2 最小合法主题包示例

```json
{
  "$schema": "https://echo.dev/schemas/echotheme-v2.json",
  "schemaVersion": 2,
  "id": "org.echo.midnight-ouroboros",
  "name": "Midnight Ouroboros",
  "author": "ECHO Community",
  "appearance": "dark",
  "tokens": {
    "surface.bgPrimary": "#0e1621",
    "surface.bgSidebar": "#17212b",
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
    "border.subtle": "rgba(255, 255, 255, 0.08)"
  }
}
```

### 1.3 常用语义 Token 命名空间
| 命名空间 | 用途 | 映射 CSS 变量示例 |
| :--- | :--- | :--- |
| `surface.*` | 页面底色、侧边栏、浮层卡片、毛玻璃模糊度 | `--echo-surface-bg-primary` |
| `text.*` | 主文字、次要时间戳、禁用态文字 | `--echo-text-primary` |
| `accent.*` | 主交互色、PQC 安全徽章色、告警/降级红 | `--echo-accent-pqc-badge` |
| `bubble.*` | 收发气泡背景（纯色或安全渐变）、圆角与阴影 | `--echo-bubble-outgoing-bg` |
| `border.*` | 分割线与焦点边框 | `--echo-border-subtle` |

---

## 2. WASM 权限沙箱模组（`libecho_wasm_runtime`）

### 2.1 架构与安全隔离边界
- **按需懒加载**：零模组用户完全不加载 `libecho_wasm_runtime`（节省 10MB+ 运行时开销）；首次启用模组时由 `DynamicLibLoader` 校验 `BLAKE3` 哈希后加载。
- **物理隔离私钥与网络**：WASM 模组运行于 `wasmtime` 线性内存沙箱中，**永不接触** `libecho_crypto` 私钥、SQLCipher 原始数据库或未授权的外网 Socket。
- **资源硬配额**：每次模组调用均受 **CPU Fuel 燃料计数** 与 **线性内存上限（默认 `16 MiB`）** 约束，超时或超限立即终止实例并返回 `EchoStatus::ErrQuotaExceeded`，不拖垮主界面。

### 2.2 模组清单 `echo-mod.toml`

每个模组包（`.echomod` 压缩归档）根目录必须包含 `echo-mod.toml` 与编译后的 `.wasm` 组件：

```toml
[mod]
id = "org.echo.mod.poll"
name = "Encrypted Poll"
version = "0.1.0"
abi_version = 2
entry = "poll_mod.wasm"

[limits]
max_memory_mib = 8
fuel_per_invocation = 500_000

[permissions]
# 细粒度最小权限声明；安装或提权需经 Rust 原生层二次确认门禁
slash_commands = ["/poll"]
custom_card_types = ["org.echo.card.poll.v1"]
composer_transform = false
read_current_conversation_metadata = false
```

### 2.3 WIT 接口能力概览（规划于 `WP-6`）

```wit
package echo:mod@2.0.0;

interface host {
    log: func(level: u8, message: string);
    now-ms: func() -> u64;
}

interface guest {
    /// 处理已声明的斜杠命令（如 /poll "晚餐吃什么" "火锅" "烧烤"）
    on-slash-command: func(cmd: string, args: string) -> result<string, string>;

    /// 将自定义结构化卡片载荷转换为前端声明式 UI Schema JSON
    render-card: func(card-type: string, payload-json: string) -> result<string, string>;
}

world echo-mod-world {
    import host;
    export guest;
}
```

### 2.4 模组开发与审核约束
1. 模组必须为纯确定性或仅使用宿主 `host` 接口提供的受限能力，禁止依赖非标准 WASI 网络/文件系统权限。
2. 模组返回的卡片渲染结果必须是受白名单约束的声明式 JSON 组件树，前端禁止使用 `dangerouslySetInnerHTML` 渲染模组输出。
3. 社区分发模组建议使用开发者密钥签名，用户在安装与提权时需通过客户端原生确认弹窗（Presence Challenge）显式授权。
