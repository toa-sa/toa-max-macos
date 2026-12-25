import Foundation
import Observation

// MARK: - Language model

/// The user's language preference as stored in settings.
enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case arabic
    case english

    var id: String { rawValue }

    /// Display order in Settings: Arabic · English · Automatic.
    /// `allCases` keeps its storage/raw-value order.
    static let pickerOrder: [AppLanguage] = [.arabic, .english, .system]
}

/// The concrete language used to render the interface.
enum ResolvedLanguage: String, Sendable {
    case arabic
    case english
}

// MARK: - Language-neutral failure kinds

/// A language-neutral failure reason stored with new failures; the display copy
/// comes from `Localization.failure(_:)` in the current language.
enum FailureKind: String, CaseIterable, Codable, Sendable {
    case challenge, unavailable, unsupported, missingTool, timeout, network, formatMismatch
}

// MARK: - String table

enum L10n {
    /// Flat key table. Every key must have both an Arabic and an English value
    /// from the moment it is added (tests enforce this).
    enum Key: String, CaseIterable {
        case appName
        case appTagline
        case langSystem
        case langArabic
        case langEnglish

        // Failure kinds
        case failureChallenge
        case failureUnavailable
        case failureUnsupported
        case failureMissingTool
        case failureTimeout
        case failureNetwork
        case failureFormatMismatch

        // Outcomes and progress details
        case outcomeCancelled
        case outcomeCancelledPhotos
        case galleryDetail
        case galleryFailure
        case statusPreparing
        case statusPreparingPhotos
        case statusProcessing
        case statusDownloadComplete
        case statusIncomplete
        case statusMissingTool
        case statusVerificationFailed
        case statusCheckingTools
        case statusToolsReady
        case statusToolsMissing
        case statusProgressNoTotal
        case statusProgressWithTotal
        case statusBytesSpeed
        case unitMB
        case unitKB

        // Errors
        case errorMissingToolName
        case errorBadMetadata
        case errorNotAVideo
        case errorMoreThanOneItem
        case errorTimeout
        case errorMissingYTDLP
        case errorFinalFileMissing
        case errorDownloadFailedCode
        case errorOutputInterrupted
        case errorGalleryFolder
        case errorCookiesDatabase
        case errorInstagramLogin
        case errorTikTokGeneric
        case errorTikTokUnsupported
        case errorTikTokShortLink
        case errorTikTokUnsupportedLink
        case errorTikTokInvalidLink
        case errorTikTokPostNotFound
        case errorTikTokNoMedia
        case errorXInvalidLink
        case errorXConnection
        case errorXPostNotFound
        case errorXNotPublic
        case errorXPostRead
        case errorInvalidLink
        case errorUnsupportedPlatform
        case errorLoginRequired
        case errorYTDLPGeneric

        // Actions
        case actionChoose
        case actionOpenApp
        case actionSettings

        // Drop card
        case cardReading
        case cardBest
        case cardBestQuality
        case cardAudioOnly
        case cardDownload
        case cardCancel
        case cardDone
        case cardReveal
        case cardPlay
        case cardOpenFolder
        case cardRetry
        case cardMore
        case cardOpenShelf
        case cardFailed
        case captureFromClipboard

        // Shelf
        case shelfTitle
        case shelfSearchPlaceholder
        case shelfDownload
        case shelfCheck
        case shelfReading
        case shelfNow
        case shelfRecent
        case shelfDropHere
        case shelfPasteAnywhere
        case shelfDropOverlay
        case shelfEmptyTitle
        case shelfEmptyHint
        case shelfPasteHint
        case shelfPaletteHint
        case shelfFolderHint
        case shelfSavedTo
        case shelfNoResults
        case shelfRecentEmpty

        // Job states
        case stateQueued
        case statePreparing
        case stateDownloading
        case stateProcessing
        case stateFinished
        case stateFailed
        case stateCancelled

        // Inspector
        case inspectorDetails
        case inspectorNew
        case inspectorClose
        case inspectorFormat
        case inspectorQuality
        case inspectorSpeed
        case inspectorSettings
        case inspectorType
        case inspectorCount
        case inspectorPhotos
        case inspectorDate
        case inspectorReason
        case inspectorGalleryNote
        case inspectorEmptyTitle
        case inspectorEmptyHint
        case inspectorTechnicalDetails

