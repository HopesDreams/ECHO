# ECHO v2 全栈架构重构与实施计划

## 目标概述

当前 `ECHO` 仓库（已归档至 `legacy-qt` 分支）处于基于 C++17 / Qt6 QML 的早期原型阶段（仅实现语言切换、注册与登录请求页面，尚无聊天主界面与服务端工程），并在密码学、网络协议与账号体系上存在以下核心瓶颈：

1. **密码学缺陷**：旧版登录与注册逻辑将明文密码自身作为 Argon2id 的 Salt，并将哈希值直接作为登录凭据在裸 TCP 上传输；随机数盐生成使用非密码学安全随机数生成器，且无端到端加密（E2EE）、前向安全棘轮与抗量子能力。
2. **协议与传输局限**：旧版 TCP 客户端采用 `0xEC 0xCE` 字节转义的定界裸 TCP 帧与扁平键值 JSON，缺乏传输层加密、多路复用、P2P NAT 打洞与大文件流式分片能力。
3. **账号与多设备缺失**：旧版 SQLite `users` 表仅以 `uid` 为单一主键（跨节点会冲突），缺少 `device_id` 设备级子密钥、会话令牌持久化、跨设备扫码配对及多端消息同步。
4. **界面与扩展性受限**：旧版 XML 主题系统强绑定底层 QML 控件 `id`，难以支撑类 Telegram 复杂度的高帧率消息流、会话文件夹、媒体预览与安全模组扩展。

本次重构将以 **Rust 核心/服务端 + Tauri 2.0 + React 19 / TypeScript** 技术栈在同一 Monorepo 内重建 **ECHO v2**，首发覆盖 **Linux、Windows 与 Android**，实现：
- **类 Telegram 现代化响应式界面**（多账号切换、会话文件夹 Folders、虚拟化消息气泡流、媒体画廊、置顶归档、本地密文全文检索与声明式语义主题热加载）；
- **可插拔抗量子混合加密引擎（Hybrid PQC）**（支持“预设档位 + 高级原语自由混搭”，涵盖经典+抗量子混合 KEM、双重签名、单/双层串联 AEAD、单聊 PQXDH + SPQR 三重棘轮、群聊 PQ-MLS）；
- **零知识多设备账号体系**（OPAQUE 零知识口令认证、旧设备扫码一键授权新设备并 P2P 同步历史消息、24 词恢复助记词、类 Telegram 在线设备管理与远程吊销）；
- **P2P 直连优先 + 节点寻址/中继/离线信箱兜底**（基于 QUIC 的 NAT 打洞直连、分片断点续传加密文件、端到端加密实时音视频通话，以及 WASM 权限沙箱模组系统）。

---

## 总体架构设计

### 1. Monorepo 分层拓扑

密码学原语、私钥内存管理（`Zeroizing<T>`）、SQLCipher 密文存储、QUIC P2P 网络栈与 WASM 模组宿主 **100% 运行于 Rust 原生层**；前端 React/TypeScript 仅作为纯视图与交互状态层，通过 Tauri v2 类型安全 IPC 通道（Command + Binary Channel）订阅视图模型，**任何根私钥、设备私钥与棘轮状态永不暴露给前端 JS 上下文或 WASM 模组线性内存**。

