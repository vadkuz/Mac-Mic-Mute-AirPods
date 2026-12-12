# Mac-Mic-Mute-AirPods

[English](README.md) · [Русский](README.ru.md) · [中文简体](README.zh-CN.md) · [Español](README.es.md) · [हिन्दी](README.hi.md) · [Français](README.fr.md) · **العربية** · [বাংলা](README.bn.md) · [Português](README.pt.md) · [اردو](README.ur.md) · [Bahasa Indonesia](README.id.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [Naijá](README.pcm.md)

تطبيق صغير لشريط قوائم macOS يكتم **ميكروفون النظام في كل مكان** عند الضغط على ساق
AirPods، ويبقي **حالة كتم Discord متزامنة** عند استخدامك شريط القوائم أو الاختصار أو أي
تطبيق آخر.

بُني على نهج [MicMute](https://github.com/bryanoliveira/mac-mic-mute) (MIT): كتم عتادي
حقيقي عبر CoreAudio، لا عَلَم داخل تطبيق واحد، مع دفق إدخال صامت ليصل إيماء الضغط إلى
التطبيق. تكامل Discord تنفيذ مستقل لبروتوكول RPC العام لدى Discord؛ لا يُستخدم أي كود
بترخيص GPL.

## المزايا

- كتم عتادي على مستوى النظام — يعمل في كل تطبيق، بما فيه التطبيقات التي تتجاهل كتم
  Discord.
- الضغط على ساق AirPods يبدّل الكتم (macOS 26+؛ واجهة SPI الخاصة
  `privateOptInToStemClickMuting`).
- مزامنة RPC اختيارية مع Discord: كتم/صمم في الاتجاهين، وفق إعداداتك.
- نقرة يسارية على أيقونة شريط القوائم للتبديل؛ نقرة يمينية للقائمة الكاملة.
- اختصار عام ⌥⌘M (قابل للتهيئة).
- تغذية صوتية اختيارية و«التشغيل عند تسجيل الدخول».
- قائمة تطبيقات مُهمَلة حتى لا تُبقي المسجلات التلقائية النقر الصامت حياً.
- استرداد من الأعطال: إذا مات التطبيق وهو مكتوم، يلغي الإطلاق التالي الكتم أولاً.
- تقرير تشخيص وتصدير سجل من القائمة.
- لا يُسجَّل أي صوت ولا يُخزَّن ولا يُرسَل.

## المتطلبات

- macOS 14 أو أحدث (إيماءة الساق نفسها تحتاج إلى macOS حديث؛ ويتدهور التطبيق برشاقة إلى
  الكتم عبر القائمة/الاختصار عند عدم توفر واجهة SPI الخاصة).
- Mac بشريحة Apple Silicon (arm64).
- سماعات AirPods بساق حساسة للضغط تدعم التحكم بالكتم:
  - AirPods (الجيل الثالث أو أحدث)
  - AirPods Pro (جميع الأجيال)
  - AirPods Max (جميع الأجيال)

  على سماعات أخرى، يظل شريط القوائم والاختصار يكتم الميكروفون العتادي.
- تطبيق Discord لسطح المكتب، اختياري.
- للبناء: سلسلة أدوات Swift 5.9+. لا يلزم Xcode الكامل؛ تعمل Command Line Tools، بما
  فيها `swift test` (تستخدم الحزمة اختبار Swift Testing من Apple المرفق مع CLT).

## التثبيت (بناء الإصدار)

1. افتح `Mac-Mic-Mute-AirPods-<version>.dmg` واسحب **Mac-Mic-Mute-AirPods** إلى
   **Applications**.
2. شغّله. يطلب دليل التشغيل الأول إذن الميكروفون ويعرض مزامنة Discord. يعيش التطبيق في
   شريط القوائم — لا أيقونة له في Dock.
3. انقر يساراً على أيقونة الميكروفون للكتم، يميناً للقائمة، أو اضغط ⌥⌘M.

يستهدف البناء Apple Silicon (arm64). الإصدار الموثّق يُفتح بنقرة مزدوجة. البناء غير
الموثّق يمنعه Gatekeeper: انقر يميناً على التطبيق → **فتح** مرة واحدة، أو شغّل
`xattr -dr com.apple.quarantine /Applications/Mac-Mic-Mute-AirPods.app`.

## البناء والتثبيت من المصدر

```sh
make test     # مجموعة اختبار Swift Testing: ترميز الإطارات، الإعدادات، النموذج
make build    # يبني dist/Mac-Mic-Mute-AirPods.app (arm64)
make install  # ينسخه إلى /Applications
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg      # يبني ملف .dmg قابلاً للتوزيع مع مجموع تحقق SHA-256
```

يربط macOS إذن الميكروفون بتوقيع الكود. توقيعات ad-hoc تتغير مع كل إعادة بناء، لذا يسأل
macOS من جديد في كل مرة. ينشئ `./scripts/setup-signing.sh` هوية محلية مستقرة يستخدمها
`build.sh` بعد ذلك، ويبقى الإذن ثابتاً.

يعمل `swift test` بأدوات Command Line Tools وحدها. يوجه البيان المترجم إلى إضافة ماكرو
Swift Testing المرفقة مع CLT، لأن SwiftPM لا يضيف ذلك المسار بنفسه. مع Xcode الكامل يُتجاهل
المسار الإضافي ببساطة.

عند الإطلاق الأول، يشرح الدليل لماذا يلزم الميكروفون ويطلب الوصول من زرّه الخاص. إذا رفضت،
فعّل التطبيق لاحقاً في **System Settings → Privacy & Security → Microphone** وأعد التشغيل.
الإذن مطلوب فقط لأن macOS يوجّه إيماءة الساق إلى التطبيقات القادرة على التقاط الصوت؛ يفتح
التطبيق نقراً صامتاً ويتخلص من كل مخزن مؤقت.

## حزم إصدار

يبني `./scripts/package.sh` تطبيق arm64 ويلفه في
`dist/Mac-Mic-Mute-AirPods-<version>.dmg` زائد ملف `.sha256`.

لبناء يُفتح دون تحذيرات Gatekeeper، وقّع بـ Developer ID ووثّق:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 ./scripts/package.sh
```

`NOTARY_PROFILE` هو ملف تعريف `xcrun notarytool store-credentials` لمرة واحدة. بدونه، ما
زال السكربت ينتج DMG، موقّعاً بالهوية المحلية من `scripts/setup-signing.sh` أو ad-hoc.
التعليمات خطوة بخطوة لحسابي Apple وDiscord موجودة في
[`docs/RELEASING.md`](docs/RELEASING.md).

## إعداد Discord (اختياري)

تستخدم المصادقة **PKCE**، لذا يلزم Client ID فقط — لا سر عميل لإنشائه أو لصقه أو تخزينه.
تُحفظ الرموز في ملف بصلاحيات `0600` في
`~/Library/Application Support/Mac-Mic-Mute-AirPods/secrets.json`، لا يقرؤه إلا أنت.

### معرّف التطبيق المدمج (للاختبار فقط)

تأتي بنيات الإصدار بمعرّف تطبيق Discord مشترك، لذا يحتاج المختبِرون فقط إلى:

1. فتح **Settings → Discord**.
2. الضغط على **Connect**.
3. قبول المطالبة في تطبيق Discord لسطح المكتب.

رفض Discord موافقة RPC لذلك التطبيق المشترك (تذكرة المطور #70569101)، لذا يعمل فقط لمالك
التطبيق وما يصل إلى 50 **App Tester** مدعواً. يحصل كل شخص آخر على خطأ مصادقة بالمعرّف
المدمج — استخدم تطبيقك الخاص أدناه بدلاً من ذلك.

### استخدم تطبيق Discord الخاص بك (موصى به)

إنشاء تطبيقك الخاص يجعلك مالكه، والمالكون غير خاضعين لحد المختبِرين:

1. افتح <https://discord.com/developers/applications> وأنشئ تطبيقاً.
2. تحت **OAuth2**، أضف `http://localhost` كعنوان إعادة توجيه.
3. تحت **OAuth2 → Public Client**، فعّله (يلزم لتحديث الرمز دون سر عميل).
4. انسخ **Client ID**، والصقه في **Settings → Discord**، واضغط **Connect**.

عند البناء من المصدر، يمكنك أيضاً خبز معرّف في البناء حتى لا يرى المستخدمون هذه الخطوة:

```sh
DISCORD_CLIENT_ID=123456789012345678 make install
```

النطاقات المطلوبة: `rpc` و`rpc.voice.read` و`rpc.voice.write` و`identify`.

> في Developer Portal، يجعل OAuth2 → **Public Client** تحديث الرمز الأسبوعي يعمل دون سر
> عميل. بدونه، يطلب التطبيق ببساطة إعادة المصادقة عند انتهاء الرمز.

> RPC لدى Discord في مرحلة تجريبية خاصة. في ديسمبر 2026، رفض Discord Developer Support
> نطاقات `rpc` / `rpc.voice.*` / `identify` لمعرّف التطبيق المدمج المشترك (التذكرة
> #70569101): هذه النطاقات «لا تُمنح عادةً»، والوظيفة التي تتيحها «غير مقصود أن تكون
> متاحة بسهولة». حتى يقول Discord غير ذلك، يقتصر المعرّف المدمج على المالك و50 مختبِراً؛
> تطبيقك الخاص (أعلاه) لا يخضع لهذا الحد. الكتم على مستوى النظام يعمل في كلتا الحالتين.

بدون تكامل Discord، ما زال التطبيق يكتم الميكروفون العتادي في كل مكان؛ فقط واجهة Discord
نفسها لن تعكس الحالة. ألغِ الوصول بـ **Reset authorization**.

## كيف يعمل

| الطبقة | الملف | الغرض |
| --- | --- | --- |
| الكتم العتادي | `Audio/MicController.swift` | خاصية CoreAudio `kAudioDevicePropertyMute` على جهاز الإدخال الافتراضي |
| كشف الميكروفون | `Audio/MicUsageWatcher.swift` | كائنات عمليات CoreAudio: هل تطبيق آخر يلتقط؟ |
| النقر الصامت | `Audio/CallStream.swift` | يُبقي دفق إدخال حاملاً للإذن حياً أثناء المكالمات فقط |
| إيماءة الساق | `System/StemGesture` (في `AppDelegate`) | اشتراك AVAudioApplication الخاص + معالج حالة الكتم |
| Discord RPC | `Discord/DiscordRPCClient.swift` | عميل Unix-socket الأصلي، OAuth2 + إعدادات الصوت |
| حارس الأعطال | `System/CrashGuard.swift` | علامة الجلسة، معالجات SIGTERM/SIGINT/SIGHUP |
| الواجهة | `App/MenuBarController.swift` و`UI/SettingsView.swift` | شريط القوائم وإعدادات SwiftUI |

أبرز ما في عمل الموثوقية:

- لا يدخل معالج الساق أبداً إلى قائمة انتظار AVFAudio (يؤجَّل إلى القائمة الرئيسية).
- لا يُعامَل أول لقطة `GET_VOICE_SETTINGS` كفعل مستخدم، لذا لا يمكن لاتصال Discord أن
  يقلب الميكروفون.
- علامة الجلسة تسترد من SIGKILL/الذعر: الخروج غير النظيف يلغي الكتم عند الإطلاق التالي.
- الاستيقاظ من النوم يعيد بناء المراقبين ويعيد اتصال Discord.
- يعيد Discord الاتصال بتراجع أسي ويُعاد تشغيله عند إعادة تشغيل تطبيق Discord.

## استكشاف الأخطاء

- **«Stem gesture unavailable»** — تغيرت واجهة SPI الخاصة أو أزالها تحديث macOS. الكتم عبر
  شريط القوائم والاختصار ما زال يعمل. تحقق من علامة Diagnostics.
- **«Microphone access denied»** — فعّل التطبيق في System Settings → Privacy & Security →
  Microphone، ثم أعد التشغيل.
- **Discord: setup needed** — لا Client ID بعد. **Discord: not running** — اضغط **Open
  Discord** بجانب الحالة؛ يعيد التطبيق الاتصال بنفسه.
  **Discord: not installed** — احصل على تطبيق سطح المكتب من discord.com/download.
- السجلات: `log show --last 10m --predicate 'subsystem == "com.macmicmuteairpods.app"'` أو
  **Save Log…** من القائمة.

## الترخيص

MIT. راجع `LICENSE`. نهج الكتم العتادي والتنفيذ الأصلي الذي يستند إليه هذا المشروع يأتيان
من MicMute بواسطة Bryan Oliveira‏ (MIT)؛ راجع `THIRD_PARTY_NOTICES.md`. كُتب دعم Discord
RPC من وثائق بروتوكول Discord العامة، ولم يُنسخ من أي مشروع GPL.