        // Profiles, quality, speed
        case profileHintOriginal
        case profileHintApple
        case profileHintMax
        case profileHintAudio
        case qualityMax
        case qualityMaxAvailable
        case speedBalanced
        case speedFast
        case speedTurbo
        case speedBalancedDetail
        case speedFastDetail
        case speedTurboDetail

        // Actions and menus
        case actionOpen
        case actionReveal
        case actionRevealFinder
        case actionDelete
        case actionTrash
        case actionRemove
        case actionRetry
        case actionStartDownload
        case actionCancelDownload
        case actionOpenFile
        case actionPasteAndDownload
        case actionPalette
        case actionShowInspector
        case actionHideInspector
        case actionOpenDownloadsFolder
        case actionCheckTools
        case menuAppearance
        case themeSystem
        case themeLight
        case themeCharcoal

        // Settings
        case settingsLanguage
        case settingsLanguageNote
        case settingsTabGeneral
        case settingsTabTools
        case settingsTabPrivacy
        case settingsAppearanceNote
        case settingsDownloadFolder
        case settingsChange
        case settingsDefaults
        case settingsQuality
        case settingsNotInstalled
        case settingsToolsUpdateNote
        case settingsCopy
        case settingsUpdates
        case settingsToolsFooter
        case settingsRecheck
        case settingsPrivacyText
        case settingsInstagram
        case settingsInstagramCookies
        case settingsCredits
        case settingsBuiltOn

        // Command palette
        case palettePlaceholder
        case paletteSection
        case paletteEmpty
        case paletteFromClipboard
        case paletteRetryLast
        case paletteDownloadFormat
        case paletteDownloadPhotos

        // Delete sheet
        case deleteTitle
        case deleteMessage
        case actionCancel
    }

