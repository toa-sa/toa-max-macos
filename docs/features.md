# Features

[العربية](features.ar.md) · English

TOA Max downloads video from five platforms and keeps every step on your Mac. It is bilingual (Arabic and English), and its interface is built around two surfaces: the floating **Drop Card** and the main **Shelf** window. This page explains what each feature does and how to use it.

## Platforms

| Platform | Supported links | Engine | Notes |
|---|---|---|---|
| YouTube | `watch?v=`, `youtu.be/`, `/shorts/` | `yt-dlp` | Quality caps up to 8K |
| X (Twitter) | `x.com/<user>/status/<id>`, `twitter.com/<user>/status/<id>` | `fxtwitter` metadata + X CDN | Public posts with a video; no login or cookies |
| Facebook | Public videos, Reels, share and group permalinks, `watch?v=`, `/videos/<id>`, `story.php` | `yt-dlp` | Public posts only |
| Instagram | Posts and Reels visible to your browser session | `yt-dlp` + browser cookies | Needs a logged-in session in Chrome, Safari, Edge or Firefox |
| TikTok | `@user/video/<id>`, `@user/photo/<id>`, `/t/<code>`, `vm.tiktok.com/…`, `vt.tiktok.com/…`, `/share/video/<id>` | `yt-dlp` (videos) · native `TikTokService` (photo posts) | No login, no watermark |

Private or login-protected links are not fetched unless the platform itself serves them to the session described above.

## TikTok

### Video posts

TikTok videos go through the same `yt-dlp` pipeline as YouTube and Facebook. `yt-dlp` selects the clean playback formats (`play_addr`) rather than the watermarked download addresses, so the saved file has no TikTok watermark. All four formats, the quality caps and the parallel speeds apply as usual.

### Photo posts

TikTok photo posts are one job with one destination:

1. `TikTokService` resolves a short link (`vm.` / `vt.` / `/t/`) if needed, then fetches `https://www.tiktok.com/@user/video/<id>` (TikTok serves the payload on the `/video/` path even for photo posts).
2. It parses the `__UNIVERSAL_DATA_FOR_REHYDRATION__` JSON and reads `webapp.video-detail.itemInfo.itemStruct`. The images are `imagePost.images[].imageURL.urlList[0]`, in post order.
3. If the native fetch hits a challenge or an incomplete page, it falls back to `yt-dlp --dump-single-json --write-pages` and parses the saved page with the same parser.
4. Each image is fetched with a `tiktok.com` referer and saved into `<download folder>/<title> [<id>] [TikTok]/` as `01.jpg`, `02.jpg`, … (extension taken from the image URL, `jpg` fallback).

Details that matter in daily use:

- **Signed URLs expire** (roughly 48 hours). Only the folder path is stored in history (the cover thumbnail URL is ordinary metadata and may expire); the post is resolved again at download start, so an old queue entry still works.
- **Count-based progress**: the card, active job and inspector show `تم تنزيل 12 من 35 صور` / `Downloaded 12 of 35 photos`, and the progress bar advances per image. The job succeeds only when every image is on disk; otherwise it fails with `نُزّلت 12 من 35 صور` / `Only 12 of 35 photos downloaded`.
- **Format, quality and speed are hidden** for photo posts — images are saved at their original quality, numbered in order. The speed setting does not apply to the image loop.
- **Cancel** stops the remaining images; images already written stay in the folder.
- **Audio is not extracted** from photo posts (images only).
- Errors are one localized sentence with a next step: a challenge asks to retry after a minute, a missing/private post says so, an unsupported link points to a video or photo post URL.

## Formats

| Format | What it does | Best for |
|---|---|---|
| `Original-MKV` | Best video + best audio, merged into MKV | Archiving, IINA/VLC |
| `Apple-MP4` | H.264 video + best audio, merged and remuxed to MP4 | QuickTime, iPhone/iPad, Apple TV |
| `Max-MP4` | Best video + best audio, merged and remuxed to MP4 | Highest bitrate MP4 |
| `Audio-M4A` | Audio only, extracted to M4A | Music, podcasts |

For X posts the format is applied to a direct MP4 from X's CDN (remux or audio extraction).

## Quality cap

Available caps: max, 8K (4320p), 4K (2160p), 2K (1440p), 1080p, 720p, 480p, 360p. The cap applies to the video stream only, so a low cap never drops the audio. Caps that the inspected video does not offer are disabled in the inspector; the app keeps your chosen default for future downloads.

## Parallel speeds

| Speed | Fragments | Notes |
|---|---|---|
| Balanced | 4 | Default, low bandwidth use |
| Fast | 8 | Faster on long videos |
| Turbo | 16 | Uses `aria2c` for DASH/HLS when installed (`brew install aria2`) |

## Drop Card

The Drop Card is a floating, non-activating panel at the top corner of the active screen (top-right in Arabic, mirrored top-left in English). It is 360 pt wide and never brings the app to the front.

**Capture sources**

- **`⌥⌘V` from anywhere** — a global hot key registered with Carbon `RegisterEventHotKey` (no Accessibility permission). It reads the first URL from the clipboard; non-link text is ignored.
- **Menu-bar «Capture from clipboard»** button.
- **Drop a link on the card** while it is visible.
- The clipboard is **never monitored** in the background — capture is always explicit.

**States**

