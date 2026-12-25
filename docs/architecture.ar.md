# البنية

[English](architecture.md) · العربية

TOA Max تطبيق واحد بواجهة SwiftUI/AppKit يُترجم مباشرة بـ `swiftc` — بلا SwiftPM وبلا حزم Swift طرف ثالث. يغلّف `yt-dlp` و`FFmpeg` للفيديو، ويضيف جالبَين أصليين (`XService` و`TikTokService`) للحالات اللي يكون فيها طلب شبيه بالمتصفح أبسط وأكثر خصوصية من تسجيل الدخول.

## الملفات

| الملف | وظيفته |
|---|---|
| `Sources/App.swift` | نقطة الدخول `@main`، والنافذة الرئيسية، ونافذة شريط القائمة `MenuBarExtra` للالتقاط السريع، وأوامر القائمة والاختصارات |
| `Sources/Model.swift` | `AppModel` (الحالة والمراقبة والقائمة والسجل والحفظ)، و`ParsedLink` و`LinkParser` و`Tools` و`MediaProfile` و`QualityCap` و`DownloadSpeed` و`Platform` |
| `Sources/DownloadEngine.swift` | فحص الروابط (`Metadata`)، واختيار كوكيز المتصفح (`BrowserCookies`)، وتشغيل العمليات، و`DownloadRunner` (مسار yt-dlp للفيديو + مسار معرض الصور)، وقراءة التقدّم، وتصنيف الأخطاء |
| `Sources/XService.swift` | بيانات منشور X من `api.fxtwitter.com` واختيار النسخة من خوادم X |
| `Sources/TikTokService.swift` | جلب صفحة منشور تيك توك، ومحلّل `__UNIVERSAL_DATA_FOR_REHYDRATION__`، وفتح الروابط المختصرة، واحتياطي `yt-dlp --write-pages`، ودوال تسمية مجلد الصور |
| `Sources/NewDownloadView.swift` | حقل الرابط وحالة الفحص وقائمة الانتظار وصفوفها وشارة المنصة |
| `Sources/OptionsCard.swift` | المفتش: المعاينة والبيانات وأزرار الصيغة والجودة والسرعة وملاحظة الصور وملخّص المهمة |
| `Sources/LibraryView.swift` | متصفّح السجل |
| `Sources/CommandPalette.swift` | لوحة الأوامر `⌘K` |
| `Sources/SettingsView.swift` | تبويبات عام والأدوات والخصوصية |
| `Sources/DeleteSheet.swift` | تأكيد النقل إلى سلة المهملات أو إزالة السجل |
| `Sources/ToaColor.swift` و`ToaComponents.swift` و`Brand.swift` و`Loader.swift` | هوية تُوَا: الألوان والخطوط والمكوّنات والشعار وحركة الانتظار |
| `Tests/run.sh` و`Tests/main.swift` | حزمة اختبار مستقلة بـ `swiftc` للمنطق الخالص (بلا واجهة) |
| `build.sh` | الترجمة والتغليف وكتابة `Info.plist` والتوقيع المحلي |

## مسار البيانات

```
paste / drop / menu-bar / URL argument
        │
        ▼
LinkParser.parse  ──►  ParsedLink(platform, normalized url, id, isPhotoPost, needsResolution)
        │
        ▼
Metadata.fetch    ──►  VideoInfo(title, channel, duration, thumbnail, heights, imageCount?)
        │
        ▼  (enqueue)
DownloadRunner.execute
   ├─ imageCount != nil ──► runGallery     (TikTok photo post → one folder of images)
   └─ otherwise ──────────► run yt-dlp     (video / audio; X uses directArguments)
        │
        ▼
DownloadUpdate → AppModel.apply → queue row, inspector, history.json, Dock badge
```

الحالة كلها في `AppModel` واحد (`@Observable` و`@MainActor`) تشترك فيه النافذة الرئيسية ونافذة الإعدادات ونافذة شريط القائمة. الإعدادات في `UserDefaults`: `defaultProfile` و`defaultQuality` و`defaultSpeed` و`sidebarVisible` و`appTheme` و`downloadFolderPath` (يُتجاهل إذا لم يعد المجلد موجودًا). والسجل في `~/Library/Application Support/YouTubeMax/history.json` (آخر 80 مهمة، وفيه المسارات والعناوين والبيانات فقط — روابط الصور الموقّعة لا تُحفظ أبدًا، أما رابط صورة الغلاف فهو بيانات وصفية وقد ينتهي).

## تحليل الروابط

`LinkParser` يوحّد صيغ روابط كل منصة ويشيل معاملات التتبّع قبل أي اتصال بالشبكة:

