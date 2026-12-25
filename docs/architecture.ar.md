# البنية

[English](architecture.md) · العربية

TOA Max تطبيق واحد بواجهة SwiftUI/AppKit يُترجم مباشرة بـ `swiftc` — بلا SwiftPM وبلا حزم Swift طرف ثالث. يغلّف `yt-dlp` و`FFmpeg` للفيديو، ويضيف جالبَين أصليين (`XService` و`TikTokService`) للحالات اللي يكون فيها طلب شبيه بالمتصفح أبسط وأكثر خصوصية من تسجيل الدخول.

## الملفات

| الملف | وظيفته |
|---|---|
| `Sources/App.swift` | نقطة الدخول `@main`، و`WindowGroup` الرئيسي (`RootView`: شريط TOA MAX والمفتّش وطبقة الإفلات ولوحة الأوامر)، ونافذة شريط القائمة `MenuBarExtra` للالتقاط السريع، وأوامر القائمة والاختصارات |
| `Sources/Model.swift` | `AppModel` (الحالة والمراقبة والمهام والسجل والحفظ وربط تبديل اللغة)، و`ParsedLink` و`LinkParser` (+ `firstURL`) و`Tools` و`MediaProfile` و`QualityCap` و`DownloadSpeed` و`Platform` و`DownloadJob` (`failureKind` و`technicalDetail` و`localizedOutcome`) |
| `Sources/Localization.swift` | `AppLanguage` / `ResolvedLanguage`، وجدول `L10n.Key` المسطّح (ar/en)، وحالة `Localization` المراقبة (`appLanguage`)، و`FailureKind` المحايد للغة، ومطابقة الأخطاء القديمة، ودوال العدّ والتاريخ والمظهر والسرعة والجودة، و`Date.stamp(_:)` |
| `Sources/DropCardModel.swift` | آلة حالة «اللقطة» الخالصة القابلة للاختبار (`DropCardPhase` و`CardProfileChoice` و`capture → ready → downloading → finished/failed/cancelled` والتسليم) |
| `Sources/DropCardWindow.swift` | `DropCardPanel` (`NSPanel` غير مُفعِّل)، و`DropCardPanelController` (اختصار Carbon `RegisterEventHotKey` بـ ⌥⌘V، والالتقاط من الحافظة، وموضع اللوحة وحركتها، والإغلاق التلقائي بعد 8 ثوانٍ، والتسليم إلى TOA MAX)، و`DropCardView`، وجسر النافذة الرئيسية |
| `Sources/ShelfView.swift` | محتوى «الرف»: قسم «الآن» (البطاقات النشطة وخانات الإفلات)، وشبكة «آخر ما نزّلت» من ثلاثة أعمدة، و`ShelfDrop`، والشريط السفلي، ومكوّنات الصور المصغّرة والشارات |
| `Sources/DownloadEngine.swift` | فحص الروابط (`Metadata`)، واختيار كوكيز المتصفح (`BrowserCookies`)، وتشغيل العمليات، و`DownloadRunner` (مسار yt-dlp للفيديو + مسار معرض الصور)، وقراءة التقدّم، وتصنيف `FailureKind` |
| `Sources/XService.swift` | بيانات منشور X من `api.fxtwitter.com` واختيار النسخة من خوادم X |
| `Sources/TikTokService.swift` | جلب صفحة منشور تيك توك، ومحلّل `__UNIVERSAL_DATA_FOR_REHYDRATION__`، وفتح الروابط المختصرة، واحتياطي `yt-dlp --write-pages`، ودوال تسمية مجلد الصور |
| `Sources/OptionsCard.swift` | المفتش: المعاينة والبيانات وأزرار الصيغة والجودة والسرعة وملاحظة الصور وملخّص المهمة وسبب الفشل الموطَّن والتفاصيل التقنية المطوية |
| `Sources/CommandPalette.swift` | لوحة الأوامر `⌘K` (موطَّنة) |
| `Sources/SettingsView.swift` | تبويبات عام (اللغة والمظهر والمجلد والافتراضيات) والأدوات والخصوصية |
| `Sources/DeleteSheet.swift` | تأكيد النقل إلى سلة المهملات أو إزالة السجل |
| `Sources/ToaColor.swift` و`ToaComponents.swift` و`Brand.swift` و`Loader.swift` | هوية تُوَا: الألوان والخطوط والمكوّنات والشعار وحركة الانتظار |
| `Tests/run.sh` و`Tests/main.swift` | حزمة اختبار مستقلة بـ `swiftc` للمنطق الخالص (بلا واجهة) |
| `build.sh` | الترجمة والتغليف وكتابة `Info.plist` والتوقيع المحلي |

## مسار البيانات

