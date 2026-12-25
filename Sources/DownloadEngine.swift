import Foundation

struct DownloadUpdate: Sendable {
    let id: UUID
    var state: DownloadJob.State
    var progress: Double?
    var detail: String?
    var outputPath: String?
    var doneCount: Int? = nil
    var failureKind: FailureKind? = nil
    var technicalDetail: String? = nil
}


enum BrowserCookies {
    /// Which browser actually has a cookie store on disk right now.
    /// Checking the database (not just the app folder) avoids yt-dlp failing with
    /// "could not find ... cookies database" while the profile is being written.
    static func source() -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        func exists(_ relative: String) -> Bool {
            FileManager.default.fileExists(atPath: home.appendingPathComponent(relative).path)
        }
        func anyFile(_ relativeDir: String, prefix: String, suffix: String) -> Bool {
            let dir = home.appendingPathComponent(relativeDir)
            guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return false }
            return names.contains { $0.hasPrefix(prefix) && $0.hasSuffix(suffix) }
        }

        // Chromium family: <root>/Default/Cookies or <root>/Profile */Cookies.
        let chromium: [(String, String)] = [
            ("chrome", "Library/Application Support/Google/Chrome"),
            ("edge", "Library/Application Support/Microsoft Edge"),
        ]
        for (name, root) in chromium {
            if exists("\(root)/Default/Cookies") { return name }
            let base = home.appendingPathComponent(root)
            if let profiles = try? FileManager.default.contentsOfDirectory(atPath: base.path) {
                for profile in profiles where profile.hasPrefix("Profile ") {
                    if exists("\(root)/\(profile)/Cookies") { return name }
                }
            }
        }
        if exists("Library/Containers/com.apple.Safari/Data/Library/Cookies/Cookies.binarycookies")
            || exists("Library/Cookies/Cookies.binarycookies")
            || exists("Library/Safari") {
            return "safari"
        }
        if anyFile("Library/Application Support/Firefox/Profiles", prefix: "", suffix: "cookies.sqlite") {
            return "firefox"
        }
        return nil
    }

    static func arguments(for link: ParsedLink) -> [String] {
        guard link.usesBrowserCookies, let browser = source() else { return [] }
        return ["--cookies-from-browser", browser]
    }

    static func arguments(for video: VideoInfo) -> [String] {
        guard video.resolvedPlatform == .instagram, let browser = source() else { return [] }
        return ["--cookies-from-browser", browser]
    }
}

enum EngineError: LocalizedError {
    case missingTool(String)
    case badMetadata
    case notAVideo
    case failed(String)
    /// A failed yt-dlp run: `message` is the Arabic sentence shown to the user,
    /// `raw` is the untouched stderr kept for retry/fallback decisions.
    case tool(message: String, raw: String)

    var errorDescription: String? {
        let loc = Localization.shared
        switch self {
        case .missingTool(let name): return loc.format(.errorMissingToolName, name)
        case .badMetadata: return loc.t(.errorBadMetadata)
        case .notAVideo: return loc.t(.errorNotAVideo)
        case .failed(let message): return message
        case .tool(let message, _): return message
        }
    }

    /// The raw yt-dlp stderr, when this error came from a failed process.
    var rawOutput: String? {
        if case .tool(_, let raw) = self { return raw }
        return nil
    }
}

/// Maps thrown errors to a language-neutral failure kind for display/storage.
/// The kind only governs raw stderr / download-stage failures. Errors that
/// already carry a specific localized message (`TikTokError`, `LinkError`,
/// `EngineError.failed`, `.badMetadata`, …) return `nil` so the UI shows that
/// specific copy instead of a generic kind sentence.
enum FailureClassification {
    static func kind(of error: Error, platform: Platform?) -> FailureKind? {
        if let engine = error as? EngineError {
            switch engine {
            case .tool(_, let raw):
                return Metadata.failureKind(for: raw, platform: platform)
            case .missingTool, .badMetadata, .notAVideo, .failed:
                return nil
            }
        }
        if error is TikTokError || error is LinkError { return nil }
        return Metadata.failureKind(for: error.localizedDescription, platform: platform)
    }

    /// Resolves the sentence to show: the neutral kind's localized copy only
    /// when there is no specific localized message; otherwise the specific copy.
    static func message(kind: FailureKind?, specific: String?, loc: Localization) -> String {
        if let kind {
            // `.formatMismatch` is progress-only ("retrying…"); a failure shows network copy.
            return loc.failure(kind == .formatMismatch ? .network : kind)
        }
        if let specific, !specific.isEmpty { return specific }
        return loc.failure(.network)
    }
}

