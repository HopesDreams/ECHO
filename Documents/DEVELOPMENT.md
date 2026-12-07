# ECHO v2 开发手册与工程规范

本文档面向参与 **ECHO v2** 重构的开发者与 AI Agent，涵盖开发环境搭建、Monorepo 目录拓扑、动态库 C-ABI 边界规范、安全与性能硬性红线、并行工作包（`WP-0` ~ `WP-6`）开发流程及自动化验收门禁。

> 总体架构设计详见 [PLAN.md](./PLAN.md)；通信协议详见 [CPHelp.md](./CPHelp.md)；主题包与 WASM 模组规范详见 [ThemePackageHelp.md](./ThemePackageHelp.md)；部署与打包详见 [DEPLOYMENT.md](./DEPLOYMENT.md)。  
> 旧版 C++17 / Qt6 QML 原型代码已完整归档至 `legacy-qt` 分支。

---

## 1. 开发环境准备

### 1.1 基础工具链

| 工具 | 最低版本要求 | 用途 | 安装方式参考 |
| :--- | :--- | :--- | :--- |
| **Rust (`rustup` + `cargo`)** | `1.82+` | 核心动态库、协议层、客户端核心与服务端编译 | `curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \| sh` |
| **Node.js** | `22+` | React 19 / TypeScript 前端构建 | 系统包管理器或 `fnm` / `nvm` |
| **pnpm** | `9+` | Monorepo 前端依赖管理 | `npm install -g pnpm` |
| **cargo-deny** | `0.16+` | GPLv3 许可证兼容性与 RustSec CVE 审计 | `cargo install --locked cargo-deny` |
| **Tauri CLI v2** | `2.2+` | 桌面端与 Android 打包调试 | 已内置于 `apps/echo-client/package.json`（`pnpm --filter echo-client tauri`） |

### 1.2 平台原生依赖

- **Linux (Arch / Debian / Fedora)**：
  - C/C++ 工具链（`gcc` / `clang`、`pkg-config`、`cmake`）
  - Tauri WebKitGTK 依赖（`webkit2gtk-4.1`、`libayatana-appindicator`、`librsvg`、`openssl`）
- **Windows**：
  - Visual Studio 2022 Build Tools（MSVC C++ 工具集）与 Windows 10/11 SDK
  - OpenSSL 64-bit（供 `libecho_storage` 编译静态 SQLCipher）：可通过 `choco install openssl` 安装，并设置环境变量 `OPENSSL_DIR=C:\Program Files\OpenSSL-Win64`
  - WebView2 Runtime（Windows 11 默认内置）
- **Android（`WP-5` 阶段）**：
  - Android SDK (API 34+) 与 Android NDK (`r26+`)
  - Rust 目标：`rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android`

---

## 2. Monorepo 目录结构与依赖有向无环图

```text
ECHO/
├── Cargo.toml                     # Rust Workspace 根配置、全局安全 Lints 与 Release LTO
├── clippy.toml                    # 禁用弱 PRNG，强制使用 OS CSPRNG (getrandom / OsRng)
├── deny.toml                      # GPL-3.0-or-later 许可证与安全漏洞门禁
├── pnpm-workspace.yaml            # 前端 Workspace 配置
├── Documents/
│   ├── PLAN.md                    # 总体架构蓝图与工作包规划
│   ├── DEVELOPMENT.md             # 本文档：开发手册与工程规范
│   ├── CPHelp.md                  # Wire Protocol v2、抗量子握手、Mesh 与离线信箱规范
│   └── ThemePackageHelp.md        # .echotheme.json 主题与 WASM 模组开发规范
├── crates/
│   ├── echo-ffi-abi/              # [rlib] 零依赖 #[repr(C)] 跨动态库契约、世代句柄、echo_ffi_guard!
│   ├── echo-proto/                # [rlib] EchoFrameV2 帧、256B 填充、限额压缩、Protobuf 模型
│   ├── echo-crypto/               # [cdylib: libecho_crypto + rlib] 抗量子混搭引擎与私钥安全池
│   ├── echo-storage/              # [cdylib: libecho_storage + rlib] 隐藏符号私有 SQLCipher + 块池
│   ├── echo-net/                  # [cdylib: libecho_net + rlib] QUIC P2P 打洞、心跳、Mesh 盲中继
│   ├── echo-av/                   # [cdylib: libecho_av (懒加载)] WebRTC/QUIC 音视频 + SFrame
│   ├── echo-wasm-host/            # [cdylib: libecho_wasm_runtime (懒加载)] Wasmtime WIT 沙箱
│   ├── echo-core/                 # [rlib] 客户端状态机、DynamicLibLoader、多端同步 (#![forbid(unsafe_code)])
│   └── echo-server/               # [bin] 自建/联邦节点与 --public-rendezvous 公益引导模式
└── apps/
    └── echo-client/               # Tauri 2.0 + React 19 / TypeScript 客户端
        ├── src/                   # 类 Telegram 三栏响应式 UI、虚拟滚动、主题引擎
        └── src-tauri/             # 断网 CSP 沙箱宿主、二进制 IPC Channel、echo-media:// 流式协议
```

