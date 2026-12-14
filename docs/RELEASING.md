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

## 2. Discord: RPC scopes

Discord does not grant the `rpc` / `rpc.voice.*` / `identify` scopes to public
applications (RPC is a private beta). For the shared built-in application that
means:

- only the app owner and up to **50 App Testers** can authorize;
- everyone else uses their own Discord application (owners are not subject to
  the tester limit) — see the README for the exact steps.

Portal settings for the shared app: OAuth2 redirect `http://localhost`,
Public Client enabled, scopes `rpc`, `rpc.voice.read`, `rpc.voice.write`,
`identify`. Bake the Client ID into the build with
`DISCORD_CLIENT_ID=... ./scripts/package.sh`, and add early users under
**App Testers** in the Developer Portal.

Do not block releases on RPC approval for the shared application.

## 3. Release checklist

- [ ] `make test` passes.
- [ ] `make dmg` on a clean checkout.
- [ ] Version bumped (`VERSION=…`), build number is the current date/time.
- [ ] Launch on a Mac that never ran the app: onboarding appears, microphone prompt is
      granted, stem press and ⌥⌘M work, Discord authorizes and mirrors mute.
- [ ] `spctl` accepts the DMG and the stapled app.
- [ ] SHA-256 published next to the DMG.
- [ ] `LICENSE` and `THIRD_PARTY_NOTICES.md` are inside `Contents/Resources`.
