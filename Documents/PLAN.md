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

### 4. P2P 直连优先网络、Mesh 协作、群聊拓扑与离线信箱

#### 4.1 传输层与协议帧 v2（替代旧版 `0xEC 0xCE` 裸 TCP）
- 主传输层采用 **QUIC（基于 `quinn` / TLS 1.3）**，天生具备多路复用无队头阻塞（大文件分片与文字聊天并行不卡顿）、连接迁移（Android 切换 Wi-Fi / 移动网络不断连）；在 UDP 受阻企业网络自动回退至 **TLS 1.3 WebSocket / TCP**。
- 二进制帧 `EchoFrameV2`：`Magic(2B: 0xEC 0x4F) | Version(1B: 0x02) | Flags(1B: 压缩算法 Zstd/LZ4/None + 分片标志) | StreamType(1B: Control/Chat/Sync/FileChunk/CallSignaling) | PayloadLen(4B BigEndian) | Protobuf Envelope`。

#### 4.2 公共/公益节点打洞与在线设备 Mesh 自组网（解耦互助打洞与盲中继）
- **双层公益打洞基础设施**：
  1. **全球公共标准 STUN 节点池**：客户端内置高可用公共 STUN（如 Cloudflare STUN 等，支持用户自定义增删），零成本探测本机公网反射地址与 NAT 类型（全锥型 / 受限锥型 / 对称型 / 原生 IPv6），不接触任何账号与聊天数据。
  2. **社区公益信令引导模式（`echo-server --public-rendezvous`）**：轻量级公益部署模式，仅转发数百字节的加密打洞坐标包、不落盘任何业务数据，允许社区志愿者极低成本共建打洞协调池。
- **将“辅助打洞”与“流量中继”解耦的 Mesh 协作角色**：
  - **轻量辅助打洞牵线人（`DCUtR` Mutual-Peer Introducer —— 桌面端与手机端均可胜任）**：
    - 全程仅转发 3~5 个加密坐标与 RTT 毫秒倒计时同步小包（单次总流量仅 **`1 ~ 2 KB`**、耗时 **`< 0.5 秒`**，直连打通后立即退出）。
    - 支持**熟人连接图互助牵线**：即便手机自身也在 NAT 内网且无公网固定 IP，只要此刻已与 `A` 和 `B` 保持活跃连接（`A <-> M <-> B`），即可复用现成 QUIC 通道协助 `A` 与 `B` 并发穿透直连；仅对已建立连接的好友/同群邻居生效，配微型令牌桶防滥用（默认上限 `10 次/分钟`、单包 `<= 2 KiB`）。
  - **受限盲中继跳板（Peer `Circuit Relay v2`）**：
    - 在双端对称型 NAT（Symmetric NAT）且无 IPv6 的极端网络下，借用同群公网设备或志愿协作节点转发加密流（支持大文件多路径分片并行中继），不可用时平滑回退至归属节点中继。
- **用户全自主电源与 Mesh 协作四档策略（`MobilePowerMeshPolicy` —— 决策权完全交给用户，允许自愿牺牲续航换取常驻直连或全功能中继）**：
  | 策略档位 | 适用人群与定位 | 定时心跳保活打洞 | 辅助打洞（`1~2 KB`） | 流量盲中继与 `GossipSub` 树干 |
  | :--- | :--- | :--- | :--- | :--- |
  | `Eco`（极致省电） | 极端续航敏感用户 | 仅前台活跃会话发送，锁屏即挂起转离线信箱 | 关闭 | 关闭（纯叶子节点） |
  | `Smart`（智能均衡，默认） | 日常手机/桌面均衡体验 | 亮屏前台与插电 Wi-Fi 持续保活；电池锁屏收缩空闲心跳 | 前台活跃期默认开启（零额外基带唤醒耗电） | 桌面端按授权开启；手机仅在插电+Wi-Fi 且手动勾选时开启 |
  | `Always-On Direct`（后台常驻直连） | 追求零掉线、秒收 P2P 消息 | 申请 Android 前台常驻服务 + `WakeLock`/`WifiLock` + 电池优化白名单，**锁屏后台仍全天候按设定周期发送定时心跳死守洞口** | 全天候开启 | 关闭（避免替他人扛大流量） |
  | `Full Mesh Node`（硬核全功能节点） | 极客/备用机/去中心化共建者（允许高耗电） | 全天候高频心跳维持全网洞口与邻接表 | 全天候开启 | **完全解除移动端叶子限制**：允许担任 `GossipSub` 树干并开放 `Circuit Relay v2` 盲中继（可单独开关蜂窝流量许可与自定义限速） |
- **其余三道安全与防滥用护栏**：
  1. **零信任盲路由（Blinded Circuit Token）**：外层使用一次性盲化路由令牌隐藏通信双方真实 `uid@node`，内层始终为抗量子端到端密文，中继设备既看不到明文也无法还原身份关系。
  2. **IP 隐私护盾（IP-Shield）**：支持在全局、公开大群或单聊级别开启“对非信任联系人隐藏真实 IP / 强制走隔跳中继（公益跳板或归属节点）”。
  3. **Reservation 配额与速率限制（支持高阶自定义或取消上限）**：默认对单条匿名中继电路与全局并发设置安全速率与流量配额防御带宽滥用，同时允许具备高承载能力的用户自定义放宽或取消全局配额上限。
