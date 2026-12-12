# Contributing to Mac-Mic-Mute-AirPods

Thanks for your interest! This document explains how to build, test, and
contribute. Please also read our [Code of Conduct](CODE_OF_CONDUCT.md).

## Ways to contribute

- **Bug reports** — include your macOS version, AirPods model, and a diagnostics
  report (**Copy Diagnostics** in the menu) plus a log export (**Save Log…**).
  Never paste OAuth tokens or the contents of `secrets.json` into an issue.
- **Features and fixes** — open an issue first for anything larger than a small
  fix, so we can agree on the approach.
- **Documentation and translations** — the English `README.md` is the source of
  truth; localized versions (`README.ru.md`, `README.zh-CN.md`, …) are welcome
  as separate files following the same structure.
- **Testing** — reports from real hardware (different AirPods generations,
  macOS releases, Discord/PTB/Canary) are especially valuable.

Note: the built-in Discord app ID is limited to the app owner plus 50 invited
testers because Discord declined RPC approval for it. That is a documented
platform limitation, not a bug — see the README's Discord section.

## Development setup

Requirements: an Apple Silicon Mac, macOS 14+, and a Swift 5.9+ toolchain.
Full Xcode is not required; Command Line Tools work, including `swift test`.

```sh
git clone https://github.com/vadkuz/Mac-Mic-Mute-AirPods.git
cd Mac-Mic-Mute-AirPods

./scripts/setup-signing.sh   # stable local signing identity (once)
make test                    # Swift Testing suite
make build                   # builds dist/Mac-Mic-Mute-AirPods.app (arm64)
make install                 # copies it to /Applications
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg                     # distributable .dmg + SHA-256
```

The stable signing identity matters: macOS ties the microphone permission to the
code signature, and the setup script keeps it across rebuilds so you are not
re-prompted after every build.

## Code guidelines

- Follow the [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/).
- **No new dependencies.** The project is deliberately dependency-free (SwiftPM,
  system frameworks only). If you think a dependency is unavoidable, open an
  issue to discuss it first.
- Respect the threading rules documented in the code: CoreAudio listeners live on
  the main run loop, the stem-gesture handler must never re-enter AVFAudio's
  queue, and Discord socket work happens on its dedicated queue.
- Keep behavior consistent when the private stem-gesture SPI is unavailable:
  menu-bar and hotkey muting must always keep working.
- Add or update tests for logic changes (frame codec, PKCE, settings, model,
  secret store). Run `make test` before submitting.

## Pull requests

1. Fork the repository and create a focused branch.
2. Make the change, with tests where applicable.
3. Run `make test` and make sure everything passes.
4. Update the README if behavior, requirements, or setup steps changed.
5. Open the pull request with a clear description of what changed and why.

Small, focused PRs are much easier to review than large ones.

## Security issues

Please do not open public issues for security vulnerabilities or leaked tokens.
Report them privately to the maintainers via GitHub instead.