enum Metadata {
    static func fetch(link: ParsedLink) async throws -> VideoInfo {
        if link.platform == .x {
            let post = try await XService.fetch(tweetID: link.id)
            return VideoInfo(
                id: link.id,
                title: post.title,
                channel: post.author,
                duration: post.duration,
                thumbnail: post.thumbnail,
                viewCount: post.viewCount,
                heights: post.heights,
                pageURL: link.url,
                platform: .x
            )
        }
        if link.platform == .tiktok {
            return try await fetchTikTok(
                link: link,
                album: { try await tiktokAlbum(link: link) },
                ytdlp: { try await fetchWithYTDLP(link: link) }
            )
        }
        return try await fetchWithYTDLP(link: link)
    }

    /// TikTok metadata decision tree, with the two lookups injected so the
    /// fallback rules can be tested without the network or yt-dlp:
    /// - `/photo/` links go straight to the page payload; if it has no images
    ///   the post may actually be a video, so yt-dlp gets a turn.
    /// - `/video/` links start with yt-dlp; an audio-only success (empty heights)
    ///   or a "can't handle this as a video" failure tries the photo payload first.
    static func fetchTikTok(
        link: ParsedLink,
        album: () async throws -> VideoInfo,
        ytdlp: () async throws -> VideoInfo
    ) async throws -> VideoInfo {
        if link.isPhotoPost {
            do {
                return try await album()
            } catch TikTokError.noMedia {
                return try await ytdlp()
            }
        }
        do {
            let info = try await ytdlp()
            if !info.heights.isEmpty { return info }
            // yt-dlp reports a photo post as an audio-only item; the page
            // payload is where the ordered images live.
            do {
                return try await album()
            } catch TikTokError.noMedia {
                // The page has no imagePost either: the yt-dlp info is still usable.
                return info
            }
        } catch let error as EngineError where isTikTokAlbumFallback(error: error) {
            do {
                return try await album()
            } catch TikTokError.noMedia {
                throw error
            }
        }
    }

    /// Whether a yt-dlp failure means "this link may be a photo post after all".
    /// Only unsupported URLs and format mismatches qualify; a private, missing or
    /// challenge-locked video already has the right Arabic message and must not
    /// wait on the page fetch.
    static func isTikTokAlbumFallback(error: Error) -> Bool {
        guard let raw = (error as? EngineError)?.rawOutput else { return false }
        return isTikTokAlbumFallback(rawError: raw)
    }

    static func isTikTokAlbumFallback(rawError: String) -> Bool {
        let lower = rawError.lowercased()
        return DownloadRunner.isFormatMismatch(lower)
            || lower.contains("unsupported url")
            || lower.contains("no video formats")
            || lower.contains("there are no formats")
    }

    /// TikTok photo post (including a `/video/` link that is actually a slideshow,
    /// and short links that resolve to one).
    private static func tiktokAlbum(link: ParsedLink) async throws -> VideoInfo {
        let post = try await TikTokService.fetch(link: link)
        guard !post.images.isEmpty else { throw TikTokError.noMedia }
        return VideoInfo(
            id: post.id,
            title: post.title,
            channel: post.author,
            duration: post.duration,
            thumbnail: post.cover,
            viewCount: post.viewCount,
            heights: [],
            pageURL: post.canonicalURL,
            platform: .tiktok,
            imageCount: post.images.count
        )
    }

