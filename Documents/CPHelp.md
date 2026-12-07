# ECHO v2 通信协议、抗量子握手与组网规范（CPHelp v2）

本文档定义 **ECHO v2** 的传输层帧格式（`EchoFrameV2`）、抗量子混合密码学组合器、三层打洞与中继序列、NAT 定时保活心跳、群聊拓扑以及零信任加密离线信箱协议。

---

## 1. 传输层与 `EchoFrameV2` 二进制帧

### 1.1 传输通道与流优先级
- **主传输层**：基于 `quinn` 的 **QUIC (TLS 1.3)**，提供多路复用无队头阻塞与连接迁移（Wi-Fi <-> 4G/5G 切换不断连）。
- **受阻网络回退**：当 UDP 被企业防火墙阻断时，自动回退至 **TLS 1.3 WebSocket / TCP**。
- **QUIC 四级流调度权重**（严禁大文件抢占文字与通话）：
  - `P0`（最高）：实时音视频帧（`SFrame`）、NAT 打洞坐标与心跳控制帧
  - `P1`（高）：文本消息、SPQR/PQ-MLS 棘轮包与 ACK
  - `P2`（中）：`ThumbHash` 缩略图、多设备 `EncryptedSyncOpLog`
  - `P3`（低）：`1 MiB` BLAKE3 Merkle 加密文件分片

### 1.2 `EchoFrameV2` 字节布局（实现于 `crates/echo-proto/src/frame.rs`）

```text
 0                   1                   2                   3
 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|     Magic (0xEC 0x4F)         | Version(0x02) |     Flags     |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|  StreamType   |                 PayloadLen (32-bit BE)        |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|  PayloadLen   |            Wire Payload (Protobuf) ...        |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
```

- **固定头部长度**：`9 Bytes`。
- **`Flags` 位定义**：
  - `bits [1:0]` 压缩算法：`00 = None`，`01 = Zstd`，`10 = LZ4`（`< 192 Bytes` 短报文及已压缩高熵媒体自动跳过压缩）。
  - `bit [2]` 分片标志：`1 = Fragmented`（用于超大抗量子密文如 `Classic-McEliece` 分片捎带）。
- **`StreamType` 与长度安全红线（防内存/解压炸弹）**：
  - `0x01 Control` / `0x02 Chat` / `0x03 Sync` / `0x05 CallSignaling`：帧长与解压后上限严格限制 `<= 64 KiB`（`65,536 B`）。
  - `0x04 FileChunk`：上限 `<= 1.1 MiB`（`1,153,434 B`）。
  - 解码器必须在分配缓冲区前校验 `PayloadLen`，并对 Zstd/LZ4 解压器强制绑定 `max_decompressed_size`。

### 1.3 流量长度隐藏（256B ISO/IEC 7816-4 填充）
所有明文载荷在可选压缩之后、进入 AEAD 加密之前，按 **`256 Bytes`** 块阶梯执行 ISO/IEC 7816-4 填充：
```text
padded = plaintext || 0x80 || (0x00 * k)   where len(padded) % 256 == 0
```
严禁将外部攻击者可控数据与长期密钥秘密混入同一压缩上下文（防御 CRIME/BREACH 类压缩侧信道）。

---

## 2. 抗量子混合加密套件（Hybrid PQC）

### 2.1 预设档位与 `CustomMixSpec`
策略由 `CryptoSuitePolicy`（见 `crates/echo-proto/proto/echo_v2.proto`）序列化并计算 `policy_hash = BLAKE3(canonical_policy)`：

| 预设档位 | KEM 混搭 | 数字签名混搭 | AEAD 对称加密 | KDF / 哈希 |
| :--- | :--- | :--- | :--- | :--- |
| `Echo-Balanced`（默认） | `X25519 + ML-KEM-768` | `Ed25519 + ML-DSA-65` | `XChaCha20-Poly1305` | `HKDF-BLAKE3` |
| `Echo-Fortress` | `X448 + ML-KEM-1024` | `Ed448 + ML-DSA-87` | `AES-256-GCM ∘ XChaCha20-Poly1305` | `HKDF-SHA3-512` |
| `Echo-Heterogeneous` | `X25519 + HQC-192 / McEliece` | `Ed25519 + SLH-DSA-SHAKE-192f` | `AES-256-GCM ∘ XChaCha20-Poly1305` | `SHAKE256` |
| `Echo-Compact` | `X25519 + ML-KEM-512` | `Ed25519 + ML-DSA-44` | `ChaCha20-Poly1305` | `HKDF-BLAKE3` |

### 2.2 组合器与棘轮规则
- **IND-CCA2 混合 KEM 组合器**：
  ```text
  ss_hybrid = KDF(
      label = "ECHO-v2-KEM-COMBINER",
      ikm   = len_prefix(ss_classical) || len_prefix(ss_pq_1) || [len_prefix(ss_pq_2)],
      info  = policy_hash || ct_classical || pk_classical || ct_pq_1 || pk_pq_1 || [ct_pq_2 || pk_pq_2]
  )
  ```