### 严格依赖原则（DAG）
1. 任何动态库 crate **只能依赖** `echo-ffi-abi` 与 `echo-proto`，禁止动态库之间直接互相链接（避免循环依赖与符号冲突）。
2. `echo-core` 统一编排各动态库加载与跨库事件分发；业务层 crate（`echo-proto`、`echo-core`、`echo-server`、`src-tauri`）顶部强制声明 `#![forbid(unsafe_code)]`。

---

## 3. 动态库拆分与 C-ABI 开发铁律

ECHO v2 客户端原生层拆分为 **3 个启动必选动态库**（`libecho_crypto`、`libecho_storage`、`libecho_net`）与 **2 个按需懒加载动态库**（`libecho_av`、`libecho_wasm_runtime`）。所有 FFI 接口必须遵守以下 5 条铁律：

1. **统一 C-ABI 签名**：
   - 所有动态库声明 `crate-type = ["cdylib", "rlib"]`；导出函数命名格式为 `#[no_mangle] pub unsafe extern "C" fn echo_<module>_<action>(...) -> EchoStatus`。
   - 严禁跨动态库边界传递 `String`、`Vec<T>`、`Result<T, E>`、`Box<dyn Trait>` 或 `tokio::runtime::Handle`。
2. **世代不透明句柄（`EchoHandle`）**：
   - 私钥、棘轮会话、数据库连接与传输会话严禁暴露原始指针或明文字节，统一以 `EchoHandle(u64)`（高 32 位 `generation` + 低 32 位 `slot`）引用，防止 ABA 与 Use-After-Free。
3. **分配器对称释放（`EchoOwnedBytes`）**：
   - 谁分配谁释放。动态库向宿主返回变长字节时，使用 `EchoOwnedBytes::from_vec(buf, echo_default_vec_free)`，确保在 Windows 多 CRT 堆环境下由分配方释放内存（且释放前执行 volatile 覆写清零）。
4. **Panic 零越界（`echo_ffi_guard!`）**：
   - 每个 `extern "C"` 函数体必须包裹于 `echo_ffi_guard!({ ... })` 内，将内部 Panic 转换为 `EchoStatus::ErrInternalPanic (-99)`；根目录 `Cargo.toml` Release Profile 强制保留 `panic = "unwind"`。
5. **防劫持加载与符号隐藏**：
   - Linux/Android 使用绝对路径 `dlopen(..., RTLD_NOW | RTLD_LOCAL)`，Windows 使用 `LoadLibraryExW(..., LOAD_LIBRARY_SEARCH_APPLICATION_DIR)`，加载前校验 `BLAKE3` 清单摘要及 `echo_<module>_abi_version`。
   - `libecho_storage` 必须私有静态链接 SQLCipher 并隐藏全部 `sqlite3_*` 符号（验收命令：`nm -D target/debug/libecho_storage.so | grep sqlite3_` 必须为空）。

---

## 4. 安全与性能工程硬性红线

### 4.1 代码静态门禁（已写入根 `Cargo.toml` 与 `clippy.toml`）
- **生产代码零 Panic**：全局启用 `clippy::unwrap_used = "deny"`、`clippy::expect_used = "deny"`、`clippy::panic = "deny"`、`clippy::todo = "deny"`、`clippy::unimplemented = "deny"`。所有错误必须使用 `thiserror` 显式向上传播并映射至 `EchoStatus`。
- **强随机数唯一来源**：`clippy.toml` 封禁 `rand::random` / `rand::thread_rng` / `SmallRng`，统一使用 `getrandom` / `OsRng`。
- **恒定时间比对**：所有 MAC、HMAC、`DeliveryCapability` 盲令牌与指纹比对必须使用 `subtle::ConstantTimeEq`。
- **秘密内存零残留**：私钥、助记词、口令与棘轮链密钥必须包裹在 `Zeroizing<T>` 内，禁止默认 `Debug`/`Display`/`Serialize` 输出；`libecho_crypto` 启动时在 Linux/Android 调用 `prctl(PR_SET_DUMPABLE, 0)` 并对长期密钥页执行 `mlock`/`VirtualLock`。
- **前端物理断网沙箱**：`apps/echo-client/src-tauri/tauri.conf.json` 锁死 CSP，前端 React/TS 层禁止直接发起外网 `fetch`/`WebSocket`，禁止在 `localStorage`/`IndexedDB` 落盘任何密钥、令牌或聊天明文。

