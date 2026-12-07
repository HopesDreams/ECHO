# ECHO v2.1 开发手册与工程规范

本文档面向参与 **ECHO v2.1** 开发的开发者与 AI Agent，涵盖环境搭建、Monorepo 目录、开发工作流、动态库 C-ABI 规范、安全与性能红线、构建测试命令以及工作包推进顺序。

> 总体架构见 [PLAN.md](./PLAN.md)；通信协议与路由见 [CPHelp.md](./CPHelp.md)；主题与模组见 [ThemePackageHelp.md](./ThemePackageHelp.md)；部署与打包见 [DEPLOYMENT.md](./DEPLOYMENT.md)。
> 历史原型处置：旧版 C++17 / Qt6 QML 原型已归档至 `legacy-qt`；原 Tauri + React 客户端（`apps/echo-client` 与 Node/pnpm 前端工具链）**彻底弃用并直接从主分支移除**，`apps/echo_flutter` 为仓库唯一客户端。

---

## 1. 开发环境准备

### 1.1 基础工具链

| 工具 | 最低版本 | 用途 | 安装参考 |
| :--- | :--- | :--- | :--- |
| **Rust (`rustup` + `cargo`)** | `1.82+` | 动态库、协议层、`echo-bridge`、服务端 | `curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \| sh` |
| **Flutter SDK** | 内置 Dart `≥ 3.12.2` 的稳定版（`flutter_miuix` 的最低要求） | Flutter 客户端 | 官方 SDK 或 `fvm` |
| **flutter_rust_bridge_codegen** | `2.x` | 生成 Dart ↔ Rust 绑定 | `cargo install flutter_rust_bridge_codegen` |
| **cargo-deny** | `0.16+` | 许可证与 CVE 审计 | `cargo install --locked cargo-deny` |
| **sqlx-cli** | `0.8+` | 服务端数据库迁移与编译期 SQL 校验 | `cargo install sqlx-cli --no-default-features --features sqlite,mysql` |
| **Docker / Docker Compose** | 近期版本 | MariaDB + Redis 集成测试、服务端镜像 | 系统包管理器 |

### 1.2 平台原生依赖

- **Linux**：`clang`、`cmake`、`ninja-build`、`pkg-config`、`libgtk-3-dev`（Flutter Linux 桌面）、`libmpv-dev`（`media_kit`）、`openssl`。
- **Windows**：Visual Studio 2022（"使用 C++ 的桌面开发"工作负载）、Windows 10/11 SDK；OpenSSL 64-bit（`libecho_storage` 静态编译 SQLCipher，设置 `OPENSSL_DIR`）。
- **Android**：Android SDK（API 34+）、NDK `r26+`、`cargo-ndk`；Rust 目标 `rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android`。

### 1.3 环境自检

```bash
flutter doctor -v
cargo --version && flutter_rust_bridge_codegen --version
cargo check --workspace
```

---

## 2. Monorepo 目录与依赖关系

```text
ECHO/
├── Cargo.toml / clippy.toml / deny.toml
├── .lib/flutter_miuix-main/       # Flutter UI 组件库 (path 依赖)
├── Documents/
├── crates/
│   ├── echo-ffi-abi/              # [rlib] C-ABI 契约
│   ├── echo-proto/                # [rlib] 帧 / Protobuf / 填充 / 压缩
│   ├── echo-crypto/               # [cdylib] libecho_crypto (四维多选题式 N 路组合器)
│   ├── echo-storage/              # [cdylib] libecho_storage
│   ├── echo-net/                  # [cdylib] libecho_net (含 src/route/ 自适应路由)
│   ├── echo-av/                   # [cdylib 懒加载] libecho_av
│   ├── echo-wasm-host/            # [cdylib 懒加载] libecho_wasm_runtime
│   ├── echo-core/                 # [rlib] 客户端业务编排 (#![forbid(unsafe_code)])
│   ├── echo-bridge/               # [cdylib] libecho_bridge: FRB API (v2.1)
│   └── echo-server/               # [bin] 服务端 (含 src/store/ 持久化抽象)
└── apps/
    └── echo_flutter/              # 唯一客户端: Flutter (旧 apps/echo-client 直接移除)
```