- **三层打洞与中继序列边界（桌面端默认不进全网公共池）**：
  1. **第 1 层 — 固定公益服务器序列（Static Public Pool）**：`7x24h` 固定公网 IP 的 `echo-server --public-rendezvous` 节点，作为全网冷启动第一引导入口。
  2. **第 2 层 — 好友与同群局部序列（Private / Group Mesh Pool —— 桌面端默认加入）**：桌面端默认仅向**已建立关系的好友与同群在线成员**暴露协作能力，全网陌生人不可枚举或探测本机家庭公网 IP。
  3. **第 3 层 — 全网公共志愿节点序列（Public DHT Super-Peer Pool —— 手动勾选 Opt-in + 自动体检准入）**：提供“公共打洞”与“公共盲中继”独立开关；用户主动勾选加入后，由 `echo-net` 执行四重保护：
     - **自动体检与稳定度门槛（Uptime Gate）**：默认自检具备公网直达能力（公网 IPv6 / IPv4 / UPnP / 全锥型 NAT）且**连续在线稳定满 `20 分钟`** 后正式广播进入公共 Kademlia DHT 序列，过滤临时开关机的抖动节点；固定常驻公网主机/服务器用户可手动勾选跳过 `20 分钟` 预热等待立即入列；
     - **家用路由器连接表保护（NAT Table Guard —— 默认安全保护，支持进阶用户一键取消上限）**：默认对普通家宽启用安全保护上限（并发 `128 ~ 256` UDP 会话槽位、打洞速率 `<= 30 次/秒` 及可调上传带宽配额），防止撑爆家用光猫 NAT 状态表；**拥有 x86 软路由、企业级网关、NAS/服务器或大上行专线能力的进阶用户，可在高级网络设置中开启 `Uncapped / Power-User Override`，自由调高或彻底取消并发连接槽位、打洞速率与中继总带宽的软件保护上限**（仅受系统 `ulimit` 文件描述符与物理带宽承载力限制）；
     - **纯内部加密帧接力（Not an Exit Node）**：仅在 ECHO 客户端之间盲转 `EchoFrameV2` 端到端密文包，**绝不解析或访问任何外部网址/第三方 IP**，杜绝被借用做外网代理出口的安全与合规风险；
     - **关机优雅摘除（Graceful Drain）**：进程退出或系统休眠前提前广播摘除信号，在 `200 ms` 内将活跃中继流无感移交备选节点。

#### 4.3 定时心跳保活打洞映射与无桌面纯移动端组网
- **定时心跳包维持 NAT 打洞映射（`HeartbeatScheduler`）**：
  - 运营商 CGNAT 与家用路由器常在 **`20 ~ 30 秒`** 静默后回收 UDP 映射表项。`echo-net` 内置定时保活心跳引擎以维持已打通的 P2P 洞口不失效：
    1. **QUIC 原生帧级保活（`PING + PADDING`）**：复用已建立的 QUIC 加密隧道发送极小保活帧（几十字节，附带轻量随机 `PADDING` 防流量指纹识别）。
    2. **自适应 NAT 超时探测 + 用户手动强制周期**：切换 Wi-Fi `SSID` 或 4G/5G 基站后，默认以安全保守间隔（蜂窝网 **`15 秒`** / Wi-Fi **`25 秒`**）起跳并可选自动探测网关真实 UDP 超时阈值以动态拉长间隔；同时在设置页开放**手动强制周期（`10s` / `15s` / `25s` / `45s` / 自定义秒数）**，用户可按网络环境与续航偏好完全自主决定。
    3. **蜂窝基带对齐批量突发（Heartbeat Coalescing）**：将本机同时维持的多个 P2P 洞口心跳强制对齐到同一时间槽（附加 `±500ms` 微抖动防全网共振）一次性突发发出，让移动基带“唤醒 1 次续命全部洞口、随后整段休眠”，在开启 `Always-On Direct` / `Full Mesh Node` 常驻保活时可降低 60%+ 基带尾态耗电。
    4. **洞口失效瞬时自愈与连接迁移**：连续 2 个心跳周期未收到 `ACK` 或本机 Wi-Fi <-> 5G 切换触发 IP 变更时，立即发起 QUIC `PATH_CHALLENGE` 连接迁移或通过现成互助邻居/引导节点后台毫秒级静默重打洞。
- **无桌面设备（100% 纯移动端）四级自适应组网链路**：
  1. **同局域网 / 热点直连**：通过本地 `mDNS` 发现同路由器或热点下的手机，零外网建立局域网高速 QUIC 直连。
  2. **4G/5G 原生公网 IPv6 并发穿透 & Wi-Fi 锥型打洞**：利用移动网络普遍分配的公网单播 IPv6 地址，经公益引导节点/归属节点同步毫秒窗口双向互发 QUIC UDP 握手包（Simultaneous Open），直接穿透运营商有状态防火墙建立手机间 1 跳直连。
  3. **协作手机互助牵线与盲中继**：借用同群/好友已连上的活跃手机执行 `DCUtR` 牵线；若遇到双端严格对称 IPv4 CGNAT 且无 IPv6，优先借用群内开启 `Full Mesh Node`（或插电 Wi-Fi 协作）的手机盲中继。
  4. **归属节点与限速公益微中继兜底**：无可用协作端时，在超时（如 `800ms`）后无感回退至归属节点 `echo-server` 盲转发或社区限速纯文字/信令公益微中继（`128 Kbps`）。

#### 4.4 群聊自适应分级连接拓扑（Full Mesh + P2P GossipSub 覆盖网）

```mermaid
flowchart LR
    subgraph SmallGroup["微型群 (<= 8 台在线设备)"]
        A1["设备 A"] <--> A2["设备 B"]
        A2 <--> A3["设备 C"]
        A1 <--> A3
    end

    subgraph LargeGroup["中大型群 (9 ~ 数千人): 自适应 P2P GossipSub / 虚拟树根"]
        S1["公网桌面端 / Full-Mesh 手机 / 节点虚拟树根"] <--> M1["移动端 1 (Leaf)"]
        S1 <--> M2["移动端 2 (Leaf)"]
        S1 <--> S2["协作节点 2"]
        S2 <--> M3["桌面端 3"]
        S2 <--> M4["移动端 4 (Leaf)"]
        M1 -.->|"懒惰摘要 Gossip 补缺"| S2
    end
```