- YouTube: `watch?v=` و`youtu.be/` و`/shorts/` و`/live/` و`/embed/`.
- X: روابط `x.com` و`twitter.com` لمنشور -> معرّف التغريدة.
- فيسبوك: روابط المشاركة والمجموعات و`watch?v=` و`/videos/<id>` و`/reel/<id>` و`story.php` القديم.
- إنستقرام: `/p/` و`/reel/` و`/tv/` و`/share/` (روابط المشاركة يفتحها `yt-dlp`).
- تيك توك: `@user/video/<id>` و`@user/photo/<id>` و`/t/<code>` وروابط `vm.` و`vt.` المختصرة (`needsResolution = true`) و`/share/video/<id>`. رابط `/photo/` يضبط `isPhotoPost`؛ ورابط `/video/` قد يكون في الحقيقة منشور صور، ويتعامل معه مسار المعرض تلقائيًا.

## مسار الفيديو (yt-dlp)

`DownloadRunner.execute` (للمهام اللي ما فيها `imageCount`):

1. يحدد مسار `yt-dlp` عبر `Tools.find` (`/opt/homebrew/bin` و`/usr/local/bin` و`/usr/bin`).
2. في X، يجلب بيانات المنشور من `XService` (`fxtwitter`)، ويختار أفضل نسخة MP4 تحت حدّ الجودة، ويبني `directArguments` (إعادة تغليف إلى MP4/MKV أو استخراج M4A).
3. لباقي المنصات، يبني `BrowserCookies.arguments` (إنستقرام فقط: يختار المتصفح اللي فيه مخزن كوكيز ويمرّر `--cookies-from-browser`) مع `arguments(for:)`:
   - `--ignore-config --no-playlist --no-overwrites --continue --remote-components ejs:npm`
   - إعادات المحاولة (`--retries 10` وإعادات الأجزاء والمستخرج، وإيقاف عند الأجزاء غير المتاحة)
   - `--concurrent-fragments` من إعداد السرعة، و`--newline --progress` مع `--progress-template` مخصّص
   - محدّد الصيغة حسب البروفايل:
     - `Original-MKV`: `bv+ba/b` مدموج في MKV
     - `Max-MP4`: `bv+ba/b` مدموج ومعاد تغليفه في MP4
     - `Apple-MP4`: `bv[vcodec^=avc1]+ba[acodec^=mp4a]` أولًا، ثم H.264 مع أي صوت، ثم MP4 تدريجي
     - `Audio-M4A`: `ba[ext=m4a]/ba/b` مستخرج إلى M4A
   - حدّ الجودة كـ `[height<=N]` على محدّد الفيديو فقط
   - توربو يضيف `--downloader aria2c` لـ DASH/HLS إذا وُجد `aria2c`
   - قالب الإخراج `%(title).160B [%(id)s] … [<profile>].%(ext)s`
4. يقرأ أسطر `YTMAXPROGRESS|…` للنسبة والحجم والسرعة والوقت المتبقي، و`YTMAXFILE:` للمسار النهائي.
5. عند أول فشل في اختيار الصيغة، يعيد المحاولة مرة واحدة بـ `fallbackFormat(for:)`؛ وبخلاف ذلك يعرض جملة عربية واحدة (لتيك توك تصنيف مخصص داخل `Metadata.processMessage`، ولا تظهر مخرجات stderr الخام أبدًا). قرار إعادة المحاولة يقرأ مخرجات stderr الخام لـ yt-dlp، فلا تحجب الجملة العربية المترجَمة خطأ عدم توفّر الصيغة.

مسار X ما يلمس الكوكيز وما يحتاج Full Disk Access. وإنستقرام هو المنصة الوحيدة اللي تستلم كوكيز المتصفح، وفقط مدة تشغيل عملية التنزيل.

## مسار فيديو تيك توك

منشورات فيديو تيك توك تمرّ بنفس مسار `yt-dlp` العادي. مستخرج تيك توك في `yt-dlp` يعرض صيغ التشغيل النظيفة (`play_addr`، بلا علامة مائية)، وصيغ التنزيل اللي عليها علامة مائية يخفضها yt-dlp ولا يختارها التطبيق.

## مسار منشورات صور تيك توك