```
⌥⌘V / شريط القوائم / إفلات على البطاقة     الحقل الموحّد / إفلات على TOA MAX / اللوحة
        │                                        │
        ▼                                        ▼
DropCardModel.capture                  AppModel.inspect
        │                                        │
        └──────────────┬─────────────────────────┘
                       ▼
LinkParser.parse / firstURL  ──►  ParsedLink(platform, normalized url, id, isPhotoPost, needsResolution)
                       │
                       ▼
Metadata.fetch               ──►  VideoInfo(title, channel, duration, thumbnail, heights, imageCount?)
                       │
                       ▼  (enqueue)
DownloadRunner.execute
   ├─ imageCount != nil ──► runGallery     (TikTok photo post → one folder of images)
   └─ otherwise ──────────► run yt-dlp     (video / audio; X uses directArguments)
                       │
                       ▼
DownloadUpdate → AppModel.apply → DropCard sync / Shelf Now+Recent / inspector / history.json / Dock badge
```

بطاقة «اللقطة» لها `DropCardModel` مستقل؛ لا تكتب `urlText` ولا `info` ولا `selectedJobID` في TOA MAX. والتعديل الوحيد اللي تسويه على `AppModel` هو `enqueue(video:profile:quality:speed:)`؛ و«…» يسلّم `VideoInfo` المحلَّلة إلى TOA MAX (`model.info` و`inspectorVisible = true`).

الحالة كلها في `AppModel` واحد (`@Observable` و`@MainActor`) تشترك فيه نافذة TOA MAX ونافذة الإعدادات ونافذة شريط القائمة وبطاقة «اللقطة». الإعدادات في `UserDefaults`: `defaultProfile` و`defaultQuality` و`defaultSpeed` و`appLanguage` (تملكه `Localization`) و`appTheme` و`downloadFolderPath` (يُتجاهل إذا لم يعد المجلد موجودًا). والسجل في `~/Library/Application Support/YouTubeMax/history.json` (آخر 80 مهمة، وفيه المسارات والعناوين والبيانات فقط — روابط الصور الموقّعة لا تُحفظ أبدًا، أما رابط صورة الغلاف فهو بيانات وصفية وقد ينتهي).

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
5. عند أول فشل في اختيار الصيغة، يعيد المحاولة مرة واحدة بـ `fallbackFormat(for:)`؛ وبخلاف ذلك يُصنَّف الفشل كـ `FailureKind` محايد للغة من `Metadata.failureKind(for:platform:)` (والواجهة تعرضه باللغة الحالية، ولا تظهر مخرجات stderr الخام أبدًا). قرار إعادة المحاولة يقرأ مخرجات stderr الخام لـ yt-dlp، فلا تحجب الرسالة المترجَمة خطأ عدم توفّر الصيغة. وسطر stderr الخام يُحفظ في `technicalDetail` ويظهر فقط كتفاصيل ثانوية في المفتّش.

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
- **تصنيف الأخطاء.** `Metadata.failureKind(for:platform:)` يحوّل الأخطاء إلى `FailureKind` (`challenge` و`unavailable` و`unsupported` و`missingTool` و`timeout` و`network` و`formatMismatch`)؛ ونصوص الأخطاء العربية القديمة تُطابَق عبر `LegacyErrorText`. وأخطاء المسارات والأدوات وSSL تصل إلى `network`. وسطر stderr الخام يُحفظ في `technicalDetail` جنبًا إلى جنب مع الرمز (`EngineError.tool` و`UpdateEmitter.lastRawError`) لقرارات إعادة المحاولة واحتياطي المعرض.

## سلوك الواجهة مع الصور

- البطاقات والمهام النشطة وبطاقات «آخر ما نزّلت» تعرض «صور ×N» / `Photos ×N` بدل الصيغة والجودة؛ والمفتّش يخفي الصيغة والجودة والسرعة ويعرض ملاحظة الصور الموطَّنة (عبر `VideoInfo.imageCount != nil`).
- لوحة الأوامر تعرض «تنزيل N صور» / `Download N photos` لمنشور صور.
- حذف مهمة صور منتهية ينقل المجلد كاملًا إلى سلة المهملات (`FileManager.trashItem`).

## داخل بطاقة «اللقطة»

- `DropCardPanel` هي `NSPanel` بلا إطار (`styleMask: [.borderless, .nonactivatingPanel]` و`level = .floating` و`canBecomeKey = true` و`canBecomeMain = false` وتنضم لكل المساحات) وتستضيف `DropCardView`. تصير key فقط لاستقبال `Enter`/`Esc` دون تفعيل التطبيق.
- `DropCardPanelController.shared` يملك اللوحة الواحدة و`DropCardModel` المشتركة والاختصار: `RegisterEventHotKey(kVK_ANSI_V, cmdKey | optionKey, …)` على هدف أحداث التطبيق، فلا يحتاج إذن Accessibility. والحافظة تُقرأ فقط عند الاختصار أو زر شريط القوائم أو الإفلات.
- الموضع: عرض 360 نقطة، هامش 18 نقطة، الزاوية العليا اليمنى للشاشة النشطة في العربية (RTL) واليسرى في الإنجليزية (LTR)؛ والارتفاع يناسب محتوى SwiftUI (`preferredContentSize`). الظهور بتلاشٍ داخل (~0.15 ثانية) والاختفاء بتلاشٍ خارج (0.12 ثانية).
- مراحل `DropCardModel`: `hidden → capturing → ready → downloading → finished | failed | cancelled`. ورمز الالتقاط (capture token) يمنع نتيجة بيانات قديمة من الكتابة فوق التقاط أحدث. و`sync(with:)` يتابع المهمة المُدخلة؛ و`handOff()` يفرّغ البطاقة ويرجع `VideoInfo` إلى TOA MAX. والبطاقة المكتملة تُغلق تلقائيًا بعد 8 ثوانٍ ما لم يكن المؤشّر فوقها.
- `CardProfileChoice`: `.best → Apple-MP4` و`.bestQuality → Max-MP4` و`.audioOnly → Audio-M4A`. والاختيار مؤقّت لهذا الالتقاط ولا يكتب `AppModel.profile`.