1. **微型群（`<= 8` 台在线设备）**：在线设备两两建立 QUIC P2P `Full Mesh` 直连，1 跳最低延迟。
2. **中大型群（`9 ~ 数千人`）**：自动切换为 **`GossipSub` 稀疏局部 Mesh + 动态广播生成树**（每个在线设备仅维护 `D ≈ 6` 个邻居连接，公网可达桌面端与开启 `Full Mesh Node` 的手机优先担任高扇出树干）；PQ-MLS 加密群消息沿生成树在 `O(log N)` 跳内扇出全群，辅以懒惰消息摘要 Gossip 自动检测并向邻居补拉丢包。
3. **纯手机中大型群无桌面降级（Virtual Super-Peer）**：当群内既无桌面端也无开启 `Full Mesh Node` 的手机时，自动将归属节点的零知识群广播扇出器挂载为 `GossipSub` 的**虚拟树根（Virtual Super-Peer）**，前台活跃手机仅维持低度数（`D = 2 ~ 3`）互传，避免普通手机充当树干锁屏断流；一旦有桌面端或 `Full Mesh Node` 手机上线，自动动态卸载回 P2P Mesh 树。
4. **离线群成员兜底**：群密文与 MLS `Commit` 密钥树演进包同步写入归属节点离线信箱（及群内在线协作端短期高可用缓存池），离线设备上线后一键拉取补齐。

#### 4.5 加密离线信箱（Offline Encrypted Mailbox）：来源真实性与唯一性保证
- **消息来源真实性（两层防伪 + 隐私兼顾）**：
  1. **第 1 层 — 服务端准入层（防垃圾滥投且不泄露社交图谱）**：已建立关系的好友与群成员采用基于盲化能力的投递令牌（**Sealed Sender `DeliveryCapability` Token**，绑定子队列 `queue_id` 的一次性 HMAC/盲签名证明）。离线信箱服务端可验证“投递者持有接收方签发的合法授权”并支持按队列单独吊销泄露令牌，但**无法获知发送方真实 `uid@node`**；未建立好友关系的首条打招呼/PQXDH 握手请求进入独立配额隔离的 `StrangerRequestBox`，强制要求联邦归属节点背书或轻量客户端工作量证明（Client Puzzle PoW）限流防刷。
  2. **第 2 层 — 客户端端到端密码学验真层（零信任服务端）**：接收端绝不信任信箱服务端声称的任何元数据。首包通过 **PQXDH 握手内嵌的 `AccountRootKey` 双重签名 `DeviceCertificate`（`Ed25519 + ML-DSA`）** 验真发送者身份与设备合法性；单聊后续消息由 **SPQR 棘轮共享 AEAD 密钥 + 绑定双方设备与序号的 `AAD`** 认证（关键控制指令额外附带设备双重签名）；群聊离线消息通过 **PQ-MLS 成员树叶子节点的混合数字签名 + `MembershipTag`** 严格验真，服务端或中继节点无法伪造或冒充任何来源。
- **消息唯一性、幂等去重与防重放（三级联动防线）**：
  1. **第 1 级 — 信箱服务端内容寻址幂等去重**：每个离线信封计算确定性外层标识 `envelope_id = BLAKE3("ECHO-v2-ENV" || queue_id || outer_ciphertext)`，服务端对 `(queue_id, envelope_id)` 建立 `UNIQUE` 唯一约束；发送端弱网超时重传同一密文包时服务端幂等返回成功不重复落盘；服务端分配严格单调递增的 `mailbox_seq` 游标，仅在收到接收端认证的 `BatchAck` 后安全销毁。
  2. **第 2 级 — 棘轮单次密钥即用即焚（密码学防重放核心）**：单聊 SPQR 棘轮每条消息对应唯一的 `(pq_epoch, dh_pub, chain_index)` 派生密钥 `K_msg`，群聊 PQ-MLS `SecretTree` 对应唯一的 `(epoch, leaf_index, generation)` 一次性密钥；**密钥一旦成功解密一次即在内存中执行 `Zeroize` 清零并在滑动重放位图中标记已消费**（乱序跳过密钥窗口亦在首次消费或过期后立即擦除）。即便恶意服务端篡改外层 `envelope_id` 重新投递旧密文，也会在密码学层被 `O(1)` 确定性拒收。
  3. **第 3 级 — 客户端跨路径逻辑 ID 去重与墓碑防复活**：同一条消息可能同时经 **P2P 直连/GossipSub** 与 **离线信箱** 双路到达（或由名下其他设备自同步到达）。内层明文载荷携带绑定至 AEAD `AAD` 的全局逻辑消息 ID `msg_id (UUIDv7)`，本地 SQLCipher 强制 `UNIQUE(conversation_id, sender_uid, sender_device_id, msg_id)` 幂等合并；同时维护持久化 **`seen_msg_tombstones`（已撤回/阅后即焚墓碑环表）**，杜绝已焚毁或已撤回消息因延迟的离线/Mesh 副本到达而“复活”。

#### 4.6 分片加密文件传输、消息交互增强与端到端实时音视频
- **分片加密文件传输与媒体预览**：
  - 大文件与高清原图按 `1 MiB` 切片，使用随机文件密钥计算 **BLAKE3 默克尔树（Merkle Tree）** 逐块 AEAD 加密，支持边下边播、断点续传与秒传去重校验；图片消息附带加密极小 `ThumbHash` 预览图。
- **消息交互增强**：支持引用回复（Reply）、多次编辑（保留本地加密编辑历史标记）、双向撤回（SignedTombstone）、表情回应（Reactions）以及**阅后即焚（Disappearing Messages）**（客户端阅读后启动倒计时，到期触发 SQLCipher 扇区安全覆写清理并写入 `seen_msg_tombstones`）。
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

## 6. 动态库拆分架构与跨库 C-ABI 边界规范（Dynamic Library Allocation & FFI Contract）

为兼顾**私钥物理内存隔离**、**第三方 C 符号防污染**、**桌面/移动端冷启动瘦身**、**CPU 硬件指令集独立升级**以及**多 AI Agent 并行增量编译**，ECHO v2 客户端原生核心拆分为 **3 个启动必选常驻动态库 + 2 个按需懒加载重型动态库**（Linux / Android 编译为 `.so`，Windows 编译为 `.dll`），所有跨库调用通过零依赖的纯 C-ABI 契约库 `echo-ffi-abi` 完成。

