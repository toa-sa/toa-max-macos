import Foundation
import Observation
import AppKit

enum MediaProfile: String, CaseIterable, Identifiable, Codable {
    case originalMKV, appleMP4, maxMP4, audioM4A

    var id: String { rawValue }

    var name: String {
        switch self {
        case .originalMKV: "Original-MKV"
        case .appleMP4: "Apple-MP4"
        case .maxMP4: "Max-MP4"
        case .audioM4A: "Audio-M4A"
        }
    }

    var symbol: String {
        switch self {
        case .originalMKV: "film.stack"
        case .appleMP4: "play.rectangle"
        case .maxMP4: "sparkles.tv"
        case .audioM4A: "waveform"
        }
    }

    var isAudio: Bool { self == .audioM4A }
}

enum QualityCap: Int, CaseIterable, Identifiable, Codable {
    case maximum = 0, k4320 = 4320, k2160 = 2160, k1440 = 1440
    case k1080 = 1080, k720 = 720, k480 = 480, k360 = 360

    var id: Int { rawValue }
}

enum DownloadSpeed: Int, CaseIterable, Identifiable, Codable {
    case balanced = 4, fast = 8, turbo = 16
    var id: Int { rawValue }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case system, light, charcoal
    var id: String { rawValue }
}

enum Platform: String, Codable, Sendable, CaseIterable {
    case youtube, x, facebook, instagram, tiktok

    var title: String {
        switch self {
        case .youtube: "YouTube"
        case .x: "X"
        case .facebook: "Facebook"
        case .instagram: "Instagram"
        case .tiktok: "TikTok"
        }
    }

    var short: String {
        switch self {
        case .youtube: "YT"
        case .x: "X"
        case .facebook: "FB"
        case .instagram: "IG"
        case .tiktok: "TT"
        }
    }

    var tint: String {
        switch self {
        case .youtube: "red"
        case .x: "primary"
        case .facebook: "blue"
        case .instagram: "purple"
        case .tiktok: "tiktok"
        }
    }
}

struct VideoInfo: Identifiable, Equatable, Sendable, Codable {
    let id: String
    let title: String
    let channel: String
    let duration: Int
    let thumbnail: URL?
    let viewCount: Int?
    let heights: [Int]
    var pageURL: URL?
    var platform: Platform?
    var imageCount: Int? = nil

    var resolvedPlatform: Platform { platform ?? .youtube }

    var resolvedURL: URL {
        pageURL ?? URL(string: "https://www.youtube.com/watch?v=\(id)")!
    }
}

struct DownloadJob: Identifiable, Equatable, Sendable, Codable {
    enum State: Equatable, Sendable, Codable {
        case queued, preparing, downloading, processing, finished, failed(String), cancelled
    }
    var id = UUID()
    var video: VideoInfo
    var profile: MediaProfile
    var quality: QualityCap
    var speed: DownloadSpeed
    var state: State = .queued
    var progress: Double = 0
    var detail: String = ""
    var outputPath: String?
    var startedAt = Date()
    var finishedAt: Date?
    var isGallery: Bool? = nil
    var mediaCount: Int? = nil
    var doneCount: Int? = nil
    /// Language-neutral failure reason for new failures (optional for old history).
    var failureKind: FailureKind? = nil
    /// Raw yt-dlp stderr line for a new failure (optional; shown only as technical detail).
    var technicalDetail: String? = nil

    init(
        id: UUID = UUID(),
        video: VideoInfo,
        profile: MediaProfile,
        quality: QualityCap,
        speed: DownloadSpeed,
        state: State = .queued,
        progress: Double = 0,
        detail: String = "",
        outputPath: String? = nil,
        startedAt: Date = Date(),
        finishedAt: Date? = nil,
        isGallery: Bool? = nil,
        mediaCount: Int? = nil,
        doneCount: Int? = nil,
        failureKind: FailureKind? = nil,
        technicalDetail: String? = nil
    ) {
        self.id = id
        self.video = video
        self.profile = profile
        self.quality = quality
        self.speed = speed
        self.state = state
        self.progress = progress
        self.detail = detail
        self.outputPath = outputPath
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        let gallery = video.imageCount != nil
        self.isGallery = isGallery ?? gallery
        self.mediaCount = mediaCount ?? video.imageCount
        self.doneCount = doneCount ?? (gallery ? 0 : nil)
        self.failureKind = failureKind
        self.technicalDetail = technicalDetail
    }