```mermaid
flowchart TB
    subgraph ClientApp["apps/echo-client (Linux / Windows / Android)"]
        UI["React 19 + TypeScript UI (Telegram-like Layout & Theme Engine)"]
        TauriBridge["src-tauri (Tauri v2 IPC Commands & Event Channels)"]
        UI <--> TauriBridge
    end

    subgraph RustCore["Rust Workspace Crates"]
        Core["echo-core (Multi-Account, Session Sync, Chat/Call/File Orchestrator)"]
        Crypto["echo-crypto (Hybrid PQC Combiner, OPAQUE, PQXDH/SPQR, PQ-MLS)"]
        Net["echo-net (QUIC P2P Hole-Punching, Relay Client, WebRTC/SFrame Media)"]
        Storage["echo-storage (SQLCipher Vault, FTS5 Encrypted Search, Chunk Store)"]
        WasmHost["echo-wasm-host (Wasmtime WIT Capability Sandbox)"]
        Proto["echo-proto (Wire Envelopes, Protobuf/CBOR Schemas, Zstd/LZ4)"]
    end

    subgraph NodeServer["crates/echo-server (Self-Hosted / Federated Node)"]
        SrvAuth["OPAQUE Auth & Device Cert Registry"]
        SrvDir["PreKey Bundle Directory & S2S Federation"]
        SrvRelay["QUIC Signaling, STUN/Hole-Punch Coordinator & Relay Fallback"]
        SrvBox["Encrypted Offline Mailbox & Ephemeral Chunk Cache"]
    end

    TauriBridge --> Core
    Core --> Crypto
    Core --> Net
    Core --> Storage
    Core --> WasmHost
    Net --> Proto
    Crypto --> Proto
    Net <-->|"1. QUIC P2P Direct (Preferred)"| PeerNet["Remote Peer echo-net"]
    Net <-->|"2. Signaling / Offline / Relay Fallback"| SrvRelay
    SrvRelay --- SrvAuth
    SrvRelay --- SrvDir
    SrvRelay --- SrvBox
```

---

### 2. 可插拔抗量子加密混搭策略（`echo-crypto`）

#### 2.1 双模式策略模型（预设档位 + 高级自由混搭）
系统将加密策略抽象为可序列化、带版本标识的 `CryptoSuitePolicy`，既支持全局默认配置，也支持**按单聊/群聊会话单独指定或动态重协商升级**：

| 模式 | 策略名称 / 维度 | KEM 密钥封装混搭 | 数字签名混搭 | 对称加密 AEAD | KDF / 哈希 | 定位说明 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **预设** | `Echo-Balanced`（默认） | `X25519 + ML-KEM-768` | `Ed25519 + ML-DSA-65` | `XChaCha20-Poly1305` | `HKDF-BLAKE3` | 兼顾 NIST 标准抗量子安全与移动端低带宽 |
| **预设** | `Echo-Fortress`（高强） | `X448 + ML-KEM-1024` | `Ed448 + ML-DSA-87` | `AES-256-GCM ∘ XChaCha20-Poly1305` | `HKDF-SHA3-512` | NIST Level 5 强度 + 异构双层串联对称加密 |
| **预设** | `Echo-Heterogeneous`（异构保守） | `X25519 + HQC-192 / Classic-McEliece` | `Ed25519 + SLH-DSA-SHAKE-192f` | `AES-256-GCM ∘ XChaCha20-Poly1305` | `SHAKE256` | 规避单一格密码（Lattice）数学假设，混搭编码密码与无状态哈希签名 |
| **预设** | `Echo-Compact`（弱网极速） | `X25519 + ML-KEM-512` | `Ed25519 + ML-DSA-44` | `ChaCha20-Poly1305` | `HKDF-BLAKE3` | 针对高丢包窄带网络优化握手包体积 |
| **自定义** | `CustomMixSpec` | 经典（`X25519`/`X448`） + 1~2 种 PQC KEM（`ML-KEM`/`FrodoKEM`/`HQC`/`McEliece`） | 经典（`Ed25519`/`Ed448`） + PQC（`ML-DSA`/`SLH-DSA`） | 单算法或 `AES-256-GCM` + `XChaCha20-Poly1305` 双层串联 | `BLAKE3` / `SHA3-512` / `SHAKE256` | 高级面板自由勾选组合，握手阶段自动校验双方能力交集 |

#### 2.2 密码学混搭组合器（Cryptographic Combiners）安全构造
- **IND-CCA2 混合 KEM 组合器**：同时绑定各算法的共享密钥（`ss`）、密文（`ct`）与接收方公钥（`pk`）及上下文协议标签，只要任一算法未被攻破即保持不可区分性：
  ```text
  ss_hybrid = KDF(
      label = "ECHO-v2-KEM-COMBINER",
      ikm   = len_prefix(ss_classical) || len_prefix(ss_pq_1) || [len_prefix(ss_pq_2)],
      info  = policy_hash || ct_classical || pk_classical || ct_pq_1 || pk_pq_1 || [ct_pq_2 || pk_pq_2]
  )
  ```