### 6.1 动态库与编译产物职责分配矩阵

| 动态库 / 编译产物 | 对应 Crate | 产物类型与加载时机 | 核心职责边界 | 独立拆分的核心工程收益 |
| :--- | :--- | :--- | :--- | :--- |
| `echo-ffi-abi` | `crates/echo-ffi-abi` | `rlib`（编译期零逻辑头文件契约） | 定义跨库唯一允许共享的 `#[repr(C)]` 基础结构体、`EchoStatus` 错误码、世代句柄（Generational Handle）与安全释放函数签名 | 彻底斩断各动态库之间的 Rust 编译器 ABI 耦合，统一多 Agent 接口契约 |
| `libecho_crypto` (`.so`/`.dll`) | `crates/echo-crypto` | `cdylib`（启动必选加载） | 全部经典+抗量子算法（`ML-KEM`/`FrodoKEM`/`HQC`/`Classic-McEliece`/`ML-DSA`/`SLH-DSA`/`X25519`/`X448`）、Hybrid Combiner、OPAQUE、PQXDH/SPQR 棘轮、PQ-MLS 状态机与 `mlock`/`VirtualLock` 私钥安全池 | **私钥字节永不离开本动态库地址空间**（外部仅持 `u64` 不透明句柄）；支持针对 AVX2/AVX-512/ARMv8-Crypto 独立分发与专项审计 |
| `libecho_storage` (`.so`/`.dll`) | `crates/echo-storage` | `cdylib`（启动必选加载） | **私有静态编译并隐藏 `sqlcipher` + FTS5 符号**，管理多账号隔离库读写池、群体提交合并器、`seen_msg_tombstones` 与 `EncryptedChunkStore` 加密媒体块池 | 物理隐藏 `sqlite3_*` 导出符号，**彻底杜绝 Linux `webkit2gtk` 或 Android 系统自带明文 `libsqlite3.so` 符号抢占导致加密静默失效** |
| `libecho_net` (`.so`/`.dll`) | `crates/echo-net` | `cdylib`（启动必选加载） | `quinn` QUIC/TLS 1.3 传输栈、公共 STUN 池、`DCUtR` 打洞协调、`Circuit Relay v2` 桌面限流盲中继、`GossipSub` 群广播生成树、分片文件并发流调度 | 网络协议栈与 UI/存储完全解耦，便于独立压测与服务端共享底层帧传输逻辑 |
| `libecho_av` (`.so`/`.dll`) | `crates/echo-av` | `cdylib`（**首次通话时懒加载**） | WebRTC / QUIC Media 实时音视频引擎、Opus/VP9/AV1 编解码、回声消除（AEC）及 `SFrame` 媒体帧端到端加密 | **剥离重型多媒体依赖，日常文字/图片聊天冷启动提速 40%+，常驻内存节省 30~50 MB** |
| `libecho_wasm_runtime` (`.so`/`.dll`) | `crates/echo-wasm-host` | `cdylib`（**启用模组时懒加载**） | 封装 `wasmtime`（Cranelift JIT / AOT `.cwasm` 引擎）、CPU Fuel 计量、内存上限沙箱与 WIT 宿主接口 | **零模组用户完全不加载 10MB+ JIT 引擎**；受限移动端可无缝切换加载无 JIT 的 AOT 变体库 |
| `echo-core` + `src-tauri` | `crates/echo-core` & `apps/echo-client/src-tauri` | 桌面主程序 / Android JNI 主库 | 动态库完整性校验与加载器（`DynamicLibLoader`）、多账号状态机、跨库事件总线、`echo-media://` 流式协议与 Tauri 二进制 IPC 桥接 | 业务编排层强制 `#![forbid(unsafe_code)]`（仅加载器胶水层受控调用 C-ABI） |
| `echo-server` | `crates/echo-server` | 独立服务端可执行文件 `bin` | OPAQUE 服务端验证、PreKey 目录、`--public-rendezvous` 公益打洞引导、Sealed-Sender 幂等离线信箱与 S2S 联邦路由 | 零 GUI/音视频/WASM 冗余依赖，单二进制极简容器化部署 |

### 6.2 动态库加载与依赖有向无环图（严格 DAG，禁止循环依赖）

```mermaid
flowchart TB
    Host["apps/echo-client (Tauri Host / Android JNI)"] --> Core["echo-core (DynamicLibLoader + State Orchestrator)"]

    Core -->|"Startup dlopen/LoadLibraryExW"| LibCrypto["libecho_crypto.so / .dll (Private Key Enclave)"]
    Core -->|"Startup dlopen/LoadLibraryExW"| LibStorage["libecho_storage.so / .dll (Hidden-Symbol SQLCipher)"]
    Core -->|"Startup dlopen/LoadLibraryExW"| LibNet["libecho_net.so / .dll (QUIC + Mesh + GossipSub)"]
    Core -.->|"Lazy Load on First Call"| LibAV["libecho_av.so / .dll (WebRTC + SFrame)"]
    Core -.->|"Lazy Load on Mod Enable"| LibWasm["libecho_wasm_runtime.so / .dll (Wasmtime Sandbox)"]

    LibCrypto --> Abi["echo-ffi-abi (Zero-Logic C-ABI Types)"]
    LibStorage --> Abi
    LibNet --> Abi
    LibAV --> Abi
    LibWasm --> Abi
    Core --> Abi

    LibCrypto --> Proto["echo-proto (Wire Envelopes & Padding)"]
    LibNet --> Proto
    Core --> Proto
```

### 6.3 AI 生成跨动态库 FFI 代码的 5 条强制铁律