    var isActive: Bool {
        switch state {
        case .queued, .preparing, .downloading, .processing: true
        default: false
        }
    }

    var isFailed: Bool {
        if case .failed = state { return true }
        return false
    }

    /// Why a failed or cancelled job stopped; nil for every other state.
    /// Gallery cancellations append the done/total count so partial albums show.
    var outcomeDetail: String? {
        switch state {
        case .failed(let message):
            return message
        case .cancelled:
            // Compatibility string only; UI rendering goes through `localizedOutcome`.
            var text = detail.isEmpty ? L10n.text(.outcomeCancelled, .english) : detail
            if isGallery == true, let done = doneCount, let total = mediaCount, total > 0 {
                text += " · \(done)/\(total)"
            }
            return text
        default:
            return nil
        }
    }

    /// Localized outcome for UI rendering. New failures render from their
    /// language-neutral `failureKind`; gallery partial failures use
    /// `loc.partial`; legacy failed jobs (no kind) show their stored detail in
    /// both languages. Finished/active jobs return nil.
    func localizedOutcome(_ loc: Localization) -> String? {
        switch state {
        case .failed(let message):
            if let kind = failureKind {
                // `.formatMismatch` is a progress-only message ("retrying…"); a
                // terminal failure renders as the generic network copy.
                return loc.failure(kind == .formatMismatch ? .network : kind)
            }
            // Only a gallery failure that actually saved some photos is partial;
            // legacy failures with no progress keep their stored reason.
            if let done = doneCount, let total = mediaCount, done > 0, total > 0 {
                return loc.partial(done: done, total: total)
            }
            if !message.isEmpty { return message }
            if !detail.isEmpty { return detail }
            return loc.failure(.network)
        case .cancelled:
            if isGallery == true, let done = doneCount, let total = mediaCount, total > 0 {
                return loc.format(.outcomeCancelledPhotos, done, total)
            }
            return loc.t(.outcomeCancelled)
        default:
            return nil
        }
    }
}

/// Remembers the folder chosen in Settings (`downloadFolderPath` in
/// `UserDefaults`). A saved folder that no longer exists is ignored.
enum DownloadFolderStore {
    static let defaultsKey = "downloadFolderPath"

    static func load(defaults: UserDefaults = .standard) -> URL? {
        guard let path = defaults.string(forKey: defaultsKey), !path.isEmpty else { return nil }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory),
              isDirectory.boolValue else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    static func save(_ url: URL, defaults: UserDefaults = .standard) {
        defaults.set(url.path, forKey: defaultsKey)
    }
}

@Observable
@MainActor
final class AppModel {
    /// Process-wide model shared by the SwiftUI app and the AppKit drop-card delegate.
    static let shared = AppModel()

    var urlText = ""
    var info: VideoInfo?
    var isInspecting = false
    var inspectError: String?
    var inspectFailureKind: FailureKind? = nil
    var profile: MediaProfile = .originalMKV {
        didSet { defaults.set(profile.rawValue, forKey: "defaultProfile") }
    }
    var quality: QualityCap = .maximum {
        didSet { defaults.set(quality.rawValue, forKey: "defaultQuality") }
    }
    var speed: DownloadSpeed = .fast {
        didSet { defaults.set(speed.rawValue, forKey: "defaultSpeed") }
    }
    var jobs: [DownloadJob] = []
    var toolsReady = false
    var toolsDetail = Localization.shared.t(.statusCheckingTools)
    var downloadFolder: URL
    var toast: String?
    var showPalette = false
    var inspectorVisible = true
    var selectedJobID: UUID?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let usesHistory: Bool
    /// Test seam: replaces the real download runner when set.
    @ObservationIgnored private let jobLauncher: ((DownloadJob) -> Void)?
    @ObservationIgnored private var active: [UUID: DownloadRunner] = [:]
    @ObservationIgnored private var history: [DownloadJob] = []

