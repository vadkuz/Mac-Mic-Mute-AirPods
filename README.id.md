# Mac-Mic-Mute-AirPods

[English](README.md) · [Русский](README.ru.md) · [中文简体](README.zh-CN.md) · [Español](README.es.md) · [हिन्दी](README.hi.md) · [Français](README.fr.md) · [العربية](README.ar.md) · [বাংলা](README.bn.md) · [Português](README.pt.md) · [اردو](README.ur.md) · **Bahasa Indonesia** · [Deutsch](README.de.md) · [日本語](README.ja.md) · [Naijá](README.pcm.md)

Aplikasi bilah menu macOS kecil yang membisukan **mikrofon sistem di mana-mana** saat Anda
menekan batang AirPods, dan menjaga **status bisu Discord tetap sinkron** saat Anda
menggunakan bilah menu, hotkey, atau aplikasi lainnya.

Aplikasi ini dibangun berdasarkan pendekatan
[MicMute](https://github.com/bryanoliveira/mac-mic-mute) (MIT): bisu perangkat keras
CoreAudio yang sesungguhnya, bukan flag per aplikasi, plus aliran input senyap agar
macOS menyampaikan gestur tekanan batang ke aplikasi. Integrasi Discord adalah
implementasi independen dari protokol RPC publik Discord; tidak ada kode GPL yang
digunakan.

## Fitur

- Bisu perangkat keras di seluruh sistem — berfungsi di setiap aplikasi, termasuk
  aplikasi yang mengabaikan bisu Discord.
- Menekan batang AirPods mengalihkan bisu (macOS 26+; SPI privat
  `privateOptInToStemClickMuting`).
- Sinkronisasi RPC Discord opsional: bisu/tuli dua arah, sesuai pengaturan Anda.
- Klik kiri ikon bilah menu untuk mengalihkan; klik kanan untuk menu lengkap.
- Hotkey global ⌥⌘M (dapat dikonfigurasi aktif/nonaktif).
- Umpan balik suara opsional dan "mulai saat login".
- Daftar aplikasi yang diabaikan agar perekam otomatis tidak menjaga tap senyap tetap
  hidup.
- Pemulihan crash: jika aplikasi mati dalam keadaan bisu, peluncuran berikutnya akan
  membatalkan bisu terlebih dahulu.
- Laporan diagnostik dan ekspor log dari menu.
- Tidak ada audio yang direkam, disimpan, atau ditransmisikan.

## Persyaratan

- macOS 14 atau lebih baru (gestur batang itu sendiri memerlukan macOS terkini; aplikasi
  menurun dengan anggun ke pembisuan melalui menu/hotkey ketika SPI privat tidak
  tersedia).
- Mac Apple Silicon (arm64).
- AirPods dengan batang sensitif tekanan yang mendukung kontrol bisu:
  - AirPods (generasi ke-3 atau lebih baru)
  - AirPods Pro (semua generasi)
  - AirPods Max (semua generasi)

  Pada headphone lain, bilah menu dan hotkey tetap membisukan mikrofon perangkat keras.
- Aplikasi desktop Discord, opsional.
- Untuk membangun: toolchain Swift 5.9+. Xcode lengkap tidak diperlukan; Command Line
  Tools berfungsi, termasuk `swift test` (suite menggunakan Swift Testing bawaan Apple,
  yang dikirim bersama CLT).

## Instalasi (build rilis)

1. Buka `Mac-Mic-Mute-AirPods-<version>.dmg` dan seret **Mac-Mic-Mute-AirPods** ke
   **Applications**.
2. Luncurkan. Panduan pertama kali meminta akses mikrofon dan menawarkan sinkronisasi
   Discord. Aplikasi tinggal di bilah menu — tidak memiliki ikon Dock.
3. Klik kiri ikon mikrofon untuk membisukan, klik kanan untuk menu, atau tekan ⌥⌘M.

Build ini menargetkan Apple Silicon (arm64). Rilis yang dinotarisasi terbuka dengan klik
dua kali. Build yang belum dinotarisasi diblokir Gatekeeper: klik kanan pada aplikasi →
**Open** sekali, atau jalankan
`xattr -dr com.apple.quarantine /Applications/Mac-Mic-Mute-AirPods.app`.

## Membangun dan memasang dari sumber

```sh
make test     # suite Swift Testing: codec frame, pengaturan, model
make build    # membangun dist/Mac-Mic-Mute-AirPods.app (arm64)
make install  # menyalin ke /Applications
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg      # membangun .dmg yang dapat didistribusikan dengan checksum SHA-256
```

macOS mengikat izin mikrofon ke tanda tangan kode. Tanda tangan ad-hoc berubah pada
setiap pembangunan ulang, jadi macOS akan meminta lagi setiap kali.
`./scripts/setup-signing.sh` membuat identitas lokal yang stabil yang kemudian digunakan
`build.sh`, dan izin tetap berlaku.

`swift test` berfungsi hanya dengan Command Line Tools. Manifes mengarahkan kompiler ke
plugin makro Swift Testing bawaan CLT, karena SwiftPM tidak menambahkan jalur itu
sendiri. Dengan Xcode lengkap, jalur tambahan itu cukup diabaikan.

Pada peluncuran pertama, panduan menjelaskan mengapa mikrofon diperlukan dan meminta akses
dari tombolnya sendiri. Jika Anda menolak, aktifkan aplikasi nanti di **System Settings →
Privacy & Security → Microphone** dan luncurkan ulang. Izin hanya diperlukan karena macOS
merutekan gestur batang hanya ke aplikasi yang dapat menangkap audio; aplikasi membuka
tap senyap dan membuang setiap buffer.

## Mengemas rilis

`./scripts/package.sh` membangun aplikasi arm64 dan membungkusnya menjadi
`dist/Mac-Mic-Mute-AirPods-<version>.dmg` plus file `.sha256`.

Untuk build yang terbuka tanpa peringatan Gatekeeper, tanda tangani dengan Developer ID
dan notarisasi:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 ./scripts/package.sh
```

`NOTARY_PROFILE` adalah profil `xcrun notarytool store-credentials` sekali pakai. Tanpa
itu, skrip tetap menghasilkan DMG, ditandatangani dengan identitas lokal dari
`scripts/setup-signing.sh` atau ad-hoc. Instruksi langkah demi langkah untuk akun Apple
dan Discord ada di [`docs/RELEASING.md`](docs/RELEASING.md).

## Penyiapan Discord (opsional)

Otorisasi menggunakan **PKCE**, jadi hanya Client ID yang diperlukan — tidak ada Client
Secret yang perlu dibuat, ditempel, atau disimpan. Token disimpan dalam file `0600` di
`~/Library/Application Support/Mac-Mic-Mute-AirPods/secrets.json`, hanya dapat dibaca oleh
Anda.

### ID aplikasi bawaan (khusus penguji)

Build rilis dikirim dengan ID aplikasi Discord bersama, sehingga penguji hanya perlu:

1. Membuka **Settings → Discord**.
2. Menekan **Connect**.
3. Menyetujui prompt di aplikasi desktop Discord.

Discord menolak persetujuan RPC untuk aplikasi bersama tersebut (tiket pengembang
#70569101), jadi hanya berfungsi untuk pemilik aplikasi dan hingga 50 **App Testers**
yang diundang. Semua orang lain akan mendapatkan kesalahan otorisasi dengan ID bawaan —
gunakan aplikasi Anda sendiri di bawah sebagai gantinya.

### Gunakan aplikasi Discord Anda sendiri (disarankan)

Membuat aplikasi Anda sendiri menjadikan Anda pemiliknya, dan pemilik tidak tunduk pada
batas penguji:

1. Buka <https://discord.com/developers/applications> dan buat sebuah aplikasi.
2. Di bawah **OAuth2**, tambahkan `http://localhost` sebagai URI pengalihan.
3. Di bawah **OAuth2 → Public Client**, aktifkan (diperlukan untuk penyegaran token tanpa
   Client Secret).
4. Salin **Client ID**, tempel ke **Settings → Discord**, dan tekan **Connect**.

Saat membangun dari sumber, Anda juga dapat memanggang ID ke dalam build agar pengguna
tidak pernah melihat langkah ini:

```sh
DISCORD_CLIENT_ID=123456789012345678 make install
```

Scopes yang diminta: `rpc`, `rpc.voice.read`, `rpc.voice.write`, `identify`.

> Di Developer Portal, OAuth2 → **Public Client** membuat penyegaran token mingguan
> berfungsi tanpa Client Secret. Tanpanya, aplikasi cukup meminta Anda mengotorisasi
> ulang saat token kedaluwarsa.

> Discord RPC adalah beta privat. Pada Desember 2026, Discord Developer Support menolak
> scopes `rpc` / `rpc.voice.*` / `identify` untuk ID aplikasi bawaan bersama (tiket
> #70569101): scopes ini "biasanya tidak diberikan", dan fungsionalitas yang mereka
> aktifkan "tidak dimaksudkan untuk tersedia dengan mudah". Hingga Discord mengatakan
> sebaliknya, ID bawaan dibatasi pada pemilik ditambah 50 App Testers; aplikasi Anda
> sendiri (di atas) tidak memiliki batasan tersebut. Pembisuan di seluruh sistem berfungsi
> dalam kedua kasus.

Tanpa integrasi Discord, aplikasi tetap membisukan mikrofon perangkat keras di mana-mana;
hanya UI Discord sendiri yang tidak akan mencerminkan statusnya. Cabut akses dengan
**Reset authorization**.

## Cara kerjanya

| Lapisan | File | Tujuan |
| --- | --- | --- |
| Bisu perangkat keras | `Audio/MicController.swift` | CoreAudio `kAudioDevicePropertyMute` pada perangkat input default |
| Deteksi mikrofon | `Audio/MicUsageWatcher.swift` | Objek proses CoreAudio: apakah aplikasi lain sedang menangkap? |
| Tap senyap | `Audio/CallStream.swift` | Menjaga aliran input pemegang izin tetap hidup hanya selama panggilan |
| Gestur batang | `System/StemGesture` (di `AppDelegate`) | Opt-in privat `AVAudioApplication` + handler status bisu |
| Discord RPC | `Discord/DiscordRPCClient.swift` | Klien socket Unix native, OAuth2 + pengaturan suara |
| Penjaga crash | `System/CrashGuard.swift` | Penanda sesi, handler SIGTERM/SIGINT/SIGHUP |
| UI | `App/MenuBarController.swift`, `UI/SettingsView.swift` | Bilah menu dan pengaturan SwiftUI |

Sorotan pekerjaan keandalan:

- Handler batang tidak pernah masuk kembali ke antrean AVFAudio (ia menunda ke antrean
  utama).
- Snapshot `GET_VOICE_SETTINGS` pertama tidak diperlakukan sebagai tindakan pengguna,
  sehingga menghubungkan ke Discord tidak dapat membalik mikrofon.
- Penanda sesi pulih dari SIGKILL/panic: keluar yang tidak bersih membatalkan bisu pada
  peluncuran berikutnya.
- Bangun dari tidur membangun ulang watcher dan menghubungkan kembali Discord.
- Discord terhubung kembali dengan backoff eksponensial dan restart saat aplikasi
  Discord restart.

## Pemecahan masalah

- **"Stem gesture unavailable"** — SPI privat berubah atau dihapus oleh pembaruan macOS.
  Pembisuan melalui bilah menu dan hotkey tetap berfungsi. Periksa tab Diagnostics.
- **"Microphone access denied"** — aktifkan aplikasi di System Settings → Privacy &
  Security → Microphone, lalu luncurkan ulang.
- **Discord: setup needed** — belum ada Client ID. **Discord: not running** — tekan
  **Open Discord** di samping status; aplikasi terhubung kembali sendiri.
  **Discord: not installed** — dapatkan aplikasi desktop dari discord.com/download.
- Log: `log show --last 10m --predicate 'subsystem == "com.macmicmuteairpods.app"'` atau
  **Save Log…** di menu.

## Lisensi

MIT. Lihat `LICENSE`. Pendekatan bisu perangkat keras dan implementasi asli yang menjadi
dasar proyek ini berasal dari MicMute oleh Bryan Oliveira (MIT); lihat
`THIRD_PARTY_NOTICES.md`. Dukungan Discord RPC ditulis dari dokumentasi protokol publik
Discord, bukan disalin dari proyek GPL mana pun.