    private static func fetchWithYTDLP(link: ParsedLink) async throws -> VideoInfo {
        guard let ytdlp = Tools.find("yt-dlp") else { throw EngineError.missingTool("yt-dlp") }
        let url = link.url.absoluteString
        var args = ["--ignore-config", "--no-playlist", "--no-warnings", "--skip-download",
                    "--no-config-locations"]
        args += BrowserCookies.arguments(for: link)
        let output = try await ProcessRunner.run(
            ytdlp,
            args + ["--dump-single-json", "--", url],
            timeout: 120
        )
        guard output.status == 0 else {
            throw EngineError.tool(
                message: processMessage(output.stderr, platform: link.platform),
                raw: output.stderr
            )
        }
        guard let data = output.stdout.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw EngineError.badMetadata
        }
        guard let videoID = root["id"] as? String else { throw EngineError.notAVideo }
        let entries = root["entries"] as? [[String: Any]] ?? []
        guard entries.count <= 1 else {
            throw EngineError.failed(Localization.shared.t(.errorMoreThanOneItem))
        }
        let item = entries.first ?? root
        guard let title = (item["title"] as? String) ?? (item["description"] as? String) else {
            throw EngineError.notAVideo
        }
        let titleText = title
            .split(whereSeparator: \.isNewline)
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? title
        let heights = (item["formats"] as? [[String: Any]] ?? [])
            .compactMap { $0["height"] as? Int }
            .filter { $0 > 0 }
        let unique = Array(Set(heights)).sorted(by: >)
        let thumbList = item["thumbnails"] as? [[String: Any]] ?? []
        let thumbString = (item["thumbnail"] as? String)
            ?? thumbList.compactMap { $0["url"] as? String }.last
            ?? (item["thumbnail"] as? String)
        let channel = (item["uploader"] as? String)
            ?? (item["channel"] as? String)
            ?? (item["uploader_id"] as? String)
            ?? link.platform.title
        let duration = (item["duration"] as? Int)
            ?? (item["duration"] as? Double).map(Int.init)
            ?? 0
        return VideoInfo(
            id: videoID,
            title: titleText,
            channel: channel,
            duration: duration,
            thumbnail: thumbString.flatMap(URL.init(string:)),
            viewCount: (item["view_count"] as? Int) ?? (item["like_count"] as? Int),
            heights: unique,
            pageURL: link.url,
            platform: link.platform
        )
    }

    /// Classifies raw yt-dlp stderr (or a raw message) into a language-neutral
    /// failure kind. Unrecognized non-empty messages are generic network failures.
    static func failureKind(for message: String, platform: Platform?) -> FailureKind? {
        let lower = message.lowercased()
        guard !lower.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        if DownloadRunner.isFormatMismatch(lower)
            || lower.contains("no video formats")
            || lower.contains("there are no formats") {
            return .formatMismatch
        }
        if lower.contains("unsupported url") || lower.contains("unsupported platform")
            || lower.contains(LegacyErrorText.unsupported) {
            return .unsupported
        }
        if lower.contains("timed out") || lower.contains("timeout") || lower.contains("time out")
            || lower.contains(LegacyErrorText.timeout) {
            return .timeout
        }
        if lower.contains("enoent")
            || lower.contains("ffmpeg not found")
            || lower.contains("ffprobe not found")
            || lower.contains("deno not found")
            || lower.contains("no such file or directory")
            || (lower.contains("yt-dlp") && lower.contains("not found"))
            || lower.contains("is not installed")
            || lower.contains(LegacyErrorText.missingTool) {
            return .missingTool
        }
        if platform == .tiktok {
            // Match TikTok-specific phrases only: generic tool/path/SSL errors
            // (e.g. a temp-directory path containing "private", `ffmpeg not found`,
            // `CERTIFICATE_VERIFY_FAILED`) must fall through to the generic line.
            let isCertificateError = lower.contains("certificate") || lower.contains("ssl") || lower.contains("tls")
            let isChallenge = lower.contains("captcha")
                || lower.contains("challenge")
                || lower.contains("login required")
                || lower.contains("empty media response")
                || lower.contains("verify to continue")
                || lower.contains("please verify")
                || lower.contains("verification required")
                || (lower.contains("verify") && !isCertificateError)
            if isChallenge { return .challenge }
        }
        if lower.contains("cookies database") || (lower.contains("could not find") && lower.contains("cookies")) {
            // Specific localized copy (errorCookiesDatabase / TikTok generic) is
            // emitted by processMessage; a neutral kind here would hide it and
            // must never classify as unavailable.
            return nil
        }
        if platform != .tiktok,
           lower.contains("login required") || lower.contains("empty media response")
            || lower.contains("requires authentication") || lower.contains("please log in")
            || lower.contains("login needed") {
            return .unavailable
        }
        if lower.contains("10204")
            || lower.contains("10216")
            || lower.contains("is private")
            || lower.contains("private video")
            || lower.contains("private account")
            || lower.contains("private post")
            || lower.contains("post not found")
            || lower.contains("video not found")
            || lower.contains("unable to find video")
            || lower.contains("unable to find post")
            || lower.contains("post is unavailable")
            || lower.contains("post unavailable")
            || lower.contains("video is unavailable")
            || lower.contains("video unavailable")
            || lower.contains("has been removed")
            || lower.contains("not publicly available")
            || lower.contains("isn't publicly available")
            || lower.contains("isn’t publicly available")
            || lower.contains("doesn't exist")
            || lower.contains(LegacyErrorText.notFound)
            || lower.contains(LegacyErrorText.unavailable) {
            return .unavailable
        }
        return .network
    }

    static func processMessage(_ stderr: String, platform: Platform? = nil) -> String {
        let lower = stderr.lowercased()
        let loc = Localization.shared
        let kind = failureKind(for: stderr, platform: platform)
        if platform == .tiktok {
            switch kind {
            case .challenge: return loc.t(.failureChallenge)
            case .unavailable: return loc.t(.failureUnavailable)
            case .unsupported: return loc.t(.errorTikTokUnsupported)
            default: return loc.t(.errorTikTokGeneric)
            }
        }
        if lower.contains("cookies database") || lower.contains("could not find") && lower.contains("cookies") {
            return loc.t(.errorCookiesDatabase)
        }
        if lower.contains("empty media response") || lower.contains("login required") {
            return loc.t(.errorInstagramLogin)
        }
        let lines = stderr.split(separator: "\n").map(String.init)
        let meaningful = lines.last { line in
            !line.hasPrefix("[debug]") && !line.trimmingCharacters(in: .whitespaces).isEmpty
        }
        return meaningful?.replacingOccurrences(of: "ERROR: ", with: "") ?? loc.t(.errorYTDLPGeneric)
    }
}

