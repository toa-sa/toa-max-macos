# TOA Max — ماك

[English](README.md) · العربية

![المنصة](https://img.shields.io/badge/platform-macOS%2014%2B-0D3B2E) ![الترخيص](https://img.shields.io/badge/license-MIT-C79A2E) ![مجرَّب على](https://img.shields.io/badge/tested-macOS%2014%2B-8A6A1E)

**تطبيق ماك أصلي ينزّل الفيديو من YouTube وX وفيسبوك وإنستقرام وتيك توك — بما فيها منشورات الصور في تيك توك — بالصيغة والجودة اللي تختارها.**

TOA Max واجهة SwiftUI/AppKit يشتغل فوق `yt-dlp` و`FFmpeg`. الصق الرابط، اختر الصيغة، وينحفظ الملف في `~/Movies/YouTube Downloads`. كل شي يشتغل على جهازك: بلا حسابات، بلا تتبّع، وبلا سيرفر وسيط.

![تطبيق TOA Max](docs/preview.png)

---

## وش يسوي

- **خمس منصات في نافذة واحدة** — YouTube (`watch` و`Shorts` و`youtu.be`)، وX، وفيسبوك (الفيديوهات العامة وReels)، وإنستقرام، وتيك توك (فيديو **وصور**).
- **تيك توك بلا علامة مائية** — صيغ الفيديو تجي من مسارات التشغيل النظيفة في تيك توك (`play_addr`)، ومنشورات الصور تنقرأ من مدخلات المنشور نفسها `imagePost.images[].imageURL`.
- **منشور صور تيك توك = مهمة واحدة** — كل الصور تنزل بالترتيب في مجلد واحد باسم العنوان ثم المعرّف ثم `[TikTok]` (`<title> [<id>] [TikTok]/01.jpg…NN.jpg`)، والعداد يبيّن «12 من 35».
- **أربع صيغ** — `Original-MKV` (أفضل جودة، يشتغل في IINA)، و`Apple-MP4` (H.264 + AAC، متوافق مع QuickTime)، و`Max-MP4` (أعلى ترميز)، و`Audio-M4A` (صوت فقط).
- **حدّ أعلى للجودة حتى 8K** — الأقصى المتاح، 8K، 4K، 2K، 1080p، 720p، 480p، 360p؛ والحدّ يُطبّق على الفيديو فقط عشان الصوت ما يفشل.
- **سرعات متوازية** — متوازن (4 أجزاء)، سريع (8)، وتوربو (16 جزءًا، ويستخدم `aria2c` إذا كان مثبتًا).
- **تقدّم حقيقي** — نسبة لحظية وسرعة ووقت متبقٍ، مع إلغاء وإعادة محاولة وتبديل تلقائي للصيغة إذا تغيّرت صيغ الموقع.
- **قائمة انتظار ومكتبة ومفتّش** — تابع التنزيلات النشطة، واحفظ سجلًّا محليًا، وراجع الرابط والصيغة ومكان الحفظ قبل ما تبدأ.
- **لوحة الأوامر (`⌘K`)** — كل الأوامر من الكيبورد.
- **التقاط سريع** — لصق وتنزيل بـ `⌥⌘V`، أو أفلت الرابط على النافذة، أو استخدم نافذة شريط القائمة.
- **ثلاثة مظاهر** — تلقائي وفاتح وفحمي، تتبع مظهر النظام أو تُثبَّت من الإعدادات.
- **واجهة عربية RTL أولًا** بهوية تُوَا (Cairo وIBM Plex وMontserrat).

التفاصيل: [docs/features.ar.md](docs/features.ar.md)

## المتطلبات

| | |
|---|---|
| ماك | **macOS 14 Sonoma أو أحدث** (Apple Silicon أو Intel) |
| أدوات البناء | Xcode Command Line Tools (`xcode-select --install`) |
| أدوات التشغيل | `yt-dlp` و`ffmpeg` (يشمل `ffprobe`) و`deno` — `brew install yt-dlp ffmpeg deno` |
| اختياري | `aria2c` لوضع توربو — `brew install aria2` |

`yt-dlp` يتغيّر بتغيّر المنصات، فخلّه محدّث: `brew upgrade yt-dlp ffmpeg deno`.

## التركيب

### الطريقة أ — نزّل التطبيق

خذ أحدث `TOA-Max-<version>-macOS.zip` من [الإصدارات](https://github.com/toa-sa/toa-max-macos/releases/latest)، وفكّه، وافتح **TOA Max**. ثبّت أدوات التشغيل أولًا بـ `brew install yt-dlp ffmpeg deno`.

التطبيق موقّع توقيعًا محليًا (ad-hoc) لا بشهادة Apple، لذلك قد يوقفه Gatekeeper عند أول فتح برسالة *«TOA Max cannot be opened because the developer cannot be verified.»* إما انقر عليه بالزر الأيمن → **Open** → **Open**، أو انزع علامة الحجر:

```sh
xattr -dr com.apple.quarantine "/Applications/TOA Max.app"
```

### الطريقة ب — ابنِه من المصدر

```sh
brew install yt-dlp ffmpeg deno
git clone https://github.com/toa-sa/toa-max-macos.git
cd toa-max-macos
./build.sh
open "build/TOA Max.app"
```

`build.sh` يترجم `Sources/*.swift` بـ `swiftc`، وينسخ الخطوط والأيقونات، ويكتب `Info.plist`، ويوقّع الحزمة توقيعًا محليًا. ولا ينزّل شيئًا من الشبكة.

خطوات مفصّلة وشرح Gatekeeper وحلول المشاكل: [docs/install.ar.md](docs/install.ar.md)

## المنصات

| المنصة | الحالة | كيف يشتغل |
|---|---|---|
| YouTube | مدعوم — الفيديوهات وShorts وروابط `youtu.be` | `yt-dlp` |
| X (تويتر) | مدعوم — المنشورات العامة اللي فيها فيديو | بيانات المنشور من واجهة `fxtwitter` العامة، ثم الفيديو من خوادم X |
| فيسبوك | مدعوم — الفيديوهات العامة وReels وروابط المشاركة | `yt-dlp` |
| إنستقرام | مدعوم — المنشورات اللي يشوفها حسابك المسجّل في المتصفح | `yt-dlp` مع كوكيز من متصفحك (`--cookies-from-browser`) |
| تيك توك | مدعوم — فيديو **وصور** | الفيديو عبر `yt-dlp`؛ ومنشورات الصور عبر `TikTokService` الأصلي (يقرأ صفحة المنشور العامة بلا تسجيل دخول) |

الروابط الخاصة أو المحمية ما تنزل بلا جلسة، والتطبيق أصلًا ما يطلب حسابًا خاصًا به.

## كيف يشتغل

1. `LinkParser` يتعرّف على المنصة، ويشيل معاملات التتبّع، ويحوّل الرابط لصيغة موحّدة (والروابط المختصرة مثل `vm.tiktok.com/…` تنفتح أولًا).
2. التطبيق يفحص الرابط ويعرض العنوان والناشر والصورة المصغّرة والمدة والجودات المتاحة.
3. تختار الصيغة وحدّ الجودة والسرعة، وبعدها `DownloadRunner` يشغّل `yt-dlp` بالخيارات المناسبة ويقرأ تقدّمه.
4. منشورات صور تيك توك لها مسار منفصل: يُجلب صفحة المنشور العامة، ويُقرأ منها JSON إعادة التهيئة لاستخراج روابط الصور بالترتيب، وتُحفظ كل صورة باسم `01.jpg…NN.jpg` داخل مجلد `<title> [<id>] [TikTok]/`.

البنية وخريطة الملفات ومسارات كل منصة: [docs/architecture.ar.md](docs/architecture.ar.md)

## الخصوصية

TOA Max يشتغل محليًا. **بلا حسابات، بلا تحليلات، بلا تتبّع، وبلا سيرفر للتطبيق.** الاتصالات الوحيدة هي:

- **المنصة نفسها** لجلب بيانات المنشور والوسائط — بما فيها خوادم تيك توك لصور المنشورات، وخوادم X لفيديوهات X.
- **`api.fxtwitter.com`** لقراءة بيانات منشورات X العامة (عشان X ما يحتاج تسجيل دخول ولا كوكيز).
- **npm** فقط إذا احتاج `yt-dlp` مكوّنه الرسمي EJS (`--remote-components ejs:npm`).
- **كوكيز جلسة إنستقرام من متصفحك**، وتُمرَّر إلى `yt-dlp` وقت التنزيل فقط (`--cookies-from-browser`). ما تُخزَّن ولا تُرسل لأي جهة، وقد يطلب macOS إذن Keychain أو Full Disk Access أول مرة.

سجل التنزيلات (`~/Library/Application Support/YouTubeMax/history.json`) والإعدادات كلها على جهازك. نزّل فقط ما تملكه أو لديك إذن بتنزيله.

## الشكر

- [ikhd/youtube-max-downloader](https://github.com/ikhd/youtube-max-downloader) لصاحبه **Khalid (ikhd)** — أداة التنزيل الأصلية للماك والأساس مفتوح المصدر (MIT) اللي بُني عليه التطبيق.
- [yt-dlp](https://github.com/yt-dlp/yt-dlp) — محرّك التنزيل (Unlicense).
- [FFmpeg](https://ffmpeg.org) — الدمج وإعادة التغليف واستخراج الصوت (LGPL/GPL).
- [Cairo](https://github.com/googlefonts/cairo) و[IBM Plex](https://github.com/IBM/plex) — رخصة الخطوط المفتوحة SIL OFL 1.1؛ و[Montserrat](https://github.com/JulietaUla/Montserrat) — SIL OFL 1.1 (الرخص في `Resources/Fonts/`).
- [fxtwitter](https://github.com/FixTweet/FxTwitter) — واجهة بيانات منشورات X العامة.

## الترخيص

[MIT](LICENSE) · وانظر كذلك [NOTICE](NOTICE). TOA Max غير تابع لـ TikTok أو YouTube أو X أو Meta، وأسماء المنصات علامات تجارية لأصحابها.
