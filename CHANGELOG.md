# Changelog

## v2.0 — 2026-12-25

**TOA Max 2.0 — the Drop Card, the TOA MAX window and a bilingual Arabic/English interface**

### Added

- **Drop Card (`⌥⌘V`)** — a floating, non-activating card (`NSPanel`, 360 pt wide) at the top corner of the active screen: right in Arabic, mirrored left in English. Capture a link with the global `⌥⌘V` hot key (Carbon `RegisterEventHotKey`, no extra permission), the menu-bar «Capture from clipboard» button, or by dropping a link on the card; the clipboard is never monitored in the background.
  - States: **reading** the link → **ready** (thumbnail, platform badge, title, author · duration, and three quick format chips: Best = `Apple-MP4`, Top quality = `Max-MP4`, Audio only = `Audio-M4A`) → **downloading** (progress bar, percentage, speed/ETA or `3 of 7` photos, cancel) → **done** (Reveal, Play / Open folder for photo posts, close) or **failed/cancelled** (localized reason, Retry, «…» opens the Shelf).
  - `Enter` starts the download with the chosen chip; `Esc` dismisses. A finished card hides after about 8 seconds unless the pointer is over it. A new capture replaces the card's content while the earlier job keeps running in the Shelf. No delete button on the card — deleting stays in the Shelf.
  - The chips are a per-capture override only; saved defaults change in Settings.
- **Shelf — the new main window** («الرف» / “Shelf”) replaces the sidebar, queue and library:
  - **Omnibox** in the toolbar: «Search or paste a link…» filters the Recent grid by title/author as you type; a pasted link plus Enter inspects it. Beside it: Download/Check, `⌘K` palette and the inspector toggle.
  - **Now**: active jobs as large cards with thumbnail, platform badge, status, progress bar and cancel; dashed drop tiles «Drop a link here» and «`⌥⌘V` from anywhere» when nothing is active; an inspecting spinner and localized inspect errors.
  - **Recent**: three-column card grid with 16:9 thumbnail, platform badge, duration (or «Photos ×N»), title, meta line (format · quality · date), hover actions (play/open folder, reveal, delete), right-click menu (open, reveal, retry, delete, remove) and a short failure reason on failed cards.
  - **Inspector** (`⌘⌥I`): preview, metadata, 2×2 format options, quality cap, speed (hidden for photo posts), destination folder and Start download — or for a finished/failed job its settings, localized reason and collapsible monospaced «Technical details» (raw `yt-dlp` output).
  - **Footer**: shortcut hints (`⌥⌘V`, `⌘K`, `⌘⇧F`) and the destination folder.
- **Bilingual Arabic/English** — Settings › General › Language: **Arabic** (default), **English**, **Automatic (system language)**. The switch is instant, with no relaunch: layout direction (RTL/LTR), locale, fonts and every string update together. Arabic uses RTL + Latin digits (`ar_SA@numbers=latn`); English uses technical, natural copy. Dates: `25 ديسمبر 2026 · 3:42 م` / `25 Dec 2026 · 3:42 PM`.
- **Localized failure reasons** — new failures store a language-neutral `FailureKind` (`challenge`, `unavailable`, `unsupported`, `missingTool`, `timeout`, `network`, `formatMismatch`) and render in the current language live. Raw tool output is secondary, collapsed, monospaced and LTR. Legacy v1.6 Arabic messages in `history.json` stay as stored and remain readable.
- New `Sources/Localization.swift`: `AppLanguage`/`ResolvedLanguage`, the flat `L10n.Key` table (Arabic + English for every key), `Localization` observable state persisted under `appLanguage`, failure kinds, count/date/theme/speed/quality helpers.

### Retained from v1.6

- All five platforms (YouTube, X, Facebook, Instagram, TikTok videos **and** watermark-free photo posts), the four formats, quality caps up to 8K, parallel speeds, automatic fallback format retry, local history (`history.json`, latest 80 jobs, back-compatible), command palette `⌘K`, menu-bar quick capture, three themes (automatic, light, charcoal) and the TOA identity.

### Changed

- `NewDownloadView.swift` and `LibraryView.swift` are replaced by `ShelfView.swift`; the sidebar and sidebar toggle are gone. The window title remains «الرف» / “Shelf”.
- Command palette, menu-bar popover, menu commands, settings, drop card and Shelf are all localized; no Arabic literal remains outside `Localization.swift`.
- Settings General now starts with the language picker, then appearance, folder and defaults.

### Internal

- Tests: `./Tests/run.sh` covers the localization table (no missing keys, both languages, no Arabic letters in English), language resolution/persistence, date stamps, count helpers, failure-kind round trip and legacy `history.json` decoding, the `DropCardModel` state machine, and an audit test that no hard-coded Arabic survives outside `Localization.swift`.
- Version 2.0 (build 8). Installer: `TOA-Max-2.0-macOS.zip`.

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
