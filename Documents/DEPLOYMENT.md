# ECHO v2 部署、自建节点与跨平台打包指南（DEPLOYMENT）

本文档介绍如何部署 **ECHO v2** 自建联邦节点、`--public-rendezvous` 社区公益打洞引导节点，以及如何构建桌面端（Linux / Windows）与移动端（Android）客户端。

---

## 1. 部署自建节点（`echo-server`）

`echo-server` 为零 GUI / 零音视频依赖的单二进制 Rust 服务，支持两种运行模式：

1. **完整联邦节点模式（默认）**：提供 OPAQUE 零知识认证、5 分钟内存级零留存邮箱 OTP（不落盘）、PreKey 目录、设备证书与吊销广播、Sealed-Sender 幂等离线信箱。
2. **社区公益打洞引导模式（`--public-rendezvous`）**：极简无状态模式，仅在内存中转发 `<= 2 KiB` 的加密 NAT 打洞坐标包，**零落盘、不承接离线信箱或账号业务**，适合志愿者极低成本共建打洞池。

### 1.1 直接编译运行

```bash
# 编译 Release 二进制
cargo build --release -p echo-server

# 启动完整联邦节点（默认监听 127.0.0.1:7443，公网部署请绑定 0.0.0.0:7443）
./target/release/echo-server --bind 0.0.0.0:7443

# 启动社区公益打洞引导模式
./target/release/echo-server --public-rendezvous --bind 0.0.0.0:7444
```

### 1.2 Docker 容器化部署

仓库根目录已提供多阶段极简 [Dockerfile](../Dockerfile)：

```bash
# 构建镜像
docker build -t echo-server:v2 .

# 运行完整联邦节点
docker run -d --name echo-node \
  --restart unless-stopped \
  -p 7443:7443/tcp \
  -p 7443:7443/udp \
  echo-server:v2 --bind 0.0.0.0:7443

# 运行社区公益打洞引导节点
docker run -d --name echo-rendezvous \
  --restart unless-stopped \
  -p 7444:7444/tcp \
  -p 7444:7444/udp \
  echo-server:v2 --public-rendezvous --bind 0.0.0.0:7444
```

### 1.3 防火墙与端口放行建议

| 端口 / 协议 | 用途 | 备注 |
| :--- | :--- | :--- |
| `7443/UDP` | QUIC (TLS 1.3) 主传输与打洞引导 | 建议优先放行 UDP |
| `7443/TCP` | `EchoFrameV2` 帧通道 / UDP 受阻回退 | 兼容企业严格防火墙环境 |
| `3478/UDP`（出站） | 客户端访问公共 STUN 池 | 仅用于本机公网反射地址探测 |

---

## 2. 桌面端与前端客户端运行与打包

### 2.1 纯前端交互开发（Mock IPC 模式）

在无原生 WebView 环境下即可零配置运行完整类 Telegram 三栏响应式 UI：

```bash
npm --prefix apps/echo-client install
npm --prefix apps/echo-client run dev
# 浏览器打开 http://localhost:1420
```

### 2.2 构建 Tauri v2 原生桌面客户端（Linux / Windows）

确保已安装平台依赖（Linux 需 `webkit2gtk-4.1`、`libssl-dev`；Windows 需 MSVC Build Tools）：

```bash
# 1. 构建前端生产包
npm --prefix apps/echo-client run build

# 2. 构建 5 个原生动态库（Release）
cargo build --release -p echo-crypto -p echo-storage -p echo-net -p echo-av -p echo-wasm-host --lib

# 3. 验证 libecho_storage.so 零泄漏 sqlite3_* 导出符号（Linux）
nm -D target/release/libecho_storage.so | grep sqlite3_ || echo "OK: ZERO sqlite3_ symbols"

# 4. 启动/构建 Tauri v2 桌面宿主
cargo build --release -p echo-client-tauri --features desktop-app
```

---

## 3. Android 移动端构建准备

```bash
# 安装 Rust Android 编译目标
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android

# 配置 ANDROID_HOME 与 NDK_HOME 后初始化并构建
cd apps/echo-client
npx tauri android init
npx tauri android build
```

> 移动端开启 `Always-On Direct` 或 `Full Mesh Node` 档位时，需在系统设置中授予前台常驻服务通知与电池优化白名单，以确保锁屏后台 NAT 定时保活心跳持续维持洞口。

---

## 4. 进阶用户 / 软路由大上行节点配置建议

- 拥有 **x86 软路由、企业网关、NAS 或独立服务器** 的进阶用户，可在客户端 **全局设置 -> 组网与电源策略** 中：
  1. 勾选 **自愿加入全网公共打洞** / **自愿开放公共盲中继**（仅盲转 ECHO 内部加密帧，绝不作为外网出口代理）；
  2. 勾选 **跳过 20 分钟稳定度预热**（适用于 7x24h 常驻主机）；
  3. 勾选 **`Uncapped / Power-User Override`**，解除默认家用光猫保护上限（`192` 并发槽位 / `30 次/秒`），由系统 `ulimit -n` 与物理上行带宽直接决定承载能力。
