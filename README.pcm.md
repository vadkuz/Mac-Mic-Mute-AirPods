# Mac-Mic-Mute-AirPods

[English](README.md) · [Русский](README.ru.md) · [中文简体](README.zh-CN.md) · [Español](README.es.md) · [हिन्दी](README.hi.md) · [Français](README.fr.md) · [العربية](README.ar.md) · [বাংলা](README.bn.md) · [Português](README.pt.md) · [اردو](README.ur.md) · [Bahasa Indonesia](README.id.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · **Naijá**

Na small macOS menu-bar app wey dey mute **di whole system microphone for everiwhere**
wen you squeeze di AirPods stem, and e dey keep **Discord mute status for sync** wen you
use di menu bar, hotkey, or any oda app.

Dem build am from di approach of
[MicMute](https://github.com/bryanoliveira/mac-mic-mute) (MIT): real CoreAudio hardware
mute, no be per-app flag, plus silent input stream make macOS fit deliver di stem-press
gesture to di app. Di Discord integration na independent implementation of Discord public
RPC protocol; dem no use any GPL code.

## Wetin e fit do

- Hardware mute for di whole system — e dey work for everi app, even apps wey dey ignore
  Discord mute.
- Press AirPods stem to toggle mute (macOS 26+; di private
  `privateOptInToStemClickMuting` SPI).
- Optional Discord RPC sync: mute/deafen for both directions, as your settings dey.
- Left-click di menu bar icon to toggle; right-click for di full menu.
- Global hotkey ⌥⌘M (you fit on/off am).
- Optional sound feedback and “start at login”.
- Ignored-apps list so auto-recorders no go keep di silent tap alive.
- Crash recovery: if di app die wen e dey muted, di next launch go unmute first.
- Diagnostics report and log export from di menu.
- Dem no dey record, store, or send any audio.

## Wetin you need

- macOS 14 or newer (di stem gesture sef need recent macOS; di app go degrade gracefully
  to menu/hotkey muting wen di private SPI no dey available).
- Apple Silicon Mac (arm64).
- AirPods wit press-sensitive stem wey support mute control:
  - AirPods (3rd gen or later)
  - AirPods Pro (all generations)
  - AirPods Max (all generations)

  For oda headfones, di menu bar and hotkey still dey mute di hardware mic.
- Discord desktop app, optional.
- To build: Swift 5.9+ toolchain. You no need full Xcode; Command Line Tools dey work,
  including `swift test` (di suite dey use Apple Swift Testing wey dey come wit CLT).

## How to install (release build)

1. Open `Mac-Mic-Mute-AirPods-<version>.dmg` and drag **Mac-Mic-Mute-AirPods** enter
   **Applications**.
2. Launch am. Di first-run guide go ask for microphone access and offer Discord sync. Di
   app dey live for di menu bar — e no get Dock icon.
3. Left-click di mic icon to mute, right-click for di menu, or press ⌥⌘M.

Di build target Apple Silicon (arm64). Notarized release go open wit double-click.
Unnotarized build Gatekeeper go block am: right-click di app → **Open** once, or run
`xattr -dr com.apple.quarantine /Applications/Mac-Mic-Mute-AirPods.app`.

## Build and install from source

```sh
make test     # Swift Testing suite: frame codec, settings, model
make build    # dey build dist/Mac-Mic-Mute-AirPods.app (arm64)
make install  # dey copy am go /Applications
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg      # dey build distributable .dmg wit SHA-256 checksum
```

macOS dey tie microphone permission to code signature. Ad-hoc signatures dey change for
everi rebuild, so macOS go ask again everi time. `./scripts/setup-signing.sh` dey create
stable local identity wey `build.sh` go use after, and di permission go stay.

`swift test` dey work wit only Command Line Tools. Di manifest dey point compiler go CLT
bundled Swift Testing macro plugin, because SwiftPM no dey add dat path by itself. Wit
full Xcode, di extra path go just dey ignored.

For first launch, di guide go explain why dem need di microphone and request access from
im own button. If you decline, enable di app later for **System Settings → Privacy &
Security → Microphone** and relaunch. Di permission na only because macOS dey route di
stem gesture to apps wey fit capture audio; di app dey open silent tap and throw away
everi buffer.

## Package a release

`./scripts/package.sh` dey build di arm64 app and wrap am enter
`dist/Mac-Mic-Mute-AirPods-<version>.dmg` plus `.sha256` file.

For build wey go open without Gatekeeper warning, sign wit Developer ID and notarize:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 ./scripts/package.sh
```

`NOTARY_PROFILE` na one-time `xcrun notarytool store-credentials` profile. Without am, di
script still dey produce DMG, signed wit local identity from `scripts/setup-signing.sh`
or ad-hoc. Step-by-step instructions for Apple and Discord accounts dey for
[`docs/RELEASING.md`](docs/RELEASING.md).

## Discord setup (optional)

Authorization dey use **PKCE**, so na only Client ID you need — no Client Secret to
create, paste, or store. Dem dey keep tokens for `0600` file for
`~/Library/Application Support/Mac-Mic-Mute-AirPods/secrets.json`, only you fit read am.

### Built-in app ID (testers only)

Release builds dey come wit shared Discord application ID, so testers only need to:

1. Open **Settings → Discord**.
2. Press **Connect**.
3. Approve di prompt for Discord desktop app.

Discord don decline RPC approval for dat shared application (developer ticket
#70569101), so e dey work only for di application owner and up to 50 invited **App
Testers**. Everibody else go get authorization error wit di built-in ID — use your own
application below instead.

### Use your own Discord application (recommended)

To create your own application go make you di owner, and owners no dey under di tester
limit:

1. Open <https://discord.com/developers/applications> and create application.
2. Under **OAuth2**, add `http://localhost` as redirect URI.
3. Under **OAuth2 → Public Client**, enable am (e dey needed for token refresh without
   Client Secret).
4. Copy di **Client ID**, paste am enter **Settings → Discord**, and press **Connect**.

Wen you dey build from source, you fit also bake ID enter di build so users no go ever see
dis step:

```sh
DISCORD_CLIENT_ID=123456789012345678 make install
```

Scopes wey dem request: `rpc`, `rpc.voice.read`, `rpc.voice.write`, `identify`.

> For Developer Portal, OAuth2 → **Public Client** dey make weekly token refresh work
> without Client Secret. Without am, di app go just ask you to authorize again wen token
> expire.

> Discord RPC na private beta. For December 2026, Discord Developer Support don decline
> di `rpc` / `rpc.voice.*` / `identify` scopes for di shared built-in application ID
> (ticket #70569101): dem tok say dese scopes “no be normally granted”, and di
> functionality wey dem enable “no be intended to dey readily available”. Until Discord
> talk oda thing, di built-in ID dey capped at owner plus 50 App Testers; your own
> application (wey dey up) no get dat cap. System-wide muting dey work either way.

Without Discord integration, di app still dey mute di hardware microphone everiwhere; na
just Discord own UI no go reflect di state. Revoke access wit **Reset authorization**.

## How e dey work

| Layer | File | Purpose |
| --- | --- | --- |
| Hardware mute | `Audio/MicController.swift` | CoreAudio `kAudioDevicePropertyMute` for default input device |
| Mic detection | `Audio/MicUsageWatcher.swift` | CoreAudio process objects: whether anoda app dey capture? |
| Silent tap | `Audio/CallStream.swift` | Dey keep permission-holding input stream alive only during calls |
| Stem gesture | `System/StemGesture` (for `AppDelegate`) | `AVAudioApplication` private opt-in + mute-state handler |
| Discord RPC | `Discord/DiscordRPCClient.swift` | Native Unix-socket client, OAuth2 + voice settings |
| Crash guard | `System/CrashGuard.swift` | Session marker, SIGTERM/SIGINT/SIGHUP handlers |
| UI | `App/MenuBarController.swift`, `UI/SettingsView.swift` | Menu bar and SwiftUI settings |

Highlights of di reliability work:

- Di stem handler no dey ever re-enter AVFAudio queue (e dey defer go main queue).
- Di first `GET_VOICE_SETTINGS` snapshot no be treated as user action, so connecting to
  Discord no fit flip di microphone.
- Session marker dey recover from SIGKILL/panic: unclean exit go unmute for next launch.
- Wake-from-sleep dey rebuild di watchers and reconnect Discord.
- Discord dey reconnect wit exponential backoff and restart wen Discord app restart.

## Troubleshooting

- **“Stem gesture unavailable”** — di private SPI don change or macOS update don remove
  am. Menu bar and hotkey muting still dey work. Check di Diagnostics tab.
- **“Microphone access denied”** — enable di app for System Settings → Privacy &
  Security → Microphone, then relaunch.
- **Discord: setup needed** — no Client ID yet. **Discord: not running** — press **Open
  Discord** near di status; di app go reconnect by itself.
  **Discord: not installed** — get di desktop app from discord.com/download.
- Logs: `log show --last 10m --predicate 'subsystem == "com.macmicmuteairpods.app"'` or
  **Save Log…** for di menu.

## License

MIT. See `LICENSE`. Di hardware-mute approach and di original implementation wey dis
project based on come from MicMute by Bryan Oliveira (MIT); see
`THIRD_PARTY_NOTICES.md`. Dem write Discord RPC support from Discord public protocol
documentation, dem no copy am from any GPL project.