- **EUF-CMA 双重签名组合器**：签名对统一附加上下文域分离前缀 `ECHO-v2-SIG || policy_hash || context_tag || message_digest`，验证端**强制要求 `verify_classical(sig_c) && verify_pq(sig_pq)` 同时通过**，严禁降级单验。
- **双层串联 AEAD（Cascaded AEAD）**：由会话消息密钥经 HKDF 派生两组完全独立的 `(K_inner, N_inner)` 与 `(K_outer, N_outer)`，内层执行 `XChaCha20-Poly1305` 加密并绑定完整头部 AAD，外层再套封 `AES-256-GCM`。
- **单聊 PQXDH + SPQR 三重棘轮**：
  - 首次异步会话建立采用 **混合 PQXDH**（消费对方节点目录中的签名混合 PreKey 与一次性混合 One-Time PreKey，即使对方离线也能立即发送首条抗量子前向安全消息）；
  - 会话建立后运行 **三重棘轮**：每条消息推进对称哈希棘轮（Symmetric Chain Ratchet），每次往返推进经典 DH 棘轮，并按步长/分片推进 **抗量子 KEM 编织棘轮（PQ-KEM Ratchet）**（支持将较大体积的 McEliece/FrodoKEM 密文自动分片捎带，避免阻塞普通短文本消息），实现抗量子级的前向安全（FS）与妥协后自愈（PCS）。
- **群聊端到端加密**：基于 **MLS（RFC 9420，`openmls` 扩展混合抗量子 CipherSuite）** 管理群成员树（TreeKEM），成员进出时以 $O(\log N)$ 开销刷新群组时代密钥（Epoch Secret），超大频道可选混合签名保护的 `Sender Keys` 高吞吐模式。

---

### 3. 账号、零知识登录与多设备同步架构

#### 3.1 账号标识与三级密钥树
- **全局联邦账号 ID**：采用 `uid@node_host`（如 `8f3k9a2m@echo.example.org`）作为全局唯一账号主键，彻底修复旧版跨节点同 `uid` 主键冲突问题；客户端支持**多账号同时在线与侧边栏一键切换**。
- **三级密钥层级**：
  1. **账号根身份密钥对（`AccountRootKey`）**：混合签名密钥对（`Ed25519 + ML-DSA`），仅用于签发与吊销名下设备的 `DeviceCertificate` 以及跨用户身份安全码交叉验证。
  2. **零知识恢复金库密钥（`VaultMasterKey`）**：由用户主密码结合 **24 词 BIP-39 恢复助记词** 经 `Argon2id (m=64MiB, t=3, p=4)` + 随机 CSPRNG Salt 派生，用于在本地加密 `AccountRootKey` 后将密文备份包托管至节点（节点仅见不可解随机密文）。
  3. **设备专属密钥簇（`DeviceKeyBundle`）**：每台登录设备（Linux PC / Windows PC / Android 手机）拥有独立 `device_id (UUIDv7)`、设备混合签名密钥、设备混合 PreKey 池及传输证书，由 `AccountRootKey` 签名背书。

#### 3.2 三种安全认证与新设备接入流程