1. **严禁跨动态库使用 Rust 原生 `dylib` ABI**：所有动态库统一声明 `crate-type = ["cdylib", "rlib"]`（`rlib` 仅供单测及可选 `static-monolith` 特性编译使用），导出函数一律为 `#[no_mangle] pub unsafe extern "C" fn echo_<module>_*`，绝不跨 DLL 边界传递 `String`、`Vec<T>`、`Result<T, E>`、`Box<dyn Trait>` 或 `tokio::runtime::Handle`。
2. **分配器对称释放铁律（防 Windows 多 DLL 独立 CRT 堆崩溃）**：哪个动态库分配的堆内存，必须由该库导出的释放函数归还——所有跨库返回的可变缓冲区封装为携带 `free_fn` 指针的 `EchoOwnedBytes`，严禁宿主对其调用 `Vec::from_raw_parts`。
3. **Panic 零越界铁律（`echo_ffi_guard!`）**：跨 `extern "C"` 栈展开属于未定义行为（UB）。每个 FFI 导出入口必须用 `std::panic::catch_unwind` 包裹，将内部 Panic 统一转换为 `EchoStatus::ErrInternalPanic (-99)` 并写入线程局部错误槽。
4. **防 DLL 劫持与加载前完整性校验**：Windows 强制使用 `LoadLibraryExW(abs_path, 0, LOAD_LIBRARY_SEARCH_APPLICATION_DIR)`，Linux / Android 使用绝对路径 `dlopen(abs_path, RTLD_NOW | RTLD_LOCAL)`；加载前 `DynamicLibLoader` 必须校验动态库文件的 `BLAKE3` 哈希与构建清单一致（Release 版叠加双重签名校验）。
5. **符号隐藏与跨库无锁回调**：所有 `cdylib` 编译期默认隐藏非导出符号（Linux `-Wl,--exclude-libs,ALL` + Version Script，Windows `.def` 显式导出表），尤其确保 `libecho_storage` 零导出 `sqlite3_*` 符号；跨库异步事件通过预注册的 `extern "C" fn(ctx: *mut c_void, view: EchoByteView)` 写入无锁环形队列，严禁在持有 `Mutex` 锁期间同步回调宿主。

#### 标准跨库 C-ABI 契约模板（`crates/echo-ffi-abi/src/lib.rs`）

```rust
#![deny(unsafe_op_in_unsafe_fn)]
use core::ffi::c_void;

#[repr(i32)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EchoStatus {
    Ok = 0,
    ErrInvalidArg = -1,
    ErrInvalidHandle = -2,
    ErrCryptoVerifyFailed = -10,
    ErrReplayDetected = -11,
    ErrStorageIo = -20,
    ErrNetworkUnreachable = -30,
    ErrPermissionDenied = -40,
    ErrInternalPanic = -99,
}

/// 世代索引不透明句柄：高 32 位为 generation，低 32 位为 slot index，杜绝 ABA 与 Use-After-Free
#[repr(C)]
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct EchoHandle(pub u64);

#[repr(C)]
pub struct EchoByteView {
    pub ptr: *const u8,
    pub len: usize,
}

/// 跨 DLL 堆归属自描述缓冲区：释放时必须调用由分配方动态库填入的 free_fn
#[repr(C)]
pub struct EchoOwnedBytes {
    pub ptr: *mut u8,
    pub len: usize,
    pub cap: usize,
    pub free_fn: Option<unsafe extern "C" fn(ptr: *mut u8, len: usize, cap: usize)>,
}

pub type EchoEventCallback = unsafe extern "C" fn(user_ctx: *mut c_void, event_type: u32, payload: EchoByteView);

#[macro_export]
macro_rules! echo_ffi_guard {
    ($body:block) => {
        match ::std::panic::catch_unwind(::std::panic::AssertUnwindSafe(move || $body)) {
            Ok(status) => status,
            Err(_) => $crate::EchoStatus::ErrInternalPanic,
        }
    };
}
```

---

## 7. 性能工程保障方法与量化红线（Performance Engineering Directives）

### 7.1 量化性能红线（SLO Budgets）

| 性能维度 | 目标量化红线 | 验收验证手段 |
| :--- | :--- | :--- |
| 客户端冷启动至主界面可交互（不含懒加载库） | Linux/Windows `< 350 ms`；Android `< 600 ms` | 启动阶段 Trace 打点基准测试 |
| 单账号在线空闲常驻内存（RSS） | 原生核心层 `< 45 MB`（含 WebView `< 140 MB`） | `heaptrack` / Android Profiler 采样 |
| `Echo-Balanced` 单条混合抗量子棘轮加解密 | 均值 `< 0.5 ms`，P99 `< 2.0 ms` | `criterion` 微基准测试（Release LTO） |
| 本地 SQLCipher 批量消息入库吞吐 | `>= 25,000 msg/s`；10 万条 FTS5 搜索 `< 25 ms` | `echo-storage` 压测套件 |
| 类 Telegram 会话与气泡列表滚动帧率 | 恒定 `60 / 120 FPS`，活跃消息 DOM 节点 `< 60` | 前端 DevTools Frame Timing 校验 |

### 7.2 四大强制性能工程手段（供 AI 编码直接落地）

1. **计算与 I/O 线程池物理隔离 + 大密文抗量子棘轮摊销**：
   - `tokio` 异步工作线程只允许处理非阻塞网络 Socket 与状态机调度（单次 `Future::poll` 耗时严格 `< 200 µs`）；
   - `libecho_crypto` 内部维护固定线程数的有界计算池 `CryptoComputePool`（承载 `Argon2id`、`ML-KEM`/`McEliece`/`FrodoKEM`/`SLH-DSA` 与大块 BLAKE3 Merkle 计算）；
   - 选用 `Classic-McEliece` / `FrodoKEM` 等超大密文策略时，SPQR 抗量子棘轮启用**后台预封装与分片捎带演进（Amortized Chunked PQ-Ratchet）**，日常短文本继续走零开销对称链棘轮，不阻塞发信延迟。
