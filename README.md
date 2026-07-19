# ECHO Ciphers Hidden Ouroboros.

ECHO ( ECHO Ciphers Hidden Ouroboros ) 是一款去中心化即时加密通讯软件，具有可扩展和跨平台的特性。
本项目采用 P2P 通信。本项目基于QT，遵循GPL开源协议。

项目中嵌入的第三方库包括：

- [Argon2](https://github.com/P-H-C/phc-winner-argon2)

作者对以上第三方库的贡献和维护者表示感谢。

----

## 使用文档

### 下载与安装

项目对各大操作系统的支持度如下：

| 操作系统 | 支持度 | 备注 |
| :--- | :--- | :--- |
| Windows | [x] 支持 | 主要支持 |
| Linux | [ ] 不支持 | 计划支持 |
| BSD | [ ] 不支持 | 无支持计划 |
| Android | [ ] 不支持 | 计划支持 |
| IOS | [ ] 不支持 | 无支持计划 |
| MacOS | [ ] 不支持 | 无支持计划 |

#### 直接安装

根据您的设备，在 [Releases](https://github.com/HopesDreams/ECHO/releases) 页面下载最新版本的安装包。

#### 编译安装

### 主题包

1. [主题包制作指南](./Documents/ThemePackageHelp.md)

### 模组包

## 技术文档

- **[通信协议概述](./Documents/CPHelp.md)**

### 注册流程

1. 客户端在 `安装目录/databases/userDatabase.db` 文件中生成 `users` 表，表结构如下：
    - **uid TEXT PRIMARY KEY：** 用户ID；
    - **src TEXT NOT NULL：** 服务端地址；
    - **name TEXT：** 用户名（后续由用户设置，默认为空）；
    - **headImagePath TEXT：** 用户头像路径（后续由用户设置，默认为空）；

2. 在客户端输入服务端地址与密码，发送注册请求。

3. 根据服务端返回的数据，客户端进入流程 4 或 5。

4. 两端完成电子邮箱验证，根据结果进入流程 5 或 4。
    - **电子邮箱仅用于验证，不会在服务端或客户端记录。**

5. 客户端将密码经 `argon2id` （salt 为明文密码） 后发送至服务端。

6. 服务端将密码经 `SHA256` 后，存入 `users` 表，表结构如下：
    - **UID char(8)：** 用户ID（随机生成）；
    - **password char(64)：** 用户密码；

7. 服务端将用户 ID 发送至客户端，客户端将用户 ID 与服务端地址存入 `users` 表，完成注册。

### 登录流程

1. 在客户端输入服务端地址、ID 与密码，发送登录请求。其中，密码经 `argon2id` （salt 为明文密码） 后发送至服务端。

2. 服务端将密码部分经 `SHA256` 后，与用户表中的密码进行比对，根据结果进入流程 3 或 1。

3. 服务端在映射表中增加新项，映射表结构如下：
    - **String host：** 客户端地址；
    - **String uid：** 用户ID；

4. 服务端返回登录结果，客户端完成登录。

### 通讯流程