    private static let table: [Key: (ar: String, en: String)] = [
        .appName: (ar: "TOA Max", en: "TOA Max"),
        .appTagline: (ar: "تنزيل الفيديو من كل المنصات", en: "Download video from every platform"),
        .langSystem: (ar: "تلقائي (حسب لغة النظام)", en: "Automatic (system language)"),
        .langArabic: (ar: "العربية", en: "Arabic"),
        .langEnglish: (ar: "English", en: "English"),

        .failureChallenge: (ar: "تيك توك عرض تحققًا — أعد المحاولة بعد دقيقة.", en: "TikTok asked for verification — try again in a minute."),
        .failureUnavailable: (ar: "هذا المنشور غير متاح أو خاص.", en: "This post is unavailable or private."),
        .failureUnsupported: (ar: "هذا الرابط غير مدعوم. الصق رابط منشور فيديو أو صور.", en: "This link isn't supported. Paste a video or photo post link."),
        .failureMissingTool: (ar: "الأداة غير مثبتة. ثبّتها بالأمر brew install yt-dlp ffmpeg deno.", en: "A required tool is missing. Install it with: brew install yt-dlp ffmpeg deno."),
        .failureTimeout: (ar: "انتهت مهلة الاتصال. تحقق من الشبكة وحاول مرة أخرى.", en: "The connection timed out. Check your network and try again."),
        .failureNetwork: (ar: "تعذّر إكمال التنزيل. أعد المحاولة.", en: "The download couldn't finish. Try again."),
        .failureFormatMismatch: (ar: "تغيّرت صيغة الموقع، نعيد المحاولة بصيغة بديلة…", en: "The site's formats changed; retrying with a fallback format…"),

        .outcomeCancelled: (ar: "أُلغي التنزيل", en: "Download cancelled"),
        .outcomeCancelledPhotos: (ar: "أُلغي التنزيل · %d من %d صور", en: "Download cancelled · %d of %d photos"),
        .galleryDetail: (ar: "تم تنزيل %d من %d صور", en: "Downloaded %d of %d photos"),
        .galleryFailure: (ar: "نُزّلت %d من %d صور", en: "Only %d of %d photos downloaded"),
        .statusPreparing: (ar: "تجهيز التنزيل…", en: "Preparing download…"),
        .statusPreparingPhotos: (ar: "تجهيز تنزيل الصور…", en: "Preparing photo download…"),
        .statusProcessing: (ar: "معالجة الملف النهائي…", en: "Processing the final file…"),
        .statusDownloadComplete: (ar: "اكتمل التنزيل", en: "Download complete"),
        .statusIncomplete: (ar: "لم يكتمل", en: "Incomplete"),
        .statusMissingTool: (ar: "أداة ناقصة", en: "Missing tool"),
        .statusVerificationFailed: (ar: "تعذّر التحقق", en: "Couldn't verify"),
        .statusCheckingTools: (ar: "جارٍ الفحص…", en: "Checking…"),
        .statusToolsReady: (ar: "كل الأدوات جاهزة: yt-dlp، FFmpeg، Deno.", en: "All tools ready: yt-dlp, FFmpeg, Deno."),
        .statusToolsMissing: (ar: "ناقص: %@. ثبّتها بالأمر: brew install %@", en: "Missing: %@. Install with: brew install %@"),
        .statusProgressNoTotal: (ar: "تم تنزيل %@", en: "Downloaded %@"),
        .statusProgressWithTotal: (ar: "تم تنزيل %@ من %@", en: "Downloaded %@ of %@"),
        .statusBytesSpeed: (ar: "%@/ث", en: "%@/s"),
        .unitMB: (ar: "م.ب", en: "MB"),
        .unitKB: (ar: "ك.ب", en: "KB"),

        .errorMissingToolName: (ar: "الأداة %@ غير مثبتة.", en: "%@ isn't installed."),
        .errorBadMetadata: (ar: "تعذّر قراءة بيانات الفيديو.", en: "Couldn't read the video's metadata."),
        .errorNotAVideo: (ar: "لم نجد مقطعًا في هذا الرابط.", en: "No video found at this link."),
        .errorMoreThanOneItem: (ar: "هذا الرابط يحتوي أكثر من مقطع. الصق رابط منشور واحد.", en: "This link contains more than one video. Paste a single post link."),
        .errorTimeout: (ar: "انتهت مهلة الاتصال. تحقق من الشبكة وحاول مرة أخرى.", en: "The connection timed out. Check your network and try again."),
        .errorMissingYTDLP: (ar: "yt-dlp غير مثبت. ثبّته بالأمر: brew install yt-dlp", en: "yt-dlp isn't installed. Install it with: brew install yt-dlp"),
        .errorFinalFileMissing: (ar: "لم يتم العثور على الملف النهائي في مجلد التنزيل.", en: "Couldn't find the final file in the downloads folder."),
        .errorDownloadFailedCode: (ar: "تعذّر التنزيل (رمز %d).", en: "The download failed (code %d)."),
        .errorOutputInterrupted: (ar: "انقطعت قراءة مخرجات التنزيل.", en: "The download output stream was interrupted."),
        .errorGalleryFolder: (ar: "تعذّر إنشاء مجلد الصور في مجلد التنزيل.", en: "Couldn't create the photos folder in the downloads folder."),
        .errorCookiesDatabase: (ar: "لم يجد التطبيق جلسة تسجيل دخول في المتصفح. افتح Chrome وتأكد أنك مسجّل الدخول في إنستقرام، ثم إعادة المحاولة.", en: "The app couldn't find a browser login session. Open Chrome, make sure you're signed in to Instagram, then try again."),
        .errorInstagramLogin: (ar: "إنستقرام يطلب تسجيل دخول لهذا المنشور. سجّل الدخول في Chrome ثم إعادة المحاولة.", en: "Instagram requires a login for this post. Sign in in Chrome, then try again."),
        .errorTikTokGeneric: (ar: "تعذّر تنزيل منشور تيك توك. أعد المحاولة بعد قليل.", en: "Couldn't download this TikTok post. Try again in a moment."),
        .errorTikTokUnsupported: (ar: "هذا الرابط غير مدعوم من تيك توك. الصق رابط منشور فيديو أو صور.", en: "This link isn't supported by TikTok. Paste a video or photo post link."),
        .errorTikTokShortLink: (ar: "تعذّر فتح رابط تيك توك المختصر. افتح الرابط في المتصفح وانسخ رابط المنشور كاملًا ثم أعد المحاولة.", en: "Couldn't open the TikTok short link. Open it in a browser, copy the full post link, and try again."),
        .errorTikTokUnsupportedLink: (ar: "رابط تيك توك غير مدعوم. الصق رابط منشور فيديو أو صور.", en: "Unsupported TikTok link. Paste a video or photo post link."),
        .errorTikTokInvalidLink: (ar: "رابط تيك توك غير صالح.", en: "Invalid TikTok link."),
        .errorTikTokPostNotFound: (ar: "المنشور غير موجود في تيك توك أو أنه محذوف.", en: "This TikTok post doesn't exist or was deleted."),
        .errorTikTokNoMedia: (ar: "لم نجد صورًا في منشور تيك توك هذا.", en: "No photos found in this TikTok post."),
        .errorXInvalidLink: (ar: "رابط X غير صالح.", en: "Invalid X link."),
        .errorXConnection: (ar: "تعذّر الاتصال بخدمة X. تحقق من الشبكة وحاول مرة أخرى.", en: "Couldn't reach X. Check your network and try again."),
        .errorXPostNotFound: (ar: "المنشور غير موجود في X أو أنه محذوف.", en: "This X post doesn't exist or was deleted."),
        .errorXNotPublic: (ar: "هذا المنشور في X غير متاح للعامة.", en: "This X post isn't publicly available."),
        .errorXPostRead: (ar: "تعذّر قراءة منشور X. تحقق من الرابط وحاول مرة أخرى.", en: "Couldn't read the X post. Check the link and try again."),
        .errorInvalidLink: (ar: "الرابط غير صالح. الصق رابط منشور واحد من YouTube أو X أو Facebook أو Instagram أو TikTok.", en: "Invalid link. Paste a single post link from YouTube, X, Facebook, Instagram, or TikTok."),
        .errorUnsupportedPlatform: (ar: "%@ يطلب تسجيل الدخول لكل المحتوى تقريبًا، ولا يدعمه التطبيق حاليًا.", en: "%@ requires a login for almost all content and isn't supported yet."),
        .errorLoginRequired: (ar: "%@ يطلب تسجيل الدخول لهذا المنشور. جرّب منشورًا عامًا.", en: "%@ requires a login for this post. Try a public post."),
        .errorYTDLPGeneric: (ar: "تعذّر تنفيذ yt-dlp.", en: "Couldn't run yt-dlp."),

        .actionChoose: (ar: "اختيار", en: "Choose"),
        .actionOpenApp: (ar: "فتح التطبيق", en: "Open App"),
        .actionSettings: (ar: "الإعدادات", en: "Settings"),

        .cardReading: (ar: "جارٍ قراءة الرابط…", en: "Reading the link…"),
        .cardBest: (ar: "الأفضل", en: "Best"),
        .cardBestQuality: (ar: "أفضل جودة", en: "Top quality"),
        .cardAudioOnly: (ar: "صوت فقط", en: "Audio only"),
        .cardDownload: (ar: "تنزيل", en: "Download"),
        .cardCancel: (ar: "إلغاء", en: "Cancel"),
        .cardDone: (ar: "تمّ", en: "Done"),
        .cardReveal: (ar: "إظهار", en: "Reveal"),
        .cardPlay: (ar: "تشغيل", en: "Play"),
        .cardOpenFolder: (ar: "فتح المجلد", en: "Open folder"),
        .cardRetry: (ar: "إعادة المحاولة", en: "Retry"),
        .cardMore: (ar: "…", en: "…"),
        .cardOpenShelf: (ar: "فتح TOA Max", en: "Open TOA Max"),
        .cardFailed: (ar: "تعذّر التنزيل", en: "Download failed"),
        .captureFromClipboard: (ar: "التقط من الحافظة ⌥⌘V", en: "Capture from clipboard ⌥⌘V"),

        .shelfTitle: (ar: "TOA MAX", en: "TOA MAX"),
        .shelfSearchPlaceholder: (ar: "ابحث أو الصق رابطًا…", en: "Search or paste a link…"),
        .shelfDownload: (ar: "تنزيل", en: "Download"),
        .shelfCheck: (ar: "تحقق", en: "Check"),
        .shelfReading: (ar: "جارٍ قراءة الرابط…", en: "Reading the link…"),
        .shelfNow: (ar: "الآن", en: "Now"),
        .shelfRecent: (ar: "آخر ما نزّلت", en: "Recent"),
        .shelfDropHere: (ar: "أفلت رابطًا هنا", en: "Drop a link here"),
        .shelfPasteAnywhere: (ar: "⌥⌘V من أي مكان", en: "⌥⌘V from anywhere"),
        .shelfDropOverlay: (ar: "أفلت الرابط هنا", en: "Drop the link here"),
        .shelfEmptyTitle: (ar: "الصق رابطًا لتبدأ", en: "Paste a link to start"),
        .shelfEmptyHint: (ar: "⌥⌘V من أي مكان · أو أفلت الرابط على النافذة", en: "⌥⌘V from anywhere · or drop a link on the window"),
        .shelfPasteHint: (ar: "الصق من أي مكان", en: "Paste from anywhere"),
        .shelfPaletteHint: (ar: "لوحة الأوامر", en: "Command palette"),
        .shelfFolderHint: (ar: "المجلد", en: "Folder"),
        .shelfSavedTo: (ar: "الحفظ في", en: "Saved to"),
        .shelfNoResults: (ar: "لا توجد نتائج", en: "No results"),
        .shelfRecentEmpty: (ar: "ستظهر التنزيلات المكتملة هنا.", en: "Finished downloads will appear here."),

        .stateQueued: (ar: "في الانتظار", en: "Queued"),
        .statePreparing: (ar: "تجهيز", en: "Preparing"),
        .stateDownloading: (ar: "تنزيل", en: "Downloading"),
        .stateProcessing: (ar: "معالجة", en: "Processing"),
        .stateFinished: (ar: "مكتمل", en: "Completed"),
        .stateFailed: (ar: "تعذّر", en: "Failed"),
        .stateCancelled: (ar: "ملغى", en: "Cancelled"),

        .inspectorDetails: (ar: "التفاصيل", en: "Details"),
        .inspectorNew: (ar: "جديد", en: "New"),
        .inspectorClose: (ar: "إغلاق المفتش", en: "Close inspector"),
        .inspectorFormat: (ar: "الصيغة", en: "Format"),
        .inspectorQuality: (ar: "الجودة", en: "Quality"),
        .inspectorSpeed: (ar: "السرعة", en: "Speed"),
        .inspectorSettings: (ar: "الإعدادات", en: "Settings"),
        .inspectorType: (ar: "النوع", en: "Type"),
        .inspectorCount: (ar: "العدد", en: "Count"),
        .inspectorPhotos: (ar: "صور", en: "Photos"),
        .inspectorDate: (ar: "التاريخ", en: "Date"),
        .inspectorReason: (ar: "السبب", en: "Reason"),
        .inspectorGalleryNote: (ar: "الصور تُحفظ بجودتها الأصلية، مرقّمة بالترتيب.", en: "Photos are saved in their original quality, numbered in order."),
        .inspectorEmptyTitle: (ar: "اختر تنزيلًا", en: "Select a download"),
        .inspectorEmptyHint: (ar: "تظهر هنا التفاصيل والصيغة والجودة.", en: "Details, format, and quality appear here."),
        .inspectorTechnicalDetails: (ar: "التفاصيل التقنية", en: "Technical details"),

        .profileHintOriginal: (ar: "أفضل جودة · IINA", en: "Best quality · IINA"),
        .profileHintApple: (ar: "H.264 · QuickTime", en: "H.264 · QuickTime"),
        .profileHintMax: (ar: "أعلى ترميز", en: "Highest bitrate"),
        .profileHintAudio: (ar: "صوت فقط", en: "Audio only"),
        .qualityMax: (ar: "الأقصى", en: "Max"),
        .qualityMaxAvailable: (ar: "الأقصى المتاح", en: "Highest available"),
        .speedBalanced: (ar: "متوازن", en: "Balanced"),
        .speedFast: (ar: "سريع", en: "Fast"),
        .speedTurbo: (ar: "توربو", en: "Turbo"),
        .speedBalancedDetail: (ar: "4 أجزاء متوازية", en: "4 parallel parts"),
        .speedFastDetail: (ar: "8 أجزاء متوازية", en: "8 parallel parts"),
        .speedTurboDetail: (ar: "16 جزءًا + aria2c", en: "16 parts + aria2c"),

        .actionOpen: (ar: "فتح", en: "Open"),
        .actionReveal: (ar: "إظهار", en: "Reveal"),
        .actionRevealFinder: (ar: "إظهار في Finder", en: "Reveal in Finder"),
        .actionDelete: (ar: "حذف", en: "Delete"),
        .actionTrash: (ar: "نقل الملف إلى سلة المهملات", en: "Move file to Trash"),
        .actionRemove: (ar: "إزالة من القائمة", en: "Remove from list"),
        .actionRetry: (ar: "إعادة المحاولة", en: "Retry"),
        .actionStartDownload: (ar: "ابدأ التنزيل", en: "Start download"),
        .actionCancelDownload: (ar: "إلغاء التنزيل", en: "Cancel download"),
        .actionOpenFile: (ar: "فتح الملف", en: "Open file"),
        .actionPasteAndDownload: (ar: "لصق وتنزيل", en: "Paste & Download"),
        .actionPalette: (ar: "لوحة الأوامر", en: "Command palette"),
        .actionShowInspector: (ar: "إظهار المفتش", en: "Show inspector"),
        .actionHideInspector: (ar: "إخفاء المفتش", en: "Hide inspector"),
        .actionOpenDownloadsFolder: (ar: "فتح مجلد التنزيلات", en: "Open Downloads Folder"),
        .actionCheckTools: (ar: "التحقق من الأدوات", en: "Check Tools"),
        .menuAppearance: (ar: "المظهر", en: "Appearance"),
        .themeSystem: (ar: "تلقائي", en: "Automatic"),
        .themeLight: (ar: "فاتح", en: "Light"),
        .themeCharcoal: (ar: "فحمي", en: "Charcoal"),

        .settingsLanguage: (ar: "اللغة", en: "Language"),
        .settingsLanguageNote: (ar: "يتغيّر كل شيء فورًا بلا إعادة تشغيل.", en: "Everything switches immediately, no restart."),
        .settingsTabGeneral: (ar: "عام", en: "General"),
        .settingsTabTools: (ar: "الأدوات", en: "Tools"),
        .settingsTabPrivacy: (ar: "الخصوصية", en: "Privacy"),
        .settingsAppearanceNote: (ar: "الفحمي مظهر داكن محايد بهوية تُوَا؛ والفاتح هو الافتراضي للطباعة والنهار.", en: "Charcoal is a neutral dark theme in TOA's identity; Light is the default for print and daylight."),
        .settingsDownloadFolder: (ar: "مجلد التنزيل", en: "Downloads folder"),
        .settingsChange: (ar: "تغيير", en: "Change"),
        .settingsDefaults: (ar: "الافتراضي للتنزيل", en: "Download defaults"),
        .settingsQuality: (ar: "الجودة", en: "Quality"),
        .settingsNotInstalled: (ar: "غير مثبت", en: "Not installed"),
        .settingsToolsUpdateNote: (ar: "تحديث الأدوات يحمي التنزيل من تغييرات المنصات. نفّذ الأمر في الطرفية عند الحاجة:", en: "Updating the tools protects downloads from platform changes. Run this command in Terminal when needed:"),
        .settingsCopy: (ar: "نسخ", en: "Copy"),
        .settingsUpdates: (ar: "التحديث", en: "Updates"),
        .settingsToolsFooter: (ar: "التطبيق يعيد المحاولة تلقائيًا إذا تغيّرت صيغ الموقع، لكن تحديث yt-dlp يبقى الأهم. صور تيك توك تُقرأ مباشرة من صفحة المنشور، فلا تحتاج أداة إضافية.", en: "The app retries automatically when a site's formats change, but keeping yt-dlp up to date matters most. TikTok photos are read directly from the post page, so they don't need an extra tool."),
        .settingsRecheck: (ar: "إعادة الفحص", en: "Recheck"),
        .settingsPrivacyText: (ar: "يعمل التطبيق محليًا بالكامل. لا حسابات، لا تتبّع، ولا تُرسل بياناتك لأي خادم. الاتصالات فقط إلى المنصة لجلب الوسائط (وصور تيك توك من خوادمها)، وإلى fxtwitter لبيانات منشورات X العامة، وإلى npm عند حاجة yt-dlp لمكوّنه الرسمي.", en: "The app runs entirely on your Mac. No accounts, no tracking, and none of your data is sent to any server. It only connects to the platform to fetch media (and to TikTok's own servers for photos), to fxtwitter for public X post metadata, and to npm when yt-dlp needs its official component."),
        .settingsInstagram: (ar: "إنستقرام", en: "Instagram"),
        .settingsInstagramCookies: (ar: "يمرّر التطبيق كوكيز جلستك من متصفحك إلى yt-dlp وقت التنزيل فقط. لا يخزّنها ولا يرسلها لأي جهة، وقد يطلب macOS إذن Keychain أول مرة.", en: "The app passes your browser session's cookies to yt-dlp only while downloading. It doesn't store them or send them anywhere else, and macOS may ask for Keychain access the first time."),
        .settingsCredits: (ar: "من تطبيقات TOA Digital · toa.sa", en: "By TOA Digital · toa.sa"),
        .settingsBuiltOn: (ar: "مبني على yt-dlp و FFmpeg.", en: "Built on yt-dlp and FFmpeg."),

        .palettePlaceholder: (ar: "اكتب أمرًا أو رابطًا…", en: "Type a command or a link…"),
        .paletteSection: (ar: "الإجراءات", en: "Actions"),
        .paletteEmpty: (ar: "لا يوجد أمر بهذا الاسم.", en: "No command matches that name."),
        .paletteFromClipboard: (ar: "من الحافظة", en: "From clipboard"),
        .paletteRetryLast: (ar: "لآخر تنزيل فاشل", en: "For the last failed download"),
        .paletteDownloadFormat: (ar: "تنزيل بصيغة", en: "Download with format"),
        .paletteDownloadPhotos: (ar: "تنزيل %d صور", en: "Download %d photos"),

        .deleteTitle: (ar: "حذف التنزيل؟", en: "Delete download?"),
        .deleteMessage: (ar: "الملف محفوظ على جهازك. اختر ما تريد:", en: "The file is saved on your Mac. Choose what to do:"),
        .actionCancel: (ar: "إلغاء", en: "Cancel"),
    ]

