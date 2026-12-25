# TOA Max — macOS

[العربية](README.ar.md) · English

![Platform](https://img.shields.io/badge/platform-macOS%2014%2B-0D3B2E) ![License](https://img.shields.io/badge/license-MIT-C79A2E) ![Tested](https://img.shields.io/badge/tested-macOS%2014%2B-8A6A1E)

**A native macOS app that downloads video from YouTube, X, Facebook, Instagram and TikTok — including TikTok photo posts — in the format and quality you choose.**

TOA Max is a SwiftUI/AppKit interface over `yt-dlp` and `FFmpeg`. Paste a link, pick a format, and the file lands in `~/Movies/YouTube Downloads`. Everything runs on your Mac: no accounts, no telemetry, no server.

![TOA Max](docs/preview.png)

---

## What it does

- **Five platforms in one window** — YouTube (`watch`, `Shorts`, `youtu.be`), X, Facebook (public videos and Reels), Instagram, and TikTok (videos **and** photo posts).
- **TikTok without a watermark** — video formats come from TikTok's clean playback streams (`play_addr`), and photo posts are read from the post's own `imagePost.images[].imageURL` entries.
- **TikTok photo posts as one job** — every image downloads in order into one folder, `<title> [<id>] [TikTok]/01.jpg…NN.jpg`, with count-based progress (`12 of 35`).
- **Four formats** — `Original-MKV` (best quality, plays in IINA), `Apple-MP4` (H.264 + AAC, QuickTime-friendly), `Max-MP4` (highest bitrate), `Audio-M4A` (audio only).
- **Quality cap up to 8K** — max available, 8K, 4K, 2K, 1080p, 720p, 480p or 360p, applied to the video stream only so audio never fails.
- **Parallel speeds** — balanced (4 fragments), fast (8) and turbo (16, uses `aria2c` when installed).
- **Real progress** — live percentage, speed and ETA, cancel, retry, and automatic fallback when a site changes its formats.
- **Queue, Library and Inspector** — follow active downloads, keep a local history, and review the link, format and destination before you start.
- **Command palette (`⌘K`)** — every action from the keyboard.
- **Quick capture** — paste-and-download with `⌥⌘V`, drop a link on the window, or use the menu-bar popover.
- **Three themes** — automatic, light and charcoal, following the system appearance or fixed in Settings.
- **Arabic-first RTL interface** in the TOA identity (Cairo, IBM Plex, Montserrat).

More detail: [docs/features.md](docs/features.md)

## Requirements

| | |
|---|---|
| macOS | **14 Sonoma or later** (Apple Silicon or Intel) |
| Build tools | Xcode Command Line Tools (`xcode-select --install`) |
| Runtime tools | `yt-dlp`, `ffmpeg` (includes `ffprobe`), `deno` — `brew install yt-dlp ffmpeg deno` |
| Optional | `aria2c` for turbo speed — `brew install aria2` |

`yt-dlp` tracks the platforms, so keep it fresh: `brew upgrade yt-dlp ffmpeg deno`.

## Install

### Option A — download the app

Get the latest `TOA-Max-<version>-macOS.zip` from [Releases](https://github.com/toa-sa/toa-max-macos/releases/latest), unzip it, and open **TOA Max**. Install the runtime tools first with `brew install yt-dlp ffmpeg deno`.

The app is ad-hoc signed (not notarised), so Gatekeeper may stop the first launch with *"TOA Max cannot be opened because the developer cannot be verified."* Either right-click the app → **Open** → **Open**, or clear the quarantine flag:

```sh
xattr -dr com.apple.quarantine "/Applications/TOA Max.app"
```

### Option B — build from source

```sh
brew install yt-dlp ffmpeg deno
git clone https://github.com/toa-sa/toa-max-macos.git
cd toa-max-macos
./build.sh
open "build/TOA Max.app"
```

`build.sh` compiles `Sources/*.swift` with `swiftc`, copies the fonts and icons, writes `Info.plist` and ad-hoc signs the bundle. It downloads nothing from the network.

Step-by-step instructions, Gatekeeper details and troubleshooting: [docs/install.md](docs/install.md)

## Platforms

| Platform | Status | How it works |
|---|---|---|
| YouTube | Supported — videos, Shorts, `youtu.be` links | `yt-dlp` |
| X (Twitter) | Supported — public video posts | Post metadata from the public `fxtwitter` API, then video from X's own CDN |
| Facebook | Supported — public videos, Reels, share links | `yt-dlp` |
| Instagram | Supported — posts visible to your logged-in browser session | `yt-dlp` with cookies passed from your browser (`--cookies-from-browser`) |
| TikTok | Supported — videos **and** photo posts | Videos via `yt-dlp`; photo posts via the native `TikTokService` (reads the public post page, no login) |

Private or login-protected links are not fetched without a session; the app never asks for an account of its own.

## How it works

1. `LinkParser` recognises the platform, strips tracking parameters and canonicalises the URL (short TikTok links such as `vm.tiktok.com/…` are resolved first).
2. The app inspects the link and shows title, author, thumbnail, duration and available heights.
3. You choose a format, quality cap and speed, then `DownloadRunner` calls `yt-dlp` with the matching arguments and parses its progress output.
4. TikTok photo posts take a separate path: the public post page is fetched, the rehydration JSON is parsed for the ordered image URLs, and each image is saved as `01.jpg…NN.jpg` inside `<title> [<id>] [TikTok]/`.

Architecture, file map and platform-specific paths: [docs/architecture.md](docs/architecture.md)

## Privacy

TOA Max works locally. **No accounts, no analytics, no tracking, no app server.** The only network connections are:

- **The platform itself**, to fetch the video or post metadata and media — including TikTok's CDN for photo-post images and X's CDN for X videos.
- **`api.fxtwitter.com`**, to read public X post metadata (so X needs no login or cookies).
- **npm**, only if `yt-dlp` asks for its official EJS component (`--remote-components ejs:npm`).
- **Your browser's Instagram session cookies**, passed to `yt-dlp` at download time only (`--cookies-from-browser`). They are not stored or sent anywhere else; macOS may ask for Keychain or Full Disk Access the first time.

Download history (`~/Library/Application Support/YouTubeMax/history.json`) and settings stay on your Mac. Download only what you own or have permission to download.

## Credits

- [ikhd/youtube-max-downloader](https://github.com/ikhd/youtube-max-downloader) by **Khalid (ikhd)** — the original macOS downloader and the MIT foundation this app is built on.
- [yt-dlp](https://github.com/yt-dlp/yt-dlp) — the download engine (Unlicense).
- [FFmpeg](https://ffmpeg.org) — merging, remuxing and audio extraction (LGPL/GPL).
- [Cairo](https://github.com/googlefonts/cairo) and [IBM Plex](https://github.com/IBM/plex) — SIL Open Font License 1.1; [Montserrat](https://github.com/JulietaUla/Montserrat) — SIL Open Font License 1.1 (licences in `Resources/Fonts/`).
- [fxtwitter](https://github.com/FixTweet/FxTwitter) — public X post metadata API.

## License

[MIT](LICENSE) · see also [NOTICE](NOTICE). TOA Max is not affiliated with TikTok, YouTube, X or Meta; all platform names are trademarks of their owners.
