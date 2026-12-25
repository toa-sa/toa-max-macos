# Architecture

[العربية](architecture.ar.md) · English

TOA Max is a single SwiftUI/AppKit app compiled directly by `swiftc` — no SwiftPM, no third-party Swift packages. It wraps `yt-dlp` and `FFmpeg` for video and adds two native fetchers (`XService`, `TikTokService`) for cases where a browser-style request is simpler and more private than a login.

## Files

| File | Job |
|---|---|
| `Sources/App.swift` | `@main` app, main `WindowGroup` (`RootView`: TOA MAX toolbar, inspector, drop overlay, palette), menu-bar `MenuBarExtra` quick capture, menu commands and shortcuts |
| `Sources/Model.swift` | `AppModel` (observable state, jobs, history, persistence, language change hook), `ParsedLink`, `LinkParser` (+ `firstURL`), `Tools`, `MediaProfile`, `QualityCap`, `DownloadSpeed`, `Platform`, `DownloadJob` (`failureKind`, `technicalDetail`, `localizedOutcome`) |
| `Sources/Localization.swift` | `AppLanguage` / `ResolvedLanguage`, flat `L10n.Key` table (ar/en), `Localization` observable state (`appLanguage`), localized failure `FailureKind`, legacy error matching, count/date/theme/speed/quality helpers, `Date.stamp(_:)` |
| `Sources/DropCardModel.swift` | Pure, testable drop-card state machine (`DropCardPhase`, `CardProfileChoice`, persistent-free capture → ready → downloading → finished/failed/cancelled, handoff) |
| `Sources/DropCardWindow.swift` | `DropCardPanel` (`NSPanel`, non-activating), `DropCardPanelController` (Carbon `RegisterEventHotKey` ⌥⌘V, clipboard capture, panel placement/animation, 8 s auto-dismiss, handoff to TOA MAX), `DropCardView`, main-window bridge |
| `Sources/ShelfView.swift` | Shelf main content: Now section (active cards, drop tiles), Recent three-column grid, `ShelfDrop` handler, footer, thumbnail/badge atoms |
| `Sources/DownloadEngine.swift` | Metadata inspection (`Metadata`), browser cookie selection (`BrowserCookies`), process runner, `DownloadRunner` (yt-dlp video path + photo-post gallery path), progress parsing, failure-kind classification |
| `Sources/XService.swift` | X post metadata from `api.fxtwitter.com` and variant selection from X's CDN |
| `Sources/TikTokService.swift` | TikTok post page fetch, `__UNIVERSAL_DATA_FOR_REHYDRATION__` parser, short-link resolution, `yt-dlp --write-pages` fallback, album naming helpers |
| `Sources/OptionsCard.swift` | Inspector: preview, metadata, format/quality/speed controls, gallery note, job summary, localized reason and collapsed technical details |
| `Sources/CommandPalette.swift` | `⌘K` command palette (localized) |
| `Sources/SettingsView.swift` | General (language, appearance, folder, defaults), Tools and Privacy tabs |
| `Sources/DeleteSheet.swift` | Trash vs. remove-record confirmation |
| `Sources/ToaColor.swift`, `ToaComponents.swift`, `Brand.swift`, `Loader.swift` | TOA identity: colours, type, components, logo, loader animation |
| `Tests/run.sh`, `Tests/main.swift` | Standalone `swiftc` test harness for pure logic (no UI) |
| `build.sh` | Compiles, packages, writes `Info.plist`, ad-hoc signs |

## Data flow