    init(
        defaults: UserDefaults = .standard,
        usesHistory: Bool = true,
        jobLauncher: ((DownloadJob) -> Void)? = nil
    ) {
        self.defaults = defaults
        self.usesHistory = usesHistory
        self.jobLauncher = jobLauncher
        let movies = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Movies")
        downloadFolder = DownloadFolderStore.load(defaults: defaults)
            ?? movies.appendingPathComponent("YouTube Downloads", isDirectory: true)
        if let raw = defaults.string(forKey: "defaultProfile"), let saved = MediaProfile(rawValue: raw) {
            profile = saved
        }
        if let raw = defaults.object(forKey: "defaultQuality") as? Int, let saved = QualityCap(rawValue: raw) {
            quality = saved
        }
        if let raw = defaults.object(forKey: "defaultSpeed") as? Int, let saved = DownloadSpeed(rawValue: raw) {
            speed = saved
        }
        loadHistory()
    }

    var activeJobs: [DownloadJob] { jobs.filter(\.isActive) }
    var finishedJobs: [DownloadJob] {
        jobs.filter { !$0.isActive }.sorted { ($0.finishedAt ?? $0.startedAt) > ($1.finishedAt ?? $1.startedAt) }
    }

    func start() async {
        if selectedJobID == nil, let first = jobs.first {
            selectedJobID = first.id
        }
        await checkTools()
        try? FileManager.default.createDirectory(at: downloadFolder, withIntermediateDirectories: true)
        let args = Array(CommandLine.arguments.dropFirst())
        if let arg = args.first(where: { $0.hasPrefix("https://") }) {
            try? await Task.sleep(for: .milliseconds(800))
            urlText = arg
            await inspect()
            if args.contains("--download"), info != nil {
                enqueue()
            }
        }
    }

    func checkTools() async {
        let report = await Tools.report()
        toolsReady = report.ready
        toolsDetail = report.text
        if !report.ready { toast = report.text }
    }

    /// Called when the interface language changes: drops transient text rendered
    /// in the previous language and closes the palette so nothing stale remains.
    func languageChanged() {
        inspectError = nil
        inspectFailureKind = nil
        showPalette = false
    }

    // MARK: - Inspecting

    func inspect() async {
        let link: ParsedLink
        do {
            link = try LinkParser.parse(urlText)
        } catch {
            info = nil
            setInspectFailure(error, platform: nil)
            return
        }
        isInspecting = true
        inspectError = nil
        inspectFailureKind = nil
        defer { isInspecting = false }
        do {
            let result = try await Metadata.fetch(link: link)
            info = result
            if !result.heights.isEmpty, quality != .maximum, !result.heights.contains(quality.rawValue) {
                // keep the user's choice; the menu disables unavailable caps
            }
        } catch {
            info = nil
            setInspectFailure(error, platform: link.platform)
        }
    }

    /// Records an inspect failure. The neutral kind is only set when the error
    /// has no specific localized copy; otherwise `inspectError` carries it.
    func setInspectFailure(_ error: Error, platform: Platform?) {
        inspectFailureKind = FailureClassification.kind(of: error, platform: platform)
        inspectError = (error as? LocalizedError)?.errorDescription
            ?? (error as NSError?)?.localizedDescription
            ?? LinkError.invalid.errorDescription
    }

    /// Selects a job for the inspector and clears any pending inspected link so
    /// the inspector shows the selected job.
    func select(_ job: DownloadJob) {
        selectedJobID = job.id
        inspectorVisible = true
        info = nil
    }

    func pasteFromClipboard() {
        guard let text = NSPasteboard.general.string(forType: .string) else { return }
        urlText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        Task { await inspect() }
    }

    // MARK: - Downloads

    func enqueue() {
        guard let info else { return }
        let id = enqueue(video: info, profile: profile, quality: quality, speed: speed)
        selectedJobID = id
        self.info = nil
    }

    /// Inserts a job at the top of the queue and starts it without touching the
    /// Shelf's selection/inspection state. Used by both `enqueue()` and the drop card.
    @discardableResult
    func enqueue(video: VideoInfo, profile: MediaProfile, quality: QualityCap?, speed: DownloadSpeed?) -> UUID {
        let job = DownloadJob(
            video: video,
            profile: profile,
            quality: quality ?? self.quality,
            speed: speed ?? self.speed
        )
        jobs.insert(job, at: 0)
        start(job)
        return job.id
    }

