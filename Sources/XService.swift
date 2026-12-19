import Foundation

struct XVideoVariant: Sendable {
    let url: URL
    let bitrate: Int
    let height: Int?
}

struct XPost: Sendable {
    let id: String
    let author: String
    let title: String
    let duration: Int
    let thumbnail: URL?
    let viewCount: Int?
    let variants: [XVideoVariant]

    var heights: [Int] {
        Array(Set(variants.compactMap(\.height))).sorted(by: >)
    }
}

/// X stopped answering yt-dlp's guest-token request with HTTP 403, and browser
/// cookies need Full Disk Access on macOS. The public fxtwitter endpoint returns the
/// post metadata and direct video URLs, which download from X's own CDN without
/// any login or cookie access.
enum XService {
    private static let endpoint = "https://api.fxtwitter.com/status/"

    static func fetch(tweetID: String) async throws -> XPost {
        guard let url = URL(string: endpoint + tweetID) else {
            throw EngineError.failed("رابط X غير صالح.")
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.setValue("TOA-Max-macOS", forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw EngineError.failed("تعذّر الاتصال بخدمة X. تحقق من الشبكة وحاول مرة أخرى.")
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let code = (root["code"] as? Int) ?? status
        guard status == 200, code == 200, let tweet = root["tweet"] as? [String: Any] else {
            if status == 404 || code == 404 {
                throw EngineError.failed("المنشور غير موجود في X أو أنه محذوف.")
            }
            if status == 401 || status == 403 || code == 401 || code == 403 {
                throw EngineError.failed("هذا المنشور في X غير متاح للعامة.")
            }
            throw EngineError.failed("تعذّر قراءة منشور X. تحقق من الرابط وحاول مرة أخرى.")
        }

        let id = (tweet["id"] as? String) ?? tweetID
        let authorDict = tweet["author"] as? [String: Any] ?? [:]
        let author = (authorDict["name"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let authorName = author.isEmpty
            ? ((authorDict["screen_name"] as? String) ?? "X")
            : author
        let text = (tweet["text"] as? String) ?? ""
        let media = tweet["media"] as? [String: Any] ?? [:]
        let videos = media["videos"] as? [[String: Any]] ?? []
        guard let first = videos.first else { throw EngineError.notAVideo }

        let rawVariants = first["variants"] as? [[String: Any]] ?? []
        let variants: [XVideoVariant] = rawVariants.compactMap { raw in
            guard let urlString = raw["url"] as? String,
                  let url = URL(string: urlString) else { return nil }
            let mime = (raw["content_type"] as? String) ?? ""
            let isMP4 = mime.contains("mp4")
                || url.pathExtension.lowercased() == "mp4"
                || url.absoluteString.contains("/vid/")
            guard isMP4 else { return nil }
            let bitrate = (raw["bitrate"] as? NSNumber)?.intValue ?? 0
            return XVideoVariant(url: url, bitrate: bitrate, height: height(from: url))
        }
        guard !variants.isEmpty else { throw EngineError.notAVideo }

        let durationRaw = (first["duration"] as? NSNumber)?.doubleValue ?? 0
        let duration = Int(durationRaw.rounded())
        let thumbnail = (first["thumbnail_url"] as? String).flatMap(URL.init(string:))
        let viewCount = (tweet["views"] as? NSNumber)?.intValue
        let cleanText = stripURLs(from: text)
            .split(whereSeparator: \.isNewline)
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let titleText = cleanText.isEmpty
            ? authorName
            : "\(authorName) - \(String(cleanText.prefix(72)))"

        return XPost(
            id: id,
            author: authorName,
            title: titleText,
            duration: duration,
            thumbnail: thumbnail,
            viewCount: viewCount,
            variants: variants
        )
    }

    /// Highest resolution MP4 under the selected cap, or the best available.
    static func pickVariant(from post: XPost, quality: QualityCap) -> XVideoVariant? {
        let sorted = post.variants.sorted { a, b in
            let ha = a.height ?? 0, hb = b.height ?? 0
            if ha != hb { return ha > hb }
            return a.bitrate > b.bitrate
        }
        guard quality.rawValue > 0 else { return sorted.first }
        return sorted.first { ($0.height ?? 0) > 0 && ($0.height ?? 0) <= quality.rawValue }
            ?? sorted.first
    }

    /// yt-dlp output template with the title already sanitized, so direct media
    /// downloads keep the same readable file names as the rest of the app.
    static func outputName(title: String, id: String, profile: MediaProfile) -> String {
        var base = title
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if base.count > 100 { base = String(base.prefix(100)) }
        base = base.replacingOccurrences(of: "%", with: "%%")
        return "\(base) [\(id)] [\(profile.name)].%(ext)s"
    }

    private static func height(from url: URL) -> Int? {
        for component in url.path.split(separator: "/") {
            let parts = component.split(separator: "x")
            if parts.count == 2,
               let w = Int(parts[0]), let h = Int(parts[1]),
               w > 0, h > 0 {
                return h
            }
        }
        return nil
    }

    private static func stripURLs(from text: String) -> String {
        text.replacingOccurrences(
            of: #"https?://\S+"#,
            with: "",
            options: .regularExpression
        )
    }
}
