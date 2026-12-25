# Features

[العربية](features.ar.md) · English

TOA Max downloads video from five platforms and keeps every step on your Mac. This page explains what each feature does and how to use it.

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
- **Count-based progress**: the row and inspector show `تم تنزيل 12 من 35 صورة` and the progress bar advances per image. The job succeeds only when every image is on disk; otherwise it fails with `نُزّلت 12 من 35 صورة`.
- **Format, quality and speed are hidden** for photo posts — images are saved at their original quality, numbered in order. The speed setting does not apply to the image loop.
- **Cancel** stops the remaining images; images already written stay in the folder.
- **Audio is not extracted** from photo posts in v1.6 (images only).
- Errors are one Arabic sentence with a next step: a challenge asks to retry after a minute, a missing/private post says so, an unsupported link points to a video or photo post URL.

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

## Download flow

1. Paste a link (or drop it on the window) — the app recognises the platform and normalises the URL.
2. The inspector shows the title, author, thumbnail, duration, available heights and destination folder.
3. Pick format, quality cap and speed; press `⌘↩` or click start.
4. `DownloadRunner` runs `yt-dlp` with `--newline --progress` and reads the progress template; the row shows percent, size, speed and ETA.
5. If the site changed its formats, the first failure triggers one automatic retry with a fallback format.

## Queue, Library and Inspector

- **Queue (التنزيلات)** lists active and finished jobs, with a status badge, progress bar, reveal/open and delete controls. Finished jobs are kept up to 200 rows in the view.
- **Library (المكتبة)** is the stored history: platform, format, quality, size, date and the saved path. Double-click opens the file or folder. The history file keeps the latest 80 jobs (`~/Library/Application Support/YouTubeMax/history.json`) and is loaded on launch; old entries remain readable after upgrades.
- **Inspector** shows the new link before download, or the selected job's settings afterwards. It can be shown or hidden with `⌘⌥I`.
- **Delete** offers two choices: move the file (or the whole photo folder) to the Trash, or remove only the history record.
- **Dock badge** shows the percentage of the leading active download.

## Keyboard and shortcuts

| Action | Shortcut |
|---|---|
| Paste link and download | `⌥⌘V` |
| Start download | `⌘↩` |
| Retry | `⌘R` |
| Remove selected job | `⌘⌫` |
| Command palette | `⌘K` |
| Queue / Library | `⌘1` / `⌘2` |
| Toggle sidebar | `⌘⌥S` |
| Toggle inspector | `⌘⌥I` |
| Open download folder | `⌘⇧F` |
| Check tools | `⌘⇧R` |
| Settings | `⌘,` |

## Command palette

`⌘K` opens the palette: paste and download, download with the current format, open the download folder, retry the last failed job, hide/show the sidebar and inspector, check tools and open Settings. Type to filter, use the arrow keys and Return.

## Menu-bar quick capture

The menu-bar item opens a small window with the link field, a start button, the progress of the active download, and links to the main window and Settings. It uses the same `AppModel` as the main window.

## Drag and drop

Drop a link (URL or plain text) anywhere on the main window. The window highlights with a gold dashed frame and the link is inspected immediately.

## Themes

`Automatic` follows the system appearance; `Light` and `Charcoal` fix it. Pick one from the Appearance menu or Settings → General. The download folder, default format, default quality, default speed and sidebar state are also remembered in Settings.

## Keeping the tools fresh

```sh
brew upgrade yt-dlp ffmpeg deno
```

`yt-dlp` is updated often to follow platform changes. The app retries once with an alternative format when a selector disappears, but an up-to-date `yt-dlp` remains the main fix for a platform break. Settings → Tools shows the installed version of `yt-dlp`, `ffmpeg`, `ffprobe`, `deno` and `aria2c` and has a copy button for the upgrade command.
