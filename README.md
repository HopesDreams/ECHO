# ECHO — ECHO Ciphers Hidden Ouroboros (v2)

**ECHO** 是一款去中心化、抗量子、跨平台的端到端加密即时通讯软件，遵循 **GPL-3.0-or-later** 开源协议。

> **架构重构说明**：项目已启动 **ECHO v2** 全栈架构重构（Rust 动态库核心 + Tauri 2.0 + React 19 / TypeScript），首发覆盖 **Linux、Windows 与 Android**。早期基于 C++17 / Qt6 QML 的原型代码已完整归档至 [`legacy-qt`](../../tree/legacy-qt) 分支。

---

## 核心特性（ECHO v2）

- **可插拔抗量子混合加密（Hybrid PQC）**：内置 `Echo-Balanced` / `Echo-Fortress` / `Echo-Heterogeneous` / `Echo-Compact` 四档预设与 `CustomMixSpec` 自由混搭，覆盖混合 KEM、双重签名、单/双层串联 AEAD、单聊 **PQXDH + SPQR 三重棘轮** 与群聊 **PQ-MLS**。
- **零知识多设备账号体系**：全局联邦 ID（`uid@node_host`）、**OPAQUE (RFC 9807)** 零知识口令认证、24 词 BIP-39 助记词金库、旧设备扫码一键授权新设备并 P2P 直传历史消息，支持在线设备远程吊销。
- **P2P 直连优先 + 三层组网兜底**：基于 **QUIC (TLS 1.3)** 四级流优先级、公共 STUN、`DCUtR` 熟人互助打洞、NAT 定时保活心跳与基带对齐突发、四档用户全自主电源/Mesh 策略、群聊自适应 `Full Mesh` / `GossipSub` 与 Sealed-Sender 幂等离线信箱。
- **原生动态库安全隔离**：核心拆分为 3 个常驻动态库（`libecho_crypto`、`libecho_storage`、`libecho_net`）与 2 个按需懒加载动态库（`libecho_av`、`libecho_wasm_runtime`），私钥永不离开加密库地址空间，WebView 物理断网沙箱隔离。
- **类 Telegram 现代界面与扩展生态**：多账号切换、会话文件夹、虚拟滚动气泡流、本地 SQLCipher FTS5 密文检索、`.echotheme.json` 声明式语义主题热切换与 `wasmtime` WIT 权限沙箱模组。

---

## 平台支持计划

| 操作系统 | 支持状态 | 说明 |
| :--- | :--- | :--- |
| **Linux** | 首发支持 | Tauri 2.0 + 原生 `.so` 动态库 |
| **Windows** | 首发支持 | Tauri 2.0 + 原生 `.dll` 动态库 |
| **Android** | 首发支持 | Tauri 2.0 Android + 前台保活服务与相机扫码 |
| macOS / iOS / BSD | 暂未纳入首发 | 后续按社区贡献评估 |

---

## 文档导航

- **[总体架构重构与实施计划](./Documents/PLAN.md)** — 全栈架构、抗量子策略、组网设计、动态库分配与 `WP-0 ~ WP-6` 工作包蓝图
- **[开发手册与工程规范](./Documents/DEVELOPMENT.md)** — 环境搭建、Monorepo 目录、C-ABI 铁律、构建测试命令与安全性能红线
- **[部署与跨平台打包指南](./Documents/DEPLOYMENT.md)** — 自建节点、Docker、`--public-rendezvous` 公益引导及桌面/Android 打包指南
- **[通信协议与组网规范 (CPHelp v2)](./Documents/CPHelp.md)** — `EchoFrameV2` 帧格式、256B 填充、Hybrid PQC 握手、NAT 心跳与离线信箱规范
- **[主题包与 WASM 模组开发指南](./Documents/ThemePackageHelp.md)** — `.echotheme.json` 语义 Token 与 `wasmtime` WIT 沙箱模组清单

---

## 快速开始（开发者）

```bash
# 1. 检查 Rust Workspace 与运行 WP-0 基础契约测试
cargo check --workspace
cargo test -p echo-ffi-abi -p echo-proto
cargo clippy --workspace --all-targets -- -D warnings

# 2. 许可证与漏洞审计
cargo deny check

# 3. 前端类型检查与构建
pnpm install
pnpm --filter echo-client typecheck
pnpm --filter echo-client build
```

---

## 开源协议

本项目基于 [GNU General Public License v3.0 or later](./LICENSE) 发布。
