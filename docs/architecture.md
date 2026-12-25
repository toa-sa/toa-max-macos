# Architecture

[العربية](architecture.ar.md) · English

TOA Max is a single SwiftUI/AppKit app compiled directly by `swiftc` — no SwiftPM, no third-party Swift packages. It wraps `yt-dlp` and `FFmpeg` for video and adds two native fetchers (`XService`, `TikTokService`) for cases where a browser-style request is simpler and more private than a login.

## Files

| File | Job |
|---|---|
| `Sources/App.swift` | `@main` app, main window, menu-bar `MenuBarExtra` quick capture, menu commands and shortcuts |
| `Sources/Model.swift` | `AppModel` (observable state, queue, history, persistence), `ParsedLink`, `LinkParser`, `Tools`, `MediaProfile`, `QualityCap`, `DownloadSpeed`, `Platform` |
| `Sources/DownloadEngine.swift` | Metadata inspection (`Metadata`), browser cookie selection (`BrowserCookies`), process runner, `DownloadRunner` (yt-dlp video path + photo-post gallery path), progress parsing, error classification |
| `Sources/XService.swift` | X post metadata from `api.fxtwitter.com` and variant selection from X's CDN |
| `Sources/TikTokService.swift` | TikTok post page fetch, `__UNIVERSAL_DATA_FOR_REHYDRATION__` parser, short-link resolution, `yt-dlp --write-pages` fallback, album naming helpers |
| `Sources/NewDownloadView.swift` | Link field, inspect state, queue list and rows, platform badge |
| `Sources/OptionsCard.swift` | Inspector: preview, metadata, format/quality/speed controls, gallery note, job summary |
| `Sources/LibraryView.swift` | History browser |
| `Sources/CommandPalette.swift` | `⌘K` command palette |
| `Sources/SettingsView.swift` | General, Tools and Privacy tabs |
| `Sources/DeleteSheet.swift` | Trash vs. remove-record confirmation |
| `Sources/ToaColor.swift`, `ToaComponents.swift`, `Brand.swift`, `Loader.swift` | TOA identity: colours, type, components, logo, loader animation |
| `Tests/run.sh`, `Tests/main.swift` | Standalone `swiftc` test harness for pure logic (no UI) |
| `build.sh` | Compiles, packages, writes `Info.plist`, ad-hoc signs |

## Data flow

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

State lives in one `AppModel` (`@Observable`, `@MainActor`) shared by the main window, the Settings window and the menu-bar popover. Settings in `UserDefaults`: `defaultProfile`, `defaultQuality`, `defaultSpeed`, `sidebarVisible`, `appTheme`, `downloadFolderPath` (ignored if the folder no longer exists). History: `~/Library/Application Support/YouTubeMax/history.json` (latest 80 jobs, only paths/titles/metadata — signed image URLs are never persisted; the cover thumbnail URL is metadata and may expire).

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
5. On the first format-selection failure, retries once with `fallbackFormat(for:)`; reports one Arabic sentence otherwise (TikTok has a dedicated mapping in `Metadata.processMessage`, never raw stderr). The retry decision reads yt-dlp's raw stderr, so a mapped Arabic message never hides a format mismatch.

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
- **Failure classification.** `Metadata.processMessage(_:platform:)` maps TikTok stderr to one of four Arabic messages: verification challenge, unavailable/private, unsupported link, or a generic retry line. Path/tool/SSL errors fall through to the generic line. The raw stderr line is kept alongside the mapped sentence (`EngineError.tool`, `UpdateEmitter.lastRawError`) for retry and album-fallback decisions.

## UI behaviour tied to galleries

- Queue and library rows show «صور ×N» instead of a format and quality; the inspector hides format/quality/speed controls and shows «الصور تُحفظ بجودتها الأصلية، مرقّمة بالترتيب.» (from `VideoInfo.imageCount != nil`).
- The command palette shows «تنزيل N صور» for a photo post.
- Deleting a finished gallery moves the whole folder to the Trash (`FileManager.trashItem`).

## Identity and type

The interface is RTL Arabic with Latin digits (`TOALocale.arabicLatin`). Type: Cairo for Arabic UI text, IBM Plex Sans Arabic for body copy, IBM Plex Mono for code-like values, Montserrat for Latin text and numbers. Colours and components come from `ToaColor.swift` / `ToaComponents.swift`; the app supports automatic, light and charcoal appearances.

## Build and test

- `./build.sh` compiles all `Sources/*.swift` with `swiftc -parse-as-library -O -target <arch>-apple-macosx14.0`, copies `Resources/*.png` and `Resources/Fonts/*.ttf`, writes `Info.plist`, and ad-hoc signs.
- `./Tests/run.sh` compiles `Model.swift`, `DownloadEngine.swift`, `XService.swift`, `TikTokService.swift` and `Tests/main.swift` into a temp binary and runs the pure-logic tests (link parsing, TikTok page parsing, album naming, gallery math, error classification).
- CI (`.github/workflows/ci.yml`) runs `./build.sh`, `./Tests/run.sh`, a shell syntax check and `gitleaks detect` on a macOS runner.
- `scripts/publish.sh` copies an explicit allow-list of files into a clean clone of the public repository, scans it for local paths/secrets and commits (or prints the plan with `--dry-run`).