    func retry(_ job: DownloadJob) {
        var copy = job
        copy.id = UUID()
        copy.state = .queued
        copy.progress = 0
        copy.detail = ""
        copy.outputPath = nil
        copy.doneCount = copy.isGallery == true ? 0 : nil
        copy.failureKind = nil
        copy.technicalDetail = nil
        copy.startedAt = Date()
        copy.finishedAt = nil
        jobs.insert(copy, at: 0)
        start(copy)
    }

    private func start(_ job: DownloadJob) {
        if let jobLauncher {
            jobLauncher(job)
            return
        }
        let runner = DownloadRunner(job: job, folder: downloadFolder) { [weak self] update in
            Task { @MainActor in self?.apply(update) }
        }
        active[job.id] = runner
        runner.start()
    }

    private func apply(_ update: DownloadUpdate) {
        guard let idx = jobs.firstIndex(where: { $0.id == update.id }) else { return }
        jobs[idx].state = update.state
        if let p = update.progress { jobs[idx].progress = p }
        if let d = update.detail { jobs[idx].detail = d }
        if let path = update.outputPath { jobs[idx].outputPath = path }
        if let done = update.doneCount { jobs[idx].doneCount = done }
        if let kind = update.failureKind { jobs[idx].failureKind = kind }
        if let tech = update.technicalDetail { jobs[idx].technicalDetail = tech }

        if !jobs[idx].isActive {
            jobs[idx].finishedAt = Date()
            active[jobs[idx].id] = nil
            history.removeAll { $0.id == jobs[idx].id }
            history.insert(jobs[idx], at: 0)
            saveHistory()
        }
        updateDock()
    }

    /// Dock badge shows the leading active download percentage.
    private func updateDock() {
        let leading = jobs.first(where: \.isActive)
        if let leading {
            NSApp.dockTile.badgeLabel = "\(Int(leading.progress * 100))%"
        } else {
            NSApp.dockTile.badgeLabel = nil
        }
    }

    func openFolder() {
        NSWorkspace.shared.open(downloadFolder)
    }

    var selectedJob: DownloadJob? {
        guard let id = selectedJobID else { return nil }
        return jobs.first { $0.id == id }
    }

    func remove(_ job: DownloadJob) {
        jobs.removeAll { $0.id == job.id }
        history.removeAll { $0.id == job.id }
        if selectedJobID == job.id { selectedJobID = nil }
        saveHistory()
        updateDock()
    }

    /// Moves the finished file to the Trash, then drops the row.
    func trash(_ job: DownloadJob) {
        if let path = job.outputPath, FileManager.default.fileExists(atPath: path) {
            try? FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)
        }
        remove(job)
    }

    func retrySelected() {
        if let id = selectedJobID, let job = jobs.first(where: { $0.id == id }), !job.isActive {
            retry(job)
        } else if let failed = jobs.first(where: { job in
            if case .failed = job.state { return true } else { return false }
        }) {
            retry(failed)
        }
    }

    func cancel(_ job: DownloadJob) {
        active[job.id]?.cancel()
    }

    func reveal(_ job: DownloadJob) {
        let target = job.outputPath.map { URL(fileURLWithPath: $0) } ?? downloadFolder
        NSWorkspace.shared.activateFileViewerSelecting([target])
    }

    func open(_ job: DownloadJob) {
        guard let path = job.outputPath else { return }
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }

    func clearFinished() {
        jobs.removeAll { !$0.isActive }
        history = jobs
        saveHistory()
    }

    func changeFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = Localization.shared.t(.actionChoose)
        panel.directoryURL = downloadFolder
        if panel.runModal() == .OK, let url = panel.url {
            downloadFolder = url
            DownloadFolderStore.save(url)
        }
    }

    // MARK: - History (only paths & titles, no network)

    private var historyURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = support.appendingPathComponent("YouTubeMax", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("history.json")
    }

    private func saveHistory() {
        guard usesHistory else { return }
        let keep = Array(history.prefix(80))
        guard let data = try? JSONEncoder().encode(keep) else { return }
        try? data.write(to: historyURL, options: .atomic)
    }

    private func loadHistory() {
        guard usesHistory else { return }
        guard let data = try? Data(contentsOf: historyURL),
              let saved = try? JSONDecoder().decode([DownloadJob].self, from: data) else { return }
        history = saved
        jobs = saved
    }
}

struct ParsedLink: Sendable {
    let platform: Platform
    let url: URL
    let id: String
    var isPhotoPost: Bool = false
    var needsResolution: Bool = false