2. **全链路零拷贝缓冲与 QUIC 四级流优先级**：
   - 帧编解码与网络收发统一使用 `bytes::Bytes` 引用计数切片 + 预分配 4KiB/64KiB Slab 缓冲池，消除高频消息下的堆分配抖动；
   - 单条 QUIC 连接内严格划分流权重：`P0 (实时音视频帧 / 打洞控制)` > `P1 (文本消息 / 棘轮 ACK)` > `P2 (ThumbHash 缩略图 / 多端同步 OpLog)` > `P3 (1 MiB 大文件分片)`，彻底杜绝大文件抢占文字与通话带宽；
   - 对 `< 192 Bytes` 短报文及 JPEG/PNG/WEBP/MP4/OPUS/ZIP 等高熵已压缩格式自动跳过 Zstd/LZ4 压缩。
3. **SQLCipher 读写分离、群体提交（Group Commit）与流式媒体协议**：
   - 数据库开启 `PRAGMA journal_mode = WAL; PRAGMA synchronous = NORMAL; PRAGMA temp_store = MEMORY; PRAGMA cache_size = -16000; PRAGMA cipher_page_size = 4096;`；
   - `libecho_storage` 采用 **`1 Writer + N Readers`** 连接池，写通道内置 `10 ms` 或 `200 ops` 群体提交合并器，将群聊 Gossip 洪峰与扫码历史迁移合并为单事务批量写入；
   - 媒体与文件绝不存入 SQLite `BLOB`，统一落盘至加密分片池 `EncryptedChunkStore`，由 Tauri 自定义流式协议 `echo-media://chunk/<id>` 支持 HTTP `Range` 分片解密直供前端 `<img />` / `<video />`，**严禁将大媒体转成 Base64 JSON 跨 IPC 传输**。
4. **二进制 Tauri IPC 通道与双向锚定虚拟滚动**：
   - 高频会话快照、新消息到达与分片传输进度走 `tauri::ipc::Channel` 紧凑二进制帧（`ArrayBuffer`）；
   - 前端基于 `@tanstack/react-virtual` 实现双向锚定虚拟滚动与预估算气泡高度缓存；图片先用 32 字节 `ThumbHash` 在首帧 0ms 渲染模糊色块再渐进替换；主题切换纯修改根元素 CSS Custom Properties，实现零 React 组件树重渲染。

---

## 8. 安全工程保障方法与防御纵深（Security Hardening Directives）

### 8.1 五大安全强制准则（供 AI 编码逐条兑现）

1. **私钥物理内存保护与零残留（Secret Memory Hygiene）**：
   - 所有私钥、恢复助记词熵、口令明文、棘轮链密钥与 SQLCipher 派生密钥必须包裹于 `Zeroizing<T>` / `SecretBox<T>`，显式禁止默认 `Debug` / `Display` / `Serialize` 明文输出（自定义 `Debug` 固定打印 `"[REDACTED]"`）；
   - `libecho_crypto` 初始化时在 Linux/Android 调用 `prctl(PR_SET_DUMPABLE, 0)` 禁止 Core Dump，并对长期私钥缓冲区调用 `mlock` / `VirtualLock` 锁定物理内存页，防止操作系统将私钥换出到未加密 Swap 或休眠镜像；
   - 账号登出或被远程踢出时立即清零全部内存句柄槽位，并在 SQLCipher 中开启 `PRAGMA cipher_memory_security = ON; PRAGMA secure_delete = ON;`。
2. **抗侧信道、流量填充与防降级锁定（Side-Channel & Anti-Downgrade）**：
   - 一切 MAC、HMAC、`DeliveryCapability` 盲令牌与指纹比对强制使用 `subtle::ConstantTimeEq` 恒定时间比较，禁止使用 `==` 短路比较；
   - 全局唯一熵源锁定操作系统内核 CSPRNG（`getrandom` / `OsRng`），通过 `clippy::disallowed_methods` 封禁弱随机数；
   - 所有明文在压缩后、进入 AEAD 加密前按 **`256 Bytes` 块阶梯执行 ISO/IEC 7816-4 随机边界填充**（消除报文长度流量分析侧信道，且严禁将外部攻击者可控输入与固定密钥秘密混入同一压缩上下文）；
   - 会话抗量子混搭策略若向更低安全强度变更，必须经双方设备双重签名确认，并在聊天流插入不可删除的红色安全降级告警事件。
3. **WebView 物理断网沙箱与高危 IPC 二次门禁（Airgapped Frontend）**：
   - `tauri.conf.json` 锁死 CSP：`default-src 'self' echo-media:; connect-src 'ipc:' http://ipc.localhost; script-src 'self'; object-src 'none'`——**前端渲染层无任何访问外网能力**，即使存在未知前端 XSS 缺陷也无法获取 Rust 侧私钥或外传数据；
   - 导出助记词、批准扫码新设备、降级加密策略、安装或提权 WASM 模组等高危 Tauri Command 必须携带 Rust 原生层签发的一次性用户交互确认令牌（Presence Challenge / 本地锁屏 PIN 校验）。
4. **恶畸输入防御与反资源耗尽（Anti-Bomb & Input Sanitization）**：
   - `FrameCodec` 在分配缓冲区前强制校验帧长度上限（控制包 `<= 64 KiB`，分片文件块 `<= 1.1 MiB`）；Zstd/LZ4 解压器必须显式绑定 `max_decompressed_size` 防御压缩炸弹（Zip Bomb）；
   - 接收文件名强制过滤路径穿越（`../`、`\`）、控制字符、Windows 保留设备名（`CON`/`NUL`/`PRN` 等）与 Unicode 双向控制符（`\u{202E}` RLO 后缀欺骗）；图片缩略图解码强制限制最大分辨率（`<= 64 MP`）防内存炸弹。
5. **编译期 `unsafe` 隔离与供应链静态门禁**：
   - 业务层 Crate（`echo-proto`、`echo-core`、`echo-server`）顶部强制声明 `#![forbid(unsafe_code)]`；仅 `echo-ffi-abi` 与动态库 FFI 边界/系统调用封装允许受控 `unsafe`（强制 `#![deny(unsafe_op_in_unsafe_fn)]`，且每处 `unsafe` 必写 `// SAFETY:` 不变量证明）；
   - 根目录 `Cargo.toml` 全局启用 `clippy::unwrap_used = "deny"`、`clippy::expect_used = "deny"`、`clippy::panic = "deny"`（非测试代码零 Panic），并配置 `deny.toml` 阻断不兼容 GPLv3 许可证与已知 CVE 漏洞依赖。

