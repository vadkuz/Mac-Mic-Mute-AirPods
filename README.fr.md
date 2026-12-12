# Mac-Mic-Mute-AirPods

[English](README.md) · [Русский](README.ru.md) · [中文简体](README.zh-CN.md) · [Español](README.es.md) · [हिन्दी](README.hi.md) · **Français** · [العربية](README.ar.md) · [বাংলা](README.bn.md) · [Português](README.pt.md) · [اردو](README.ur.md) · [Bahasa Indonesia](README.id.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [Naijá](README.pcm.md)

Une petite application macOS dans la barre de menus qui coupe le **microphone système
partout** lorsque vous serrez la tige des AirPods, et maintient le **statut de muet de
Discord synchronisé** lorsque vous utilisez la barre de menus, le raccourci clavier ou
n'importe quelle autre application.

Elle repose sur l'approche de [MicMute](https://github.com/bryanoliveira/mac-mic-mute)
(MIT) : un vrai muet matériel CoreAudio, et non un indicateur par application, plus un
flux d'entrée silencieux pour que macOS transmette le geste de pression de la tige à
l'application. L'intégration Discord est une implémentation indépendante du protocole RPC
public de Discord ; aucun code GPL n'est utilisé.

## Fonctionnalités

- Muet matériel à l'échelle du système — fonctionne dans toutes les applications, y
  compris celles qui ignorent le muet de Discord.
- Appuyer sur la tige des AirPods bascule le muet (macOS 26+ ; l'SPI privée
  `privateOptInToStemClickMuting`).
- Synchronisation RPC Discord optionnelle : muet/sourd dans les deux sens, selon vos
  réglages.
- Clic gauche sur l'icône de la barre de menus pour basculer ; clic droit pour le menu
  complet.
- Raccourci global ⌥⌘M (activable/désactivable).
- Retour sonore optionnel et « démarrer à l'ouverture de la session ».
- Liste d'applications ignorées pour que les enregistreurs automatiques ne maintiennent
  pas le tap silencieux en vie.
- Reprise après plantage : si l'application meurt en muet, le lancement suivant
  réactive le son en premier.
- Rapport de diagnostic et export du journal depuis le menu.
- Aucun audio n'est enregistré, stocké ni transmis.

## Prérequis

- macOS 14 ou plus récent (le geste de la tige nécessite lui-même un macOS récent ;
  l'application se dégrade gracieusement vers le muet par menu/raccourci lorsque l'SPI
  privée est indisponible).
- Mac Apple Silicon (arm64).
- AirPods à tige sensible à la pression prenant en charge le contrôle du muet :
  - AirPods (3e génération ou plus récents)
  - AirPods Pro (toutes générations)
  - AirPods Max (toutes générations)

  Sur d'autres casques, la barre de menus et le raccourci coupent toujours le micro matériel.
- Application Discord pour bureau, optionnelle.
- Pour compiler : chaîne d'outils Swift 5.9+. Xcode complet n'est pas requis ; les
  Command Line Tools fonctionnent, y compris `swift test` (la suite utilise Swift
  Testing d'Apple, livré avec CLT).

## Installation (version publiée)

1. Ouvrez `Mac-Mic-Mute-AirPods-<version>.dmg` et faites glisser **Mac-Mic-Mute-AirPods**
   dans **Applications**.
2. Lancez-la. Le guide de premier lancement demande l'accès au microphone et propose la
   synchronisation Discord. L'application vit dans la barre de menus — elle n'a pas
   d'icône dans le Dock.
3. Cliquez à gauche sur l'icône du micro pour couper le son, à droite pour le menu, ou
   appuyez sur ⌥⌘M.

La compilation cible Apple Silicon (arm64). Une version notariée s'ouvre d'un
double-clic. Une compilation non notariée est bloquée par Gatekeeper : cliquez avec le
bouton droit sur l'application → **Ouvrir** une fois, ou exécutez
`xattr -dr com.apple.quarantine /Applications/Mac-Mic-Mute-AirPods.app`.

## Compiler et installer depuis les sources

```sh
make test     # suite Swift Testing : codec de trames, réglages, modèle
make build    # construit dist/Mac-Mic-Mute-AirPods.app (arm64)
make install  # copie dans /Applications
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg      # construit un .dmg distribuable avec somme de contrôle SHA-256
```

macOS lie l'autorisation du microphone à la signature de code. Les signatures ad-hoc
changent à chaque recompilation, donc macOS redemande à chaque fois.
`./scripts/setup-signing.sh` crée une identité locale stable que `build.sh` utilise
ensuite, et l'autorisation tient.

`swift test` fonctionne avec les seules Command Line Tools. Le manifeste pointe le
compilateur vers le plugin de macros Swift Testing fourni avec CLT, car SwiftPM
n'ajoute pas ce chemin lui-même. Avec Xcode complet, le chemin supplémentaire est
simplement ignoré.

Au premier lancement, le guide explique pourquoi le microphone est nécessaire et demande
l'accès depuis son propre bouton. Si vous refusez, activez plus tard l'application dans
**Réglages Système → Confidentialité et sécurité → Microphone** et relancez. L'autorisation
n'est nécessaire que parce que macOS achemine le geste de la tige uniquement vers les
applications capables de capturer l'audio ; l'application ouvre un tap silencieux et
jette chaque tampon.

## Empaqueter une release

`./scripts/package.sh` compile l'application arm64 et l'enveloppe dans
`dist/Mac-Mic-Mute-AirPods-<version>.dmg` plus un fichier `.sha256`.

Pour une compilation qui s'ouvre sans avertissements Gatekeeper, signez avec un
Developer ID et notarisez :

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 ./scripts/package.sh
```

`NOTARY_PROFILE` est un profil unique de `xcrun notarytool store-credentials`. Sans lui,
le script produit quand même un DMG, signé avec l'identité locale de
`scripts/setup-signing.sh` ou ad-hoc. Les instructions pas à pas pour les comptes Apple et
Discord sont dans [`docs/RELEASING.md`](docs/RELEASING.md).

## Configuration de Discord (optionnel)

L'autorisation utilise **PKCE**, donc seul un Client ID est nécessaire — aucun Client
Secret à créer, coller ou stocker. Les tokens sont conservés dans un fichier `0600` à
`~/Library/Application Support/Mac-Mic-Mute-AirPods/secrets.json`, lisible uniquement
par vous.

### ID d'application intégré (testeurs uniquement)

Les versions publiées embarquent un ID d'application Discord partagé, donc les testeurs
n'ont qu'à :

1. Ouvrir **Settings → Discord**.
2. Appuyer sur **Connect**.
3. Approuver l'invite dans l'application de bureau Discord.

Discord a refusé l'approbation RPC pour cette application partagée (ticket développeur
#70569101), donc elle fonctionne uniquement pour le propriétaire de l'application et
jusqu'à 50 **App Testers** invités. Tout le monde reçoit une erreur d'autorisation avec
l'ID intégré — utilisez plutôt votre propre application ci-dessous.

### Utilisez votre propre application Discord (recommandé)

Créer votre propre application fait de vous son propriétaire, et les propriétaires ne sont
pas soumis à la limite de testeurs :

1. Ouvrez <https://discord.com/developers/applications> et créez une application.
2. Sous **OAuth2**, ajoutez `http://localhost` comme URI de redirection.
3. Sous **OAuth2 → Public Client**, activez-la (nécessaire pour le renouvellement du
   token sans Client Secret).
4. Copiez le **Client ID**, collez-le dans **Settings → Discord**, et appuyez sur
   **Connect**.

En compilant depuis les sources, vous pouvez aussi intégrer un ID dans la compilation
pour que les utilisateurs ne voient jamais cette étape :

```sh
DISCORD_CLIENT_ID=123456789012345678 make install
```

Scopes demandés : `rpc`, `rpc.voice.read`, `rpc.voice.write`, `identify`.

> Dans le Developer Portal, OAuth2 → **Public Client** permet au renouvellement
> hebdomadaire du token de fonctionner sans Client Secret. Sans elle, l'application vous
> redemandera simplement une autorisation à l'expiration du token.

> Le RPC de Discord est une bêta privée. En décembre 2026, Discord Developer Support a
> refusé les scopes `rpc` / `rpc.voice.*` / `identify` pour l'ID d'application intégré
> partagé (ticket #70569101) : ces scopes « ne sont normalement pas accordés », et la
> fonctionnalité qu'ils habilitent « n'est pas destinée à être facilement disponible ».
> Jusqu'à nouvel avis de Discord, l'ID intégré est limité au propriétaire plus 50 App
> Testers ; votre propre application (ci-dessus) n'a pas cette limite. Le muet à
> l'échelle du système fonctionne dans les deux cas.

Sans intégration Discord, l'application coupe toujours le microphone matériel partout ;
seule l'interface propre de Discord ne reflétera pas l'état. Révoquez l'accès avec
**Reset authorization**.

## Comment ça fonctionne

| Couche | Fichier | Rôle |
| --- | --- | --- |
| Muet matériel | `Audio/MicController.swift` | CoreAudio `kAudioDevicePropertyMute` sur le périphérique d'entrée par défaut |
| Détection du micro | `Audio/MicUsageWatcher.swift` | Objets de processus CoreAudio : une autre application capture-t-elle ? |
| Tap silencieux | `Audio/CallStream.swift` | Maintient un flux d'entrée détenteur d'autorisation uniquement pendant les appels |
| Geste de la tige | `System/StemGesture` (dans `AppDelegate`) | Opt-in privé de `AVAudioApplication` + gestionnaire d'état de muet |
| Discord RPC | `Discord/DiscordRPCClient.swift` | Client natif par socket Unix, OAuth2 + réglages vocaux |
| Garde anti-plantage | `System/CrashGuard.swift` | Marqueur de session, gestionnaires SIGTERM/SIGINT/SIGHUP |
| Interface | `App/MenuBarController.swift`, `UI/SettingsView.swift` | Barre de menus et réglages SwiftUI |

Points forts du travail de fiabilité :

- Le gestionnaire de la tige ne rentre jamais dans la file d'AVFAudio (il se diffère vers
  la file principale).
- Le premier instantané `GET_VOICE_SETTINGS` n'est pas traité comme une action
  utilisateur, donc la connexion à Discord ne peut pas retourner le microphone.
- Un marqueur de session récupère après SIGKILL/panique : une sortie sale réactive le son
  au lancement suivant.
- Le réveil du sommeil reconstruit les observateurs et reconnecte Discord.
- Discord se reconnecte avec un backoff exponentiel et redémarre lorsque l'application
  Discord redémarre.

## Dépannage

- **« Stem gesture unavailable »** — l'SPI privée a changé ou a été retirée par une mise
  à jour macOS. Le muet par barre de menus et raccourci fonctionne toujours. Consultez
  l'onglet Diagnostics.
- **« Microphone access denied »** — activez l'application dans Réglages Système →
  Confidentialité et sécurité → Microphone, puis relancez.
- **Discord: setup needed** — aucun Client ID pour l'instant. **Discord: not running** —
  appuyez sur **Open Discord** à côté du statut ; l'application se reconnecte seule.
  **Discord: not installed** — récupérez l'application de bureau sur discord.com/download.
- Journaux : `log show --last 10m --predicate 'subsystem == "com.macmicmuteairpods.app"'`
  ou **Save Log…** dans le menu.

## Licence

MIT. Voir `LICENSE`. L'approche du muet matériel et l'implémentation d'origine sur
laquelle ce projet repose proviennent de MicMute par Bryan Oliveira (MIT) ; voir
`THIRD_PARTY_NOTICES.md`. Le support RPC de Discord a été écrit à partir de la
documentation publique du protocole Discord, sans copier aucun projet GPL.