    /// Keys that have no table entry at all. Tests require this list to be empty.
    static func missingKeys() -> [Key] {
        Key.allCases.filter { table[$0] == nil }
    }

    /// Pure lookup: returns the value for `key` in `lang`. A key without a table
    /// entry resolves to an empty string so the completeness test can't pass by
    /// falling back to the key's own name.
    static func text(_ key: Key, _ lang: ResolvedLanguage) -> String {
        guard let pair = table[key] else { return "" }
        switch lang {
        case .arabic: return pair.ar
        case .english: return pair.en
        }
    }
}

/// Legacy Arabic phrases still matched when classifying old/raw error text
/// (error strings from earlier versions and stored history). They live here so
/// no Arabic literal remains outside the localization table.
enum LegacyErrorText {
    static let unsupported = "غير مدعوم"
    static let timeout = "مهلة"
    static let missingTool = "غير مثبت"
    static let notFound = "غير موجود"
    static let unavailable = "غير متاح"
}

// MARK: - Localization state

/// Observable language state. Injected into SwiftUI via `.environment(Localization.shared)`;
/// non-view code reads `Localization.shared` directly.
@Observable
final class Localization {
    static let shared = Localization()
    static let defaultsKey = "appLanguage"

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let preferred: [String]

    /// Setting persisted under `defaultsKey`; changing it re-resolves and re-renders immediately.
    var setting: AppLanguage {
        didSet {
            defaults.set(setting.rawValue, forKey: Self.defaultsKey)
            language = Self.resolve(setting, preferred: preferred)
        }
    }