```
⌥⌘V / menu bar / drop on card        omnibox / drop on TOA MAX / palette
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

The drop card has its own `DropCardModel`; it never writes TOA MAX window's `urlText`, `info` or `selectedJobID`. Its only `AppModel` mutation is `enqueue(video:profile:quality:speed:)`; «…» hands the parsed `VideoInfo` to TOA MAX window (`model.info`, `inspectorVisible = true`).

State lives in one `AppModel` (`@Observable`, `@MainActor`) shared by TOA MAX window, the Settings window, the menu-bar popover and the drop card. Settings in `UserDefaults`: `defaultProfile`, `defaultQuality`, `defaultSpeed`, `appLanguage` (owned by `Localization`), `appTheme`, `downloadFolderPath` (ignored if the folder no longer exists). History: `~/Library/Application Support/YouTubeMax/history.json` (latest 80 jobs, only paths/titles/metadata — signed image URLs are never persisted; the cover thumbnail URL is metadata and may expire).

## Link parsing

`LinkParser` normalises each platform's URL forms and strips tracking parameters before any network call:

- YouTube: `watch?v=`, `youtu.be/`, `/shorts/`, `/live/` and `/embed/`.
- X: `x.com` / `twitter.com` status links -> tweet id.
- Facebook: share and group permalinks, `watch?v=`, `/videos/<id>`, `/reel/<id>`, legacy `story.php`.
- Instagram: `/p/`, `/reel/`, `/tv/`, `/share/` (left for `yt-dlp` to resolve share links).
- TikTok: `@user/video/<id>`, `@user/photo/<id>`, `/t/<code>`, `vm.` and `vt.` short links (`needsResolution = true`), `/share/video/<id>`. A `/photo/` link sets `isPhotoPost`; a `/video/` link can still turn out to be a slideshow and is handled by the gallery fallback.

## Video path (yt-dlp)

`DownloadRunner.execute` (for jobs without `imageCount`):

1. Resolves `yt-dlp` with `Tools.find` (`/opt/homebrew/bin`, `/usr/local/bin`, `/usr/bin`).
2. For X, fetches post metadata from `XService` (`fxtwitter`), picks the best MP4 variant under the quality cap, and builds `directArguments` (remux to MP4/MKV or extract M4A).
3. For every other platform, builds `BrowserCookies.arguments` (Instagram only: selects the browser that has a cookie store and passes `--cookies-from-browser`) plus `arguments(for:)`:
   - `--ignore-config --no-playlist --no-overwrites --continue --remote-components ejs:npm`
   - retries (`--retries 10`, fragment/extractor retries, abort on unavailable fragments)
   - `--concurrent-fragments` from the speed setting, `--newline --progress` with a custom `--progress-template`
   - format selector per profile:
     - `Original-MKV`: `bv+ba/b` merged to MKV
     - `Max-MP4`: `bv+ba/b` merged and remuxed to MP4
     - `Apple-MP4`: `bv[vcodec^=avc1]+ba[acodec^=mp4a]` first, then H.264 + any audio, then progressive MP4
     - `Audio-M4A`: `ba[ext=m4a]/ba/b` extracted to M4A
   - the quality cap as `[height<=N]` on the video selector only
   - turbo adds `--downloader aria2c` for DASH/HLS when `aria2c` exists
   - output template `%(title).160B [%(id)s] … [<profile>].%(ext)s`
4. Parses `YTMAXPROGRESS|…` lines for percent, size, speed and ETA, and `YTMAXFILE:` for the final path.
5. On the first format-selection failure, retries once with `fallbackFormat(for:)`; otherwise reports a language-neutral `FailureKind` from `Metadata.failureKind(for:platform:)` (the UI renders it in the current language, never raw stderr). The retry decision reads yt-dlp's raw stderr, so a mapped message never hides a format mismatch. The raw stderr line is stored as `technicalDetail` and shown only as secondary details in the inspector.

The `X` path never touches cookies and needs no Full Disk Access. Instagram is the only platform that receives browser cookies, and only for the duration of the download process.

## TikTok video path

TikTok video posts use the ordinary `yt-dlp` pipeline above. `yt-dlp`'s TikTok extractor exposes the clean playback formats (`play_addr`, no watermark); the watermarked download formats are deprioritised by yt-dlp and not selected.

## TikTok photo-post path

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

Design points:

- **One job = one destination.** A photo post is a single `DownloadJob` with `imageCount` set; its `outputPath` is the album folder, not an image. Success requires every image on disk (`galleryComplete`), not a process exit code.
- **No stored image URLs.** Signed image URLs expire (~48 h), so the post is resolved again at the start of every download and only the folder path is persisted in history. The cover thumbnail URL is stored as ordinary metadata and may expire.
- **Own temp directory.** The `yt-dlp` fallback runs with its working directory set to a per-call temp directory (a Finder-launched app starts with `/` as CWD, where `--write-pages` would fail).
- **Back-compatible model.** `VideoInfo.imageCount`, `DownloadJob.isGallery`, `mediaCount`, `doneCount` are optional so existing `history.json` files still decode.
- **No new dependency.** The parser is ~150 lines of Swift over `JSONSerialization`; `gallery-dl` is not used.
- **Failure classification.** `Metadata.failureKind(for:platform:)` maps errors to a `FailureKind` (`challenge`, `unavailable`, `unsupported`, `missingTool`, `timeout`, `network`, `formatMismatch`); legacy Arabic error text is still matched through `LegacyErrorText`. Path/tool/SSL errors fall through to `network`. The raw stderr line is kept as `technicalDetail` alongside the kind (`EngineError.tool`, `UpdateEmitter.lastRawError`) for retry and album-fallback decisions.

## UI behaviour tied to galleries

- Cards, active jobs and recent tiles show «صور ×N» / `Photos ×N` instead of a format and quality; the inspector hides format/quality/speed controls and shows the localized gallery note (`VideoInfo.imageCount != nil`).
- The command palette shows «تنزيل N صور» / `Download N photos` for a photo post.
- Deleting a finished gallery moves the whole folder to the Trash (`FileManager.trashItem`).

## Drop Card internals

- `DropCardPanel` is a borderless `NSPanel` (`styleMask: [.borderless, .nonactivatingPanel]`, `level = .floating`, `canBecomeKey = true`, `canBecomeMain = false`, joins all Spaces) hosting `DropCardView`. It becomes key only to receive `Enter`/`Esc`, never activating the app.
- `DropCardPanelController.shared` owns the single panel, the shared `DropCardModel` and the hot key: `RegisterEventHotKey(kVK_ANSI_V, cmdKey | optionKey, …)` on the application event target, so no Accessibility permission is needed. The clipboard is read only when the hot key, menu-bar button or drop fires.
- Placement: 360 pt wide, 18 pt margin, top-right corner of the active screen in Arabic (RTL) and top-left in English (LTR); height fits the SwiftUI content (`preferredContentSize`). Show fades in (~0.15 s), hide fades out (0.12 s).
- `DropCardModel` phases: `hidden → capturing → ready → downloading → finished | failed | cancelled`. A capture token drops stale metadata results. `sync(with:)` tracks the enqueued job; `handOff()` clears the card and returns the `VideoInfo` for TOA MAX window. A finished card auto-dismisses after 8 s unless hovered.
- `CardProfileChoice`: `.best → Apple-MP4`, `.bestQuality → Max-MP4`, `.audioOnly → Audio-M4A`. The choice is per-capture and never writes `AppModel.profile`.

## Localization architecture

- `AppLanguage` (`system`, `arabic`, `english`) is the stored setting (`appLanguage`); `ResolvedLanguage` (`arabic`, `english`) is what renders. `Localization.resolve(_:preferred:)` is pure: explicit choices win; `system` picks Arabic when any preferred language starts with `ar` (case-insensitive), else English. Default when nothing is stored is Arabic.
- `Localization` is `@Observable` and injected through `.environment(loc)`; its `setting` setter persists and re-resolves immediately, so SwiftUI re-renders without a relaunch. `isRTL` drives `\.layoutDirection`; `localeIdentifier` is `ar_SA@numbers=latn` or `en_US`.
- `L10n.Key` is a flat `String` enum; `L10n.table` maps every key to `(ar, en)`. `L10n.missingKeys()` is empty and the tests enforce both values non-empty, no Arabic letters in English, and no Arabic literal left in any other `Sources/*.swift` (comments stripped).
- Dynamic text has helpers on `Localization`: `downloaded(done:total:)`, `partial(done:total:)`, `photosCount(_:)`, `failure(_:)`, `profileHint`, `qualityLabel`/`qualityCapLabel`/`qualityShortLabel`, `themeTitle`, `speedTitle`/`speedDetail`, `format(_:_:)` for placeholder keys. Dates use `Date.stamp(_:)` (Arabic months + ص/م, English short months + AM/PM, Latin digits).
- `FailureKind` is stored in new failures; `DownloadJob.localizedOutcome(_:)` returns `loc.failure(kind)` for kinds, `loc.partial` for partial galleries, and the stored message for legacy jobs with no kind (shown as stored in both languages). `outcomeDetail` remains for compatibility.

## Identity and type

The interface follows the language: RTL Arabic with Latin digits (`ar_SA@numbers=latn`) or LTR English (`en_US`). Type: Cairo for UI text in both languages, IBM Plex Sans Arabic for body copy, IBM Plex Mono for code-like values, Montserrat for Latin text and numbers. Colours and components come from `ToaColor.swift` / `ToaComponents.swift`; the app supports automatic, light and charcoal appearances.

## Build and test

- `./build.sh` compiles all `Sources/*.swift` with `swiftc -parse-as-library -O -target <arch>-apple-macosx14.0`, copies `Resources/*.png` and `Resources/Fonts/*.ttf`, writes `Info.plist`, and ad-hoc signs.
- `./Tests/run.sh` compiles `Localization.swift`, `Model.swift`, `DropCardModel.swift`, `DownloadEngine.swift`, `XService.swift`, `TikTokService.swift` and `Tests/main.swift` into a temp binary and runs the pure-logic tests (link parsing, TikTok page parsing, album naming, gallery math, failure kinds and legacy history, localization table/resolution/persistence/stamps, the Drop Card state machine, and the no-Arabic-outside-Localization audit).
- CI (`.github/workflows/ci.yml`) runs `./build.sh`, `./Tests/run.sh`, a shell syntax check and `gitleaks detect` on a macOS runner.
- `scripts/publish.sh` copies an explicit allow-list of files into a clean clone of the public repository, scans it for local paths/secrets and commits (or prints the plan with `--dry-run`).