    /// Instagram only serves media to a logged-in session, so the app passes the
    /// user's own browser cookies to yt-dlp. Nothing is stored or sent anywhere else.
    var usesBrowserCookies: Bool { platform == .instagram }
}

enum LinkError: LocalizedError {
    case invalid
    case unsupportedPlatform(String)
    case loginRequired(Platform)

    var errorDescription: String? {
        let loc = Localization.shared
        switch self {
        case .invalid:
            return loc.t(.errorInvalidLink)
        case .unsupportedPlatform(let name):
            return loc.format(.errorUnsupportedPlatform, name)
        case .loginRequired(let platform):
            return loc.format(.errorLoginRequired, platform.title)
        }
    }
}

enum LinkParser {
    /// First whitespace-delimited token in arbitrary text that contains `http://`
    /// or `https://`, trimmed of surrounding prose punctuation.
    static func firstURL(in text: String) -> String? {
        for token in text.split(whereSeparator: { $0.isWhitespace }) {
            let https = token.range(of: "https://")
            let http = token.range(of: "http://")
            let start = [https?.lowerBound, http?.lowerBound].compactMap { $0 }.min()
            guard let start else { continue }
            var candidate = String(token[start...])
            let trailing = CharacterSet(charactersIn: ")]}>,.!?;:،؛\"'")
            while let last = candidate.unicodeScalars.last, trailing.contains(last) {
                candidate.removeLast()
            }
            if !candidate.isEmpty { return candidate }
        }
        return nil
    }

    static func parse(_ raw: String) throws -> ParsedLink {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.hasPrefix("https://"), !text.contains(" "), !text.contains("\\"),
              let comps = URLComponents(string: text),
              let host = comps.host?.lowercased() else { throw LinkError.invalid }

        if isYouTube(host) {
            guard let id = youtubeID(host: host, comps: comps) else { throw LinkError.invalid }
            let url = URL(string: "https://www.youtube.com/watch?v=\(id)")!
            return ParsedLink(platform: .youtube, url: url, id: id)
        }

        if isX(host) {
            let parts = comps.path.split(separator: "/").map(String.init)
            guard parts.count >= 3, parts[1] == "status",
                  let rawID = parts.last, rawID.allSatisfy(\.isNumber), rawID.count >= 10 else {
                throw LinkError.invalid
            }
            let clean = "https://x.com/\(parts[0])/status/\(rawID)"
            guard let url = URL(string: clean) else { throw LinkError.invalid }
            return ParsedLink(platform: .x, url: url, id: rawID)
        }

        if isFacebook(host) {
            guard let url = facebookURL(host: host, comps: comps, path: comps.path) else {
                throw LinkError.invalid
            }
            return ParsedLink(platform: .facebook, url: url, id: facebookID(url) ?? url.absoluteString)
        }

        if isInstagram(host) {
            guard let url = instagramURL(comps: comps, path: comps.path) else {
                throw LinkError.invalid
            }
            let code = url.path.split(separator: "/").last.map(String.init) ?? url.absoluteString
            return ParsedLink(platform: .instagram, url: url, id: code)
        }

        if isTikTok(host) {
            let parts = comps.path.split(separator: "/").map(String.init)

            // Short share links (vm./vt. codes and tiktok.com/t/CODE) are resolved by yt-dlp itself.
            if host == "vm.tiktok.com" || host == "vt.tiktok.com",
               parts.count == 1, isTikTokCode(parts[0]),
               let url = URL(string: "https://\(host)/\(parts[0])/") {
                return ParsedLink(platform: .tiktok, url: url, id: parts[0], needsResolution: true)
            }
            if parts.count == 2, parts[0] == "t", isTikTokCode(parts[1]),
               let url = URL(string: "https://\(host)/t/\(parts[1])/") {
                return ParsedLink(platform: .tiktok, url: url, id: parts[1], needsResolution: true)
            }
            if let video = tiktokVideoOrPhotoID(host: host, path: comps.path),
               let url = URL(string: "https://www.tiktok.com/\(video.user)/\(video.kind)/\(video.id)") {
                return ParsedLink(platform: .tiktok, url: url, id: video.id,
                                  isPhotoPost: video.kind == "photo")
            }
            if parts.count == 3, parts[0] == "share", parts[1] == "video", isTikTokID(parts[2]),
               let url = URL(string: "https://www.tiktok.com/@_/video/\(parts[2])") {
                return ParsedLink(platform: .tiktok, url: url, id: parts[2])
            }
            throw LinkError.invalid
        }

        throw LinkError.invalid
    }