    private(set) var language: ResolvedLanguage

    var isRTL: Bool { language == .arabic }

    var localeIdentifier: String {
        switch language {
        case .arabic: return "ar_SA@numbers=latn"
        case .english: return "en_US"
        }
    }

    init(defaults: UserDefaults = .standard, preferred: [String] = Locale.preferredLanguages) {
        self.defaults = defaults
        self.preferred = preferred
        let stored = defaults.string(forKey: Self.defaultsKey).flatMap(AppLanguage.init(rawValue:)) ?? .arabic
        self.setting = stored
        self.language = Self.resolve(stored, preferred: preferred)
    }

    /// Pure resolution: explicit choices win; `.system` picks Arabic for a preferred
    /// language starting with "ar" (case-insensitive), otherwise English.
    static func resolve(_ setting: AppLanguage, preferred: [String]) -> ResolvedLanguage {
        switch setting {
        case .arabic: return .arabic
        case .english: return .english
        case .system:
            return preferred.first?.lowercased().hasPrefix("ar") == true ? .arabic : .english
        }
    }

    func t(_ key: L10n.Key) -> String {
        L10n.text(key, language)
    }

    /// Formats a key that contains `String(format:)` placeholders (`%@`, `%d`).
    func format(_ key: L10n.Key, _ args: CVarArg...) -> String {
        String(format: t(key), arguments: args)
    }

