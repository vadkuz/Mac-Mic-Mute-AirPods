# Mac-Mic-Mute-AirPods

[English](README.md) · [Русский](README.ru.md) · [中文简体](README.zh-CN.md) · [Español](README.es.md) · [हिन्दी](README.hi.md) · [Français](README.fr.md) · [العربية](README.ar.md) · [বাংলা](README.bn.md) · [Português](README.pt.md) · [اردو](README.ur.md) · [Bahasa Indonesia](README.id.md) · **Deutsch** · [日本語](README.ja.md) · [Naijá](README.pcm.md)

Eine kleine macOS-Menüleisten-App, die das **Mikrofon des Systems überall stummschaltet**,
wenn du den AirPods-Stegel drückst, und den **Stummschalt-Status von Discord synchron
hält**, wenn du die Menüleiste, den Hotkey oder eine beliebige andere App verwendest.

Sie baut auf dem Ansatz von
[MicMute](https://github.com/bryanoliveira/mac-mic-mute) (MIT) auf: echtes
CoreAudio-Hardware-Stummschalten statt eines Flags pro App, plus ein stiller
Eingabestream, damit macOS die Stegel-Geste an die App liefert. Die Discord-Integration
ist eine unabhängige Implementierung des öffentlichen RPC-Protokolls von Discord; es
wird kein GPL-Code verwendet.

## Funktionen

- Hardware-Stummschaltung im ganzen System — funktioniert in jeder App, auch in solchen,
  die Discords Stummschaltung ignorieren.
- AirPods-Stegel drücken schaltet stumm (macOS 26+; die private SPI
  `privateOptInToStemClickMuting`).
- Optionale Discord-RPC-Synchronisation: Stumm/Deafen in beide Richtungen, nach deinen
  Einstellungen.
- Linksklick auf das Menüleistensymbol zum Umschalten; Rechtsklick für das volle Menü.
- Globaler Hotkey ⌥⌘M (ein-/ausschaltbar).
- Optionales Sound-Feedback und „beim Anmelden starten“.
- Ignorierte-Apps-Liste, damit Auto-Recorder den stillen Tap nicht am Leben halten.
- Crash-Wiederherstellung: Stirbt die App im stummen Zustand, schaltet der nächste Start
  zuerst die Stummschaltung aus.
- Diagnosebericht und Log-Export aus dem Menü.
- Es wird kein Audio aufgezeichnet, gespeichert oder übertragen.

## Voraussetzungen

- macOS 14 oder neuer (die Stegel-Geste selbst braucht ein aktuelles macOS; die App
  degradiert elegant auf Stummschaltung über Menü/Hotkey, wenn die private SPI nicht
  verfügbar ist).
- Apple-Silicon-Mac (arm64).
- AirPods mit druckempfindlichem Stegel und Stummschalt-Steuerung:
  - AirPods (3. Generation oder neuer)
  - AirPods Pro (alle Generationen)
  - AirPods Max (alle Generationen)

  Bei anderen Kopfhörern schalten Menüleiste und Hotkey das Hardware-Mikrofon weiterhin stumm.
- Discord-Desktop-App, optional.
- Zum Bauen: Swift-5.9+-Toolchain. Vollständiges Xcode ist nicht erforderlich; die
  Command Line Tools funktionieren, einschließlich `swift test` (die Suite nutzt Apples
  Swift Testing, das mit CLT ausgeliefert wird).

## Installation (Release-Build)

1. Öffne `Mac-Mic-Mute-AirPods-<version>.dmg` und ziehe **Mac-Mic-Mute-AirPods** in
   **Programme**.
2. Starte sie. Die Anleitung beim ersten Start fragt nach Mikrofonzugriff und bietet die
   Discord-Synchronisation an. Die App lebt in der Menüleiste — sie hat kein
   Dock-Symbol.
3. Klicke links auf das Mikrofon-Symbol zum Stummschalten, rechts für das Menü oder
   drücke ⌥⌘M.

Der Build zielt auf Apple Silicon (arm64). Ein notarisiertes Release öffnet sich per
Doppelklick. Ein nicht notarisierter Build wird von Gatekeeper blockiert: Rechtsklick auf
die App → einmal **Öffnen**, oder führe aus
`xattr -dr com.apple.quarantine /Applications/Mac-Mic-Mute-AirPods.app`.

## Aus dem Quellcode bauen und installieren

```sh
make test     # Swift-Testing-Suite: Frame-Codec, Einstellungen, Modell
make build    # baut dist/Mac-Mic-Mute-AirPods.app (arm64)
make install  # kopiert nach /Applications
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg      # baut ein verteilbares .dmg mit SHA-256-Prüfsumme
```

macOS bindet die Mikrofon-Erlaubnis an die Codesignatur. Ad-hoc-Signaturen ändern sich
bei jedem Neu-Build, sodass macOS jedes Mal erneut fragt. `./scripts/setup-signing.sh`
erstellt eine stabile lokale Identität, die `build.sh` dann verwendet, und die Erlaubnis
bleibt bestehen.

`swift test` funktioniert mit nur den Command Line Tools. Das Manifest verweist den
Compiler auf das mit CLT ausgelieferte Swift-Testing-Makro-Plugin, weil SwiftPM diesen
Pfad nicht selbst hinzufügt. Mit vollem Xcode wird der Extra-Pfad einfach ignoriert.

Beim ersten Start erklärt die Anleitung, warum das Mikrofon gebraucht wird, und fordert
den Zugriff über ihre eigene Schaltfläche an. Wenn du ablehnst, aktiviere die App später
in **Systemeinstellungen → Datenschutz & Sicherheit → Mikrofon** und starte neu. Die
Erlaubnis wird nur benötigt, weil macOS die Stegel-Geste nur an Apps weiterleitet, die
Audio erfassen können; die App öffnet einen stillen Tap und verwirft jeden Puffer.

## Ein Release paketieren

`./scripts/package.sh` baut die arm64-App und verpackt sie in
`dist/Mac-Mic-Mute-AirPods-<version>.dmg` plus eine `.sha256`-Datei.

Für einen Build, der sich ohne Gatekeeper-Warnungen öffnen lässt, signiere mit einer
Developer ID und notarisiere:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 ./scripts/package.sh
```

`NOTARY_PROFILE` ist ein einmaliges `xcrun notarytool store-credentials`-Profil. Ohne es
erzeugt das Skript trotzdem ein DMG, signiert mit der lokalen Identität aus
`scripts/setup-signing.sh` oder ad-hoc. Schritt-für-Schritt-Anleitungen für die Apple- und
Discord-Konten stehen in [`docs/RELEASING.md`](docs/RELEASING.md).

## Discord einrichten (optional)

Die Autorisierung nutzt **PKCE**, sodass nur eine Client-ID nötig ist — kein Client
Secret muss erstellt, eingefügt oder gespeichert werden. Tokens werden in einer
`0600`-Datei unter `~/Library/Application Support/Mac-Mic-Mute-AirPods/secrets.json`
gespeichert, nur für dich lesbar.

### Eingebaute App-ID (nur Tester)

Release-Builds werden mit einer gemeinsamen Discord-Anwendungs-ID ausgeliefert, sodass
Tester nur Folgendes tun müssen:

1. **Settings → Discord** öffnen.
2. **Connect** drücken.
3. Die Aufforderung in der Discord-Desktop-App bestätigen.

Discord hat die RPC-Freigabe für diese gemeinsame Anwendung abgelehnt
(Entwickler-Ticket #70569101), sodass sie nur für den Anwendungsbesitzer und bis zu 50
eingeladene **App Testers** funktioniert. Alle anderen erhalten mit der eingebauten ID
einen Autorisierungsfehler — verwende stattdessen unten deine eigene Anwendung.

### Verwende deine eigene Discord-Anwendung (empfohlen)

Eine eigene Anwendung zu erstellen macht dich zu ihrem Besitzer, und Besitzer unterliegen
nicht dem Tester-Limit:

1. Öffne <https://discord.com/developers/applications> und erstelle eine Anwendung.
2. Füge unter **OAuth2** `http://localhost` als Redirect-URI hinzu.
3. Aktiviere unter **OAuth2 → Public Client** diese Option (nötig für Token-Refresh ohne
   Client Secret).
4. Kopiere die **Client-ID**, füge sie in **Settings → Discord** ein und drücke
   **Connect**.

Beim Bauen aus dem Quellcode kannst du eine ID auch in den Build einbacken, sodass
Benutzer diesen Schritt nie sehen:

```sh
DISCORD_CLIENT_ID=123456789012345678 make install
```

Angeforderte Scopes: `rpc`, `rpc.voice.read`, `rpc.voice.write`, `identify`.

> Im Developer Portal lässt OAuth2 → **Public Client** den wöchentlichen Token-Refresh
> ohne Client Secret funktionieren. Ohne sie fordert die App einfach erneut zur
> Autorisierung auf, wenn der Token abläuft.

> Discord-RPC ist eine private Beta. Im Dezember 2026 lehnte der Discord Developer
> Support die Scopes `rpc` / `rpc.voice.*` / `identify` für die gemeinsame eingebaute
> Anwendungs-ID ab (Ticket #70569101): Diese Scopes werden „normalerweise nicht
> gewährt“, und die von ihnen ermöglichte Funktionalität ist „nicht dafür gedacht, leicht
> verfügbar zu sein“. Bis Discord etwas anderes sagt, ist die eingebaute ID auf den
> Besitzer plus 50 App Testers beschränkt; deine eigene Anwendung (oben) hat keine solche
> Grenze. Die systemweite Stummschaltung funktioniert in beiden Fällen.

Ohne Discord-Integration schaltet die App das Hardware-Mikrofon trotzdem überall stumm;
nur Discords eigene Oberfläche zeigt den Status nicht an. Widerrufe den Zugriff mit
**Reset authorization**.

## So funktioniert es

| Ebene | Datei | Zweck |
| --- | --- | --- |
| Hardware-Stummschaltung | `Audio/MicController.swift` | CoreAudio `kAudioDevicePropertyMute` auf dem Standard-Eingabegerät |
| Mikrofon-Erkennung | `Audio/MicUsageWatcher.swift` | CoreAudio-Prozessobjekte: erfasst eine andere App? |
| Stiller Tap | `Audio/CallStream.swift` | Hält einen Eingabestream mit Berechtigung nur während Anrufen am Leben |
| Stegel-Geste | `System/StemGesture` (in `AppDelegate`) | Privates Opt-in von `AVAudioApplication` + Mute-State-Handler |
| Discord RPC | `Discord/DiscordRPCClient.swift` | Nativer Unix-Socket-Client, OAuth2 + Voice-Einstellungen |
| Crash-Guard | `System/CrashGuard.swift` | Sitzungsmarker, SIGTERM-/SIGINT-/SIGHUP-Handler |
| Oberfläche | `App/MenuBarController.swift`, `UI/SettingsView.swift` | Menüleiste und SwiftUI-Einstellungen |

Höhepunkte der Zuverlässigkeitsarbeit:

- Der Stegel-Handler betritt niemals die AVFAudio-Warteschlange erneut (er stellt auf die
  Hauptwarteschlange zurück).
- Der erste `GET_VOICE_SETTINGS`-Snapshot wird nicht als Benutzeraktion behandelt, sodass
  das Verbinden mit Discord das Mikrofon nicht umschalten kann.
- Ein Sitzungsmarker erholt sich von SIGKILL/Panik: Ein unsauberes Beenden schaltet beim
  nächsten Start die Stummschaltung aus.
- Das Aufwachen aus dem Ruhezustand baut die Beobachter neu auf und verbindet Discord
  erneut.
- Discord verbindet sich mit exponentiellem Backoff neu und startet neu, wenn die
  Discord-App neu startet.

## Fehlerbehebung

- **„Stem gesture unavailable“** — die private SPI wurde geändert oder durch ein
  macOS-Update entfernt. Stummschaltung über Menüleiste und Hotkey funktioniert weiterhin.
  Siehe den Tab Diagnostics.
- **„Microphone access denied“** — aktiviere die App in Systemeinstellungen →
  Datenschutz & Sicherheit → Mikrofon und starte neu.
- **Discord: setup needed** — noch keine Client-ID. **Discord: not running** — drücke
  **Open Discord** neben dem Status; die App verbindet sich selbst neu.
  **Discord: not installed** — hole die Desktop-App von discord.com/download.
- Logs: `log show --last 10m --predicate 'subsystem == "com.macmicmuteairpods.app"'` oder
  **Save Log…** im Menü.

## Lizenz

MIT. Siehe `LICENSE`. Der Hardware-Stummschalt-Ansatz und die ursprüngliche
Implementierung, auf der dieses Projekt basiert, stammen von MicMute von Bryan Oliveira
(MIT); siehe `THIRD_PARTY_NOTICES.md`. Die Discord-RPC-Unterstützung wurde aus der
öffentlichen Protokolldokumentation von Discord geschrieben und nicht aus einem
GPL-Projekt kopiert.
