# ECHO — ECHO Ciphers Hidden Ouroboros (v2.1)

**ECHO** 是一款去中心化、抗量子、跨平台的端到端加密即时通讯软件，遵循 **GPL-3.0-or-later** 开源协议。

---

## 一图了解 ECHO

```mermaid
flowchart LR
    subgraph Device["你的设备"]
        UI["Flutter 界面<br/>(不持有任何秘密)"] <--> Core["Rust 核心<br/>抗量子加密 / 加密数据库 / 自适应组网"]
    end
    Core <-->|"直连 / 网状多跳 / 树状分发"| Peers["好友与群成员设备"]
    Core <-->|"注册验证 / 打洞协调 / 离线信箱"| Node["echo-server 节点<br/>SQLite 或 MariaDB + Redis"]
```

## 核心特性

- **纯 Flutter 跨平台客户端**（v2.1，已彻底弃用旧 WebView/Tauri 客户端）：Impeller 自绘界面 + `flutter_miuix` HyperOS 风格组件，经 `flutter_rust_bridge` 同进程直连 Rust 核心；Dart 层不持有任何密钥或令牌。
- **多选题式自由组合加密**（v2.1）：在 **KEM 密钥协商、数字签名、对称 AEAD、密钥派生 KDF** 四个维度中，均可像做多选题一样**任意勾选 $1 \sim N$ 种算法**（$N$ 路并联 KEM 锁、全票通过多签、多层洋葱套娃 AEAD、链式混合 KDF），预设仅作为快捷打勾模板；单聊支持多路 **PQXDH + SPQR 棘轮**，群聊支持 **PQ-MLS**。
- **零知识多设备账号**：`uid@node_host` 联邦 ID、**OPAQUE** 零知识口令认证、24 词助记词恢复、扫码授权新设备并直传历史、远程吊销。
- **服务端持久化双档**（v2.1）：个人 / 小团队用 **SQLite** 单文件零运维；社区 / 机构用 **MariaDB + Redis** 多实例横向扩展。数据库中不存在明文密码、可爆破口令哈希、明文邮箱或聊天内容。
- **自适应覆盖网路由**（v2.1）：借鉴以太网交换 + IP 路由的分层思想，按网络环境自动选择 **直连 / 网状多跳 / 树状 / 网树混合** 拓扑；NAT 打洞、心跳保活、四档电源协作策略、Sealed-Sender 幂等离线信箱兜底。
- **原生动态库安全隔离**：`libecho_bridge` 入口 + 3 个常驻库（`libecho_crypto` / `libecho_storage` / `libecho_net`）+ 2 个懒加载库（`libecho_av` / `libecho_wasm_runtime`），私钥永不离开加密库地址空间。
- **类 Telegram 体验与扩展生态**：多账号、会话文件夹、虚拟化气泡流、本地密文全文检索、`.echotheme.json` 主题热切换、`wasmtime` WIT 沙箱模组。

---

## 平台支持计划

| 操作系统 | 状态 | 说明 |
| :--- | :--- | :--- |
| **Linux** | 支持 | Flutter Linux 桌面 + 原生 `.so` |
| **Windows** | 支持 | Flutter Windows 桌面 + 原生 `.dll` |
| **Android** | 支持 | Flutter Android + 前台保活服务 / 相机扫码 / 生物识别 |
| macOS / iOS | v2.2 候选 | Flutter 架构已具备条件，按社区需求评估 |

---

## 文档导航

| 文档 | 适合谁 | 内容 |
| :--- | :--- | :--- |
| **[总体架构与实施计划](./Documents/PLAN.md)** | 所有人（从这里开始） | 阅读导览与术语表、Flutter 客户端与旧端清退、四维多选自由加密、账号与注册、服务端双档持久化、自适应组网、工作包 `WP-7 ~ WP-11` |
| **[开发手册与工程规范](./Documents/DEVELOPMENT.md)** | 开发者 / AI Agent | 环境搭建、目录与依赖、开发工作流、C-ABI 铁律、构建测试命令 |
| **[部署与跨平台打包指南](./Documents/DEPLOYMENT.md)** | 运维 / 节点管理员 | SQLite 与 MariaDB + Redis 部署、迁移、公益引导节点、Flutter 三平台打包 |
| **[通信协议与组网路由规范](./Documents/CPHelp.md)** | 网络 / 协议开发 | `EchoFrameV2`、四维多选加密组合器与分项握手、认证消息、打洞与心跳、Mesh / Tree / Hybrid 路由协议、离线信箱 |
| **[主题包与 WASM 模组指南](./Documents/ThemePackageHelp.md)** | 主题作者 / 模组开发者 | `.echotheme.json` Token 与 Flutter 映射、WIT 沙箱、卡片 Widget 白名单 |

---

## 快速开始（开发者）

```bash
# 1. Rust Workspace 检查与基础测试
cargo check --workspace
cargo test -p echo-ffi-abi -p echo-proto
cargo clippy --workspace --all-targets -- -D warnings
cargo deny check

# 2. Flutter 客户端 (Mock 模式, 无需编译 Rust)
cd apps/echo_flutter
flutter pub get
flutter run -d linux --dart-define=ECHO_API=mock

# 3. 本地运行服务端 (SQLite 档)
cargo run --release -p echo-server -- --bind 127.0.0.1:7443
```

---

## 开源协议

本项目基于 [GNU General Public License v3.0 or later](./LICENSE) 发布。