    /// Localized main sentence for a language-neutral failure kind.
    func failure(_ kind: FailureKind) -> String {
        switch kind {
        case .challenge: return t(.failureChallenge)
        case .unavailable: return t(.failureUnavailable)
        case .unsupported: return t(.failureUnsupported)
        case .missingTool: return t(.failureMissingTool)
        case .timeout: return t(.failureTimeout)
        case .network: return t(.failureNetwork)
        case .formatMismatch: return t(.failureFormatMismatch)
        }
    }

    // MARK: Dynamic helpers (Latin digits in both languages)

    func downloaded(done: Int, total: Int) -> String {
        switch language {
        case .arabic: return "تم تنزيل \(done) من \(total) صور"
        case .english: return "Downloaded \(done) of \(total) photos"
        }
    }

    func partial(done: Int, total: Int) -> String {
        switch language {
        case .arabic: return "نُزّلت \(done) من \(total) صور"
        case .english: return "Only \(done) of \(total) photos downloaded"
        }
    }

    func photosCount(_ n: Int) -> String {
        switch language {
        case .arabic: return "صور ×\(n)"
        case .english: return "Photos ×\(n)"
        }
    }

    // MARK: Display helpers for model enums

    /// Short localized hint under each format option in the inspector.
    func profileHint(_ profile: MediaProfile) -> String {
        switch profile {
        case .originalMKV: return t(.profileHintOriginal)
        case .appleMP4: return t(.profileHintApple)
        case .maxMP4: return t(.profileHintMax)
        case .audioM4A: return t(.profileHintAudio)
        }
    }

