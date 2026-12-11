# Releasing Mac-Mic-Mute-AirPods

Two external services decide whether other people can just download and use the app:
Apple (Gatekeeper/notarization) and Discord (RPC approval). Everything else is already
handled by `build.sh` and `scripts/package.sh`.

## 1. Apple: signing and notarization

Required for a build that opens with a double-click on someone else's Mac. Without it,
users must right-click → **Open** or remove the quarantine attribute manually.

### One-time setup (you do this once)

1. Enroll in the Apple Developer Program (~$99/year).
2. Create a **Developer ID Application** certificate:
   - Xcode → Settings → Accounts → Manage Certificates → **+** → Developer ID Application, or
   - <https://developer.apple.com/account/resources/certificates> → Certificates → **+**.
3. Install the certificate and its private key in your login keychain.
   Check it is visible:
   ```sh
   security find-identity -v -p codesigning
   ```
4. Store notarization credentials once:
   ```sh
   xcrun notarytool store-credentials "mac-mic-mute-airpods" \
     --apple-id "you@example.com" \
     --team-id "YOURTEAMID" \
     --password "app-specific-password"
   ```

### Every release

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 \
./scripts/package.sh
```

`package.sh` then:

- builds an Apple Silicon (`arm64`) app,
- signs it with hardened runtime and a secure timestamp,
- submits the app to the notary service and staples the ticket,
- builds `dist/Mac-Mic-Mute-AirPods-<version>.dmg`,
- notarizes and staples the DMG,
- writes `dist/Mac-Mic-Mute-AirPods-<version>.dmg.sha256`.

### Verify before publishing

```sh
spctl -a -vv /Applications/Mac-Mic-Mute-AirPods.app   # accepted, source=Notarized Developer ID
codesign -dv --verbose=2 dist/Mac-Mic-Mute-AirPods.app
xcrun stapler validate dist/Mac-Mic-Mute-AirPods-1.0.0.dmg
```

Notes:

- The microphone permission is tied to the code signature. A Developer ID identity is
  stable across versions, so users are not asked again after an update.
- The app uses a private AVFAudio SPI for the stem gesture, so it cannot go to the Mac
  App Store. Direct distribution with notarization is the supported path.
- Hardened runtime is enabled automatically whenever `SIGN_IDENTITY` starts with
  `Developer ID`. No entitlements are needed for audio input; macOS handles it via TCC.

## 2. Discord: RPC approval

RPC access is restricted while the application is unapproved:

- only the app owner and up to **50 testers** can authorize,
- testers must be added in the Developer Portal,
- after approval the limit is removed.

### Portal settings for the shared app

1. <https://discord.com/developers/applications> → your application.
2. **OAuth2** → add redirect URI `http://localhost`.
3. **OAuth2 → Public Client**: enabled (needed for refresh tokens without a secret).
4. Copy the **Client ID** and bake it into the build:
   ```sh
   DISCORD_CLIENT_ID=123456789012345678 ./scripts/package.sh
   ```
5. For each early user: **App Testers** → add their Discord account.

Scopes requested by the app: `rpc`, `rpc.voice.read`, `rpc.voice.write`, `identify`.

### Reality check: there is no approval button

RPC is a **private beta**. The Developer Portal has no "Apply for RPC" form, and the
public docs only describe the tester list. Discord keeps a whitelist of approved
applications (Overlayed, StreamDeck, Streamkit and a few others); approval is granted
case by case, usually to established integrations. A small open-source app may simply
never get an answer, so do not block a release on it.

### What works today: App Testers (up to 50)

1. <https://discord.com/developers/applications> → your application.
2. **App Testers** in the left sidebar.
3. Add each early user by Discord username or user ID.
4. They can now authorize the app and use Discord sync; everyone else gets an
   authorization error until the application is approved.

The owner of the application always has access, which is why "create your own
application" is a working fallback for advanced users.

### Requesting approval

1. Open <https://support-dev.discord.com> → **Submit a request** (Developer Support).
2. Choose the closest category (application review / RPC / API access).
3. Include: Client ID, repository or download link, the exact scopes, why the app needs
   them, what data it touches, and screenshots of the feature. A ready-to-adapt text:

   ```text
   Subject: RPC access request for Mac-Mic-Mute-AirPods (Client ID 1579232995510853744)

   Hello Discord Developer Support,

   I maintain Mac-Mic-Mute-AirPods, an open-source macOS menu-bar app that mirrors the
   hardware microphone mute state with Discord's voice mute state over the local RPC
   IPC socket. It is not a bot and not an Activity.

   Scopes used: rpc, rpc.voice.read, rpc.voice.write, identify.
   Commands: AUTHORIZE, AUTHENTICATE, GET_VOICE_SETTINGS, SET_VOICE_SETTINGS,
   SUBSCRIBE (VOICE_SETTINGS_UPDATE).

   Repository: <link>
   Client ID: 1579232995510853744
   Distribution: direct download (signed DMG), not the Mac App Store.
   Data: no audio is recorded, stored or transmitted; OAuth tokens stay on the user's
   Mac in a 0600 file. OAuth2 uses PKCE with a public client and redirect
   http://localhost.

   The app currently only works for App Testers (50 limit). Could the application be
   added to the RPC whitelist so any Discord user can use it? If there is a different
   process for RPC access in 2026, please point me to it.

   Thank you.
   ```

4. Wait for a reply. Approval is granted by Discord, not by the app; nothing in the
   codebase can bypass the tester limit.

### Fallbacks

- Ship the app with the 50-tester limit and say so in the README: system-wide mute works
  for everyone, Discord sync is for testers.
- Advanced users can create **their own** Discord application (owner access needs no
  approval) and paste its Client ID in Settings → Discord.
- Discord's Social SDK is the recommended path for new integrations, but it covers
  friends/voice chat, not control of the desktop client's mute state, so it does not
  replace this use case.

## 3. Release checklist

- [ ] `make test` passes.
- [ ] `make dmg` on a clean checkout.
- [ ] Version bumped (`VERSION=…`), build number is the current date/time.
- [ ] Launch on a Mac that never ran the app: onboarding appears, microphone prompt is
      granted, stem press and ⌥⌘M work, Discord authorizes and mirrors mute.
- [ ] `spctl` accepts the DMG and the stapled app.
- [ ] SHA-256 published next to the DMG.
- [ ] `LICENSE` and `THIRD_PARTY_NOTICES.md` are inside `Contents/Resources`.