```
short link ──► resolveShortLink (HEAD/GET follow redirects)
              │
              ▼
GET https://www.tiktok.com/@user/video/<id>   (Safari UA, en)
              │
              ├─ 200 + __UNIVERSAL_DATA_FOR_REHYDRATION__ ──► parseRehydration
              │        scope "webapp.video-detail" → itemInfo.itemStruct
              │        images = imagePost.images[].imageURL.urlList[0]
              │
              └─ challenge / incomplete ──► yt-dlp --dump-single-json --write-pages
                                               (temp dir, same parser)
                                                    │
                                                    ▼
                                 DownloadRunner.runGallery
                                 re-fetch at start (signed URLs expire)
                                 for each image: GET with Referer tiktok.com
                                 write <title> [<id>] [TikTok]/01.jpg…NN.jpg
                                 emit count progress + doneCount
```

نقاط التصميم:

- **مهمة واحدة = وجهة واحدة.** منشور الصور مهمة `DownloadJob` واحدة فيها `imageCount`، و`outputPath` هو مجلد الصور لا صورة واحدة. والنجاح يتطلب وجود كل الصور على القرص (`galleryComplete`)، لا رمز خروج العملية.
- **بلا روابط صور محفوظة.** روابط الصور الموقّعة تنتهي (خلال 48 ساعة تقريبًا)، لذلك يُعاد جلب المنشور عند بداية كل تنزيل، ولا يُحفظ في السجل إلا مسار المجلد. أما رابط صورة الغلاف فيُحفظ كبيانات وصفية عادية وقد ينتهي.
- **مجلد مؤقت خاص.** احتياطي `yt-dlp` يشتغل بمجلد عمل مؤقت لكل استدعاء (لأن التطبيق إذا فُتح من Finder يكون مجلد عمله `/`، وحينها يفشل `--write-pages`).
- **نموذج متوافق مع الإصدارات السابقة.** `VideoInfo.imageCount` و`DownloadJob.isGallery` و`mediaCount` و`doneCount` كلها اختيارية عشان ملفات `history.json` القديمة تبقى تُقرأ.
- **بلا اعتمادية جديدة.** المحلّل حوالي 150 سطر Swift فوق `JSONSerialization`، ولا يُستخدم `gallery-dl`.
- **تصنيف الأخطاء.** `Metadata.processMessage(_:platform:)` يحوّل مخرجات أخطاء تيك توك إلى واحدة من أربع رسائل عربية: تحقق، غير متاح/خاص، رابط غير مدعوم، أو سطر إعادة محاولة عام. وأخطاء المسارات والأدوات وSSL تصل للسطر العام.

## سلوك الواجهة مع الصور

- صفوف القائمة والمكتبة تعرض «صور ×N» بدل الصيغة والجودة؛ والمفتش يخفي الصيغة والجودة والسرعة ويعرض «الصور تُحفظ بجودتها الأصلية، مرقّمة بالترتيب.» (عبر `VideoInfo.imageCount != nil`).
- لوحة الأوامر تعرض «تنزيل N صور» لمنشور صور.
- حذف مهمة صور منتهية ينقل المجلد كاملًا إلى سلة المهملات (`FileManager.trashItem`).

## الهوية والخطوط

الواجهة عربية RTL بأرقام لاتينية (`TOALocale.arabicLatin`). الخطوط: Cairo لنصوص الواجهة العربية، وIBM Plex Sans Arabic لنصوص القراءة، وIBM Plex Mono للقيم البرمجية، وMontserrat للنص اللاتيني والأرقام. الألوان والمكوّنات من `ToaColor.swift` و`ToaComponents.swift`، والتطبيق يدعم المظهر التلقائي والفاتح والفحمي.

## البناء والاختبار

- `./build.sh` يترجم كل `Sources/*.swift` بـ `swiftc -parse-as-library -O -target <arch>-apple-macosx14.0`، وينسخ `Resources/*.png` و`Resources/Fonts/*.ttf`، ويكتب `Info.plist`، ويوقّع توقيعًا محليًا.
- `./Tests/run.sh` يترجم `Model.swift` و`DownloadEngine.swift` و`XService.swift` و`TikTokService.swift` و`Tests/main.swift` في ملف تنفيذي مؤقت ويشغّل اختبارات المنطق الخالص (تحليل الروابط، تحليل صفحة تيك توك، تسمية مجلد الصور، حسابات المعرض، تصنيف الأخطاء).
- الـ CI (`.github/workflows/ci.yml`) يشغّل `./build.sh` و`./Tests/run.sh` وفحص صياغة السكربتات و`gitleaks detect` على مشغّل macOS.
- `scripts/publish.sh` ينسخ قائمة مسموحة صريحة من الملفات إلى نسخة نظيفة من المستودع العام، ويفحصها بحثًا عن مسارات محلية أو أسرار، ثم يثبّت التغييرات (أو يطبع الخطة مع `--dry-run`).
