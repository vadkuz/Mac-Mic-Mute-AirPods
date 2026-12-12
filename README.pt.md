# Mac-Mic-Mute-AirPods

[English](README.md) · [Русский](README.ru.md) · [中文简体](README.zh-CN.md) · [Español](README.es.md) · [हिन्दी](README.hi.md) · [Français](README.fr.md) · [العربية](README.ar.md) · [বাংলা](README.bn.md) · **Português** · [اردو](README.ur.md) · [Bahasa Indonesia](README.id.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [Naijá](README.pcm.md)

Um pequeno app de barra de menus para macOS que silencia o **microfone do sistema em
toda parte** quando você aperta a haste dos AirPods, e mantém o **estado de mudo do
Discord sincronizado** quando você usa a barra de menus, o atalho ou qualquer outro app.

Ele é baseado na abordagem do [MicMute](https://github.com/bryanoliveira/mac-mic-mute)
(MIT): um mudo de hardware real via CoreAudio, e não uma flag por aplicativo, mais um
fluxo de entrada silencioso para que o macOS entregue o gesto de pressionar a haste ao
app. A integração com o Discord é uma implementação independente do protocolo RPC
público do Discord; nenhum código GPL é usado.

## Recursos

- Mudo de hardware em todo o sistema — funciona em todos os apps, incluindo os que
  ignoram o mudo do Discord.
- Pressionar a haste dos AirPods alterna o mudo (macOS 26+; a SPI privada
  `privateOptInToStemClickMuting`).
- Sincronização RPC opcional com o Discord: mudo/ensurdecimento em ambas as direções,
  conforme suas configurações.
- Clique esquerdo no ícone da barra de menus para alternar; clique direito para o menu
  completo.
- Atalho global ⌥⌘M (configurável).
- Feedback sonoro opcional e "iniciar ao fazer login".
- Lista de apps ignorados para que gravadores automáticos não mantenham o tap silencioso
  vivo.
- Recuperação de falhas: se o app morrer silenciado, a próxima inicialização remove o
  mudo primeiro.
- Relatório de diagnóstico e exportação de log pelo menu.
- Nenhum áudio é gravado, armazenado ou transmitido.

## Requisitos

- macOS 14 ou mais novo (o gesto da haste em si precisa de um macOS recente; o app degrada
  graciosamente para mudo pelo menu/atalho quando a SPI privada está indisponível).
- Mac com Apple Silicon (arm64).
- AirPods com haste sensível à pressão que suporte controle de mudo:
  - AirPods (3.ª geração ou posterior)
  - AirPods Pro (todas as gerações)
  - AirPods Max (todas as gerações)

  Em outros fones, a barra de menus e o atalho ainda silenciam o microfone de hardware.
- App para desktop do Discord, opcional.
- Para compilar: toolchain Swift 5.9+. Xcode completo não é necessário; as Command Line
  Tools funcionam, incluindo `swift test` (a suíte usa o Swift Testing da Apple, que vem
  com o CLT).

## Instalação (build de release)

1. Abra `Mac-Mic-Mute-AirPods-<version>.dmg` e arraste **Mac-Mic-Mute-AirPods** para
   **Applications**.
2. Inicie-o. O guia de primeira execução pede acesso ao microfone e oferece a
   sincronização com o Discord. O app vive na barra de menus — não tem ícone no Dock.
3. Clique esquerdo no ícone do microfone para silenciar, clique direito para o menu, ou
   pressione ⌥⌘M.

O build tem como alvo Apple Silicon (arm64). Uma release notarizada abre com um clique
duplo. Um build não notarizado é bloqueado pelo Gatekeeper: clique com o botão direito no
app → **Abrir** uma vez, ou execute
`xattr -dr com.apple.quarantine /Applications/Mac-Mic-Mute-AirPods.app`.

## Compilar e instalar a partir do código-fonte

```sh
make test     # suíte Swift Testing: codec de quadros, configurações, modelo
make build    # constrói dist/Mac-Mic-Mute-AirPods.app (arm64)
make install  # copia para /Applications
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg      # constrói um .dmg distribuível com soma de verificação SHA-256
```

O macOS vincula a permissão do microfone à assinatura de código. Assinaturas ad-hoc
mudam a cada recompilação, então o macOS pergunta de novo toda vez.
`./scripts/setup-signing.sh` cria uma identidade local estável que `build.sh` usa depois,
e a permissão permanece.

`swift test` funciona só com as Command Line Tools. O manifesto aponta o compilador para o
plugin de macros do Swift Testing incluído no CLT, porque o SwiftPM não adiciona esse
caminho por conta própria. Com o Xcode completo, o caminho extra é simplesmente ignorado.

Na primeira execução, o guia explica por que o microfone é necessário e solicita o acesso
a partir do próprio botão. Se você recusar, habilite o app depois em **Ajustes do Sistema →
Privacidade e Segurança → Microfone** e reinicie. A permissão só é necessária porque o
macOS roteia o gesto da haste apenas para apps que podem capturar áudio; o app abre um tap
silencioso e descarta cada buffer.

## Empacotar uma release

`./scripts/package.sh` compila o app arm64 e o empacota em
`dist/Mac-Mic-Mute-AirPods-<version>.dmg` mais um arquivo `.sha256`.

Para um build que abre sem avisos do Gatekeeper, assine com um Developer ID e notarize:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 ./scripts/package.sh
```

`NOTARY_PROFILE` é um perfil único de `xcrun notarytool store-credentials`. Sem ele, o
script ainda produz um DMG, assinado com a identidade local de
`scripts/setup-signing.sh` ou ad-hoc. Instruções passo a passo para as contas Apple e
Discord estão em [`docs/RELEASING.md`](docs/RELEASING.md).

## Configuração do Discord (opcional)

A autorização usa **PKCE**, então só é necessário um Client ID — não há Client Secret para
criar, colar ou armazenar. Os tokens ficam em um arquivo `0600` em
`~/Library/Application Support/Mac-Mic-Mute-AirPods/secrets.json`, legível apenas por você.

### ID de aplicativo embutido (somente testadores)

Builds de release acompanham um ID de aplicativo do Discord compartilhado, então os
testadores só precisam:

1. Abrir **Settings → Discord**.
2. Pressionar **Connect**.
3. Aprovar o prompt no app para desktop do Discord.

O Discord recusou a aprovação RPC para esse aplicativo compartilhado (ticket do
desenvolvedor #70569101), então ele funciona apenas para o proprietário do aplicativo e
para até 50 **App Testers** convidados. Todos os outros receberão um erro de autorização
com o ID embutido — use o seu próprio aplicativo abaixo.

### Use o seu próprio aplicativo do Discord (recomendado)

Criar o seu próprio aplicativo faz de você o proprietário dele, e proprietários não estão
sujeitos ao limite de testadores:

1. Abra <https://discord.com/developers/applications> e crie um aplicativo.
2. Em **OAuth2**, adicione `http://localhost` como URI de redirecionamento.
3. Em **OAuth2 → Public Client**, ative-o (necessário para a renovação do token sem um
   Client Secret).
4. Copie o **Client ID**, cole-o em **Settings → Discord** e pressione **Connect**.

Ao compilar a partir do código-fonte, você também pode embutir um ID no build para que os
usuários nunca vejam esta etapa:

```sh
DISCORD_CLIENT_ID=123456789012345678 make install
```

Scopes solicitados: `rpc`, `rpc.voice.read`, `rpc.voice.write`, `identify`.

> No Developer Portal, OAuth2 → **Public Client** faz a renovação semanal do token
> funcionar sem um Client Secret. Sem ela, o app simplesmente pede para você autorizar de
> novo quando o token expirar.

> O RPC do Discord é um beta privado. Em dezembro de 2026, o Discord Developer Support
> recusou os scopes `rpc` / `rpc.voice.*` / `identify` para o ID de aplicativo embutido
> compartilhado (ticket #70569101): esses scopes "normalmente não são concedidos", e a
> funcionalidade que eles habilitam "não é destinada a ficar prontamente disponível".
> Até que o Discord diga outra coisa, o ID embutido está limitado ao proprietário mais 50
> App Testers; o seu próprio aplicativo (acima) não tem esse limite. O silenciamento em
> todo o sistema funciona de qualquer forma.

Sem a integração com o Discord, o app ainda silencia o microfone de hardware em toda
parte; apenas a própria interface do Discord não refletirá o estado. Revogue o acesso com
**Reset authorization**.

## Como funciona

| Camada | Arquivo | Finalidade |
| --- | --- | --- |
| Mudo de hardware | `Audio/MicController.swift` | CoreAudio `kAudioDevicePropertyMute` no dispositivo de entrada padrão |
| Detecção do microfone | `Audio/MicUsageWatcher.swift` | Objetos de processo do CoreAudio: outro app está capturando? |
| Tap silencioso | `Audio/CallStream.swift` | Mantém um fluxo de entrada com permissão vivo apenas durante chamadas |
| Gesto da haste | `System/StemGesture` (em `AppDelegate`) | Opt-in privado do `AVAudioApplication` + manipulador de estado de mudo |
| Discord RPC | `Discord/DiscordRPCClient.swift` | Cliente nativo via socket Unix, OAuth2 + configurações de voz |
| Guarda de falhas | `System/CrashGuard.swift` | Marcador de sessão, manipuladores SIGTERM/SIGINT/SIGHUP |
| Interface | `App/MenuBarController.swift`, `UI/SettingsView.swift` | Barra de menus e configurações em SwiftUI |

Destaques do trabalho de confiabilidade:

- O manipulador da haste nunca reentra na fila do AVFAudio (ele adia para a fila principal).
- O primeiro snapshot de `GET_VOICE_SETTINGS` não é tratado como ação do usuário, então
  conectar ao Discord não pode inverter o microfone.
- Um marcador de sessão se recupera de SIGKILL/pânico: uma saída suja remove o mudo na
  próxima inicialização.
- Ao acordar do sono, reconstrói os observadores e reconecta ao Discord.
- O Discord reconecta com backoff exponencial e reinicia quando o app do Discord reinicia.

## Solução de problemas

- **"Stem gesture unavailable"** — a SPI privada mudou ou foi removida por uma atualização
  do macOS. O mudo pela barra de menus e pelo atalho continua funcionando. Consulte a aba
  Diagnostics.
- **"Microphone access denied"** — habilite o app em Ajustes do Sistema → Privacidade e
  Segurança → Microfone e reinicie.
- **Discord: setup needed** — ainda sem Client ID. **Discord: not running** — pressione
  **Open Discord** ao lado do status; o app se reconecta sozinho.
  **Discord: not installed** — obtenha o app para desktop em discord.com/download.
- Logs: `log show --last 10m --predicate 'subsystem == "com.macmicmuteairpods.app"'` ou
  **Save Log…** no menu.

## Licença

MIT. Veja `LICENSE`. A abordagem de mudo por hardware e a implementação original em que
este projeto se baseia vêm do MicMute, de Bryan Oliveira (MIT); veja
`THIRD_PARTY_NOTICES.md`. O suporte a RPC do Discord foi escrito a partir da documentação
pública do protocolo do Discord, sem copiar nenhum projeto GPL.
