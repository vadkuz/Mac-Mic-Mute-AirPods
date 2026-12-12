# Mac-Mic-Mute-AirPods

[English](README.md) · [Русский](README.ru.md) · [中文简体](README.zh-CN.md) · [Español](README.es.md) · [हिन्दी](README.hi.md) · [Français](README.fr.md) · [العربية](README.ar.md) · [বাংলা](README.bn.md) · [Português](README.pt.md) · **اردو** · [Bahasa Indonesia](README.id.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [Naijá](README.pcm.md)

ایک چھوٹی macOS مینو بار ایپ جو AirPods اسٹیم دبانے پر **سسٹم مائیکروفون کو ہر جگہ میوٹ**
کرتی ہے، اور جب آپ مینو بار، ہاٹ کی، یا کوئی اور ایپ استعمال کرتے ہیں تو **Discord کی میوٹ
حالت کو ہم آہنگ** رکھتی ہے۔

یہ [MicMute](https://github.com/bryanoliveira/mac-mic-mute) (MIT) کے طریقہ کار پر مبنی ہے:
ایپ کے اندر صرف ایک جھنڈا نہیں بلکہ اصل CoreAudio ہارڈویئر میوٹ، ساتھ ایک خاموش ان پٹ
اسٹریم تاکہ macOS اسٹیم دبانے کا اشارہ ایپ تک پہنچائے۔ Discord انٹیگریشن Discord کے عوامی
RPC پروٹوکول کا آزاد نفاذ ہے؛ کوئی GPL کوڈ استعمال نہیں کیا گیا۔

## خصوصیات

- پورے سسٹم کا ہارڈویئر میوٹ — ہر ایپ میں کام کرتا ہے، ان میں بھی جو Discord کے میوٹ کو
  نظرانداز کرتی ہیں۔
- AirPods اسٹیم دبانے سے میوٹ بدلتا ہے (macOS 26+؛ نجی SPI
  `privateOptInToStemClickMuting`)۔
- اختیاری Discord RPC ہم آہنگی: آپ کی سیٹنگز کے مطابق دونوں سمتوں میں میوٹ/ڈیف۔
- ٹوگل کے لیے مینو بار آئیکن پر بائیں کلک؛ مکمل مینو کے لیے دائیں کلک۔
- عالمی ہاٹ کی ⌥⌘M (کانفیگر کرنے کے قابل)۔
- اختیاری صوتی فیڈبیک اور “لاگ ان پر شروع کریں”۔
- نظرانداز ایپس کی فہرست تاکہ خودکار ریکارڈرز خاموش ٹیپ کو زندہ نہ رکھیں۔
- کریش ریکوری: اگر ایپ میوٹ حالت میں مر جائے تو اگلی لانچ پہلے ان میوٹ کرتی ہے۔
- مینو سے تشخیصی رپورٹ اور لاگ برآمد۔
- کوئی آڈیو ریکارڈ، ذخیرہ یا منتقل نہیں ہوتا۔

## تقاضے

- macOS 14 یا نیا (اسٹیم اشارے کو خود حالیہ macOS درکار ہے؛ جب نجی SPI دستیاب نہ ہو تو ایپ
  مینو/ہاٹ کی میوٹنگ تک خوش اسلوبی سے گر جاتی ہے)۔
- Apple Silicon Mac (arm64)۔
- دباؤ کے حساس اسٹیم والے AirPods جو میوٹ کنٹرول کی حمایت کرتے ہوں:
  - AirPods (تیسری نسل یا اس کے بعد)
  - AirPods Pro (تمام نسلیں)
  - AirPods Max (تمام نسلیں)

  دیگر ہیڈ فون پر بھی مینو بار اور ہاٹ کی ہارڈویئر مائیک کو میوٹ کرتے ہیں۔
- Discord ڈیسک ٹاپ ایپ، اختیاری۔
- بلڈ کے لیے: Swift 5.9+ ٹول چین۔ مکمل Xcode درکار نہیں؛ Command Line Tools کام کرتے ہیں،
  `swift test` سمیت (سوٹ Apple کے Swift Testing کو استعمال کرتا ہے، جو CLT کے ساتھ آتا ہے)۔

## انسٹال (ریلیز بلڈ)

1. `Mac-Mic-Mute-AirPods-<version>.dmg` کھولیں اور **Mac-Mic-Mute-AirPods** کو
   **Applications** میں گھسیٹیں۔
2. اسے لانچ کریں۔ پہلی بار چلنے کا گائیڈ مائیکروفون رسائی مانگتا ہے اور Discord ہم آہنگی
   پیش کرتا ہے۔ ایپ مینو بار میں رہتی ہے — اس کا کوئی Dock آئیکن نہیں ہے۔
3. میوٹ کے لیے مائیک آئیکن پر بائیں کلک کریں، مینو کے لیے دائیں کلک کریں، یا ⌥⌘M دبائیں۔

بلڈ Apple Silicon (arm64) کو ہدف بناتا ہے۔ نوٹرائزڈ ریلیز ڈبل کلک سے کھلتی ہے۔ غیر نوٹرائزڈ
بلڈ کو Gatekeeper روکتا ہے: ایپ پر دائیں کلک → ایک بار **Open**، یا یہ چلائیں
`xattr -dr com.apple.quarantine /Applications/Mac-Mic-Mute-AirPods.app`۔

## ماخذ سے بلڈ اور انسٹال

```sh
make test     # Swift Testing سوٹ: فریم کوڈیک، سیٹنگز، ماڈل
make build    # dist/Mac-Mic-Mute-AirPods.app بناتا ہے (arm64)
make install  # /Applications میں کاپی کرتا ہے
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg      # SHA-256 چیکسم کے ساتھ تقسیم کے قابل .dmg بناتا ہے
```

macOS مائیکروفون اجازت کو کوڈ سائننگ سے باندھتا ہے۔ Ad-hoc دستخط ہر ری بلڈ پر بدلتے ہیں، اس
لیے macOS ہر بار دوبارہ پوچھتا ہے۔ `./scripts/setup-signing.sh` ایک مستحکم مقامی شناخت
بناتا ہے جسے `build.sh` پھر استعمال کرتا ہے، اور اجازت برقرار رہتی ہے۔

`swift test` صرف Command Line Tools کے ساتھ کام کرتا ہے۔ مینی فیسٹ کمپائلر کو CLT کے بنڈل
Swift Testing میکرو پلگ ان کی طرف اشارہ کرتا ہے، کیونکہ SwiftPM وہ راستہ خود نہیں جوڑتا۔
مکمل Xcode کے ساتھ اضافی راستہ بس نظرانداز کر دیا جاتا ہے۔

پہلی لانچ پر گائیڈ بتاتا ہے کہ مائیکروفون کیوں درکار ہے اور اپنے بٹن سے رسائی مانگتا ہے۔ اگر
آپ انکار کریں تو بعد میں ایپ کو **System Settings → Privacy & Security → Microphone** میں
فعال کریں اور دوبارہ لانچ کریں۔ اجازت صرف اس لیے درکار ہے کہ macOS اسٹیم اشارے کو صرف ان
ایپس تک بھیجتا ہے جو آڈیو کیپچر کر سکتی ہیں؛ ایپ ایک خاموش ٹیپ کھولتی ہے اور ہر بفر کو
پھینک دیتی ہے۔

## ریلیز پیک کرنا

`./scripts/package.sh` arm64 ایپ بناتا ہے اور اسے
`dist/Mac-Mic-Mute-AirPods-<version>.dmg` پلس ایک `.sha256` فائل میں لپیٹتا ہے۔

Gatekeeper انتباہات کے بغیر کھلنے والے بلڈ کے لیے، Developer ID سے سائن کریں اور نوٹرائز
کریں:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 ./scripts/package.sh
```

`NOTARY_PROFILE` ایک دفعہ کا `xcrun notarytool store-credentials` پروفائل ہے۔ اس کے بغیر
اسکرپٹ پھر بھی DMG بناتی ہے، `scripts/setup-signing.sh` کی مقامی شناخت یا ad-hoc سے سائن
شدہ۔ Apple اور Discord اکاؤنٹس کے لیے مرحلہ وار ہدایات
[`docs/RELEASING.md`](docs/RELEASING.md) میں ہیں۔

## Discord سیٹ اپ (اختیاری)

اجازت **PKCE** استعمال کرتی ہے، اس لیے صرف Client ID درکار ہے — کوئی Client Secret بنانے،
چسپاں کرنے یا ذخیرہ کرنے کی ضرورت نہیں۔ ٹوکنز `0600` فائل میں رکھے جاتے ہیں:
`~/Library/Application Support/Mac-Mic-Mute-AirPods/secrets.json`، صرف آپ کے قابلِ مطالعہ۔

### بلٹ ان ایپ ID (صرف ٹیسٹرز کے لیے)

ریلیز بلڈز ایک مشترکہ Discord ایپلیکیشن ID کے ساتھ آتے ہیں، اس لیے ٹیسٹرز کو بس اتنا کرنا
ہے:

1. **Settings → Discord** کھولیں۔
2. **Connect** دبائیں۔
3. Discord ڈیسک ٹاپ ایپ میں پرامپٹ کی منظوری دیں۔

Discord نے اس مشترکہ ایپلیکیشن کے لیے RPC منظوری مسترد کر دی ہے (ڈیولپر ٹکٹ #70569101)،
اس لیے یہ صرف ایپلیکیشن مالک اور زیادہ سے زیادہ 50 مدعو **App Testers** کے لیے کام کرتا
ہے۔ باقی سب کو بلٹ ان ID کے ساتھ اجازت کی خرابی ملے گی — اس کے بجائے نیچے اپنی ایپ استعمال
کریں۔

### اپنی Discord ایپلیکیشن استعمال کریں (تجویز کردہ)

اپنی ایپلیکیشن بنانا آپ کو اس کا مالک بناتا ہے، اور مالکان ٹیسٹر حد کے تابع نہیں ہیں:

1. <https://discord.com/developers/applications> کھولیں اور ایک ایپلیکیشن بنائیں۔
2. **OAuth2** کے تحت `http://localhost` کو ری ڈائریکٹ URI کے طور پر شامل کریں۔
3. **OAuth2 → Public Client** فعال کریں (Client Secret کے بغیر ٹوکن ری فریش کے لیے درکار)۔
4. **Client ID** کاپی کریں، اسے **Settings → Discord** میں چسپاں کریں، اور **Connect**
   دبائیں۔

ماخذ سے بلڈ کرتے وقت، آپ ID کو بلڈ میں بھی پکا سکتے ہیں تاکہ صارفین کو یہ مرحلہ کبھی نہ
دکھے:

```sh
DISCORD_CLIENT_ID=123456789012345678 make install
```

درخواست کردہ اسکوپس: `rpc`، `rpc.voice.read`، `rpc.voice.write`، `identify`۔

> Developer Portal میں، OAuth2 → **Public Client** ہفتہ وار ٹوکن ری فریش کو Client Secret
> کے بغیر کام کرنے دیتا ہے۔ اس کے بغیر، ایپ بس ٹوکن کی میعاد ختم ہونے پر دوبارہ اجازت
> مانگتی ہے۔

> Discord RPC ایک نجی بیٹا ہے۔ دسمبر 2026 میں Discord Developer Support نے مشترکہ بلٹ ان
> ایپلیکیشن ID کے لیے `rpc` / `rpc.voice.*` / `identify` اسکوپس مسترد کر دیے (ٹکٹ
> #70569101): یہ اسکوپس “عام طور پر نہیں دیے جاتے”، اور جو فعالیت وہ فعال کرتے ہیں وہ
> “آسانی سے دستیاب کرنے کے لیے نہیں ہے”۔ جب تک Discord کچھ اور نہ کہے، بلٹ ان ID مالک
> جمع 50 App Testers تک محدود ہے؛ آپ کی اپنی ایپلیکیشن (اوپر) ایسی حد کے تابع نہیں ہے۔
> پورے سسٹم کی میوٹنگ دونوں صورتوں میں کام کرتی ہے۔

Discord انٹیگریشن کے بغیر بھی ایپ ہارڈویئر مائیکروفون کو ہر جگہ میوٹ کرتی ہے؛ بس Discord کا
اپنا UI حالت نہیں دکھائے گا۔ رسائی **Reset authorization** سے منسوخ کریں۔

## یہ کیسے کام کرتا ہے

| پرت | فائل | مقصد |
| --- | --- | --- |
| ہارڈویئر میوٹ | `Audio/MicController.swift` | ڈیفالٹ ان پٹ ڈیوائس پر CoreAudio `kAudioDevicePropertyMute` |
| مائیک کی شناخت | `Audio/MicUsageWatcher.swift` | CoreAudio پروسیس آبجیکٹس: کیا کوئی اور ایپ کیپچر کر رہی ہے؟ |
| خاموش ٹیپ | `Audio/CallStream.swift` | اجازت رکھنے والی ان پٹ اسٹریم کو صرف کالوں کے دوران زندہ رکھتا ہے |
| اسٹیم اشارہ | `System/StemGesture` (`AppDelegate` میں) | `AVAudioApplication` کی نجی آپٹ ان + میوٹ حالت ہینڈلر |
| Discord RPC | `Discord/DiscordRPCClient.swift` | مقامی Unix ساکٹ کلائنٹ، OAuth2 + آواز سیٹنگز |
| کرش گارڈ | `System/CrashGuard.swift` | سیشن مارکر، SIGTERM/SIGINT/SIGHUP ہینڈلرز |
| UI | `App/MenuBarController.swift`، `UI/SettingsView.swift` | مینو بار اور SwiftUI سیٹنگز |

قابلِ اعتماد کے کام کی جھلکیاں:

- اسٹیم ہینڈلر کبھی AVFAudio کی قطار میں دوبارہ داخل نہیں ہوتا (یہ مین قطار تک ملتوی کرتا
  ہے)۔
- پہلا `GET_VOICE_SETTINGS` اسنیپ شاٹ صارف کی کارروائی کے طور پر نہیں لیا جاتا، اس لیے
  Discord سے منسلک ہونے پر مائیکروفون نہیں پلٹ سکتا۔
- سیشن مارکر SIGKILL/پینک سے بحال ہوتا ہے: ناپاک اخراج اگلی لانچ پر ان میوٹ کرتا ہے۔
- نیند سے جاگنے پر واچرز دوبارہ بنائے جاتے ہیں اور Discord دوبارہ منسلک ہوتا ہے۔
- Discord کثیرالدرجہ بیک آف کے ساتھ دوبارہ منسلک ہوتا ہے اور Discord ایپ کے ری اسٹارٹ ہونے
  پر ری اسٹارٹ ہوتا ہے۔

## خرابیوں کا ازالہ

- **“Stem gesture unavailable”** — نجی SPI بدل گئی ہے یا macOS اپ ڈیٹ نے اسے ہٹا دیا ہے۔
  مینو بار اور ہاٹ کی سے میوٹنگ پھر بھی کام کرتی ہے۔ Diagnostics ٹیب دیکھیں۔
- **“Microphone access denied”** — System Settings → Privacy & Security → Microphone میں
  ایپ فعال کریں، پھر دوبارہ لانچ کریں۔
- **Discord: setup needed** — ابھی کوئی Client ID نہیں ہے۔ **Discord: not running** —
  اسٹیٹس کے پاس **Open Discord** دبائیں؛ ایپ خود دوبارہ منسلک ہو جاتی ہے۔
  **Discord: not installed** — discord.com/download سے ڈیسک ٹاپ ایپ حاصل کریں۔
- لاگز: `log show --last 10m --predicate 'subsystem == "com.macmicmuteairpods.app"'` یا مینو
  میں **Save Log…**۔

## لائسنس

MIT۔ `LICENSE` دیکھیں۔ جس ہارڈویئر میوٹ طریقے اور اصل نفاذ پر یہ پراجیکٹ مبنی ہے وہ Bryan
Oliveira کے MicMute (MIT) سے آیا ہے؛ `THIRD_PARTY_NOTICES.md` دیکھیں۔ Discord RPC سپورٹ
Discord کی عوامی پروٹوکول دستاویزات سے لکھی گئی تھی، کسی GPL پراجیکٹ سے کاپی نہیں کی گئی۔
