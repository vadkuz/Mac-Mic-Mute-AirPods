# Mac-Mic-Mute-AirPods

[English](README.md) · [Русский](README.ru.md) · [中文简体](README.zh-CN.md) · [Español](README.es.md) · **हिन्दी** · [Français](README.fr.md) · [العربية](README.ar.md) · [বাংলা](README.bn.md) · [Português](README.pt.md) · [اردو](README.ur.md) · [Bahasa Indonesia](README.id.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [Naijá](README.pcm.md)

एक छोटा macOS मेनू-बार ऐप जो AirPods स्टेम दबाने पर **सिस्टम माइक्रोफ़ोन को हर जगह
म्यूट** कर देता है, और जब आप मेनू बार, हॉटकी या किसी अन्य ऐप का उपयोग करते हैं तो
**Discord की म्यूट स्थिति को सिंक** में रखता है।

यह [MicMute](https://github.com/bryanoliveira/mac-mic-mute) (MIT) के दृष्टिकोण पर बना
है: प्रति-ऐप फ़्लैग नहीं, बल्कि असली CoreAudio हार्डवेयर म्यूट, साथ ही एक मौन इनपुट
स्ट्रीम ताकि macOS स्टेम-प्रेस इशारे को ऐप तक पहुँचाए। Discord एकीकरण Discord के
सार्वजनिक RPC प्रोटोकॉल का स्वतंत्र कार्यान्वयन है; कोई GPL कोड उपयोग नहीं किया गया है।

## सुविधाएँ

- सिस्टम-व्यापी हार्डवेयर म्यूट — हर ऐप में काम करता है, उन ऐप्स में भी जो Discord के
  म्यूट को अनदेखा करते हैं।
- AirPods स्टेम दबाना म्यूट टॉगल करता है (macOS 26+; निजी SPI
  `privateOptInToStemClickMuting`)।
- वैकल्पिक Discord RPC सिंक: आपकी सेटिंग्स के अनुसार दोनों दिशाओं में म्यूट/डेफ़न।
- टॉगल के लिए मेनू बार आइकन पर बायाँ-क्लिक; पूरा मेनू के लिए दायाँ-क्लिक।
- वैश्विक हॉटकी ⌥⌘M (चालू/बंद किया जा सकता है)।
- वैकल्पिक ध्वनि प्रतिक्रिया और “login पर शुरू करें”।
- उपेक्षित-ऐप्स सूची ताकि ऑटो-रिकॉर्डर मौन टैप को हमेशा जीवित न रखें।
- क्रैश रिकवरी: यदि ऐप म्यूट अवस्था में मर जाए, तो अगला लॉन्च पहले अनम्यूट करता है।
- मेनू से डायग्नोस्टिक्स रिपोर्ट और लॉग निर्यात।
- कोई ऑडियो रिकॉर्ड, संग्रहीत या प्रसारित नहीं होता।

## आवश्यकताएँ

- macOS 14 या नया (स्टेम इशारा स्वयं हाल के macOS की माँग करता है; निजी SPI उपलब्ध न
  होने पर ऐप मेनू/हॉटकी म्यूटिंग तक सुंदर ढंग से गिर जाता है)।
- Apple सिलिकॉन Mac (arm64)।
- दबाव-संवेदी स्टेम वाले AirPods जो म्यूट नियंत्रण का समर्थन करते हों (AirPods 4,
  AirPods Pro 2/3, AirPods Max USB-C)। अन्य हेडफ़ोन पर भी मेनू बार और हॉटकी हार्डवेयर
  माइक को म्यूट करते हैं।
- Discord डेस्कटॉप ऐप, वैकल्पिक।
- बिल्ड के लिए: Swift 5.9+ टूलचेन। पूर्ण Xcode आवश्यक नहीं; Command Line Tools काम
  करते हैं, `swift test` सहित (सूट Apple के Swift Testing का उपयोग करता है, जो CLT के
  साथ आता है)।

## इंस्टॉल (रिलीज़ बिल्ड)

1. `Mac-Mic-Mute-AirPods-<version>.dmg` खोलें और **Mac-Mic-Mute-AirPods** को
   **Applications** में खींचें।
2. इसे लॉन्च करें। पहला-रन गाइड माइक्रोफ़ोन एक्सेस माँगता है और Discord सिंक देता है।
   ऐप मेनू बार में रहता है — इसका कोई Dock आइकॉन नहीं है।
3. म्यूट के लिए माइक आइकन पर बायाँ-क्लिक करें, मेनू के लिए दायाँ-क्लिक करें, या ⌥⌘M दबाएँ।

बिल्ड Apple सिलिकॉन (arm64) को लक्षित करता है। नोटराइज़्ड रिलीज़ डबल-क्लिक से खुलती है।
अन-नोटराइज़्ड बिल्ड को Gatekeeper रोकता है: ऐप पर राइट-क्लिक → एक बार **Open** करें, या
चलाएँ `xattr -dr com.apple.quarantine /Applications/Mac-Mic-Mute-AirPods.app`।

## सोर्स से बिल्ड और इंस्टॉल

```sh
make test     # Swift Testing सूट: फ्रेम कोडेक, सेटिंग्स, मॉडल
make build    # dist/Mac-Mic-Mute-AirPods.app बनाता है (arm64)
make install  # /Applications में कॉपी करता है
open /Applications/Mac-Mic-Mute-AirPods.app
make dmg      # SHA-256 चेकसम के साथ वितरण योग्य .dmg बनाता है
```

macOS माइक्रोफ़ोन अनुमति को कोड साइनिंग से बाँधता है। Ad-hoc हस्ताक्षर हर रीबिल्ड पर
बदलते हैं, इसलिए macOS हर बार फिर पूछता है। `./scripts/setup-signing.sh` एक स्थिर
स्थानीय पहचान बनाता है जिसे `build.sh` फिर उपयोग करता है, और अनुमति बनी रहती है।

`swift test` केवल Command Line Tools के साथ काम करता है। मैनिफ़ेस्ट कंपाइलर को CLT के
बंडल Swift Testing मैक्रो प्लगइन की ओर इशारा करता है, क्योंकि SwiftPM वह पथ अपने आप
नहीं जोड़ता। पूर्ण Xcode के साथ अतिरिक्त पथ केवल अनदेखा कर दिया जाता है।

पहले लॉन्च पर गाइड बताता है कि माइक्रोफ़ोन क्यों आवश्यक है और अपने बटन से एक्सेस माँगता
है। यदि आप अस्वीकार करते हैं, तो ऐप को बाद में **System Settings → Privacy & Security →
Microphone** में सक्षम करें और फिर से लॉन्च करें। अनुमति केवल इसलिए आवश्यक है क्योंकि
macOS स्टेम इशारे को केवल उन ऐप्स तक भेजता है जो ऑडियो कैप्चर कर सकते हैं; ऐप एक मौन
टैप खोलता है और हर बफ़र को फेंक देता है।

## रिलीज़ पैकेज करना

`./scripts/package.sh` arm64 ऐप बनाता है और उसे
`dist/Mac-Mic-Mute-AirPods-<version>.dmg` में लपेटता है, साथ में `.sha256` फ़ाइल।

Gatekeeper चेतावनियों के बिना खुलने वाले बिल्ड के लिए, Developer ID से साइन करें और
नोटराइज़ करें:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=mac-mic-mute-airpods \
VERSION=1.0.0 ./scripts/package.sh
```

`NOTARY_PROFILE` एक बार का `xcrun notarytool store-credentials` प्रोफ़ाइल है। इसके बिना
स्क्रिप्ट फिर भी DMG बनाती है, `scripts/setup-signing.sh` की स्थानीय पहचान या ad-hoc से
साइन किया हुआ। Apple और Discord खातों के चरण-दर-चरण निर्देश
[`docs/RELEASING.md`](docs/RELEASING.md) में हैं।

## Discord सेटअप (वैकल्पिक)

अधिकृति **PKCE** का उपयोग करती है, इसलिए केवल Client ID चाहिए — कोई Client Secret
बनाने, चिपकाने या संग्रहीत करने की आवश्यकता नहीं। टोकन `0600` फ़ाइल में रखे जाते हैं:
`~/Library/Application Support/Mac-Mic-Mute-AirPods/secrets.json`, केवल आपके द्वारा
पठनीय।

### अंतर्निहित ऐप ID (केवल परीक्षक)

रिलीज़ बिल्ड एक साझा Discord एप्लिकेशन ID के साथ आते हैं, इसलिए परीक्षकों को केवल इतना
करना है:

1. **Settings → Discord** खोलें।
2. **Connect** दबाएँ।
3. Discord डेस्कटॉप ऐप में प्रॉम्प्ट स्वीकार करें।

Discord ने उस साझा एप्लिकेशन के लिए RPC स्वीकृति अस्वीकार कर दी है (डेवलपर टिकट
#70569101), इसलिए यह केवल एप्लिकेशन मालिक और अधिकतम 50 आमंत्रित **App Testers** के
लिए काम करता है। बाकी सभी को अंतर्निहित ID के साथ अधिकृति त्रुटि मिलेगी — इसके बजाय
नीचे अपना स्वयं का एप्लिकेशन उपयोग करें।

### अपना स्वयं का Discord एप्लिकेशन उपयोग करें (अनुशंसित)

अपना स्वयं का एप्लिकेशन बनाने से आप उसके मालिक बन जाते हैं, और मालिक परीक्षक सीमा के
अधीन नहीं होते:

1. <https://discord.com/developers/applications> खोलें और एक एप्लिकेशन बनाएँ।
2. **OAuth2** के अंतर्गत `http://localhost` को रीडायरेक्ट URI के रूप में जोड़ें।
3. **OAuth2 → Public Client** सक्षम करें (Client Secret के बिना टोकन रिफ़्रेश के लिए
   आवश्यक)।
4. **Client ID** कॉपी करें, इसे **Settings → Discord** में चिपकाएँ, और **Connect**
   दबाएँ।

सोर्स से बिल्ड करते समय, आप ID को बिल्ड में भी पका सकते हैं ताकि उपयोगकर्ताओं को यह
चरण कभी न दिखे:

```sh
DISCORD_CLIENT_ID=123456789012345678 make install
```

अनुरोधित scopes: `rpc`, `rpc.voice.read`, `rpc.voice.write`, `identify`।

> Developer Portal में, OAuth2 → **Public Client** साप्ताहिक टोकन रिफ़्रेश को Client
> Secret के बिना काम करने देता है। इसके बिना ऐप बस टोकन समाप्त होने पर फिर से अधिकृत
> करने को कहता है।

> Discord RPC एक निजी बीटा है। दिसंबर 2026 में Discord Developer Support ने साझा
> अंतर्निहित एप्लिकेशन ID के लिए `rpc` / `rpc.voice.*` / `identify` scopes अस्वीकार कर
> दिए (टिकट #70569101): ये scopes “आमतौर पर दिए नहीं जाते”, और जो कार्यक्षमता ये सक्षम
> करते हैं वह “आसानी से उपलब्ध कराने के लिए नहीं है”। जब तक Discord अन्यथा न कहे,
> अंतर्निहित ID मालिक और 50 App Testers तक सीमित है; आपका स्वयं का एप्लिकेशन (ऊपर)
> ऐसी सीमा के अधीन नहीं है। सिस्टम-व्यापी म्यूटिंग दोनों ही मामलों में काम करती है।

Discord एकीकरण के बिना भी ऐप हर जगह हार्डवेयर माइक्रोफ़ोन को म्यूट करता है; बस
Discord का अपना UI स्थिति नहीं दिखाएगा। एक्सेस **Reset authorization** से रद्द करें।

## यह कैसे काम करता है

| परत | फ़ाइल | उद्देश्य |
| --- | --- | --- |
| हार्डवेयर म्यूट | `Audio/MicController.swift` | डिफ़ॉल्ट इनपुट डिवाइस पर CoreAudio `kAudioDevicePropertyMute` |
| माइक डिटेक्शन | `Audio/MicUsageWatcher.swift` | CoreAudio प्रोसेस ऑब्जेक्ट्स: क्या कोई अन्य ऐप कैप्चर कर रहा है? |
| मौन टैप | `Audio/CallStream.swift` | कॉल के दौरान ही अनुमति-धारक इनपुट स्ट्रीम जीवित रखता है |
| स्टेम इशारा | `System/StemGesture` (`AppDelegate` में) | `AVAudioApplication` निजी ऑप्ट-इन + म्यूट-स्थिति हैंडलर |
| Discord RPC | `Discord/DiscordRPCClient.swift` | नेटिव Unix-सॉकेट क्लाइंट, OAuth2 + वॉइस सेटिंग्स |
| क्रैश गार्ड | `System/CrashGuard.swift` | सत्र मार्कर, SIGTERM/SIGINT/SIGHUP हैंडलर |
| UI | `App/MenuBarController.swift`, `UI/SettingsView.swift` | मेनू बार और SwiftUI सेटिंग्स |

विश्वसनीयता कार्य की मुख्य बातें:

- स्टेम हैंडलर कभी AVFAudio की कतार में पुनः प्रवेश नहीं करता (यह मेन कतार पर विलंबित
  होता है)।
- पहला `GET_VOICE_SETTINGS` स्नैपशॉट उपयोगकर्ता क्रिया के रूप में नहीं लिया जाता, इसलिए
  Discord से कनेक्ट होने पर माइक्रोफ़ोन नहीं पलटता।
- सत्र मार्कर SIGKILL/पैनिक से उबरता है: अशुद्ध निकास अगले लॉन्च पर अनम्यूट करता है।
- स्लीप से जागने पर वॉचर्स फिर से बनाए जाते हैं और Discord फिर से कनेक्ट होता है।
- Discord घातांकीय बैकऑफ़ के साथ फिर से कनेक्ट होता है और Discord ऐप के पुनरारंभ होने
  पर रीस्टार्ट होता है।

## समस्या निवारण

- **“Stem gesture unavailable”** — निजी SPI बदल गया है या macOS अपडेट द्वारा हटा दिया
  गया है। मेनू बार और हॉटकी म्यूटिंग फिर भी काम करती है। Diagnostics टैब देखें।
- **“Microphone access denied”** — System Settings → Privacy & Security → Microphone में
  ऐप सक्षम करें, फिर फिर से लॉन्च करें।
- **Discord: setup needed** — अभी कोई Client ID नहीं है। **Discord: not running** —
  स्थिति के बगल में **Open Discord** दबाएँ; ऐप स्वयं फिर से कनेक्ट हो जाता है।
  **Discord: not installed** — discord.com/download से डेस्कटॉप ऐप प्राप्त करें।
- लॉग: `log show --last 10m --predicate 'subsystem == "com.macmicmuteairpods.app"'` या
  मेनू में **Save Log…**।

## लाइसेंस

MIT। `LICENSE` देखें। इस परियोजना पर आधारित हार्डवेयर-म्यूट दृष्टिकोण और मूल
कार्यान्वयन Bryan Oliveira के MicMute (MIT) से आता है; `THIRD_PARTY_NOTICES.md` देखें।
Discord RPC समर्थन Discord के सार्वजनिक प्रोटोकॉल दस्तावेज़ से लिखा गया था, किसी GPL
परियोजना से कॉपी नहीं किया गया।
