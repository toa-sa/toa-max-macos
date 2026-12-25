import Foundation

struct TikTokPost: Sendable {
    let id: String
    let author: String
    let title: String
    let duration: Int
    let viewCount: Int?
    let cover: URL?
    let images: [URL]
    let isPhotoAlbum: Bool
    let canonicalURL: URL
}

enum TikTokError: LocalizedError {
    case challenge
    case unavailable(String)
    case noMedia

    var errorDescription: String? {
        switch self {
        case .challenge:
            "تيك توك عرض تحققًا — أعد المحاولة بعد دقيقة."
        case .unavailable(let message):
            message
        case .noMedia:
            "لم نجد صورًا في منشور تيك توك هذا."
        }
    }
}

/// TikTok ships the post payload inside the `__UNIVERSAL_DATA_FOR_REHYDRATION__`
/// script tag on the `/video/<ID>` page (photo posts included). When TikTok answers
/// with a challenge page instead, yt-dlp fetches the page as a transport fallback.
enum TikTokService {
    private static let safariUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Safari/605.1.15"
    private static let rehydrationID = "id=\"__UNIVERSAL_DATA_FOR_REHYDRATION__\""
    private static let scriptClose = "</script>"

    // MARK: - Pure parsing

    /// Finds the rehydration `<script>` tag and parses its JSON body. Only the
    /// `id` attribute is required inside a `<script …>` opening tag: attribute
    /// order and extra attributes (nonce, type, data-…) are tolerated. Every
    /// occurrence of the id is tried, so a stray mention in inline JavaScript
    /// does not hide the real tag.
    static func parseRehydration(_ html: String) -> TikTokPost? {
        var searchStart = html.startIndex
        while let marker = html.range(of: rehydrationID, range: searchStart..<html.endIndex) {
            searchStart = marker.upperBound
            // The `<script` opening tag must still be open where the id appears.
            guard let open = html[..<marker.lowerBound].range(of: "<script", options: .backwards),
                  !html[open.upperBound..<marker.lowerBound].contains(">") else { continue }
            guard let tagEnd = html[marker.upperBound...].firstIndex(of: ">") else { continue }
            let bodyStart = html.index(after: tagEnd)
            guard let close = html[bodyStart...].range(of: scriptClose) else { continue }
            let jsonText = String(html[bodyStart..<close.lowerBound])
            if let post = parseRehydration(jsonText: jsonText) { return post }
        }
        return nil
    }