---

## 9. 模块目录结构与 AI 并行生产工作包（AI Production Spec）

### 9.1 目标仓库目录树

```text
ECHO/
├── Cargo.toml                     # Rust Workspace 根配置 (统一 LTO、安全 lints 与依赖版本)
├── deny.toml                      # cargo-deny 许可证 (GPLv3) 与安全漏洞审计配置
├── pnpm-workspace.yaml            # 前端 Workspace 配置
├── Documents/
│   ├── PLAN.md                    # 本总体架构与 AI 生产级工程蓝图
│   ├── CPHelp.md                  # Wire Protocol v2、Mesh 路由与抗量子握手规范
│   └── ThemePackageHelp.md        # .echotheme.json 与 WASM 模组开发规范
├── crates/
│   ├── echo-ffi-abi/              # [rlib] 零依赖 #[repr(C)] 跨动态库 ABI 类型、世代句柄与错误码契约
│   ├── echo-proto/                # [rlib] 二进制帧、Protobuf 信封、256B 填充与 Zstd/LZ4 限额压缩
│   ├── echo-crypto/               # [cdylib: libecho_crypto + rlib] 抗量子混搭引擎、mlock 私钥池、OPAQUE、SPQR、PQ-MLS
│   ├── echo-storage/              # [cdylib: libecho_storage + rlib] 隐藏符号私有 SQLCipher、群体提交、FTS5、墓碑去重、加密块池
│   ├── echo-net/                  # [cdylib: libecho_net + rlib] QUIC P2P 打洞、公共 STUN、Mesh 盲中继、GossipSub 群树
│   ├── echo-av/                   # [cdylib: libecho_av (懒加载)] WebRTC/QUIC 音视频编解码与 SFrame 帧加密引擎
│   ├── echo-wasm-host/            # [cdylib: libecho_wasm_runtime (懒加载)] Wasmtime Fuel/内存限额沙箱与 WIT 宿主
│   ├── echo-core/                 # [rlib] 客户端状态机、DynamicLibLoader 安全加载器、扫码迁移与多端同步编排
│   └── echo-server/               # [bin] 自建/联邦节点（--public-rendezvous 公益打洞、Sealed-Sender 离线信箱）
└── apps/
    └── echo-client/               # Tauri 2.0 (Linux/Windows/Android) + React 19 / TS 客户端宿主
        ├── src/                   # 类 Telegram 响应式界面、二进制 IPC 订阅层、抗量子实验室、主题引擎
        └── src-tauri/             # 桌面可执行宿主 / Android 主 JNI 库、断网 CSP 沙箱、echo-media:// 流式协议
```

### 9.2 AI 代码生成十条硬性红线（MUST / NEVER Checklist）

1. **NEVER** 在非测试生产代码中编写 `.unwrap()`、`.expect()`、`panic!()` 或 `todo!()`，所有错误必须经 `thiserror` 映射至 `EchoStatus`。
2. **NEVER** 跨动态库传递 Rust 标准库堆类型或放任 Panic 跨越 `extern "C"` 边界；所有 FFI 导出函数必用 `echo_ffi_guard!` 且遵循分配器对称释放。
3. **NEVER** 在 `libecho_crypto` 之外持久化或打印明文私钥字节；外部模块只能通过 `EchoHandle(u64)` 间接操作密钥。
4. **NEVER** 将 `echo-storage` 动态链接到系统 `libsqlite3.so`；必须私有静态编译 SQLCipher 并验证导出的 `.so`/`.dll` 零泄漏 `sqlite3_*` 符号。
5. **NEVER** 在 `tokio` 异步工作线程中同步执行 `Argon2id`、PQC 运算或阻塞 SQLite 磁盘 I/O，必须派发至对应专用计算/写入线程池。
6. **NEVER** 在前端 React/TS 层直接发起外网 `fetch`/`WebSocket` 请求，或在 `localStorage`/`IndexedDB` 存储任何密钥、会话令牌或明文聊天记录。
7. **NEVER** 使用 `==` 比对密码学摘要/MAC/盲令牌，必须使用 `subtle::ConstantTimeEq`。
8. **NEVER** 将大文件或高清媒体编码为 Base64 字符串经 Tauri JSON Command 传输，必须走 `echo-media://` 流式 Range 协议或二进制 `Channel`。
9. **NEVER** 在未校验 `max_decompressed_size` 与帧长度上限前对网络不可信数据分配内存或执行解压。
10. **MUST** 在每个工作包完成后独立通过 `cargo clippy -- -D warnings`、该工作包专属单测/集成测试及 FFI 符号隔离校验，方可进入下游集成。

### 9.3 多 AI Agent 并行生产工作包拆解（`WP-0` ~ `WP-6`）

锁定基础契约包 **`WP-0`** 后，5 个相互独立的子系统可由多个 AI Agent **零文件冲突并行生产**，再按依赖关系逐级汇合联调：