    /// Short quality label for cards and summary rows ("الأقصى"/"Max" or "1080p").
    func qualityLabel(_ cap: QualityCap) -> String {
        cap == .maximum ? t(.qualityMax) : "\(cap.rawValue)p"
    }

    /// Full quality label for pickers ("الأقصى المتاح"/"Highest available" or "4K · 2160p").
    func qualityCapLabel(_ cap: QualityCap) -> String {
        switch cap {
        case .maximum: return t(.qualityMaxAvailable)
        case .k4320: return "8K · 4320p"
        case .k2160: return "4K · 2160p"
        case .k1440: return "2K · 1440p"
        case .k1080: return "Full HD · 1080p"
        case .k720: return "HD · 720p"
        case .k480: return "480p"
        case .k360: return "360p"
        }
    }

    /// Compact quality label for chips ("الأقصى"/"Max", "4K", "1080", …).
    func qualityShortLabel(_ cap: QualityCap) -> String {
        switch cap {
        case .maximum: return t(.qualityMax)
        case .k4320: return "8K"
        case .k2160: return "4K"
        case .k1440: return "2K"
        case .k1080: return "1080"
        case .k720: return "720"
        case .k480: return "480"
        case .k360: return "360"
        }
    }

    /// Localized title for the appearance picker and appearance menu.
    func themeTitle(_ theme: AppTheme) -> String {
        switch theme {
        case .system: return t(.themeSystem)
        case .light: return t(.themeLight)
        case .charcoal: return t(.themeCharcoal)
        }
    }