    private static func parseRehydration(jsonText: String) -> TikTokPost? {
        guard let data = jsonText.data(using: .utf8),
              let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let scope = root["__DEFAULT_SCOPE__"] as? [String: Any],
              let detail = scope["webapp.video-detail"] as? [String: Any],
              let itemInfo = detail["itemInfo"] as? [String: Any],
              let item = itemInfo["itemStruct"] as? [String: Any] else { return nil }
        guard let id = nonEmpty(item["id"] as? String) else { return nil }

        let authorDict = item["author"] as? [String: Any] ?? [:]
        let author = nonEmpty(authorDict["uniqueId"] as? String)
            ?? nonEmpty(authorDict["nickname"] as? String)
            ?? "TikTok"

        let desc = (item["desc"] as? String) ?? ""
        let firstLine = desc
            .split(whereSeparator: \.isNewline)
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let title = firstLine.isEmpty ? author : firstLine

        let video = item["video"] as? [String: Any] ?? [:]
        let duration = (video["duration"] as? NSNumber)?.intValue ?? 0
        let originCover = nonEmpty(video["originCover"] as? String).flatMap(URL.init(string:))

        let imagePost = item["imagePost"] as? [String: Any]
        let rawImages = imagePost?["images"] as? [[String: Any]] ?? []
        let images: [URL] = rawImages.compactMap { raw in
            guard let imageURL = raw["imageURL"] as? [String: Any],
                  let list = imageURL["urlList"] as? [String],
                  let first = list.first else { return nil }
            return URL(string: first)
        }
        let isPhotoAlbum = imagePost != nil

        let stats = item["stats"] as? [String: Any] ?? [:]
        let viewCount = (stats["playCount"] as? NSNumber)?.intValue

        let kind = isPhotoAlbum ? "photo" : "video"
        let safeAuthor = author.addingPercentEncoding(
            withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "._-"))
        ) ?? "_"
        guard let canonical = URL(string: "https://www.tiktok.com/@\(safeAuthor)/\(kind)/\(id)") else {
            return nil
        }

        return TikTokPost(
            id: id,
            author: author,
            title: title,
            duration: duration,
            viewCount: viewCount,
            cover: originCover ?? images.first,
            images: images,
            isPhotoAlbum: isPhotoAlbum,
            canonicalURL: canonical
        )
    }

    static func imageURLs(from post: TikTokPost) -> [URL] {
        post.images
    }

    // MARK: - Network

    /// Follows a short share link (vm./vt./t/) to the canonical post URL.
    static func resolveShortLink(_ url: URL) async -> URL? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue(safariUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        guard let (_, response) = try? await URLSession.shared.data(for: request),
              let finalURL = response.url,
              tiktokPostLocation(from: finalURL) != nil else { return nil }
        return finalURL
    }

    static func fetch(link: ParsedLink) async throws -> TikTokPost {
        let location: PostLocation
        if link.needsResolution {
            guard let resolved = await resolveShortLink(link.url),
                  let parsed = tiktokPostLocation(from: resolved) else {
                throw TikTokError.unavailable(
                    "تعذّر فتح رابط تيك توك المختصر. افتح الرابط في المتصفح وانسخ رابط المنشور كاملًا ثم أعد المحاولة."
                )
            }
            location = parsed
        } else if let parsed = tiktokPostLocation(from: link.url) {
            location = parsed
        } else {
            throw TikTokError.unavailable(
                "رابط تيك توك غير مدعوم. الصق رابط منشور فيديو أو صور."
            )
        }

        // Always fetch the `/video/` path: TikTok serves the rehydration payload
        // there even for photo posts, while `/photo/` carries neither `imagePost`
        // nor `webapp.video-detail`.
        guard let fetchURL = URL(string: "https://www.tiktok.com/\(location.user)/video/\(location.id)") else {
            throw TikTokError.unavailable("رابط تيك توك غير صالح.")
        }

        if let post = try await fetchNative(fetchURL) {
            return post
        }
        if let post = await fetchViaYTDLP(fetchURL, id: location.id) {
            return post
        }
        throw TikTokError.challenge
    }

    private static func fetchNative(_ url: URL) async throws -> TikTokPost? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        request.setValue(safariUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else {
            return nil
        }
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 404 {
                throw TikTokError.unavailable("المنشور غير موجود في تيك توك أو أنه محذوف.")
            }
            if http.statusCode >= 400 { return nil }
        }
        guard let html = String(data: data, encoding: .utf8) else { return nil }
        return parseRehydration(html)
    }

    private static func fetchViaYTDLP(_ url: URL, id: String) async -> TikTokPost? {
        guard let ytdlp = Tools.find("yt-dlp") else { return nil }
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("toamax-tiktok-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            return nil
        }
        defer { try? FileManager.default.removeItem(at: dir) }

        // The working directory must be the temp dir: a Finder-launched app starts
        // with CWD `/`, where `--write-pages` fails with EROFS.
        let args = [
            "--ignore-config", "--no-playlist", "--no-warnings",
            "--ignore-no-formats-error", "--dump-single-json", "--write-pages",
            "--", url.absoluteString,
        ]
        _ = try? await ProcessRunner.run(ytdlp, args, timeout: 60, directory: dir)
        return parseYTDLPDump(in: dir, id: id)
    }

    private static func parseYTDLPDump(in dir: URL, id: String) -> TikTokPost? {
        let preferred = dir.appendingPathComponent("\(id).page")
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        let dumps = files.filter { ["page", "dump"].contains($0.pathExtension.lowercased()) }
        let ordered: [URL] = {
            if FileManager.default.fileExists(atPath: preferred.path) {
                return [preferred] + dumps.filter { $0 != preferred }
            }
            // yt-dlp names page dumps `<id>_<md5>_<url>.dump`; prefer the one matching the post.
            return dumps.sorted { a, b in
                let aMatch = a.lastPathComponent.hasPrefix(id)
                let bMatch = b.lastPathComponent.hasPrefix(id)
                if aMatch != bMatch { return aMatch }
                return a.lastPathComponent < b.lastPathComponent
            }
        }()
        for file in ordered {
            guard let data = try? Data(contentsOf: file),
                  let html = String(data: data, encoding: .utf8),
                  let post = parseRehydration(html) else { continue }
            return post
        }
        return nil
    }

    // MARK: - File naming (used by the album downloader)

    static func albumFolderName(title: String, id: String) -> String {
        "\(sanitizeTitle(title)) [\(id)] [TikTok]"
    }

    /// 1-based index → "01.jpg". Unknown extensions fall back to jpg.
    static func imageFileName(index: Int, ext: String) -> String {
        let raw = ext
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))
        let allowed: Set<String> = ["jpg", "jpeg", "png", "webp", "heic", "avif"]
        let suffix = allowed.contains(raw) ? raw : "jpg"
        return String(format: "%02d.%@", max(1, index), suffix)
    }

    /// Mirrors `XService.outputName` but for filesystem names only (the album
    /// folder never goes through a yt-dlp template): no `/ : { }`, no newlines,
    /// `%` kept as-is, base capped at 100 chars.
    private static func sanitizeTitle(_ title: String) -> String {
        var base = title
            .components(separatedBy: .newlines)
            .joined(separator: " ")
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: "\\", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "{", with: "")
            .replacingOccurrences(of: "}", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if base.isEmpty { base = "TikTok" }
        if base.count > 100 { base = String(base.prefix(100)) }
        return base
    }

    // MARK: - Helpers

    private struct PostLocation {
        let user: String
        let id: String
    }

    private static func tiktokPostLocation(from url: URL) -> PostLocation? {
        guard let host = URLComponents(url: url, resolvingAgainstBaseURL: false)?.host?.lowercased(),
              let parsed = LinkParser.tiktokVideoOrPhotoID(host: host, path: url.path) else { return nil }
        return PostLocation(user: parsed.user, id: parsed.id)
    }

    private static func nonEmpty(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed
    }
}