```mermaid
flowchart LR
    WP0["WP-0: Workspace + echo-ffi-abi + echo-proto"]

    WP0 --> WP1A["WP-1A: libecho_crypto (Hybrid PQC + OPAQUE + Ratchet)"]
    WP0 --> WP1B["WP-1B: libecho_storage (Hidden SQLCipher + FTS5)"]
    WP0 --> WP1C["WP-1C: libecho_net (QUIC + STUN + Mesh Relay)"]
    WP0 --> WP2A["WP-2A: echo-server (OPAQUE + Rendezvous + Mailbox)"]
    WP0 --> WP3B["WP-3B: echo-client UI Shell (Telegram Layout + Mock IPC)"]

    WP1A --> WP2B["WP-2B/3A: echo-core (DynamicLibLoader + Multi-Device + 1v1 Chat)"]
    WP1B --> WP2B
    WP1C --> WP2B
    WP2A --> WP2B
    WP3B --> WP2B

    WP2B --> WP4["WP-4: PQ-MLS + GossipSub Groups + Chunked Files"]
    WP2B --> WP5["WP-5: Lazy libecho_av (Calls) + Android Adaptation"]
    WP2B --> WP6["WP-6: Lazy libecho_wasm_runtime + Themes + Packaging"]
```

| 工作包 ID | 对应里程碑 | 目标 Crate / 动态库 | 前置依赖 | 核心生产内容（文件级归属） | 自动化验收门禁（Definition of Done） |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `WP-0` | M1 | 根目录、`echo-ffi-abi`、`echo-proto` | 无 | 初始化 Cargo/pnpm 工作区、`deny.toml`、`EchoStatus`/`EchoHandle`/`echo_ffi_guard!` 契约、`EchoFrameV2` 编解码与 256B 填充、全量 `.proto` 模型 | `cargo check --workspace && cargo test -p echo-ffi-abi -p echo-proto && cargo clippy -p echo-ffi-abi -p echo-proto -- -D warnings` |
| `WP-1A` | M1 | `echo-crypto` (`libecho_crypto`) | `WP-0` | 4 套预设档位 + `CustomMixSpec` 组合器、OPAQUE、24 词助记词金库、PQXDH/SPQR 棘轮、`mlock` 句柄池、`CryptoComputePool` 与 C-ABI 导出 | `cargo test -p echo-crypto --release && cargo build -p echo-crypto --lib`（含篡改拒验、重放拒解与基准 `< 0.8ms` 断言） |
| `WP-1B` | M1 | `echo-storage` (`libecho_storage`) | `WP-0` | 静态隐藏符号 SQLCipher、`1 Writer + N Readers` WAL 连接池、群体提交合并器、跨路径 `msg_id` 唯一索引、`seen_msg_tombstones`、FTS5、`EncryptedChunkStore` 与 C-ABI 导出 | `cargo test -p echo-storage` + Linux 校验 `nm -D target/debug/libecho_storage.so \| grep sqlite3_` 为空 |
| `WP-1C` | M3 | `echo-net` (`libecho_net`) | `WP-0` | `quinn` QUIC 4 级优先级流、`heartbeat.rs`（自适应/手动周期 NAT 定时保活心跳与基带时间槽对齐突发）、公共 STUN 池、纯移动端 IPv6 并发穿透、熟人图 `DCUtR` 互助打洞、`Circuit Relay v2` 与四档 `MobilePowerMeshPolicy`、分片文件流与 C-ABI 导出 | `cargo test -p echo-net`（含 NAT 保活时间槽合并、对称 NAT 回退盲中继及四档功耗协作策略单测） |
| `WP-2A` | M2 | `echo-server` | `WP-0`, `WP-1A` (rlib) | OPAQUE 认证服务、内存级零留存邮箱 OTP、`DeviceCertificate` 校验与吊销广播、PreKey 目录、`--public-rendezvous` 公益模式、Sealed-Sender 幂等离线信箱与 S2S 路由 | `cargo test -p echo-server`（含无令牌拒收、重复投递幂等、`BatchAck` 销毁测试） |
| `WP-3B` | M3 | `apps/echo-client/src` | `WP-0` | 类 Telegram 三栏响应式 UI、多账号抽屉、虚拟化气泡流、抗量子混搭实验室、活跃设备管理页、网络心跳与四档电源协作策略设置页、`.echotheme.json` CSS 变量引擎（基于可切换 Mock IPC Adapter） | `pnpm --filter echo-client typecheck && pnpm --filter echo-client test && pnpm --filter echo-client build` |
| `WP-2B/3A` | M2~M3 | `echo-core` & `src-tauri` | `WP-1A/B/C`, `WP-2A`, `WP-3B` | `DynamicLibLoader`（防劫持加载 + BLAKE3 校验）、扫码跨设备 P2P 历史迁移、Sesame 多端扇出、单聊实网打通、`echo-media://` 流式协议与二进制 Tauri Channel 联调 | `cargo test -p echo-core --test e2e_multidevice_p2p` + `cargo tauri build --no-bundle` |
| `WP-4` | M4 | `echo-crypto` / `echo-net` / `echo-core` / UI | `WP-2B/3A` | `PQ-MLS` 群成员树 + 自适应 Full-Mesh/`GossipSub`（含纯手机无桌面虚拟树根降级）、1 MiB BLAKE3 Merkle 分片断点续传、会话文件夹、本地 FTS5 密文检索与阅后即焚清理器 | `cargo test --workspace --test e2e_group_gossip_mls_files` |
| `WP-5` | M5 | `echo-av` (`libecho_av`) + Android | `WP-2B/3A` | 懒加载 `libecho_av`（WebRTC/QUIC Media + Opus/VP9/AV1 + `SFrame` + 4-Emoji 安全核验）、Android 触摸导航、相机扫码、前台常驻服务 / `WakeLock` / 电池优化白名单适配（支撑 `Always-On Direct` / `Full Mesh Node` 常驻保活） | `cargo test -p echo-av` + `cargo tauri android build`（验证未通话时不加载 `libecho_av`） |
| `WP-6` | M6 | `echo-wasm-host` (`libecho_wasm_runtime`) + 打包 | `WP-2B/3A` | 懒加载 `libecho_wasm_runtime`（`wasmtime` Fuel/内存配额 WIT 沙箱 + 示例斜杠模组）、主题包聊天内导入导出、新版技术文档与跨平台发布流水线 | `cargo test -p echo-wasm-host` + `cargo deny check` + `cargo clippy --workspace -- -D warnings` |