### 4.2 量化性能红线（SLO Budgets）
- **冷启动可交互耗时**（不含懒加载库）：Linux/Windows `< 350 ms`，Android `< 600 ms`。
- **空闲常驻内存（RSS）**：原生核心层 `< 45 MB`（含 WebView `< 140 MB`）。
- **单条混合抗量子加解密（`Echo-Balanced`）**：均值 `< 0.5 ms`，P99 `< 2.0 ms`。
- **SQLCipher 写入与检索**：群体提交吞吐 `>= 25,000 msg/s`，10 万条 FTS5 密文检索 `< 25 ms`。
- **线程池隔离**：`tokio` I/O 线程单次 `Future::poll < 200 µs`；`Argon2id`、PQC 运算与大块 BLAKE3 计算派发至 `CryptoComputePool`，SQLite 写入走 `1 Writer + N Readers` 群体提交通道。
- **零 Base64 媒体 IPC**：媒体与文件统一落盘至加密分片池，经 `echo-media://chunk/<id>` 流式 Range 协议直供前端。

---

## 5. 常用构建、测试与验收命令

```bash
# 1. 检查整个 Rust Workspace 编译
cargo check --workspace

# 2. 运行 WP-0 基础契约与协议层测试
cargo test -p echo-ffi-abi -p echo-proto

# 3. 严格 Clippy 静态检查（零警告、零 unwrap/expect/panic）
cargo clippy --workspace --all-targets -- -D warnings

# 4. 供应链许可证（GPLv3 兼容）与 CVE 安全审计
cargo deny check

# 5. 构建指定动态库（例如 libecho_crypto / libecho_storage）
cargo build -p echo-crypto --lib
cargo build -p echo-storage --lib

# 6. 验证 libecho_storage 零泄漏 sqlite3_* 导出符号（Linux）
nm -D target/debug/libecho_storage.so | grep sqlite3_

# 7. 前端依赖安装、类型检查、单测与构建
pnpm install
pnpm --filter echo-client typecheck
pnpm --filter echo-client test
pnpm --filter echo-client build
```

---

## 6. 工作包（WP-0 ~ WP-6）协作与推进顺序

| 工作包 | 状态 | 负责模块 | 关键交付与验收门禁 |
| :--- | :--- | :--- | :--- |
| **`WP-0`** | 已验收 | 根目录、`echo-ffi-abi`、`echo-proto` | Workspace 配置、C-ABI 契约、`EchoFrameV2`、256B 填充、限额压缩、Protobuf 模型 |
| **`WP-1A`** | 已验收 | `crates/echo-crypto` | 4 套预设 + `CustomMixSpec`、Hybrid Combiner、OPAQUE、PQXDH/SPQR、`mlock` 句柄池 |
| **`WP-1B`** | 已验收 | `crates/echo-storage` | 私有静态隐藏符号 SQLCipher、`1W+NR` WAL、群体提交、`seen_msg_tombstones`、FTS5、块池 |
| **`WP-1C`** | 已验收 | `crates/echo-net` | `quinn` QUIC 4 级优先级、`HeartbeatScheduler`、STUN/`DCUtR`、盲中继、`MobilePowerMeshPolicy` |
| **`WP-2A`** | 已验收 | `crates/echo-server` | OPAQUE 服务端、内存级零留存邮箱 OTP、PreKey 目录、`--public-rendezvous`、Sealed-Sender 离线信箱 |
| **`WP-3B`** | 已验收 | `apps/echo-client/src` | 类 Telegram 三栏 UI、多账号抽屉、虚拟滚动、抗量子混搭实验室、电源与心跳设置、主题引擎 |
| **`WP-2B/3A`** | 已验收 | `echo-core` & `src-tauri` | `DynamicLibLoader`（BLAKE3 校验）、扫码跨设备 P2P 迁移、Sesame 多端扇出、`echo-media://` |
| **`WP-4`** | 已验收 | 群聊与文件全链路 | PQ-MLS 树 + 自适应 Full-Mesh/`GossipSub`（含虚拟树根降级）、1 MiB Merkle 分片续传 |
| **`WP-5`** | 已验收 | `echo-av` (`libecho_av`) | 懒加载 `libecho_av`（`SFrame` 帧加密 + 4-Emoji 通话核验 + Opus/AV1 编解码协商） |
| **`WP-6`** | 已验收 | `echo-wasm-host` (`libecho_wasm_runtime`) | 懒加载 `libecho_wasm_runtime`（Fuel/内存配额权限沙箱 + `/poll` 示例与 XSS 卡片防注入） |

> `WP-0` 契约锁定后，`WP-1A`、`WP-1B`、`WP-1C`、`WP-2A`、`WP-3B` 五个工作包相互独立，可零文件冲突并行推进。
