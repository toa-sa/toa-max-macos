# التركيب

[English](install.md) · العربية

TOA Max يشتغل على macOS 14 Sonoma أو أحدث، على أجهزة Apple Silicon وIntel. يُبنى بأدوات سطر أوامر Xcode ويحتاج ثلاث أدوات من Homebrew وقت التشغيل: `yt-dlp` و`ffmpeg` و`deno`.

## 1. ثبّت أدوات التشغيل

```sh
brew install yt-dlp ffmpeg deno
```

لا بد من Homebrew، وإذا ما كان مثبتًا ثبّته من <https://brew.sh>. و`ffmpeg` يتضمّن `ffprobe` اللي يفحصه التطبيق أيضًا.

اختياري — وضع توربو يستخدم `aria2c`:

```sh
brew install aria2
```

عند التشغيل يفحص التطبيق الأدوات الأساسية (`yt-dlp` و`ffmpeg` و`ffprobe` و`deno`) وينبّه إذا ناقص منها شيء. والإعدادات ← الأدوات تعرض نسخ الأدوات الخمس المثبتة، بما فيها `aria2c` الاختياري.

## 2. اختر طريقة تركيب التطبيق

### الطريقة أ — نزّل إصدارًا جاهزًا

1. افتح [الإصدارات](https://github.com/toa-sa/toa-max-macos/releases/latest).
2. نزّل `TOA-Max-<version>-macOS.zip`.
3. فكّه واسحب `TOA Max.app` إلى مجلد التطبيقات (أو خلّه في مجلد البناء).
4. افتح التطبيق. عند أول فتح قد يوقفه Gatekeeper — انظر تحت.

### الطريقة ب — ابنِ من المصدر

```sh
git clone https://github.com/toa-sa/toa-max-macos.git
cd toa-max-macos
./build.sh
open "build/TOA Max.app"
```

`build.sh` يسوي التالي:

- يترجم `Sources/*.swift` بـ `swiftc` لمعمارية جهازك، بمستهدف macOS 14؛
- ينسخ الخطوط (`Resources/Fonts`) والأيقونات إلى الحزمة؛
- يكتب `Info.plist` (معرّف الحزمة `sa.toa.max` والاسم `TOA Max`)؛
- يوقّع الحزمة توقيعًا محليًا (ad-hoc) بـ `codesign --sign -`.

البناء ما ينزّل شيئًا من الشبكة. وتُكتب الحزمة في `build/TOA Max.app`، ومجلد `build/` غير مرفوع للمستودع.

## 3. أول تشغيل وGatekeeper

التطبيق موقّع توقيعًا محليًا ولا يحمل توثيق Apple، لذلك قد يعرض Gatekeeper:

> "TOA Max" cannot be opened because the developer cannot be verified.

هذا متوقع لأي تطبيق يُبنى محليًا أو يُوزَّع بلا Developer ID. اختر أحد الحلّين:

**من Finder**

1. انقر على `TOA Max.app` بالزر الأيمن (أو Control + نقر).
2. اختر **Open**.
3. اضغط **Open** في نافذة التأكيد.

بعدها يفتح التطبيق عاديًا في المرات الجاية.

**من Terminal**

```sh
xattr -dr com.apple.quarantine "/Applications/TOA Max.app"
open "/Applications/TOA Max.app"
```

استخدم `build/TOA Max.app` إذا خلّيت التطبيق في مجلد البناء داخل المستودع.

لا تنزّل نسخة من التطبيق من مكان غير هذا المستودع، ولا تعطّل Gatekeeper للنظام كله.

## 4. تأكّد من التركيب

1. افتح TOA Max ← الإعدادات (`⌘,`) ← الأدوات: لازم تشوف علامات صح وأرقام نسخ لـ `yt-dlp` و`ffmpeg` و`ffprobe` و`deno`.
2. أو اضغط `⌘⇧R` (التحقق من الأدوات) وشوف الرسالة.
3. الصق رابطًا عامًا واضغط `⌥⌘V` — لازم يعرض المفتش العنوان والصيغ.

وإذا عندك نسخة من هذا المستودع تقدر تشغّل حزمة الاختبار المستقلة، وتحتاج أدوات سطر أوامر Xcode بلا أي اتصال بالشبكة:

```sh
./Tests/run.sh
```

## 5. حلول المشاكل

| العَرَض | الحل |
|---|---|
| رسالة `ناقص: …` عند التشغيل | ثبّت الأدوات الناقصة: `brew install yt-dlp ffmpeg deno` |
| منصة كانت تشتغل ثم فشلت | حدّث الأدوات: `brew upgrade yt-dlp ffmpeg deno` |
| رابط X يفشل | X في هذا الإصدار ما يحتاج كوكيز؛ اقرأ رسالة الخطأ — قد يكون المنشور محذوفًا أو بلا فيديو |
| إنستقرام يطلب إذنًا أو يفشل | سجّل الدخول لإنستقرام في Chrome أو Safari أو Edge أو Firefox (التطبيق يختار المتصفح اللي فيه الجلسة). قد يطلب macOS إذن Keychain أو Full Disk Access أول مرة |
| تيك توك يقول طلب تحقق | انتظر دقيقة وأعد المحاولة؛ وإذا استمر، حدّث `yt-dlp` |
| منشور صور تيك توك يقول الرابط غير مدعوم | الصق الرابط الكامل `/@user/photo/<id>` أو `/@user/video/<id>` المنسوخ من المتصفح |
| الجودة أقل من المتوقع | ارفع حدّ الجودة من المفتش (الجودات المتاحة تجي من الوسائط المفحوصة) |
| التطبيق ما يفتح | اتبع خطوات Gatekeeper فوق |

## 6. الإزالة

1. أغلِق TOA Max وانقل `TOA Max.app` إلى سلة المهملات.
2. اختياريًا احذف بياناته:
   - الإعدادات: `defaults delete sa.toa.max`
   - السجل: `~/Library/Application Support/YouTubeMax/`
   - الملفات المنزّلة: `~/Movies/YouTube Downloads` (أو المجلد اللي اخترته)
3. اختياريًا احذف الأدوات: `brew uninstall yt-dlp ffmpeg deno aria2` (فقط إذا ما تستخدمها برامج ثانية).