## بنية التوطين

- `AppLanguage` (`system` و`arabic` و`english`) هو الإعداد المحفوظ (`appLanguage`)؛ و`ResolvedLanguage` (`arabic` و`english`) هو اللي يُعرض. و`Localization.resolve(_:preferred:)` دالة خالصة: الاختيار الصريح يفوز؛ و`system` يختار العربية إذا بدأت أي لغة مفضّلة بـ `ar` (بلا حساسية لحالة الأحرف)، وإلا الإنجليزية. والافتراضي عند عدم وجود قيمة محفوظة هو العربية.
- `Localization` مراقَبة (`@Observable`) وتُمرَّر عبر `.environment(loc)`؛ وضابط `setting` يحفظ ويعيد الحل فورًا، فتتحدّث SwiftUI بلا إعادة تشغيل. و`isRTL` يقود `\.layoutDirection`؛ و`localeIdentifier` قيمته `ar_SA@numbers=latn` أو `en_US`.
- `L10n.Key` تعداد `String` مسطّح؛ و`L10n.table` يربط كل مفتاح بقيمة `(ar, en)`. و`L10n.missingKeys()` فارغة، والاختبارات تفرض أن القيمتين غير فارغتين، وألا حروف عربية في الإنجليزية، ولا يبقى نص عربي ثابت في أي `Sources/*.swift` آخر (بعد إسقاط التعليقات).
- للنصوص المتغيّرة دوال على `Localization`: `downloaded(done:total:)` و`partial(done:total:)` و`photosCount(_:)` و`failure(_:)` و`profileHint` و`qualityLabel`/`qualityCapLabel`/`qualityShortLabel` و`themeTitle` و`speedTitle`/`speedDetail` و`format(_:_:)` للمفاتيح ذات العناصر البديلة. والتواريخ عبر `Date.stamp(_:)` (شهور عربية + ص/م، وشهور إنجليزية قصيرة + AM/PM، وأرقام لاتينية).
- `FailureKind` يُحفظ في المهام الفاشلة الجديدة؛ و`DownloadJob.localizedOutcome(_:)` يرجع `loc.failure(kind)` للرموز، و`loc.partial` للمعارض الجزئية، والرسالة المحفوظة للمهام القديمة بلا رمز (تظهر كما حُفظت في اللغتين). و`outcomeDetail` باقٍ للتوافق.

## الهوية والخطوط

الواجهة تتبع اللغة: عربية RTL بأرقام لاتينية (`ar_SA@numbers=latn`) أو إنجليزية LTR (`en_US`). الخطوط: Cairo لنصوص الواجهة في اللغتين، وIBM Plex Sans Arabic لنصوص القراءة، وIBM Plex Mono للقيم البرمجية، وMontserrat للنص اللاتيني والأرقام. الألوان والمكوّنات من `ToaColor.swift` و`ToaComponents.swift`، والتطبيق يدعم المظهر التلقائي والفاتح والفحمي.

## البناء والاختبار

- `./build.sh` يترجم كل `Sources/*.swift` بـ `swiftc -parse-as-library -O -target <arch>-apple-macosx14.0`، وينسخ `Resources/*.png` و`Resources/Fonts/*.ttf`، ويكتب `Info.plist`، ويوقّع توقيعًا محليًا.
- `./Tests/run.sh` يترجم `Localization.swift` و`Model.swift` و`DropCardModel.swift` و`DownloadEngine.swift` و`XService.swift` و`TikTokService.swift` و`Tests/main.swift` في ملف تنفيذي مؤقت ويشغّل اختبارات المنطق الخالص (تحليل الروابط، تحليل صفحة تيك توك، تسمية مجلد الصور، حسابات المعرض، رموز الفشل والسجل القديم، جدول التوطين وحل اللغة وحفظها والطوابع، آلة حالة بطاقة «اللقطة»، وتدقيق خلوّ المصادر من العربية خارج `Localization.swift`).
- الـ CI (`.github/workflows/ci.yml`) يشغّل `./build.sh` و`./Tests/run.sh` وفحص صياغة السكربتات و`gitleaks detect` على مشغّل macOS.
- `scripts/publish.sh` ينسخ قائمة مسموحة صريحة من الملفات إلى نسخة نظيفة من المستودع العام، ويفحصها بحثًا عن مسارات محلية أو أسرار، ثم يثبّت التغييرات (أو يطبع الخطة مع `--dry-run`).