struct ProcessOutput: Sendable {
    let status: Int32
    let stdout: String
    let stderr: String
}

enum ProcessRunner {
    static func run(
        _ path: String,
        _ args: [String],
        timeout: TimeInterval,
        directory: URL? = nil
    ) async throws -> ProcessOutput {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        if let directory {
            process.currentDirectoryURL = directory
        }
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:" + (env["PATH"] ?? "")
        process.environment = env
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        process.standardInput = FileHandle.nullDevice

        try process.run()

        let box = PipeBox()
        let group = DispatchGroup()
        DispatchQueue.global(qos: .userInitiated).async(group: group) {
            box.out = out.fileHandleForReading.readDataToEndOfFile()
        }
        DispatchQueue.global(qos: .utility).async(group: group) {
            box.err = err.fileHandleForReading.readDataToEndOfFile()
        }
        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning, Date() < deadline {
            try await Task.sleep(for: .milliseconds(120))
        }
        if process.isRunning {
            process.terminate()
            try? await Task.sleep(for: .milliseconds(400))
            if process.isRunning { process.interrupt() }
            throw EngineError.failed(Localization.shared.t(.errorTimeout))
        }
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            group.notify(queue: .global()) { c.resume() }
        }
        return ProcessOutput(
            status: process.terminationStatus,
            stdout: String(data: box.out, encoding: .utf8) ?? "",
            stderr: String(data: box.err, encoding: .utf8) ?? ""
        )
    }

    private final class PipeBox: @unchecked Sendable {
        var out = Data(), err = Data()
    }
}

final class DownloadRunner: @unchecked Sendable {
    private let job: DownloadJob
    private let folder: URL
    private let onUpdate: @Sendable (DownloadUpdate) -> Void
    private let lock = NSLock()
    private var process: Process?
    private var imageTask: URLSessionDataTask?
    private var cancelled = false

    init(job: DownloadJob, folder: URL, onUpdate: @escaping @Sendable (DownloadUpdate) -> Void) {
        self.job = job
        self.folder = folder
        self.onUpdate = onUpdate
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let running = process
        let task = imageTask
        lock.unlock()
        running?.terminate()
        task?.cancel()
    }