    private static func isYouTube(_ host: String) -> Bool {
        ["youtu.be", "youtube.com", "www.youtube.com", "m.youtube.com",
         "music.youtube.com", "youtube-nocookie.com", "www.youtube-nocookie.com"].contains(host)
    }

    private static func youtubeID(host: String, comps: URLComponents) -> String? {
        var candidate: String?
        if host == "youtu.be" {
            candidate = comps.path.split(separator: "/").first.map(String.init)
        } else if comps.path == "/watch" {
            candidate = comps.queryItems?.first(where: { $0.name == "v" })?.value
        } else {
            let parts = comps.path.split(separator: "/").map(String.init)
            if parts.count >= 2, ["shorts", "live", "embed", "v"].contains(parts[0]) { candidate = parts[1] }
        }
        guard let id = candidate, id.count == 11,
              id.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }) else { return nil }
        return id
    }

    private static func isX(_ host: String) -> Bool {
        ["x.com", "www.x.com", "mobile.x.com", "twitter.com", "www.twitter.com", "mobile.twitter.com"].contains(host)
    }

    private static func isFacebook(_ host: String) -> Bool {
        host == "fb.watch" || host == "fb.com" || host.hasSuffix("facebook.com")
    }

    private static func isInstagram(_ host: String) -> Bool {
        host.hasSuffix("instagram.com") || host == "instagr.am"
    }

    static let tiktokHosts = [
        "tiktok.com", "www.tiktok.com", "m.tiktok.com",
        "tiktokv.com", "www.tiktokv.com", "vm.tiktok.com", "vt.tiktok.com",
    ]

    static func isTikTok(_ host: String) -> Bool {
        tiktokHosts.contains(host)
    }

    /// Parses /@user/video/<ID> and /@user/photo/<ID>; nil for every other path.
    static func tiktokVideoOrPhotoID(host: String, path: String) -> (user: String, kind: String, id: String)? {
        guard isTikTok(host) else { return nil }
        let parts = path.split(separator: "/").map(String.init)
        guard parts.count == 3, parts[0].hasPrefix("@"),
              parts[1] == "video" || parts[1] == "photo" else { return nil }
        let username = String(parts[0].dropFirst())
        guard !username.isEmpty,
              username.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" || $0 == "." }),
              isTikTokID(parts[2]) else { return nil }
        return (user: "@" + username, kind: parts[1], id: parts[2])
    }

    private static func isTikTokID(_ text: String) -> Bool {
        text.count >= 18 && text.allSatisfy(\.isNumber)
    }

    private static func isTikTokCode(_ text: String) -> Bool {
        !text.isEmpty && !text.contains(" ")
    }

    private static func isSlug(_ text: String) -> Bool {
        !text.isEmpty && text.count <= 64
            && text.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
    }

    private static func isNumericID(_ text: String) -> Bool {
        !text.isEmpty && text.count <= 32 && text.allSatisfy(\.isNumber)
    }

    private static func instagramURL(comps: URLComponents, path: String) -> URL? {
        let parts = path.split(separator: "/").map(String.init)
        // Short links (instagram.com/share/…) are resolved by yt-dlp itself.
        if parts.first == "share", parts.count >= 2, isSlug(parts[1]) {
            return URL(string: "https://www.instagram.com/share/\(parts[1])/")
        }
        if parts.first == "stories", parts.count >= 3, isSlug(parts[2]) {
            return URL(string: "https://www.instagram.com/stories/\(parts[1])/\(parts[2])/")
        }
        if parts.count >= 2, ["p", "reel", "reels", "tv"].contains(parts[0]), isSlug(parts[1]) {
            let kind = parts[0] == "reels" ? "reel" : parts[0]
            return URL(string: "https://www.instagram.com/\(kind)/\(parts[1])/")
        }
        return nil
    }

    private static func facebookURL(host: String, comps: URLComponents, path: String) -> URL? {
        let parts = path.split(separator: "/").map(String.init)

        // Short share links (facebook.com/share/v/CODE) and fb.watch codes are resolved
        // by yt-dlp itself, so keep the link as-is and drop tracking parameters.
        if host == "fb.watch" || host == "fb.com" {
            guard let code = parts.first, isSlug(code) else { return nil }
            let base = host == "fb.watch" ? "https://fb.watch/" : "https://www.facebook.com/"
            return URL(string: base + code + "/")
        }
        if parts.first == "share", parts.count >= 3, isSlug(parts[1]), isSlug(parts[2]) {
            return URL(string: "https://www.facebook.com/share/\(parts[1])/\(parts[2])/")
        }

        // Group and page permalinks both point at a single public post.
        if parts.count >= 4, parts[2] == "permalink" || parts[2] == "posts" {
            let owner = parts[0], ownerID = parts[1], postID = parts[3]
            guard (owner == "groups" || owner == "permalink"), isNumericID(ownerID), isNumericID(postID) else {
                return nil
            }
            return URL(string: "https://www.facebook.com/\(owner)/\(ownerID)/\(parts[2])/\(postID)/")
        }

        if let v = comps.queryItems?.first(where: { $0.name == "v" })?.value, isNumericID(v) {
            return URL(string: "https://www.facebook.com/watch/?v=\(v)")
        }
        if parts.first == "watch", parts.count >= 2, isNumericID(parts[1]) {
            return URL(string: "https://www.facebook.com/watch/?v=\(parts[1])")
        }
        if parts.first == "reel", parts.count >= 2, isNumericID(parts[1]) {
            return URL(string: "https://www.facebook.com/reel/\(parts[1])")
        }
        if let index = parts.firstIndex(of: "videos"), parts.count > index + 1 {
            let id = parts[index + 1]
            guard isNumericID(id) else { return nil }
            let owner = parts.first.flatMap { $0 == "videos" ? nil : $0 } ?? "watch"
            guard isSlug(owner) else { return nil }
            return URL(string: "https://www.facebook.com/\(owner)/videos/\(id)/")
        }
        // Legacy story.php?story_fbid=…&id=…
        if parts.first == "story.php" {
            let items = comps.queryItems ?? []
            guard let story = items.first(where: { $0.name == "story_fbid" })?.value, isNumericID(story) else {
                return nil
            }
            let owner = items.first(where: { $0.name == "id" })?.value
            guard let owner, isNumericID(owner) else { return nil }
            return URL(string: "https://www.facebook.com/story.php?story_fbid=\(story)&id=\(owner)")
        }
        return nil
    }

    private static func facebookID(_ url: URL) -> String? {
        let parts = url.path.split(separator: "/").map(String.init)
        if let last = parts.last, last.allSatisfy(\.isNumber) { return last }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "v" })?.value
    }
}