1. **Reading** — the TOA mark and «Reading the link…» while the link is parsed and metadata is fetched.
2. **Ready** — thumbnail, platform badge, title, a line with author · duration · size (size is shown only when known), and three format chips: **Best** (`Apple-MP4`, default), **Top quality** (`Max-MP4`), **Audio only** (`Audio-M4A`). `Enter` or **Download** starts the job; «…» hands the capture to the Shelf inspector.
3. **Downloading** — progress bar, percentage, speed / ETA (or «3 of 7» photos), and cancel.
4. **Done** — Reveal and Play (Open folder for photo posts); the card hides after about 8 seconds unless the pointer is over it. There is no delete button on the card — deleting stays in the Shelf.
5. **Failed / cancelled** — a localized reason (same source as the rest of the app), Retry, and «…» to open the Shelf.

One card only. A new capture replaces the card's content while the previous job keeps running in the Shelf. The chips are a temporary override for that capture and never change the defaults saved in Settings. `Esc` closes the card.

## Shelf — the main window

One window («الرف» / “Shelf”) with a toolbar, content, a right inspector and a footer; the old sidebar, queue and library are gone.

- **Toolbar omnibox** — «Search or paste a link…». Typing filters the Recent grid by title or author; pasting a link and pressing Enter inspects it. Beside it: Download / Check, the `⌘K` command palette and the inspector toggle.
- **Now** — active jobs as large cards with thumbnail, platform badge, status, progress bar, speed/ETA or photo count and cancel. When nothing is active, two dashed tiles appear: «Drop a link here» and «`⌥⌘V` from anywhere». An inspecting spinner and localized inspect errors also live here.
- **Recent** — a three-column grid of finished and failed jobs: 16:9 thumbnail, platform badge, duration (or «Photos ×N»), two-line title, meta line (format · quality · date), hover actions (play / open folder, reveal, delete) and a right-click menu (open, reveal, retry, delete, remove). Failed cards show a short reason line; selected cards are outlined in gold.
- **Inspector (`⌘⌥I`)** — preview, metadata, 2×2 format options, quality cap, speed (hidden for photo posts), destination folder and **Start download**. For a selected job it shows the job summary, a localized failure reason and a collapsed monospaced **Technical details** disclosure with the raw `yt-dlp` output.
- **Footer** — shortcut hints (`⌥⌘V`, `⌘K`, `⌘⇧F`) and the destination folder (`~/Movies/YouTube Downloads`).
- **History** — the same local store as before: `~/Library/Application Support/YouTubeMax/history.json`, latest 80 jobs, readable after upgrades.
- **Delete** — move the file (or the whole photo folder) to the Trash, or remove only the history record.
- **Dock badge** — the percentage of the leading active download.

## Language

Settings › General › Language offers **Arabic** (default), **English** and **Automatic (system language)**. The switch is immediate, with no relaunch: layout direction (RTL / LTR), locale, fonts and every string update together. Arabic keeps Latin digits; English uses technical, natural copy. Dates follow the language: `25 ديسمبر 2026 · 3:42 م` in Arabic and `25 Dec 2026 · 3:42 PM` in English. The choice is stored in `UserDefaults` under `appLanguage`.

Failures are stored as a language-neutral kind (`challenge`, `unavailable`, `unsupported`, `missingTool`, `timeout`, `network`, `formatMismatch`) and rendered in the current language, so a visible failure switches language live. Old v1.6 Arabic messages in history remain as stored and are shown unchanged in English (documented exception).

## Download flow

1. Press `⌥⌘V`, paste into the Shelf omnibox, or drop a link on the window — the app recognises the platform and normalises the URL.
2. The Drop Card or the inspector shows the title, author, thumbnail, duration, available heights and destination folder.
3. Pick format, quality cap and speed in the inspector; press `⌘↩` or click start. (On the card, pick one of the three chips and press `Enter`.)
4. `DownloadRunner` runs `yt-dlp` with `--newline --progress` and reads the progress template; the card and Now card show percent, size, speed and ETA.
5. If the site changed its formats, the first failure triggers one automatic retry with a fallback format.

## Keyboard and shortcuts

| Action | Shortcut |
|---|---|
| Capture from clipboard (Drop Card) | `⌥⌘V` |
| Start download | `⌘↩` |
| Retry | `⌘R` |
| Remove selected job | `⌘⌫` |
| Command palette | `⌘K` |
| Toggle inspector | `⌘⌥I` |
| Open download folder | `⌘⇧F` |
| Check tools | `⌘⇧R` |
| Settings | `⌘,` |
| Close Drop Card | `Esc` |

## Command palette

`⌘K` opens the palette: paste and download, download with the current format (or «Download N photos» for a photo post), open the download folder, retry the selected/last failed job, show/hide the inspector, check tools and open Settings. Type to filter, use the arrow keys and Return.

## Menu-bar quick capture

The menu-bar item opens a small popover with the **Capture from clipboard ⌥⌘V** button, the progress of the active download, and links to the app window and Settings. It uses the same `AppModel` as the main window.

## Drag and drop

Drop a link (URL or plain text) anywhere on the main window, on the «Drop a link here» tile, or on the drop card while it is visible. The window highlights with a gold dashed frame and the link is inspected immediately.

## Themes

`Automatic` follows the system appearance; `Light` and `Charcoal` fix it. Pick one from the Appearance menu or Settings → General. The download folder, default format, default quality, default speed and language are remembered in Settings.

## Keeping the tools fresh

```sh
brew upgrade yt-dlp ffmpeg deno
```

`yt-dlp` is updated often to follow platform changes. The app retries once with an alternative format when a selector disappears, but an up-to-date `yt-dlp` remains the main fix for a platform break. Settings → Tools shows the installed version of `yt-dlp`, `ffmpeg`, `ffprobe`, `deno` and `aria2c` and has a copy button for the upgrade command.