### 2.1 依赖有向无环图（DAG）

```mermaid
flowchart BT
    Abi["echo-ffi-abi"]
    Proto["echo-proto"]
    Crypto["echo-crypto"] --> Abi
    Crypto --> Proto
    Storage["echo-storage"] --> Abi
    Net["echo-net"] --> Abi
    Net --> Proto
    AV["echo-av"] --> Abi
    Wasm["echo-wasm-host"] --> Abi
    Core["echo-core"] --> Abi
    Core --> Proto
    Bridge["echo-bridge"] --> Core
    Server["echo-server"] --> Proto
    Server -->|"rlib, 仅 OPAQUE 服务端"| Crypto
    Flutter["apps/echo_flutter"] -->|"FRB 生成的 Dart FFI"| Bridge
    Core -.->|"运行时 dlopen, 非编译期链接"| Crypto
    Core -.-> Storage
    Core -.-> Net
    Core -.-> AV
    Core -.-> Wasm
```

**依赖原则**：
1. 动态库 crate 只能依赖 `echo-ffi-abi` 与 `echo-proto`，禁止动态库之间互相链接。
2. `echo-core` 在运行时加载动态库（虚线），不在编译期链接它们的 `cdylib`。
3. Flutter 只依赖 `echo-bridge`；`presentation/` 层不得直接 import FRB 生成代码。

---

## 3. 开发工作流

### 3.1 Flutter 客户端开发循环

```mermaid
flowchart LR
    A["修改 crates/echo-bridge/src/api/*.rs"] --> B["flutter_rust_bridge_codegen generate"]
    B --> C["生成 lib/infrastructure/bridge/*.dart"]
    C --> D["application/ 层适配 EchoApi 接口"]
    D --> E["presentation/ 层编写 Widget"]
    E --> F["flutter run -d linux / windows / android"]
    F -->|"热重载 (仅 Dart 改动)"| E
    F -->|"Rust 改动需重新编译"| A
```

- **纯 UI 开发**：`flutter run --dart-define=ECHO_API=mock` 使用 `MockEchoApi`，无需编译 Rust。
- **FRB 绑定提交规范**：生成代码纳入版本库；CI 中重新生成并 `git diff --exit-code` 确认无差异。

### 3.2 服务端存储开发

```mermaid
flowchart LR
    A["新增迁移脚本<br/>migrations/sqlite/ 与 migrations/mariadb/ 各一份"] --> B["实现 ServerStore trait 的两个后端"]
    B --> C["cargo sqlx prepare<br/>生成离线查询元数据"]
    C --> D["cargo test -p echo-server --features store-sqlite"]
    D --> E["docker compose -f deploy/compose.test.yml up -d"]
    E --> F["cargo test -p echo-server --features store-mariadb-redis"]
```

- **两档同测**：每个 `ServerStore` 方法必须同时通过两档后端的同一套行为测试（`tests/store_conformance.rs` 以泛型方式运行）。
- **热数据禁持久化**：`HotStore` 中标记为 `ephemeral` 的键空间必须写入 `store.redis.ephemeral_url` 指向的实例，测试中断言该实例 `CONFIG GET appendonly` 为 `no` 且 `save` 为空。

### 3.3 路由层开发与网络仿真

```mermaid
flowchart LR
    A["route/policy.rs 决策表单测"] --> B["route/mesh.rs / tree.rs 单元测试<br/>(模拟时钟 + 模拟链路)"]
    B --> C["netns 仿真拓扑<br/>scripts/netsim/*.sh"]
    C --> D["tc netem 注入延迟 / 丢包 / 断链"]
    D --> E["断言: 收敛时间 / 无环 / 每节点收包次数"]
```