enum Tools {
    struct Report: Sendable { let ready: Bool; let text: String }

    static func find(_ name: String) -> String? {
        let paths = ["/opt/homebrew/bin/\(name)", "/usr/local/bin/\(name)", "/usr/bin/\(name)"]
        return paths.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    static func version(_ name: String) async -> String? {
        guard let path = find(name) else { return nil }
        guard let out = try? await ProcessRunner.run(path, ["--version"], timeout: 15) else { return nil }
        let text = out.stdout.isEmpty ? out.stderr : out.stdout
        return text.split(separator: "\n").first.map(String.init)?.trimmingCharacters(in: .whitespaces)
    }

    static func report() async -> Report {
        let loc = Localization.shared
        let required = ["yt-dlp", "ffmpeg", "ffprobe", "deno"]
        let missing = required.filter { find($0) == nil }
        if missing.isEmpty {
            return Report(ready: true, text: loc.t(.statusToolsReady))
        }
        let separator = loc.language == .arabic ? "، " : ", "
        let list = missing.joined(separator: separator)
        let install = missing.filter { $0 != "ffprobe" }.joined(separator: " ")
        return Report(ready: false, text: loc.format(.statusToolsMissing, list, install))
    }
}

extension Int {
    var videoClock: String {
        let h = self / 3600, m = (self % 3600) / 60, s = self % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
    var shortCount: String {
        switch self {
        case 1_000_000...: String(format: "%.1fM", Double(self) / 1_000_000)
        case 1_000...: String(format: "%.1fK", Double(self) / 1_000)
        default: "\(self)"
        }
    }
}