```mermaid
sequenceDiagram
    autonumber
    actor User as 用户
    participant NewDev as 新设备 (D_new)
    participant OldDev as 已登录设备 (D_old)
    participant Server as 归属节点 (echo-server)

    rect rgb(35, 45, 60)
    Note over User,Server: 场景 A：日常新设备扫码一键接入（推荐，零密码输入 + 历史直传）
    NewDev->>Server: 请求临时配对通道，上传临时混合公钥 pk_eph
    NewDev->>User: 渲染动态二维码 (含 node, pair_id, H(pk_eph))
    User->>OldDev: 使用手机或已登录端扫描二维码
    OldDev->>NewDev: 经 P2P QUIC (或节点中继) 完成 X25519+ML-KEM-768 握手并核对 4 位表情/SAS 码
    OldDev->>OldDev: 使用 AccountRootKey 为 D_new 签发 DeviceCertificate
    OldDev->>NewDev: 加密传输受限 AccountRootKey 副本、联系人信任表与压缩历史消息流
    NewDev->>Server: 提交已签名的 DeviceCertificate 与设备 PreKey 池，激活独立设备会话令牌
    end

    rect rgb(45, 40, 55)
    Note over User,Server: 场景 B：所有旧设备均离线/遗失时恢复登录
    User->>NewDev: 输入账号 + 密码 + 24 词恢复助记词
    NewDev->>Server: 执行 OPAQUE (RFC 9807) 零知识口令握手 (密码永不出本地)
    Server-->>NewDev: 验证通过，下发 EncryptedRootKeyBackup
    NewDev->>NewDev: 用密码 + 助记词本地解密恢复 AccountRootKey，签发新 DeviceCertificate
    NewDev->>Server: 注册新设备并可选批量签发旧丢失设备的吊销证书 (RevocationCert)
    end
```

- **零留存邮箱防刷验证（可选开启）**：延续 ECHO 原设计中“服务端与客户端均不记录用户邮箱”的理念——若自建节点管理员开启注册邮箱验证，服务端仅在内存中维护 5 分钟 TTL 的 `HMAC-SHA256(ephemeral_boot_secret, canonical_email) -> otp_hash`，验证通过签发一次性匿名盲化注册凭据后立即销毁内存记录，数据库零落盘。
- **多设备端到端同步（Sesame 多端扇出 + 自同步日志）**：
  - 当 `Alice@Android` 向 `Bob` 发送消息时，`echo-core` 自动针对 `Bob` 的所有有效设备及 `Alice` 自己的其他在线/离线设备（如 `Alice@Linux`）进行会话扇出加密；
  - 已读游标、会话置顶、自定义文件夹（Folders）、草稿与本地联系人备注通过加密增量操作日志（`EncryptedSyncOpLog`）在名下多设备间实时同步；
  - 内置类 Telegram **“收藏夹 / 已保存消息（Saved Messages）”**，支持在电脑与手机之间直接 P2P 加密互传文件与剪贴板笔记。
- **设备会话管理面板**：展示所有活跃设备的名称、系统平台、连接模式（P2P / 中继）、首次接入时间、混合密钥指纹，支持**一键踢出单台设备**（发布 `AccountRootKey` 签名的 `DeviceRevocationCert`，使其他联系人和群聊立即停止向该被踢设备加密消息）及“闲置 N 天自动注销设备”。

---

### 4. P2P 直连优先网络、二进制协议与富媒体功能

- **传输层与协议帧 v2（替代旧版 `0xEC 0xCE` 裸 TCP）**：
  - 主传输层采用 **QUIC（基于 `quinn` / TLS 1.3）**，天生具备多路复用无队头阻塞（大文件分片与文字聊天并行不卡顿）、连接迁移（Android 切换 Wi-Fi / 移动网络不断连）；在 UDP 受阻企业网络自动回退至 **TLS 1.3 WebSocket / TCP**。
  - 二进制帧 `EchoFrameV2`：`Magic(2B: 0xEC 0x4F) | Version(1B: 0x02) | Flags(1B: 压缩算法 Zstd/LZ4/None + 分片标志) | StreamType(1B: Control/Chat/Sync/FileChunk/CallSignaling) | PayloadLen(4B BigEndian) | Protobuf Envelope`。
