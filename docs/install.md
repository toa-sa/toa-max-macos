# Install

[العربية](install.ar.md) · English

TOA Max runs on macOS 14 Sonoma or later, on Apple Silicon and Intel Macs. It is built with the Xcode Command Line Tools and needs three Homebrew tools at runtime: `yt-dlp`, `ffmpeg` and `deno`.

## 1. Install the runtime tools

```sh
brew install yt-dlp ffmpeg deno
```

Homebrew is required. If it is missing, install it first from <https://brew.sh>. `ffmpeg` includes `ffprobe`, which the app also checks.

Optional — turbo speed uses `aria2c`:

```sh
brew install aria2
```

At launch the app checks the required tools (`yt-dlp`, `ffmpeg`, `ffprobe`, `deno`) and warns if one is missing. Settings → Tools shows the installed version of all five tools, including the optional `aria2c`.

## 2. Choose how to install the app

### Option A — download a release

1. Open [Releases](https://github.com/toa-sa/toa-max-macos/releases/latest).
2. Download `TOA-Max-<version>-macOS.zip`.
3. Unzip it and drag `TOA Max.app` to Applications (or keep it in the build folder).
4. Open the app. On the first launch Gatekeeper may stop it — see below.

### Option B — build from source

```sh
git clone https://github.com/toa-sa/toa-max-macos.git
cd toa-max-macos
./build.sh
open "build/TOA Max.app"
```

`build.sh`:

- compiles `Sources/*.swift` with `swiftc` for the current architecture, targeting macOS 14;
- copies the fonts (`Resources/Fonts`) and icons into the bundle;
- writes `Info.plist` (bundle id `sa.toa.max`, name `TOA Max`);
- signs the bundle ad-hoc (`codesign --sign -`).

The build does not download anything from the network. The app bundle is written to `build/TOA Max.app`; the `build/` folder is not committed.

## 3. First launch and Gatekeeper

The app is ad-hoc signed, not notarised by Apple. Gatekeeper may show:

> "TOA Max" cannot be opened because the developer cannot be verified.

This is expected for an app built locally or distributed without a Developer ID. Choose one:

**From Finder**

1. Right-click `TOA Max.app` (or Control-click).
2. Choose **Open**.
3. Press **Open** in the confirmation dialog.

The app opens normally on later launches.

**From Terminal**

```sh
xattr -dr com.apple.quarantine "/Applications/TOA Max.app"
open "/Applications/TOA Max.app"
```

Use `build/TOA Max.app` if you kept the app in the repository's build folder.

Do not download a copy of the app from anywhere other than this repository, and do not disable Gatekeeper for the whole system.

## 4. Verify the installation

1. Open TOA Max → Settings (`⌘,`) → Tools: `yt-dlp`, `ffmpeg`, `ffprobe` and `deno` should have check marks and version numbers.
2. Or press `⌘⇧R` (Check tools) and check the toast.
3. Paste a public link and press `⌥⌘V` — the inspector should show the title and formats.

From a checkout of this repository you can also run the standalone test harness, which needs the Xcode Command Line Tools but no network:

```sh
./Tests/run.sh
```

## 5. Troubleshooting

| Symptom | Fix |
|---|---|
| `ناقص: …` toast on launch | Install the missing tools: `brew install yt-dlp ffmpeg deno` |
| A platform fails after working before | Update the tools: `brew upgrade yt-dlp ffmpeg deno` |
| X link fails | X needs no cookies in this version; check the error toast — the post may be deleted or have no video |
| Instagram asks for permission or fails | Sign in to Instagram in Chrome, Safari, Edge or Firefox (the app picks the browser that has the session). macOS may ask for Keychain or Full Disk Access the first time |
| TikTok says it asked for verification | Wait a minute and retry; if it persists, update `yt-dlp` |
| TikTok photo post says a link is unsupported | Paste the full `/@user/photo/<id>` or `/@user/video/<id>` link copied from a browser |
| Image or video quality is lower than expected | Raise the quality cap in the inspector (available heights come from the inspected media) |
| App will not open | Follow the Gatekeeper steps above |

## 6. Uninstall

1. Quit TOA Max and move `TOA Max.app` to the Trash.
2. Optionally delete its data:
   - settings: `defaults delete sa.toa.max`
   - history: `~/Library/Application Support/YouTubeMax/`
   - downloaded files: `~/Movies/YouTube Downloads` (or your chosen folder)
3. Optionally remove the tools: `brew uninstall yt-dlp ffmpeg deno aria2` (only if nothing else uses them).