    private func isCancelled() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func start() {
        let job = job
        let folder = folder
        let onUpdate = onUpdate
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            await self.execute(job: job, folder: folder, emit: onUpdate)
        }
    }

    private func execute(job: DownloadJob, folder: URL, emit emitIn: @escaping @Sendable (DownloadUpdate) -> Void) async {
        let emit = emitIn
        let loc = Localization.shared
        func send(
            _ state: DownloadJob.State,
            _ progress: Double? = nil,
            _ detail: String? = nil,
            _ path: String? = nil,
            kind: FailureKind? = nil,
            technicalDetail: String? = nil
        ) {
            emit(DownloadUpdate(
                id: job.id,
                state: state,
                progress: progress,
                detail: detail,
                outputPath: path,
                failureKind: kind,
                technicalDetail: technicalDetail
            ))
        }

        if job.video.imageCount != nil {
            await runGallery(job: job, folder: folder, emit: emit)
            return
        }

        guard let ytdlp = Tools.find("yt-dlp") else {
            send(.failed(loc.t(.errorMissingYTDLP)), 0, loc.t(.statusMissingTool))
            return
        }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        send(.preparing, 0, loc.t(.statusPreparing))

        // X posts resolve through the public fxtwitter metadata and download from
        // X's own CDN, so no browser cookies or Full Disk Access are needed.
        var directMediaURL: URL?
        if job.video.resolvedPlatform == .x {
            do {
                let post = try await XService.fetch(tweetID: job.video.id)
                guard let variant = XService.pickVariant(from: post, quality: job.quality) else {
                    send(.failed(loc.t(.errorNotAVideo)), 0, loc.t(.statusIncomplete))
                    return
                }
                directMediaURL = variant.url
            } catch {
                let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                let kind = FailureClassification.kind(of: error, platform: .x)
                send(.failed(message), 0, loc.t(.statusIncomplete), kind: kind)
                return
            }
        }

        var attempt = 0
        while true {
            let override: String? = attempt == 0 ? nil : fallbackFormat(for: job)
            let args: [String]
            if let directMediaURL {
                args = directArguments(for: job, folder: folder, mediaURL: directMediaURL)
            } else {
                args = BrowserCookies.arguments(for: job.video)
                    + arguments(for: job, folder: folder, formatOverride: override)
            }
            let wrapped: @Sendable (DownloadJob.State, Double?, String?, String?) -> Void = { state, progress, detail, path in
                emit(DownloadUpdate(id: job.id, state: state, progress: progress, detail: detail, outputPath: path))
            }
            let result = await run(ytdlp: ytdlp, args: args, platform: job.video.resolvedPlatform, emit: wrapped)

            if result.cancelled {
                send(.cancelled, nil, loc.t(.outcomeCancelled))
                return
            }

            if result.status == 0,
               let path = result.path,
               FileManager.default.fileExists(atPath: path),
               ((try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.intValue ?? 0) > 0 {
                send(.finished, 1, loc.t(.statusDownloadComplete), path)
                return
            }

            if result.status == 0 {
                send(.failed(loc.t(.errorFinalFileMissing)), 0, loc.t(.statusVerificationFailed))
                return
            }

            let message = result.error ?? loc.format(.errorDownloadFailedCode, result.status)
            let retryable = DownloadRunner.shouldRetryWithFallback(
                attempt: attempt,
                rawError: result.rawError,
                mappedError: result.error
            )
            if retryable {
                attempt += 1
                send(.preparing, 0, loc.failure(.formatMismatch))
                continue
            }
            send(
                .failed(message),
                0,
                loc.t(.statusIncomplete),
                kind: Self.terminalFailureKind(result.failureKind),
                technicalDetail: result.rawError
            )
            return
        }
    }

    /// Kind stored on a terminal failure update. `.formatMismatch` only
    /// describes the retrying progress step, so a terminal mismatch becomes the
    /// generic network kind instead. `nil` stays `nil`: the failure then carries
    /// a specific localized message (cookies database, exit code, …).
    static func terminalFailureKind(_ kind: FailureKind?) -> FailureKind? {
        guard let kind, kind != .formatMismatch else { return kind == nil ? nil : .network }
        return kind
    }

    // MARK: - TikTok photo albums

    static func galleryDetail(done: Int, total: Int) -> String {
        Localization.shared.format(.galleryDetail, done, total)
    }

    static func galleryFailure(done: Int, total: Int) -> String {
        Localization.shared.format(.galleryFailure, done, total)
    }

    static func galleryProgress(done: Int, total: Int) -> Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(done) / Double(total)))
    }

    static func galleryComplete(done: Int, total: Int) -> Bool {
        total > 0 && done == total
    }

    /// Downloads a TikTok photo post as one folder of ordered images (`01.jpg…NN.jpg`).
    /// Signed CDN URLs expire (~48h), so the post is fetched again at download start and
    /// only the folder path is reported back to the app (never the CDN URLs).
    private func runGallery(job: DownloadJob, folder: URL, emit: @escaping @Sendable (DownloadUpdate) -> Void) async {
        let loc = Localization.shared
        func send(
            _ state: DownloadJob.State,
            progress: Double? = nil,
            detail: String? = nil,
            path: String? = nil,
            done: Int? = nil,
            kind: FailureKind? = nil,
            technicalDetail: String? = nil
        ) {
            emit(DownloadUpdate(
                id: job.id,
                state: state,
                progress: progress,
                detail: detail,
                outputPath: path,
                doneCount: done,
                failureKind: kind,
                technicalDetail: technicalDetail
            ))
        }

        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        send(.preparing, progress: 0, detail: loc.t(.statusPreparingPhotos), done: 0)

        let raw = job.video.pageURL?.absoluteString
            ?? "https://www.tiktok.com/@_/video/\(job.video.id)"
        let fallbackURL = URL(string: "https://www.tiktok.com/@_/video/\(job.video.id)")!
        let link = (try? LinkParser.parse(raw))
            ?? ParsedLink(platform: .tiktok, url: fallbackURL, id: job.video.id)

        let post: TikTokPost
        do {
            post = try await TikTokService.fetch(link: link)
        } catch {
            if isCancelled() {
                send(.cancelled, progress: 0, detail: loc.t(.outcomeCancelled), done: 0)
                return
            }
            let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            let kind = FailureClassification.kind(of: error, platform: .tiktok)
            send(.failed(message), progress: 0, detail: loc.t(.statusIncomplete), done: 0, kind: kind)
            return
        }

        if isCancelled() {
            send(.cancelled, progress: 0, detail: loc.t(.outcomeCancelled), done: 0)
            return
        }

        let images = post.images
        let total = images.count
        guard total > 0 else {
            let message = TikTokError.noMedia.errorDescription ?? loc.t(.errorTikTokNoMedia)
            send(.failed(message), progress: 0, detail: loc.t(.statusIncomplete), done: 0)
            return
        }

        let albumFolder = folder.appendingPathComponent(
            TikTokService.albumFolderName(title: job.video.title, id: job.video.id),
            isDirectory: true
        )
        do {
            try FileManager.default.createDirectory(at: albumFolder, withIntermediateDirectories: true)
        } catch {
            send(.failed(loc.t(.errorGalleryFolder)), progress: 0, detail: loc.t(.statusIncomplete), done: 0)
            return
        }

        let folderPath = albumFolder.path
        var done = 0
        for (offset, imageURL) in images.enumerated() {
            if isCancelled() {
                send(.cancelled, progress: Self.galleryProgress(done: done, total: total),
                     detail: loc.t(.outcomeCancelled), path: folderPath, done: done)
                return
            }
            let fileName = TikTokService.imageFileName(index: offset + 1, ext: imageURL.pathExtension)
            guard let data = await downloadImage(from: imageURL) else {
                if isCancelled() {
                    send(.cancelled, progress: Self.galleryProgress(done: done, total: total),
                         detail: loc.t(.outcomeCancelled), path: folderPath, done: done)
                    return
                }
                continue
            }
            if isCancelled() {
                send(.cancelled, progress: Self.galleryProgress(done: done, total: total),
                     detail: loc.t(.outcomeCancelled), path: folderPath, done: done)
                return
            }
            let file = albumFolder.appendingPathComponent(fileName)
            do {
                try data.write(to: file, options: .atomic)
            } catch {
                continue
            }
            done += 1
            send(.downloading,
                 progress: Self.galleryProgress(done: done, total: total),
                 detail: Self.galleryDetail(done: done, total: total),
                 path: folderPath,
                 done: done)
        }

        if Self.galleryComplete(done: done, total: total) {
            send(.finished, progress: 1, detail: loc.t(.statusDownloadComplete), path: folderPath, done: done)
        } else {
            let message = Self.galleryFailure(done: done, total: total)
            send(.failed(message),
                 progress: Self.galleryProgress(done: done, total: total),
                 detail: message,
                 path: folderPath,
                 done: done,
                 kind: done == 0 ? .network : nil)
        }
    }

    private func downloadImage(from url: URL) async -> Data? {
        guard !isCancelled() else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 60
        request.setValue("https://www.tiktok.com/", forHTTPHeaderField: "Referer")

        let data: Data? = await withCheckedContinuation { (continuation: CheckedContinuation<Data?, Never>) in
            let task = URLSession.shared.dataTask(with: request) { data, response, error in
                guard error == nil, let data,
                      let http = response as? HTTPURLResponse,
                      Self.isValidImageResponse(
                          status: http.statusCode,
                          contentType: http.value(forHTTPHeaderField: "Content-Type"),
                          byteCount: data.count
                      ) else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: data)
            }
            task.resume()
            lock.lock()
            if cancelled {
                lock.unlock()
                task.cancel()
                return
            }
            imageTask = task
            lock.unlock()
        }
        clearImageTask()
        return data
    }

    private func clearImageTask() {
        lock.lock()
        imageTask = nil
        lock.unlock()
    }

    /// Sites move formats around. If the requested combination disappears,
    /// let yt-dlp pick the best complete file instead of failing the job.
    private func fallbackFormat(for job: DownloadJob) -> String {
        job.profile.isAudio ? "ba/b" : "bv*+ba/b"
    }

    static func isFormatMismatch(_ message: String) -> Bool {
        let lower = message.lowercased()
        return lower.contains("requested format is not available")
            || lower.contains("no video formats found")
            || lower.contains("requested format not available")
    }

    /// The retry decision must look at yt-dlp's raw stderr: on TikTok the displayed
    /// message is always mapped to Arabic, so the raw line is the only place
    /// "Requested format is not available" survives.
    static func shouldRetryWithFallback(attempt: Int, rawError: String?, mappedError: String?) -> Bool {
        guard attempt == 0 else { return false }
        return isFormatMismatch(rawError ?? mappedError ?? "")
    }

    /// Gallery images are written to disk verbatim, so a 2xx HTML/challenge body
    /// must never be counted as a downloaded image.
    static func isValidImageResponse(status: Int, contentType: String?, byteCount: Int) -> Bool {
        (200..<300).contains(status)
            && byteCount > 0
            && (contentType?.lowercased().hasPrefix("image/") ?? false)
    }

    private struct AttemptResult {
        let status: Int32
        let error: String?
        let rawError: String?
        let path: String?
        let cancelled: Bool
        let failureKind: FailureKind?
    }

    private func run(ytdlp: String, args: [String], platform: Platform, emit: @escaping @Sendable (DownloadJob.State, Double?, String?, String?) -> Void) async -> AttemptResult {
        let handle = Process()
        handle.executableURL = URL(fileURLWithPath: ytdlp)
        handle.arguments = args
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:" + (env["PATH"] ?? "")
        handle.environment = env
        handle.standardInput = FileHandle.nullDevice
        let outPipe = Pipe(), errPipe = Pipe()
        handle.standardOutput = outPipe
        handle.standardError = errPipe

        lock.lock()
        process = handle
        lock.unlock()

        do {
            try handle.run()
        } catch {
            lock.lock(); process = nil; lock.unlock()
            return AttemptResult(
                status: -1,
                error: error.localizedDescription,
                rawError: nil,
                path: nil,
                cancelled: false,
                failureKind: .missingTool
            )
        }

        let emitter = UpdateEmitter(send: emit, platform: platform)
        let outTask = Task.detached(priority: .utility) {
            do {
                for try await line in outPipe.fileHandleForReading.bytes.lines {
                    await emitter.handle(line: line)
                }
            } catch {
                await emitter.handle(line: "ERROR: " + Localization.shared.t(.errorOutputInterrupted))
            }
        }
        let errTask = Task.detached(priority: .utility) {
            do {
                for try await line in errPipe.fileHandleForReading.bytes.lines {
                    await emitter.handle(line: line)
                }
            } catch {
                // The pipe closes when the process ends; nothing else to report.
            }
        }

        handle.waitUntilExit()
        _ = await outTask.value
        _ = await errTask.value
        let status = handle.terminationStatus

        lock.lock()
        process = nil
        let wasCancelled = cancelled
        lock.unlock()

        let path = await emitter.finalPath
        let error = await emitter.lastError
        let rawError = await emitter.lastRawError
        let failureKind = await emitter.lastFailureKind
        return AttemptResult(
            status: status,
            error: error,
            rawError: rawError,
            path: path,
            cancelled: wasCancelled,
            failureKind: failureKind
        )
    }

    private func baseArguments(for job: DownloadJob, folder: URL) -> [String] {
        [
            "--ignore-config", "--no-playlist", "--no-overwrites", "--continue",
            "--remote-components", "ejs:npm",
            "--retries", "10", "--fragment-retries", "10", "--extractor-retries", "3",
            "--abort-on-unavailable-fragments",
            "--concurrent-fragments", String(job.speed.rawValue),
            "--no-simulate", "--newline", "--progress",
            "--progress-template",
            "download:YTMAXPROGRESS|%(progress.downloaded_bytes)s|%(progress.total_bytes)s|%(progress.total_bytes_estimate)s|%(progress.speed)s|%(progress.eta)s",
            "--print", "after_move:YTMAXFILE:%(filepath)s",
            "--embed-metadata", "--no-embed-info-json",
            "-P", folder.path
        ]
    }

    private func turboArguments(for job: DownloadJob) -> [String] {
        guard job.speed == .turbo, let aria = Tools.find("aria2c") else { return [] }
        return [
            "--downloader", aria, "--downloader", "dash,m3u8:native",
            "--downloader-args", "aria2c:-x 8 -s 8 -k 1M --max-tries=5 --retry-wait=2"
        ]
    }

    /// Direct media URL (an MP4 on X's CDN): no format selector, just the
    /// conversion the chosen profile asks for.
    private func directArguments(for job: DownloadJob, folder: URL, mediaURL: URL) -> [String] {
        var args = baseArguments(for: job, folder: folder)
        switch job.profile {
        case .audioM4A:
            args += ["--extract-audio", "--audio-format", "m4a"]
        case .appleMP4, .maxMP4:
            args += ["--remux-video", "mp4"]
        case .originalMKV:
            args += ["--remux-video", "mkv"]
        }
        args += ["-o", XService.outputName(title: job.video.title, id: job.video.id, profile: job.profile)]
        args += turboArguments(for: job)
        args += ["--", mediaURL.absoluteString]
        return args
    }

    private func arguments(for job: DownloadJob, folder: URL, formatOverride: String? = nil) -> [String] {
        var args = baseArguments(for: job, folder: folder)

        // Height only exists on video streams. Audio-only streams report none, so a
        // height cap on `ba` matches nothing and makes yt-dlp fail the whole request.
        let height = job.quality.rawValue > 0 ? "[height<=\(job.quality.rawValue)]" : ""
        let format: String
        if let formatOverride {
            format = formatOverride
        } else {
        switch job.profile {
        case .audioM4A:
            format = "ba[ext=m4a]/ba/b"
            args += ["-f", format, "--extract-audio", "--audio-format", "m4a"]
        case .appleMP4:
            // Some sites (X) label the video codec but never the audio codec, so the
            // exact H.264 + AAC pair finds nothing there. Keep it first for YouTube,
            // then accept the same H.264 video with whatever audio stream exists,
            // then fall back to a progressive MP4.
            format = "bv[vcodec^=avc1]\(height)+ba[acodec^=mp4a]/bv[vcodec^=avc1]\(height)+ba/b[ext=mp4]\(height)/b\(height)"
            args += ["--merge-output-format", "mp4", "--remux-video", "mp4", "-f", format]
        case .maxMP4:
            format = "bv\(height)+ba/b\(height)"
            args += ["--merge-output-format", "mp4", "--remux-video", "mp4", "-f", format]
        case .originalMKV:
            format = "bv\(height)+ba/b\(height)"
            args += ["--merge-output-format", "mkv", "--remux-video", "mkv", "-f", format]
        }
        }

        // Only YouTube reliably exposes height; other sites would print "NAp".
        let heightTemplate = (job.profile.isAudio || job.video.resolvedPlatform != .youtube)
            ? "" : " [%(height)sp]"
        let template = "%(title).160B [%(id)s]\(heightTemplate) [\(job.profile.name)].%(ext)s"
        args += ["-o", template]
        args += turboArguments(for: job)
        args += ["--", job.video.resolvedURL.absoluteString]
        return args
    }
}