- **P2P 优先打洞 + 节点中继与离线兜底**：
  1. **在线会话**：客户端通过节点交换加密的候选地址（STUN 反射地址 + 局域网直连地址 + IPv6 地址），发起并发 QUIC UDP 打洞（Hole Punching）；局域网内设备更支持零外网流量的高速直传。
  2. **打洞失败兜底**：对称型 NAT 无法穿透时，无缝平滑降级至归属节点的零知识加密中继流（Relay Stream），服务端仅根据路由盲令牌转发密文帧。
  3. **隐私保护开关（IP-Shield）**：在设置与单聊面板提供“对非好友隐藏真实 IP / 强制走节点中继”开关，兼顾 P2P 高速直连与高敏场景下的 IP 隐私。
  4. **离线投递**：对端设备全部离线时，密文包自动投递至对端归属节点的**加密离线信箱（Offline Encrypted Mailbox）**，设备上线后按序拉取并确认销毁。
- **分片加密文件传输与媒体预览**：
  - 大文件与高清原图按 `1 MiB` 切片，使用随机文件密钥计算 **BLAKE3 默克尔树（Merkle Tree）** 逐块 AEAD 加密，支持边下边播、断点续传与秒传去重校验；图片消息附带加密极小 `ThumbHash` 预览图。
- **消息交互增强**：支持引用回复（Reply）、多次编辑（保留本地加密编辑历史标记）、双向撤回（SignedTombstone）、表情回应（Reactions）以及**阅后即焚（Disappearing Messages）**（客户端阅读后启动倒计时，到期触发 SQLCipher 扇区安全覆写清理）。
- **端到端加密实时语音/视频通话**：基于 P2P WebRTC / QUIC Media 通道，使用双方混合抗量子会话导出的 `SFrame` 帧级端到端媒体密钥加密音频（Opus）与视频（VP9/AV1）流，并在通话界面顶部展示 **类 Telegram 4 枚 Emoji 通话安全校验码**。

---

### 5. 类 Telegram 界面架构、语义化主题包与 WASM 模组系统

- **桌面端（Linux / Windows）自适应三栏+抽屉布局**：
  - **最左侧窄导航栏 + 侧滑抽屉**：多账号头像状态切换、会话分组文件夹（`全部`、`未读`、`私聊`、`群组` 及自定义规则文件夹）、收藏夹、归档会话、模组中心、设备管理与日夜主题快速切换。
  - **左二会话列表栏**：本地 SQLCipher FTS5 密文全文搜索框、置顶会话区、基于 `@tanstack/react-virtual` 的高帧率虚拟滚动会话项（显示未读角标、发送状态双勾、草稿、P2P 直连闪电图标）。
  - **右侧主聊天舞台**：顶部栏显示会话对象、实时链路状态（`P2P 直连` / `节点中继`）与**当前生效的抗量子混搭套件徽章**（点击可查看详细算法并随时发起混合策略切换重协商）；中部为聚合气泡流、代码块高亮、语音波形条与图片灯箱；底部为富文本输入框、拖拽分片传文件与斜杠模组命令面板。
  - **可折叠右侧详情栏**：混合密钥安全指纹与扫码当面核验、本会话专属抗量子混搭策略配置、阅后即焚定时、共享媒体/文件/链接分类视图。
- **Android 移动端自适应体验**：共用同一套核心组件与状态层，在小屏断点自动切换为单栏手势推拉路由（边缘右滑返回会话列表）、底部安全区适配、相机扫码接入与后台前台保活服务通知。
- **声明式主题包 v2（`.echotheme.json`）**：取代旧版脆弱的控件名 XML 映射，基于语义化色彩/圆角/毛玻璃/聊天气泡渐变 Token 与 CSS 变量实时注入，支持在聊天窗中直接点击好友分享的 `.echotheme.json` 一键预览与热切换。
- **WASM 权限沙箱模组（`echo-wasm-host`）**：基于 `wasmtime` 组件模型（WIT 接口），模组通过 `echo-mod.toml` 声明细粒度权限（如注册 `/poll`、`/calc` 斜杠命令、自定义结构化消息卡片渲染器、输入框文本转换），运行于受 CPU Fuel 与内存配额限制的沙箱内，物理隔离私钥与未授权网络访问。

---

## 模块拆分与目录规划

