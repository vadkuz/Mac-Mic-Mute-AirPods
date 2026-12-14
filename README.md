# Mac-Mic-Mute-AirPods

**English** · [Русский](README.ru.md) · [中文简体](README.zh-CN.md) · [Español](README.es.md) · [हिन्दी](README.hi.md) · [Français](README.fr.md) · [العربية](README.ar.md) · [বাংলা](README.bn.md) · [Português](README.pt.md) · [اردو](README.ur.md) · [Bahasa Indonesia](README.id.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [Naijá](README.pcm.md)

**Website:** <https://mac-mic-mute-airpods.vercel.app/>

A small macOS menu-bar app that mutes the **system microphone everywhere** when you
squeeze the AirPods stem, and keeps **Discord's mute state in sync** when you use the
menu bar, the hotkey, or any other app.

It is built on the approach of [MicMute](https://github.com/bryanoliveira/mac-mic-mute)
(MIT): a real CoreAudio hardware mute, not a per-app flag, plus a silent input stream so
macOS delivers the stem-press gesture to the app. Discord integration is an independent
implementation of Discord's public RPC protocol; no GPL code is used.

## Features

- System-wide hardware mute — works in every app, including apps that ignore Discord's mute.
- AirPods stem press toggles mute (macOS 26+; the private `privateOptInToStemClickMuting` SPI).
- Optional Discord RPC sync: mute/deafen in either direction, per your settings.
- Left-click the menu bar icon to toggle; right-click for the full menu.
- Global hotkey ⌥⌘M (configurable on/off).
- Optional sound feedback and "start at login".
- Ignored-apps list so auto-recorders don't keep the silent tap alive.
- Crash recovery: if the app dies while muted, the next launch unmutes first.
- Diagnostics report and log export from the menu.
- No audio is recorded, stored, or transmitted.

## Requirements

- macOS 14 or newer (the stem gesture itself needs a recent macOS; the app degrades
  gracefully to menu/hotkey muting when the private SPI is unavailable).
- Apple Silicon Mac (arm64).
- AirPods with a press-sensitive stem that supports mute control:
  - AirPods (3rd generation or later)
  - AirPods Pro (all generations)
  - AirPods Max (all generations)

  On other headphones the menu bar and hotkey still mute the hardware mic.
- Discord desktop app, optional.
- To build: Swift 5.9+ toolchain. Full Xcode is not required; Command Line Tools work,
  including `swift test` (the suite uses Apple's Swift Testing, which ships with CLT).

## Install (release build)

1. Open `Mac-Mic-Mute-AirPods-<version>.dmg` and drag **Mac-Mic-Mute-AirPods** into
   **Applications**.
2. Launch it. The first-run guide asks for microphone access and offers Discord
   sync. The app lives in the menu bar — it has no Dock icon.
3. Left-click the mic icon to mute, right-click for the menu, or press ⌥⌘M.

The build targets Apple Silicon (arm64). A notarized release opens with a
double-click. An unnotarized build is blocked by Gatekeeper: right-click the app →
**Open** once, or run
`xattr -dr com.apple.quarantine /Applications/Mac-Mic-Mute-AirPods.app`.

## Build and install from source

```sh
make test     # Swift Testing suite: frame codec, settings, model
make build    # builds dist/Mac-Mic-Mute-AirPods.app (arm64)
make install  # copies it to /Applications
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg      # builds a distributable .dmg with a SHA-256 checksum
```

macOS ties microphone permission to the code signature. Ad-hoc signatures change on
every rebuild, so macOS asks again each time. `./scripts/setup-signing.sh` creates a
stable local identity that `build.sh` then uses, and the permission sticks.

`swift test` works with Command Line Tools alone. The manifest points the compiler at
CLT's bundled Swift Testing macro plugin, because SwiftPM does not add that path on its
own. With full Xcode the extra path is simply ignored.

On first launch the guide explains why the microphone is needed and requests access
from its own button. If you decline, enable the app later in
**System Settings → Privacy & Security → Microphone** and relaunch. The permission is
needed only because macOS routes the stem gesture to apps that can capture audio; the
app opens a silent tap and discards every buffer.

## Packaging a release

`./scripts/package.sh` builds the arm64 app and wraps it into
`dist/Mac-Mic-Mute-AirPods-<version>.dmg` plus a `.sha256` file.

For a build that opens without Gatekeeper warnings, sign with a Developer ID and
notarize:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 ./scripts/package.sh
```

`NOTARY_PROFILE` is a one-time `xcrun notarytool store-credentials` profile. Without
it the script still produces a DMG, signed with the local identity from
`scripts/setup-signing.sh` or ad-hoc. Step-by-step instructions for the Apple and
Discord accounts are in [`docs/RELEASING.md`](docs/RELEASING.md).

## Discord setup (optional)

Authorization uses **PKCE**, so a Client ID is the only thing needed — there is no
Client Secret to create, paste or store. Tokens are kept in a `0600` file at
`~/Library/Application Support/Mac-Mic-Mute-AirPods/secrets.json`, readable only by you.

### Built-in app ID (testers only)

Release builds ship a shared Discord application ID, so testers only have to:

1. Open **Settings → Discord**.
2. Press **Connect**.
3. Approve the prompt in the Discord desktop app.

Discord declined RPC approval for that shared application (developer ticket
#70569101), so it works only for the application owner and up to 50 invited
**App Testers**. Everyone else gets an authorization error with the built-in ID —
use your own application below instead.

### Use your own Discord application (recommended)

Creating your own application makes you its owner, and owners are not subject to
the tester limit:

1. Open <https://discord.com/developers/applications> and create an application.
2. Under **OAuth2**, add `http://localhost` as a redirect URI.
3. Under **OAuth2 → Public Client**, enable it (needed for token refresh without
   a Client Secret).
4. Copy the **Client ID**, paste it into **Settings → Discord**, and press
   **Connect**.

Building from source, you can also bake an ID into the build so users never see
this step:

```sh
DISCORD_CLIENT_ID=123456789012345678 make install
```

Scopes requested: `rpc`, `rpc.voice.read`, `rpc.voice.write`, `identify`.

> In the Developer Portal, OAuth2 → **Public Client** makes the weekly token
> refresh work without a Client Secret. Without it the app simply asks you to
> authorize again when the token expires.

> Discord RPC is a private beta. In December 2026 Discord Developer Support
> declined the `rpc` / `rpc.voice.*` / `identify` scopes for the shared built-in
> application ID (ticket #70569101): these scopes "are not usually granted", and
> the functionality is "not intended to be readily available". On Dec 14, 2026,
> Discord confirmed there is no partner path to these scopes, so the built-in ID
> remains capped at the owner plus 50 App Testers; your own
> application (above) has no such cap. System-wide muting works either way.

Without Discord integration the app still mutes the hardware microphone everywhere;
Discord's own UI just won't reflect the state. Revoke access with **Reset authorization**.

## How it works

| Layer | File | Purpose |
| --- | --- | --- |
| Hardware mute | `Audio/MicController.swift` | CoreAudio `kAudioDevicePropertyMute` on the default input device |
| Mic detection | `Audio/MicUsageWatcher.swift` | CoreAudio process objects: is another app capturing? |
| Silent tap | `Audio/CallStream.swift` | Keeps a permission-holding input stream alive only during calls |
| Stem gesture | `System/StemGesture` (in `AppDelegate`) | `AVAudioApplication` private opt-in + mute-state handler |
| Discord RPC | `Discord/DiscordRPCClient.swift` | Native Unix-socket client, OAuth2 + voice settings |
| Crash guard | `System/CrashGuard.swift` | Session marker, SIGTERM/SIGINT/SIGHUP handlers |
| UI | `App/MenuBarController.swift`, `UI/SettingsView.swift` | Menu bar and SwiftUI settings |

Highlights of the reliability work:

- The stem handler never re-enters AVFAudio's queue (it defers to the main queue).
- The first `GET_VOICE_SETTINGS` snapshot is not treated as a user action, so connecting
  to Discord can't flip the microphone.
- A session marker recovers from SIGKILL/panic: an unclean exit unmutes on next launch.
- Wake-from-sleep rebuilds the watchers and reconnects Discord.
- Discord reconnects with exponential backoff and restarts when the Discord app does.

## Troubleshooting

- **"Stem gesture unavailable"** — the private SPI changed or was removed by a macOS
  update. Menu bar and hotkey muting still work. Check the Diagnostics tab.
- **"Microphone access denied"** — enable the app in System Settings → Privacy &
  Security → Microphone, then relaunch.
- **Discord: setup needed** — no Client ID yet. **Discord: not running** — press
  **Open Discord** next to the status; the app reconnects by itself.
  **Discord: not installed** — get the desktop app from discord.com/download.
- Logs: `log show --last 10m --predicate 'subsystem == "com.macmicmuteairpods.app"'`
  or **Save Log…** in the menu.

## License

MIT. See `LICENSE`. The hardware-mute approach and the original implementation this
project is based on come from MicMute by Bryan Oliveira (MIT); see
`THIRD_PARTY_NOTICES.md`. Discord RPC support was written from Discord's public protocol
documentation, not copied from any GPL project.