actor UpdateEmitter {
    private let send: @Sendable (DownloadJob.State, Double?, String?, String?) -> Void
    private let platform: Platform?
    /// The localized sentence shown to the user for the last `ERROR:` line.
    private(set) var lastError: String?
    /// The raw `ERROR:` line from yt-dlp, kept for retry/fallback decisions.
    private(set) var lastRawError: String?
    /// Language-neutral kind classified from the raw `ERROR:` line.
    private(set) var lastFailureKind: FailureKind?
    private(set) var finalPath: String?
    private var lastPercent = -1.0
    private var lastStage = ""

    init(send: @escaping @Sendable (DownloadJob.State, Double?, String?, String?) -> Void, platform: Platform? = nil) {
        self.send = send
        self.platform = platform
    }

    func handle(line raw: String) async {
        let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if line.hasPrefix("YTMAXPROGRESS|") {
            let parts = line.split(separator: "|", omittingEmptySubsequences: false)
            guard parts.count >= 6 else { return }
            let downloaded = Double(parts[1]) ?? 0
            let total = Double(parts[2]) ?? Double(parts[3])
            let speed = Double(parts[4])
            var fraction = 0.0
            if let total, total > 0 { fraction = min(1, downloaded / total) }
            let percent = (fraction * 1000).rounded() / 10
            guard percent != lastPercent else { return }
            lastPercent = percent
            let detail = UpdateEmitter.detail(downloaded: downloaded, total: total, speed: speed)
            send(.downloading, fraction, detail, nil)
            return
        }
        if line.hasPrefix("YTMAXFILE:") {
            finalPath = String(line.dropFirst("YTMAXFILE:".count))
            return
        }
        if line.hasPrefix("[Merger]") || line.hasPrefix("[VideoRemuxer]") || line.hasPrefix("[FixupM4a]")
            || line.hasPrefix("[ExtractAudio]") || line.hasPrefix("[Metadata]") {
            if lastStage != "processing" {
                lastStage = "processing"
                send(.processing, nil, Localization.shared.t(.statusProcessing), nil)
            }
            return
        }
        if line.hasPrefix("ERROR:") {
            lastRawError = line
            lastFailureKind = Metadata.failureKind(for: line, platform: platform)
            lastError = Metadata.processMessage(line, platform: platform)
        }
    }

    static func size(_ bytes: Double) -> String {
        let loc = Localization.shared
        if bytes >= 1_048_576 {
            return String(format: "%.1f ", bytes / 1_048_576) + loc.t(.unitMB)
        }
        return String(format: "%.0f ", bytes / 1024) + loc.t(.unitKB)
    }

    static func detail(downloaded: Double, total: Double?, speed: Double?) -> String {
        let loc = Localization.shared
        var text = loc.format(.statusProgressNoTotal, size(downloaded))
        if let total, total > 0 {
            text = loc.format(.statusProgressWithTotal, size(downloaded), size(total))
        }
        if let speed, speed > 0 {
            text += " · " + loc.format(.statusBytesSpeed, size(speed))
        }
        return text
    }
}