```text
ECHO/
├── Cargo.toml                     # Rust Workspace 根配置
├── pnpm-workspace.yaml            # 前端 Workspace 配置
├── Documents/
│   ├── PLAN.md                    # 本架构与实施路线图文档
│   ├── CPHelp.md                  # Wire Protocol v2 与抗量子握手规范
│   └── ThemePackageHelp.md        # .echotheme.json 与 WASM 模组开发规范
├── crates/
│   ├── echo-proto/                # 二进制协议帧、Protobuf/CBOR 模型、Zstd/LZ4 压缩
│   ├── echo-crypto/               # 抗量子混搭组合器、OPAQUE、PQXDH/SPQR、PQ-MLS
│   ├── echo-storage/              # 多账号隔离 SQLCipher 密文库、FTS5 检索、加密分片池
│   ├── echo-net/                  # QUIC P2P 打洞、节点中继回退、SFrame 实时音视频流
│   ├── echo-wasm-host/            # Wasmtime 组件沙箱与细粒度权限宿主
│   ├── echo-core/                 # 客户端状态机、扫码跨设备迁移、Sesame 多端扇出同步
│   └── echo-server/               # 自建/联邦节点服务端（认证目录、打洞协调、离线信箱）
└── apps/
    └── echo-client/               # Tauri 2.0 (Linux/Windows/Android) + React 19 / TS 客户端
        ├── src/                   # 类 Telegram 界面、抗量子配置实验室、设备管理、主题引擎
        └── src-tauri/             # 原生宿主桥接、无边框窗口/托盘、移动端生命周期适配
```

---

## 分阶段实施路线图（Milestones）

```mermaid
flowchart LR
    M1["M1: Workspace 与抗量子混合密码引擎"] --> M2["M2: 节点服务端、OPAQUE 登录与多设备扫码体系"]
    M2 --> M3["M3: P2P QUIC 打洞、中继兜底与类 Telegram 单聊核心界面"]
    M3 --> M4["M4: 群聊 PQ-MLS、文件夹、分片加密文件与阅后即焚"]
    M4 --> M5["M5: 端到端加密音视频通话与 Android 移动端适配"]
    M5 --> M6["M6: WASM 沙箱模组系统、主题市场导入导出与跨平台打包"]
```

1. **M1 — 基础工程与抗量子混搭密码核心**：初始化 Rust + Tauri v2 + React/TS Monorepo，完整实现 `echo-proto`、`echo-crypto`（全预设档位 + 自由混搭组合器 + OPAQUE + PQXDH/SPQR 棘轮）与 `echo-storage`（SQLCipher 隔离库 + FTS5），通过完备密码学向量测试。
2. **M2 — 归属节点服务端与零知识多设备账号体系**：实现 `echo-server` 与 `echo-core` 账号/设备管理，跑通 OPAQUE 注册登录、零留存可选邮箱验证、24 词助记词恢复、新设备扫码跨端授权同步以及设备列表远程吊销，完成客户端认证与设备管理 UI。
3. **M3 — P2P 优先网络与类 Telegram 核心聊天界面**：落地 QUIC P2P NAT 打洞 + 节点中继/离线信箱无缝切换，完成类 Telegram 三栏主界面、多账号切换、单聊实时收发、Sesame 多设备自同步、引用/编辑/双向撤回与会话级抗量子混搭策略切换。
4. **M4 — 抗量子加密群聊、文件夹检索与分片媒体系统**：接入 `PQ-MLS` 群聊管理、自定义会话文件夹（Folders）、置顶归档、本地密文全文搜索、阅后即焚清理器，以及 1 MiB 分片 BLAKE3 校验断点续传文件与高清图片/媒体预览。
5. **M5 — 实时加密音视频通话与 Android 端适配**：实现 P2P WebRTC/QUIC + SFrame 端到端加密语音视频通话（含 4-Emoji 安全码校验），完成 Android 触摸导航、扫码相机与移动端构建适配。
6. **M6 — 语义化主题包与 WASM 模组生态收尾**：实现 `echo-wasm-host` 沙箱插件加载与示例模组、`.echotheme.json` 热加载导入导出、完善新版协议/模组/主题技术文档与 Linux/Windows/Android 打包流水线。
