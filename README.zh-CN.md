# Mac-Mic-Mute-AirPods

[English](README.md) · [Русский](README.ru.md) · **中文简体** · [Español](README.es.md) · [हिन्दी](README.hi.md) · [Français](README.fr.md) · [العربية](README.ar.md) · [বাংলা](README.bn.md) · [Português](README.pt.md) · [اردو](README.ur.md) · [Bahasa Indonesia](README.id.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [Naijá](README.pcm.md)

一款小巧的 macOS 菜单栏应用：当你挤压 AirPods 腿（stem）时，它会让**整个系统的麦克风
静音**；同时，无论你使用菜单栏、快捷键还是其他任何应用，它都会保持 **Discord 自身的
静音状态与之同步**。

它的原理来自 [MicMute](https://github.com/bryanoliveira/mac-mic-mute)（MIT）：使用真实的
CoreAudio 硬件静音，而不是某个应用内部的标志，并保持一条静默输入流，让 macOS 能把
挤压腿部的手势送达本应用。Discord 集成是基于 Discord 公开 RPC 协议的独立实现；未使用
任何 GPL 代码。

## 功能

- 全系统硬件静音——在每个应用中都有效，包括那些忽略 Discord 静音的应用。
- 挤压 AirPods 腿切换静音（macOS 26+；私有 SPI `privateOptInToStemClickMuting`）。
- 可选的 Discord RPC 同步：按你的设置双向同步静音/拒听。
- 左键单击菜单栏图标切换；右键单击打开完整菜单。
- 全局快捷键 ⌥⌘M（可开关）。
- 可选的声音反馈与“登录时启动”。
- 忽略应用列表，让自动录音类应用不会一直保持静默窃听流存活。
- 崩溃恢复：如果应用在静音状态下退出，下次启动会先解除静音。
- 菜单中的诊断报告与日志导出。
- 不录制、不存储、不传输任何音频。

## 系统要求

- macOS 14 或更高版本（腿部手势本身需要较新的 macOS；当私有 SPI 不可用时，应用会
  优雅降级为菜单/快捷键静音）。
- Apple 芯片 Mac（arm64）。
- 支持静音控制的带压感腿部 AirPods：
  - AirPods（第 3 代及更新机型）
  - AirPods Pro（所有代）
  - AirPods Max（所有代）

  使用其他耳机时，菜单栏与快捷键仍可静音硬件麦克风。
- Discord 桌面应用（可选）。
- 编译需要：Swift 5.9+ 工具链。无需完整 Xcode；Command Line Tools 即可，包括
  `swift test`（测试套件使用随 CLT 附带的 Apple Swift Testing）。

## 安装（发布版本）

1. 打开 `Mac-Mic-Mute-AirPods-<version>.dmg`，将 **Mac-Mic-Mute-AirPods** 拖入
   **Applications**。
2. 启动它。首次运行向导会请求麦克风权限，并提供 Discord 同步选项。应用位于菜单栏
   ——没有 Dock 图标。
3. 左键单击麦克风图标静音，右键单击打开菜单，或按 ⌥⌘M。

该构建面向 Apple 芯片（arm64）。已公证的版本可双击打开。未经公证的构建会被
Gatekeeper 阻止：右键单击应用 → **打开**一次，或运行
`xattr -dr com.apple.quarantine /Applications/Mac-Mic-Mute-AirPods.app`。

## 从源码构建与安装

```sh
make test     # Swift Testing 测试套件：帧编解码、设置、模型
make build    # 构建 dist/Mac-Mic-Mute-AirPods.app（arm64）
make install  # 复制到 /Applications
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg      # 构建可分发的 .dmg，附带 SHA-256 校验和
```

macOS 将麦克风权限与代码签名绑定。临时签名（ad-hoc）在每次重新构建时都会变化，
macOS 因此每次都会重新询问。`./scripts/setup-signing.sh` 会创建一个稳定的本地身份，
`build.sh` 随后使用它，权限便不会丢失。

仅用 Command Line Tools 即可运行 `swift test`。清单会将编译器指向 CLT 自带的 Swift
Testing 宏插件，因为 SwiftPM 不会自行添加该路径。安装完整 Xcode 时，多余的路径会被
直接忽略。

首次启动时，向导会解释为什么需要麦克风，并通过其自身按钮请求访问。若你拒绝，可
稍后在**系统设置 → 隐私与安全性 → 麦克风**中启用该应用并重新启动。需要此权限仅仅是
因为 macOS 只会将腿部手势路由给能够采集音频的应用；本应用打开一条静默窃听流并丢弃
每一个缓冲区。

## 打包发布

`./scripts/package.sh` 构建 arm64 应用，并打包为
`dist/Mac-Mic-Mute-AirPods-<version>.dmg` 及一个 `.sha256` 文件。

若要构建不触发 Gatekeeper 警告、可直接打开的版本，请使用 Developer ID 签名并公证：

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 ./scripts/package.sh
```

`NOTARY_PROFILE` 是一次性的 `xcrun notarytool store-credentials` 配置文件。没有它，
脚本仍会生成 DMG，由 `scripts/setup-signing.sh` 创建的本地身份签名，或使用临时签名。
Apple 与 Discord 账号的分步说明见
[`docs/RELEASING.md`](docs/RELEASING.md)。

## Discord 设置（可选）

授权使用 **PKCE**，因此只需一个 Client ID——无需创建、粘贴或存储任何 Client
Secret。令牌保存在权限为 `0600` 的文件中：
`~/Library/Application Support/Mac-Mic-Mute-AirPods/secrets.json`，仅你本人可读。

### 内置应用 ID（仅限测试者）

发布版本内置了一个共享的 Discord 应用 ID，因此测试者只需：

1. 打开 **Settings → Discord**。
2. 点击 **Connect**。
3. 在 Discord 桌面应用中批准提示。

Discord 已拒绝该共享应用的 RPC 批准（开发者工单 #70569101），因此它仅对应用所有者
以及最多 50 位受邀的 **App Testers** 有效。其他人使用内置 ID 会授权失败——请改用下文
自己的应用。

### 使用你自己的 Discord 应用（推荐）

创建自己的应用即成为其所有者，而所有者不受测试者上限限制：

1. 打开 <https://discord.com/developers/applications> 并创建一个应用。
2. 在 **OAuth2** 下添加重定向 URI `http://localhost`。
3. 在 **OAuth2 → Public Client** 中启用它（无需 Client Secret 即可刷新令牌；
   详情见下方说明）。
4. 复制 **Client ID**，粘贴到 **Settings → Discord**，然后点击 **Connect**。

从源码构建时，你也可以把 ID 烘焙进构建，使用户无需看到此步骤：

```sh
DISCORD_CLIENT_ID=123456789012345678 make install
```

请求的 scopes：`rpc`、`rpc.voice.read`、`rpc.voice.write`、`identify`。

> 在开发者门户中，OAuth2 → **Public Client** 可让每周一次的令牌刷新无需 Client
> Secret 即可工作。未启用时，应用只会在令牌过期时简单地要求重新授权。

> Discord RPC 是私有测试版。2026 年 12 月，Discord Developer Support 拒绝了为共享
> 内置应用 ID 授予 `rpc` / `rpc.voice.*` / `identify` scopes（工单 #70569101）：这些
> scopes“通常不会被授予”，其所启用的功能“并非有意广泛开放”。在 Discord 改变决定
> 之前，内置 ID 仅限所有者加 50 位 App Testers；你自己的应用（上文）没有此限制。
> 无论哪种方式，全系统静音都有效。

未集成 Discord 时，本应用仍会在所有应用中静默硬件麦克风；只是 Discord 自身的界面
不会反映状态。使用 **Reset authorization** 可撤销访问。

## 工作原理

| 层 | 文件 | 用途 |
| --- | --- | --- |
| 硬件静音 | `Audio/MicController.swift` | 默认输入设备上的 CoreAudio `kAudioDevicePropertyMute` |
| 麦克风检测 | `Audio/MicUsageWatcher.swift` | CoreAudio 进程对象：是否有其他应用在采集？ |
| 静默窃听 | `Audio/CallStream.swift` | 仅在通话期间保持持有权限的输入流存活 |
| 腿部手势 | `System/StemGesture`（位于 `AppDelegate`） | `AVAudioApplication` 私有 opt-in + 静音状态处理器 |
| Discord RPC | `Discord/DiscordRPCClient.swift` | 原生 Unix 套接字客户端、OAuth2 + 语音设置 |
| 崩溃守护 | `System/CrashGuard.swift` | 会话标记、SIGTERM/SIGINT/SIGHUP 处理器 |
| 界面 | `App/MenuBarController.swift`、`UI/SettingsView.swift` | 菜单栏与 SwiftUI 设置 |

可靠性工作的要点：

- 腿部处理器从不重入 AVFAudio 的队列（它会延迟到主队列执行）。
- 第一个 `GET_VOICE_SETTINGS` 快照不会被当作用户操作，因此连接 Discord 不会翻转
  麦克风。
- 会话标记可从 SIGKILL/panic 中恢复：异常退出后，下次启动会先解除静音。
- 从睡眠唤醒时会重建监听器并重新连接 Discord。
- Discord 以指数退避重连，并在 Discord 应用重启时同步重启。

## 故障排除

- **“Stem gesture unavailable”**——私有 SPI 已更改或被 macOS 更新移除。菜单栏与快捷键
  静音仍可用。请查看 Diagnostics 标签页。
- **“Microphone access denied”**——在系统设置 → 隐私与安全性 → 麦克风中启用本应用，
  然后重新启动。
- **Discord: setup needed**——尚无 Client ID。**Discord: not running**——点击状态旁的
  **Open Discord**；应用会自行重连。
  **Discord: not installed**——从 discord.com/download 获取桌面应用。
- 日志：`log show --last 10m --predicate 'subsystem == "com.macmicmuteairpods.app"'`
  或菜单中的 **Save Log…**。

## 许可证

MIT。见 `LICENSE`。本项目所基于的硬件静音方法与原始实现来自 Bryan Oliveira 的
MicMute（MIT）；见 `THIRD_PARTY_NOTICES.md`。Discord RPC 支持依据 Discord 公开的协议
文档独立编写，未复制任何 GPL 项目代码。
