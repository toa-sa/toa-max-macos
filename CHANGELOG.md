# Changelog

## v1.6 — 2026-12-25

TikTok support (videos and photo posts), bug fixes, and a bilingual public repository.

### Added

- **TikTok videos** through `yt-dlp`: `tiktok.com/@user/video/<id>`, short share links (`vm.tiktok.com/…`, `vt.tiktok.com/…`, `/t/<code>`) and `/share/video/<id>` links. Formats come from TikTok's clean playback streams (`play_addr`), so the download has no watermark.
- **TikTok photo posts** through the new native `TikTokService`: the public post page is fetched, `__UNIVERSAL_DATA_FOR_REHYDRATION__` is parsed, and the ordered `imagePost.images[].imageURL` images are saved as one folder `<title> [<id>] [TikTok]/01.jpg…NN.jpg`. Signed image URLs are re-resolved at download start (they expire), and `yt-dlp --write-pages` is the fallback when TikTok serves a challenge. No new dependency and no third-party API.
- Gallery UI: queue and library rows show «صور ×N», the inspector hides format/quality/speed for photo posts and shows the image count, and progress is count-based (for example «تم تنزيل 12 من 35 صورة»).
- Arabic-only error messages for TikTok (challenge, unavailable/private, unsupported link).
- Standalone test harness (`./Tests/run.sh`) covering link parsing, TikTok page parsing, gallery logic and error classification.

### Fixed

- Sidebar toggle now drives the real sidebar state, is reachable from the command palette and menu (`⌘⌥S`), and survives relaunch.
- Default format, quality and speed chosen in Settings now persist across launches.
- Removed dead code (unused `PasteField`, `TOASelectPill`, `GlassCard`, `MediaProfile` helpers and `TOAFont` helpers); the inspecting row now uses the brand mini loader.

### Documentation

- Bilingual English/Arabic repository: `README.md` + `README.ar.md`, `docs/features`, `docs/install`, `docs/architecture` (each in both languages), this changelog, `scripts/publish.sh` (allow-list publishing) and a macOS GitHub Actions workflow.

## v1.5 — 2026-12-19

**TOA Max 1.5 — X links fixed without permissions**

- Fixed the `Operation not permitted` error when pasting an X link.
- X post metadata is read through the public `fxtwitter` API and the video is downloaded directly from X's CDN.
- No login, no Safari cookies and no Full Disk Access required for X.
- Format, quality and speed options are fully available for X, like the other platforms.
- Clear Arabic errors for a deleted post or a post without a video.

## v1.4 — 2026-12-19

**TOA Max 1.4 — X posts through the browser session**

- Fixed the 403 error when pasting an X (Twitter) link.
- X blocks requests without a logged-in session, so the app passes cookies from the browser that holds the X session to `yt-dlp` at fetch and download time only.
- The app picks the browser that actually holds the X session from the cookie stores on disk; nothing is stored by the app.
- When no session is found, an Arabic message asks the user to sign in and retry.

### v1.3 — 2026-12-17

**TOA identity v3.0**

- Adopted the TOA visual identity v3.0 across the interface: variable Cairo, IBM Plex (Arabic + Mono) and Montserrat fonts, updated colours and the DataTrace background.

## v1.2 — 2026-12-10

**TOA Max 1.2 — TOA identity and a native Mac interface**

- Rebuilt the interface around the TOA identity with a native macOS layout, charcoal theme with a white logo, Latin digits and an explicit delete action (move to Trash or remove the record only).
- Hardened downloads: the format retry loop, a proper choice of format when a site only labels one stream, and clearer failures.
- Ship installer `TOA-Max-1.2-macOS.zip`.

## v1.1 — 2026-12-10

**YouTube Max 1.1 — X download fix**

- X downloads in `Apple-MP4` now work: X labels the video codec but not the audio codec, so the app pairs H.264 video with the best available audio and merges them into a QuickTime-compatible MP4.
- Fixed `Apple-MP4` on YouTube when a quality cap (720p or lower) was selected: the cap now applies to the video stream only.
- Other formats unchanged: `Original-MKV`, `Max-MP4` and `Audio-M4A`.
- Ship installer `YouTube-Max-1.1-macOS.zip`.

## v1.0 — 2026-11-19

**YouTube Max for macOS — first release**

- Native SwiftUI/AppKit interface over `yt-dlp` and `FFmpeg` for YouTube (`watch`, `Shorts`, `youtu.be`).
- Four formats (`Original-MKV`, `Apple-MP4`, `Max-MP4`, `Audio-M4A`), quality caps up to 8K, parallel fragment downloads, real progress, cancel and retry.
- Local download folder (`~/Movies/YouTube Downloads`) and local history.
- First-launch Gatekeeper instructions for the ad-hoc signed app.
