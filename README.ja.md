# Mac-Mic-Mute-AirPods

[English](README.md) · [Русский](README.ru.md) · [中文简体](README.zh-CN.md) · [Español](README.es.md) · [हिन्दी](README.hi.md) · [Français](README.fr.md) · [العربية](README.ar.md) · [বাংলা](README.bn.md) · [Português](README.pt.md) · [اردو](README.ur.md) · [Bahasa Indonesia](README.id.md) · [Deutsch](README.de.md) · **日本語** · [Naijá](README.pcm.md)

AirPods のステムを握ると Mac の**システムマイクをどこでもミュート**する小さな
macOS メニューバーアプリで、メニューバー、ホットキー、その他のアプリのいずれかを
使う場合にも **Discord のミュート状態を同期**し続けます。

このアプリは
[MicMute](https://github.com/bryanoliveira/mac-mic-mute)（MIT）の方式に基づいて作ら
れています。アプリごとのフラグではなく、実際の CoreAudio ハードウェアミュートに加え、
macOS がステム押下ジェスチャをアプリに届けられるよう無音入力ストリームを開きます。
Discord 統合は Discord の公開 RPC プロトコルの独立実装であり、GPL コードは使用して
いません。

## 機能

- システム全体のハードウェアミュート——Discord のミュートを無視するアプリを含め、
  すべてのアプリで動作します。
- AirPods のステム押下でミュートを切り替えます（macOS 26+；非公開 SPI
  `privateOptInToStemClickMuting`）。
- オプションの Discord RPC 同期：設定に応じて両方向にミュート/聞こえなくするを同期。
- メニューバーアイコンを左クリックで切り替え、右クリックでフルメニューを開きます。
- グローバルホットキー ⌥⌘M（オン/オフ設定可能）。
- オプションのサウンドフィードバックと「ログイン時に開始」。
- 自動録音アプリが無音タップを存続させないための無視アプリリスト。
- クラッシュ回復：ミュート中にアプリが終了した場合、次回起動時にまずミュートを解除
  します。
- メニューからの診断レポートとログエクスポート。
- 音声は録音、保存、送信されません。

## 要件

- macOS 14 以降（ステムジェスチャ自体には新しい macOS が必要です；非公開 SPI が利用
  できない場合、アプリはメニュー/ホットキーによるミュートに優雅に劣化します）。
- Apple Silicon Mac（arm64）。
- ミュートコントロールに対応した圧感ステム付き AirPods：
  - AirPods（第3世代以降）
  - AirPods Pro（全世代）
  - AirPods Max（全世代）

  他のヘッドフォンでは、メニューバーとホットキーでハードウェアマイクをミュートできます。
- Discord デスクトップアプリ（オプション）。
- ビルドに必要なもの：Swift 5.9+ ツールチェーン。Xcode 本体は不要で、Command Line
  Tools で十分です（`swift test` を含む。スイートは CLT に付属する Apple の Swift
  Testing を使用します）。

## インストール（リリースビルド）

1. `Mac-Mic-Mute-AirPods-<version>.dmg` を開き、**Mac-Mic-Mute-AirPods** を
   **Applications** にドラッグします。
2. 起動します。初回起動ガイドでマイクアクセスを求め、Discord 同期を案内します。
   アプリはメニューバーに常駐します——Dock アイコンはありません。
3. マイクアイコンを左クリックでミュート、右クリックでメニュー、または ⌥⌘M を押します。

ビルドは Apple Silicon（arm64）を対象としています。公証済みリリースはダブルクリックで
開きます。公証されていないビルドは Gatekeeper にブロックされます：アプリを右クリック
→ **開く**を一度実行するか、次を実行してください：
`xattr -dr com.apple.quarantine /Applications/Mac-Mic-Mute-AirPods.app`。

## ソースからのビルドとインストール

```sh
make test     # Swift Testing スイート：フレームコーデック、設定、モデル
make build    # dist/Mac-Mic-Mute-AirPods.app をビルド（arm64）
make install  # /Applications にコピー
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg      # SHA-256 チェックサム付きで配布可能な .dmg をビルド
```

macOS はマイク許可をコード署名に結びつけます。アドホック署名は再ビルドごとに変わる
ため、macOS は毎回再度尋ねます。`./scripts/setup-signing.sh` は安定したローカル
アイデンティティを作成し、`build.sh` がそれを使用することで、許可が持続します。

`swift test` は Command Line Tools のみで動作します。マニフェストはコンパイラを CLT
同梱の Swift Testing マクロプラグインに向けており、SwiftPM がそのパスを自動では追加
しないためです。Xcode 本体がある場合は、余分なパスは単に無視されます。

初回起動時、ガイドはマイクが必要な理由を説明し、自前のボタンからアクセスをリクエスト
します。拒否した場合は、後で**システム設定 → プライバシーとセキュリティ → マイク**で
アプリを有効にして再起動してください。許可が必要なのは、macOS がステムジェスチャを
オーディオをキャプチャできるアプリにのみルーティングするためであり、アプリは無音
タップを開いてすべてのバッファを破棄します。

## リリースのパッケージ化

`./scripts/package.sh` は arm64 アプリをビルドし、
`dist/Mac-Mic-Mute-AirPods-<version>.dmg` と `.sha256` ファイルにまとめます。

Gatekeeper の警告なしに開けるビルドを作るには、Developer ID で署名し、公証してください：

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 ./scripts/package.sh
```

`NOTARY_PROFILE` は一度だけの `xcrun notarytool store-credentials` プロファイルです。
これがない場合でも、スクリプトは DMG を生成します（`scripts/setup-signing.sh` の
ローカルアイデンティティ、またはアドホックで署名）。Apple アカウントと Discord
アカウントの手順は [`docs/RELEASING.md`](docs/RELEASING.md) にあります。

## Discord のセットアップ（オプション）

認可には **PKCE** を使用するため、必要なのは Client ID のみです——作成、貼り付け、
保存すべき Client Secret はありません。トークンは `0600` 権限のファイル
`~/Library/Application Support/Mac-Mic-Mute-AirPods/secrets.json` に保存され、あなたのみ
が読み取れます。

### 組み込みアプリ ID（テスター限定）

リリースビルドには共有の Discord アプリケーション ID が同梱されているため、テスターは
次のだけで済みます：

1. **Settings → Discord** を開く。
2. **Connect** を押す。
3. Discord デスクトップアプリでプロンプトを承認する。

Discord はその共有アプリケーションに対する RPC 承認を拒否しました（開発者チケット
#70569101）。そのため、アプリ所有者と招待された最大 50 名の **App Testers** のみで動作
します。誰もが組み込み ID では認可エラーを受けます——代わりに以下の自分のアプリを
使用してください。

### 自分専用の Discord アプリケーションを使用（推奨）

自分専用のアプリケーションを作成すると所有者になり、所有者はテスター上限の対象外
です：

1. <https://discord.com/developers/applications> を開き、アプリケーションを作成します。
2. **OAuth2** の下でリダイレクト URI として `http://localhost` を追加します。
3. **OAuth2 → Public Client** を有効にします（Client Secret なしでトークンをリフレッシュ
   するために必要です）。
4. **Client ID** をコピーし、**Settings → Discord** に貼り付けて **Connect** を押します。

ソースからビルドする場合、ID をビルドに焼き込むこともでき、ユーザーがこの手順を見る
ことはありません：

```sh
DISCORD_CLIENT_ID=123456789012345678 make install
```

要求されるスコープ：`rpc`、`rpc.voice.read`、`rpc.voice.write`、`identify`。

> Developer Portal で OAuth2 → **Public Client** を有効にすると、Client Secret なしで
> 毎週のトークンリフレッシュが機能します。これがない場合、アプリはトークンの期限切れ
> 時に単に再認可を求めます。

> Discord RPC は非公開ベータです。2026 年 12 月、Discord Developer Support は共有の
> 組み込みアプリケーション ID に対する `rpc` / `rpc.voice.*` / `identify` スコープを
> 拒否しました（チケット #70569101）：これらのスコープは「通常付与されず」、それが
> 可能にする機能は「容易に利用可能にすることを意図していない」とのことです。Discord
> が別途述べない限り、組み込み ID は所有者と 50 名の App Testers に制限されます。
> あなた自身のアプリケーション（上記）にはこの制限がありません。システム全体の
> ミュートはいずれの場合も動作します。

Discord 統合なしでも、アプリはハードウェアマイクをどこでもミュートします。ただ
Discord 自体の UI には状態が反映されません。アクセスは **Reset authorization** で
取り消せます。

## 仕組み

| レイヤー | ファイル | 目的 |
| --- | --- | --- |
| ハードウェアミュート | `Audio/MicController.swift` | デフォルト入力デバイス上の CoreAudio `kAudioDevicePropertyMute` |
| マイク検出 | `Audio/MicUsageWatcher.swift` | CoreAudio プロセスオブジェクト：別のアプリがキャプチャ中か？ |
| 無音タップ | `Audio/CallStream.swift` | 通話中のみ許可保持入力ストリームを存続 |
| ステムジェスチャ | `System/StemGesture`（`AppDelegate` 内） | `AVAudioApplication` の非公開オプトイン + ミュート状態ハンドラ |
| Discord RPC | `Discord/DiscordRPCClient.swift` | ネイティブ Unix ソケットクライアント、OAuth2 + 音声設定 |
| クラッシュガード | `System/CrashGuard.swift` | セッションマーカー、SIGTERM/SIGINT/SIGHUP ハンドラ |
| UI | `App/MenuBarController.swift`、`UI/SettingsView.swift` | メニューバーと SwiftUI 設定 |

信頼性向上の要点：

- ステムハンドラは AVFAudio のキューに再入しません（メインキューに延期します）。
- 最初の `GET_VOICE_SETTINGS` スナップショットはユーザー操作として扱われないため、
  Discord への接続でマイクが反転することはありません。
- セッションマーカーは SIGKILL/パニックから回復します：クリーンでない終了の場合、
  次回起動時にミュートを解除します。
- スリープからの復帰でウォッチャーを再構築し、Discord に再接続します。
- Discord は指数バックオフで再接続し、Discord アプリの再起動時に再起動します。

## トラブルシューティング

- **「Stem gesture unavailable」**——非公開 SPI が macOS アップデートで変更または
  削除されました。メニューバーとホットキーによるミュートは引き続き動作します。
  Diagnostics タブを確認してください。
- **「Microphone access denied」**——システム設定 → プライバシーとセキュリティ →
  マイクでアプリを有効にし、再起動してください。
- **Discord: setup needed**——Client ID がまだありません。**Discord: not running**——
  ステータスの横の **Open Discord** を押してください。アプリは自動的に再接続します。
  **Discord: not installed**——discord.com/download からデスクトップアプリを取得して
  ください。
- ログ：`log show --last 10m --predicate 'subsystem == "com.macmicmuteairpods.app"'`
  またはメニューの **Save Log…**。

## ライセンス

MIT。`LICENSE` を参照してください。このプロジェクトが基づくハードウェアミュートの
アプローチと元の実装は Bryan Oliveira の MicMute（MIT）に由来します；
`THIRD_PARTY_NOTICES.md` を参照してください。Discord RPC サポートは Discord の公開
プロトコルドキュメントから書かれたもので、GPL プロジェクトからのコピーではありま
せん。