- 路由逻辑与真实 Socket 解耦：通过 `trait LinkLayer` 注入模拟链路，单测中使用确定性模拟时钟。
- netns 仿真需要 root 或 `unshare -rn`，仅在 CI 专用 runner 或本地手动执行。

---

## 4. 动态库与 C-ABI 开发铁律

1. **统一 C-ABI 签名**：`crate-type = ["cdylib", "rlib"]`；导出 `#[no_mangle] pub unsafe extern "C" fn echo_<module>_<action>(...) -> EchoStatus`；禁止跨库传递 `String` / `Vec<T>` / `Result` / `Box<dyn Trait>` / `tokio` 句柄。
2. **世代不透明句柄**：私钥、会话、数据库连接、传输会话一律 `EchoHandle(u64)`；在 FRB 层映射为 `RustOpaque`，Dart 侧不可解引用。
3. **分配器对称释放**：返回变长字节用 `EchoOwnedBytes::from_vec(buf, echo_default_vec_free)`，释放前 volatile 清零。
4. **Panic 零越界**：每个 `extern "C"` 函数体包裹 `echo_ffi_guard!`；Release 保留 `panic = "unwind"`。FRB API 函数返回 `anyhow::Result` / 自定义错误，由 FRB 转为 Dart 异常，禁止 Panic 越过 FRB 边界。
5. **防劫持加载与符号隐藏**：绝对路径 `dlopen(RTLD_NOW | RTLD_LOCAL)` / `LoadLibraryExW(LOAD_LIBRARY_SEARCH_APPLICATION_DIR)`，加载前校验 BLAKE3 清单与 `echo_<module>_abi_version`；`libecho_storage` 零导出 `sqlite3_*`。

---

## 5. 安全与性能硬性红线

### 5.1 静态门禁
- **Rust 零 Panic**：`clippy::unwrap_used` / `expect_used` / `panic` / `todo` / `unimplemented` 全部 `deny`。
- **强随机数**：`clippy.toml` 封禁 `rand::random` / `thread_rng` / `SmallRng`，只用 `getrandom` / `OsRng`。
- **恒定时间比对**：MAC、令牌、指纹、服务端 `token_hash` 比对一律 `subtle::ConstantTimeEq`。
- **秘密内存零残留**：`Zeroizing<T>`、自定义 `Debug`、`prctl(PR_SET_DUMPABLE, 0)`、`mlock` / `VirtualLock`。
- **Dart 静态门禁**（`analysis_options.yaml` + `custom_lint`）：
  - 禁止 `lib/` 下 import `dart:io` 的网络类与 `package:http` / `package:dio`；
  - 禁止 `shared_preferences` 写入键名匹配 `token|key|secret|session` 的值；
  - 禁止空 `catch`；启用 `strict-casts` / `strict-raw-types`。
- **服务端 SQL**：只允许 `sqlx::query!` / `query_as!` 宏（编译期校验 + 参数化），禁止字符串拼接 SQL。

### 5.2 量化性能红线（SLO）
- **冷启动可交互**：Linux / Windows `< 400 ms`，Android `< 700 ms`。
- **常驻内存**：Rust 原生层 `< 45 MB`，整体 `< 110 MB`。
- **单条混合加解密（`Echo-Balanced`）**：均值 `< 0.5 ms`，P99 `< 2.0 ms`。
- **SQLCipher**：群体提交 `≥ 25,000 msg/s`，10 万条 FTS5 检索 `< 25 ms`。
- **UI 帧率**：`60 / 120 FPS`，DevTools 无连续 Jank 帧。
- **服务端鉴权**：`sqlite` 档 P99 `< 20 ms`；`mariadb_redis` 档缓存命中 P99 `< 5 ms`。
- **路由收敛**：备份路径切换 `< 300 ms`，树重收敛 `< 1 s`。

---

## 6. 常用构建、测试与验收命令

