# Mac-Mic-Mute-AirPods

[English](README.md) · [Русский](README.ru.md) · [中文简体](README.zh-CN.md) · **Español** · [हिन्दी](README.hi.md) · [Français](README.fr.md) · [العربية](README.ar.md) · [বাংলা](README.bn.md) · [Português](README.pt.md) · [اردو](README.ur.md) · [Bahasa Indonesia](README.id.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [Naijá](README.pcm.md)

Una pequeña app de barra de menú para macOS que silencia el **micrófono del sistema en
todas partes** cuando aprietas la patilla del AirPods, y mantiene el **estado de silencio
de Discord sincronizado** cuando usas la barra de menú, el atajo de teclado o cualquier
otra app.

Está construida sobre el enfoque de
[MicMute](https://github.com/bryanoliveira/mac-mic-mute) (MIT): un silenciamiento real
por hardware mediante CoreAudio, no una marca por aplicación, más un flujo de entrada
silencioso para que macOS entregue el gesto de presión de la patilla a la app. La
integración con Discord es una implementación independiente del protocolo RPC público
de Discord; no se usa código GPL.

## Funciones

- Silenciamiento por hardware en todo el sistema: funciona en todas las apps, incluidas
  las que ignoran el silencio de Discord.
- Pulsar la patilla del AirPods alterna el silencio (macOS 26+; la SPI privada
  `privateOptInToStemClickMuting`).
- Sincronización opcional con Discord vía RPC: silencio/sordera en ambas direcciones,
  según tus ajustes.
- Clic izquierdo en el icono de la barra de menú para alternar; clic derecho para el
  menú completo.
- Atajo global ⌥⌘M (configurable).
- Comentario sonoro opcional e «iniciar sesión».
- Lista de apps ignoradas para que los grabadores automáticos no mantengan vivo el tap
  silencioso.
- Recuperación ante fallos: si la app muere silenciada, el siguiente inicio desactiva el
  silencio primero.
- Informe de diagnóstico y exportación de registros desde el menú.
- No se graba, almacena ni transmite audio alguno.

## Requisitos

- macOS 14 o posterior (el gesto de la patilla en sí necesita un macOS reciente; la app
  degrada con elegancia al silenciamiento por menú/teclado cuando la SPI privada no
  está disponible).
- Mac con Apple Silicon (arm64).
- AirPods con patilla sensible a la presión que admitan control de silencio:
  - AirPods (3.ª generación o posterior)
  - AirPods Pro (todas las generaciones)
  - AirPods Max (todas las generaciones)

  Con otros auriculares, la barra de menú y el atajo siguen silenciando el micrófono por hardware.
- App de escritorio de Discord, opcional.
- Para compilar: cadena de herramientas Swift 5.9+. No hace falta Xcode completo;
  funcionan las Command Line Tools, incluido `swift test` (la suite usa Swift Testing de
  Apple, incluido en CLT).

## Instalación (compilación de release)

1. Abre `Mac-Mic-Mute-AirPods-<version>.dmg` y arrastra **Mac-Mic-Mute-AirPods** a
   **Applications**.
2. Ábrela. La guía de primer uso pide acceso al micrófono y ofrece la sincronización con
   Discord. La app vive en la barra de menú: no tiene icono en el Dock.
3. Haz clic izquierdo en el icono del micrófono para silenciar, clic derecho para el
   menú, o pulsa ⌥⌘M.

La compilación está pensada para Apple Silicon (arm64). Una release notarizada se abre
con doble clic. Una compilación sin notarizar es bloqueada por Gatekeeper: haz clic
derecho en la app → **Abrir** una vez, o ejecuta
`xattr -dr com.apple.quarantine /Applications/Mac-Mic-Mute-AirPods.app`.

## Compilar e instalar desde el código fuente

```sh
make test     # suite de Swift Testing: códec de tramas, ajustes, modelo
make build    # construye dist/Mac-Mic-Mute-AirPods.app (arm64)
make install  # la copia a /Applications
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg      # construye un .dmg distribuible con suma SHA-256
```

macOS vincula el permiso de micrófono a la firma de código. Las firmas ad-hoc cambian
con cada recompilación, y macOS vuelve a preguntar cada vez. `./scripts/setup-signing.sh`
crea una identidad local estable que `build.sh` usa después, y el permiso se mantiene.

`swift test` funciona solo con las Command Line Tools. El manifiesto apunta el compilador
al plugin de macros de Swift Testing incluido en CLT, porque SwiftPM no añade esa ruta
por sí solo. Con Xcode completo, la ruta extra simplemente se ignora.

Al primer inicio, la guía explica por qué se necesita el micrófono y solicita el acceso
desde su propio botón. Si lo rechazas, habilita después la app en **Ajustes del sistema →
Privacidad y seguridad → Micrófono** y vuelve a iniciarla. El permiso solo hace falta
porque macOS enruta el gesto de la patilla a las apps que pueden capturar audio; la app
abre un tap silencioso y descarta cada búfer.

## Empaquetar una release

`./scripts/package.sh` compila la app arm64 y la empaqueta en
`dist/Mac-Mic-Mute-AirPods-<version>.dmg` más un archivo `.sha256`.

Para una compilación que se abra sin avisos de Gatekeeper, firma con un Developer ID y
notariza:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 ./scripts/package.sh
```

`NOTARY_PROFILE` es un perfil único de `xcrun notarytool store-credentials`. Sin él, el
script igualmente produce un DMG, firmado con la identidad local de
`scripts/setup-signing.sh` o ad-hoc. Las instrucciones paso a paso para las cuentas de
Apple y Discord están en [`docs/RELEASING.md`](docs/RELEASING.md).

## Configuración de Discord (opcional)

La autorización usa **PKCE**, así que solo hace falta un Client ID: no hay Client Secret
que crear, pegar ni almacenar. Los tokens se guardan en un archivo `0600` en
`~/Library/Application Support/Mac-Mic-Mute-AirPods/secrets.json`, legible solo por ti.

### ID de aplicación integrado (solo probadores)

Las compilaciones de release incluyen un ID de aplicación de Discord compartido, así que
los probadores solo tienen que:

1. Abrir **Settings → Discord**.
2. Pulsar **Connect**.
3. Aprobar el aviso en la app de escritorio de Discord.

Discord denegó la aprobación RPC para esa aplicación compartida (ticket de desarrollador
#70569101), así que funciona solo para el propietario de la aplicación y hasta 50
**App Testers** invitados. Todos los demás reciben un error de autorización con el ID
integrado: usa en su lugar tu propia aplicación (abajo).

### Usa tu propia aplicación de Discord (recomendado)

Crear tu propia aplicación te convierte en su propietario, y los propietarios no están
sujetos al límite de probadores:

1. Abre <https://discord.com/developers/applications> y crea una aplicación.
2. En **OAuth2**, añade `http://localhost` como URI de redirección.
3. En **OAuth2 → Public Client**, actívala (necesaria para renovar el token sin Client
   Secret).
4. Copia el **Client ID**, pégalo en **Settings → Discord** y pulsa **Connect**.

Al compilar desde el código fuente, también puedes hornear un ID en la compilación para
que los usuarios nunca vean este paso:

```sh
DISCORD_CLIENT_ID=123456789012345678 make install
```

Scopes solicitados: `rpc`, `rpc.voice.read`, `rpc.voice.write`, `identify`.

> En el Developer Portal, OAuth2 → **Public Client** hace que la renovación semanal del
> token funcione sin Client Secret. Sin ella, la app simplemente te pedirá que vuelvas a
> autorizar cuando el token expire.

> El RPC de Discord es una beta privada. En diciembre de 2026, Discord Developer Support
> denegó los scopes `rpc` / `rpc.voice.*` / `identify` para el ID de aplicación integrado
> compartido (ticket #70569101): estos scopes «normalmente no se conceden» y la
> funcionalidad que habilitan «no está pensada para estar disponible fácilmente». Hasta
> que Discord diga otra cosa, el ID integrado está limitado al propietario más 50 App
> Testers; tu propia aplicación (arriba) no tiene ese límite. El silenciamiento de todo
> el sistema funciona de cualquier modo.

Sin integración con Discord, la app sigue silenciando el micrófono por hardware en todas
partes; solo que la propia interfaz de Discord no reflejará el estado. Revoca el acceso
con **Reset authorization**.

## Cómo funciona

| Capa | Archivo | Propósito |
| --- | --- | --- |
| Silencio por hardware | `Audio/MicController.swift` | CoreAudio `kAudioDevicePropertyMute` en el dispositivo de entrada predeterminado |
| Detección de micrófono | `Audio/MicUsageWatcher.swift` | Objetos de proceso de CoreAudio: ¿alguna otra app está capturando? |
| Tap silencioso | `Audio/CallStream.swift` | Mantiene vivo un flujo de entrada con permiso solo durante llamadas |
| Gesto de la patilla | `System/StemGesture` (en `AppDelegate`) | Opt-in privado de `AVAudioApplication` + manejador de estado de silencio |
| Discord RPC | `Discord/DiscordRPCClient.swift` | Cliente nativo por socket Unix, OAuth2 + ajustes de voz |
| Guardia de fallos | `System/CrashGuard.swift` | Marcador de sesión, manejadores SIGTERM/SIGINT/SIGHUP |
| Interfaz | `App/MenuBarController.swift`, `UI/SettingsView.swift` | Barra de menú y ajustes en SwiftUI |

Aspectos destacados del trabajo de fiabilidad:

- El manejador de la patilla nunca reentra en la cola de AVFAudio (se difiere a la cola
  principal).
- La primera instantánea de `GET_VOICE_SETTINGS` no se trata como acción del usuario,
  así que conectar con Discord no puede voltear el micrófono.
- Un marcador de sesión se recupera de SIGKILL/pánico: una salida sucia desactiva el
  silencio en el siguiente inicio.
- Al despertar del sueño se reconstruyen los observadores y se reconecta Discord.
- Discord se reconecta con backoff exponencial y se reinicia cuando se reinicia la app
  de Discord.

## Solución de problemas

- **«Stem gesture unavailable»**: la SPI privada cambió o fue eliminada por una
  actualización de macOS. El silenciamiento por menú y atajo sigue funcionando. Consulta
  la pestaña Diagnostics.
- **«Microphone access denied»**: habilita la app en Ajustes del sistema → Privacidad y
  seguridad → Micrófono y vuelve a iniciarla.
- **Discord: setup needed**: aún no hay Client ID. **Discord: not running**: pulsa
  **Open Discord** junto al estado; la app se reconecta sola.
  **Discord: not installed**: obtén la app de escritorio en discord.com/download.
- Registros: `log show --last 10m --predicate 'subsystem == "com.macmicmuteairpods.app"'`
  o **Save Log…** en el menú.

## Licencia

MIT. Consulta `LICENSE`. El enfoque de silenciamiento por hardware y la implementación
original en la que se basa este proyecto proceden de MicMute, de Bryan Oliveira (MIT);
consulta `THIRD_PARTY_NOTICES.md`. El soporte RPC de Discord se escribió desde la
documentación pública del protocolo de Discord, sin copiar ningún proyecto GPL.