- **EUF-CMA 双重签名**：域分离前缀 `ECHO-v2-SIG || policy_hash || context_tag || message_digest`，验证端**必须同时通过经典签名与抗量子签名**，严禁降级单验。
- **单聊 PQXDH + SPQR 三重棘轮**：首次离线建链采用混合 PQXDH；会话建立后运行对称链棘轮 + 经典 DH 棘轮 + 抗量子 KEM 编织棘轮（大密文算法启用后台预封装与分片捎带演进）。
- **群聊 PQ-MLS**：基于 RFC 9420 TreeKEM 扩展混合抗量子 CipherSuite，成员变更开销 $O(\log N)$。
- **防降级锁定**：任何向更低安全档位的策略变更必须经双方设备双重签名确认，并在本地聊天流写入不可删除的降级告警事件。

---

## 3. 账号、认证与多设备同步

- **全局联邦账号 ID**：`uid@node_host`，彻底避免跨节点 ID 冲突。
- **三级密钥层级**：`AccountRootKey`（签发/吊销 `DeviceCertificate`）-> `VaultMasterKey`（主密码 + 24 词 BIP-39 助记词经 `Argon2id(m=64MiB, t=3, p=4)` + CSPRNG Salt 派生）-> `DeviceKeyBundle`（每设备独立 `UUIDv7` 与 PreKey 池）。
- **零知识登录（OPAQUE, RFC 9807）**：口令永不离开本地；无旧设备时凭口令 + 24 词助记词恢复根密钥。
- **扫码一键接入**：新设备生成临时混合公钥二维码 -> 旧设备扫码建立 P2P 加密通道并核对 4 位 SAS 码 -> 签发 `DeviceCertificate` 并加密流式直传历史消息。
- **零留存邮箱验证（可选）**：仅在节点内存维护 5 分钟 TTL 的 `HMAC-SHA256(ephemeral_boot_secret, canonical_email) -> otp_hash`，签发匿名盲化注册凭据后立即销毁，数据库零落盘。

---

## 4. P2P 打洞、三层序列边界与 NAT 定时保活

### 4.1 三层打洞与中继序列边界
1. **第 1 层 — 固定公益服务器序列**：`echo-server --public-rendezvous` 节点，仅转发打洞坐标包、不落盘业务数据，作为冷启动引导入口。
2. **第 2 层 — 好友与同群局部序列（桌面端默认）**：仅向已建立关系的好友/同群在线设备开放 `DCUtR` 辅助打洞（`1~2 KB`）与局部协作，全网陌生人不可枚举本机 IP。
3. **第 3 层 — 全网公共志愿节点序列（手动 Opt-in）**：
   - 自动体检（公网直达能力 + 默认连续稳定在线满 `20 分钟`，固定常驻主机可手动跳过预热）；
   - 家用路由连接表默认安全保护（`128~256` 槽位 / `<= 30 次/秒`），进阶用户可开启 `Uncapped / Power-User Override` 自定义调高或取消上限；
   - 纯 ECHO 加密帧内部接力（**Not an Exit Node**），退出前 `200 ms` 优雅摘除（Graceful Drain）。

### 4.2 NAT 定时保活心跳与四档电源策略
- **`HeartbeatScheduler`**：发送 QUIC 原生 `PING + PADDING` 帧；默认蜂窝网 `15s` / Wi-Fi `25s` 起跳并支持自适应探测或用户手动强制周期；开启 **基带对齐批量突发（Heartbeat Coalescing）** 将多个洞口心跳对齐至同一时间槽（`±500ms` 抖动），降低 60%+ 移动基带耗电。
- **四档 `MobilePowerMeshPolicy`**：`Eco`（省电纯叶子）、`Smart`（默认均衡）、`Always-On Direct`（后台常驻心跳死守洞口）、`Full Mesh Node`（解除移动端叶子限制，允许承担 `GossipSub` 树干与 `Circuit Relay v2` 盲中继）。
- **群聊拓扑**：`<= 8` 台在线设备使用 `Full Mesh`；`>= 9` 台自动切换至 `GossipSub`（纯手机无桌面且无 `Full Mesh Node` 时自动挂载归属节点为虚拟树根 `Virtual Super-Peer`）。

---

## 5. 加密离线信箱：防伪、幂等与防重放

1. **两层防伪（来源真实性）**：
   - **服务端准入层**：好友/群消息携带盲化 `DeliveryCapability` 令牌（服务端仅验证授权合法性，不可见真实发送方 `uid@node`）；陌生人首包进入独立配额隔离的 `StrangerRequestBox` 并受联邦节点背书或 Client Puzzle PoW 限流。
   - **客户端零信任验真层**：首包验真 `AccountRootKey` 双重签名的 `DeviceCertificate`；后续消息由 SPQR 棘轮 AEAD + `AAD` 或 PQ-MLS 叶子签名与 `MembershipTag` 验真。
2. **三级去重与防重放（唯一性）**：
   - **服务端内容寻址幂等**：`envelope_id = BLAKE3("ECHO-v2-ENV" || queue_id || outer_ciphertext)`，按 `(queue_id, envelope_id)` 建唯一索引，收到 `MailboxBatchAck` 后销毁。
   - **棘轮单次密钥即用即焚**：每条消息密钥成功解密后立即 `Zeroize` 并在滑动位图标记已消费，篡改外层 ID 重放旧密文在密码学层 `O(1)` 拒收。
   - **客户端跨路径逻辑 ID 与墓碑防复活**：内层绑定 `UUIDv7 msg_id` 至 AEAD `AAD`，SQLCipher 强制 `UNIQUE(conversation_id, sender_uid, sender_device_id, msg_id)`，并持久化 `seen_msg_tombstones` 防止已撤回/阅后即焚消息复活。