```bash
# ---------- Rust Workspace ----------
cargo check --workspace
cargo test -p echo-ffi-abi -p echo-proto
cargo clippy --workspace --all-targets -- -D warnings
cargo deny check

# 构建全部客户端动态库 (Release)
cargo build --release -p echo-bridge -p echo-crypto -p echo-storage -p echo-net -p echo-av -p echo-wasm-host --lib

# 校验 libecho_storage 零泄漏 sqlite3_* 符号 (Linux)
nm -D target/release/libecho_storage.so | grep sqlite3_ || echo "OK: ZERO sqlite3_ symbols"

# ---------- FRB 绑定 ----------
flutter_rust_bridge_codegen generate
git diff --exit-code apps/echo_flutter/lib/infrastructure/bridge

# ---------- Flutter 客户端 ----------
cd apps/echo_flutter
flutter pub get
flutter analyze
flutter test
flutter run -d linux --dart-define=ECHO_API=mock     # 纯 UI 开发
flutter test integration_test                        # 端到端 (需真实 Rust 库)

# ---------- 服务端存储 ----------
cargo test -p echo-server --features store-sqlite
docker compose -f deploy/compose.test.yml up -d      # MariaDB + Redis + 无持久化 Redis
cargo test -p echo-server --features store-mariadb-redis

# ---------- 路由层 ----------
cargo test -p echo-net route::
sudo scripts/netsim/run_all.sh                       # netns 网络仿真 (CI 专用 runner)
```

---

## 7. 工作包推进状态

| 工作包 | 状态 | 模块 | 关键交付 |
| :--- | :--- | :--- | :--- |
| `WP-0` ~ `WP-6`（Rust 核心） | ✅ 已就绪 | Rust 底座 | 契约 / 加密基础 / 存储 / 网络传输 / 服务端基础 / 群聊 / 通话 / 模组宿主 |
| `WP-7A` | ⏳ 待开始 | 清退旧端 + `crates/echo-bridge` | **删除 `apps/echo-client` 与 `pnpm-workspace.yaml`**；FRB API、`RustOpaque` 句柄、媒体零拷贝与回环流 |
| `WP-7B` | ⏳ 待开始 | `apps/echo_flutter` | `flutter_miuix` 自适应 UI + 四维多选加密答题卡 + 拓扑状态页 + `MockEchoApi` |
| `WP-7C` | ⏳ 待开始 | 平台集成 | Android 前台服务 / 扫码 / 生物识别 / 三平台打包 |
| `WP-7D` | ⏳ 待开始 | 主题与模组渲染 | `EchoThemeTokens` + Widget 白名单卡片 |
| `WP-8A` | ⏳ 待开始 | `echo-server/src/store` | `ServerStore` trait + SQLite 档（含分项 `alg_id` PreKey 表） |
| `WP-8B` | ⏳ 待开始 | 同上 | MariaDB + Redis 档 |
| `WP-8C` | ⏳ 待开始 | 运维 | 迁移工具、Compose 模板、备份 |
| `WP-9A` | ⏳ 待开始 | `echo-net/src/route` | 环境探测 + 拓扑策略引擎 |
| `WP-9B` | ⏳ 待开始 | 同上 | 网状多跳路由 |
| `WP-9C` | ⏳ 待开始 | 同上 | 树状分发 |
| `WP-9D` | ⏳ 待开始 | 同上 | 簇与混合拓扑 + 群聊集成 |
| `WP-10A` | ⏳ 待开始 | `echo-crypto` | 四维多选加密组合器（$N$-KEM / $m$-SIG / $p$-AEAD / $q$-KDF）+ 多 PQC 轮转棘轮 |
| `WP-10B` | ⏳ 待开始 | `echo-crypto` / `echo-core` | 模块化分项 PreKey 池、按需子密钥握手与多选交集协商 |
| `WP-11` | ⏳ 待开始 | 全局 | 三端全链路联调、性能核验、签名发布 |

> `WP-7A`、`WP-7B`、`WP-8A`、`WP-9A`、`WP-10A` 五条线互不冲突，可并行启动。详细 DoD 见 [PLAN.md §12.3](./PLAN.md#123-工作包总览)。