    func speedTitle(_ speed: DownloadSpeed) -> String {
        switch speed {
        case .balanced: return t(.speedBalanced)
        case .fast: return t(.speedFast)
        case .turbo: return t(.speedTurbo)
        }
    }

    func speedDetail(_ speed: DownloadSpeed) -> String {
        switch speed {
        case .balanced: return t(.speedBalancedDetail)
        case .fast: return t(.speedFastDetail)
        case .turbo: return t(.speedTurboDetail)
        }
    }
}

// MARK: - Date stamp

extension Date {
    /// Localized date stamp with Latin digits and a 12-hour clock:
    /// ar: "25 ديسمبر 2026 · 3:42 م" ; en: "25 Dec 2026 · 3:42 PM".
    func stamp(_ lang: ResolvedLanguage) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: self)
        let hour = c.hour ?? 0
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        let monthIndex = max(0, min(11, (c.month ?? 1) - 1))
        let minute = String(format: "%02d", c.minute ?? 0)
        switch lang {
        case .arabic:
            let months = ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو",
                          "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]
            let suffix = hour < 12 ? "ص" : "م"
            return "\(c.day ?? 0) \(months[monthIndex]) \(c.year ?? 0) · \(h12):\(minute) \(suffix)"
        case .english:
            let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun",
                          "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
            let suffix = hour < 12 ? "AM" : "PM"
            return "\(c.day ?? 0) \(months[monthIndex]) \(c.year ?? 0) · \(h12):\(minute) \(suffix)"
        }
    }

    /// Legacy Arabic stamp kept as a thin wrapper for existing call sites.
    var toaStamp: String { stamp(.arabic) }
}
