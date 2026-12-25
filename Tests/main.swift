import Foundation

var passed = 0

func expect(_ name: String, _ cond: Bool) {
    if cond {
        passed += 1
        print("ok - \(name)")
    } else {
        print("FAIL - \(name)")
        exit(1)
    }
}

/// Runs a throwing expression and reports whether it threw `LinkError.invalid`.
func throwsInvalid(_ body: () throws -> Void) -> Bool {
    do {
        try body()
        return false
    } catch LinkError.invalid {
        return true
    } catch {
        return false
    }
}

// MARK: - TikTok

expect("tt video", try! LinkParser.parse("https://www.tiktok.com/@u/video/7722780826282298644").platform == .tiktok)
expect("tt video id", try! LinkParser.parse("https://www.tiktok.com/@u/video/7722780826282298644").id == "7722780826282298644")
expect("tt photo flag", try! LinkParser.parse("https://www.tiktok.com/@u/photo/7684712891978665249").isPhotoPost == true)
expect("tt video is not photo", try! LinkParser.parse("https://www.tiktok.com/@u/video/7722780826282298644").isPhotoPost == false)
expect("tt share form", try! LinkParser.parse("https://www.tiktok.com/share/video/7722780826282298644").platform == .tiktok)
expect("tt share canonical", try! LinkParser.parse("https://www.tiktok.com/share/video/7722780826282298644").url.absoluteString == "https://www.tiktok.com/@_/video/7722780826282298644")
expect("tt vm short", try! LinkParser.parse("https://vm.tiktok.com/ZMabc123/").needsResolution == true)
expect("tt vt short", try! LinkParser.parse("https://vt.tiktok.com/ZSabc123/").needsResolution == true)
expect("tt short strips query", try! LinkParser.parse("https://vm.tiktok.com/ZMabc123/?_r=1").url.absoluteString == "https://vm.tiktok.com/ZMabc123/")
expect("tt t short", try! LinkParser.parse("https://www.tiktok.com/t/ZMabc123/").needsResolution == true)
expect("tt mobile host", try! LinkParser.parse("https://m.tiktok.com/@u/video/7722780826282298644").platform == .tiktok)
expect("tt tiktokv host", try! LinkParser.parse("https://www.tiktokv.com/@u/video/7722780826282298644").platform == .tiktok)
expect("tt tracking stripped", try! LinkParser.parse("https://www.tiktok.com/@u/video/7722780826282298644?_r=1&_t=ZS-9&is_from_webapp=1").url.absoluteString == "https://www.tiktok.com/@u/video/7722780826282298644")
expect("tt bad id", throwsInvalid { _ = try LinkParser.parse("https://www.tiktok.com/@u/video/abc") })
expect("tt short id rejected", throwsInvalid { _ = try LinkParser.parse("https://www.tiktok.com/@u/video/12345678901234567") })
expect("tt profile rejected", throwsInvalid { _ = try LinkParser.parse("https://www.tiktok.com/@u") })
expect("tt music rejected", throwsInvalid { _ = try LinkParser.parse("https://www.tiktok.com/music/original-sound-123") })
expect("tt tag rejected", throwsInvalid { _ = try LinkParser.parse("https://www.tiktok.com/tag/foo") })
expect("tt live rejected", throwsInvalid { _ = try LinkParser.parse("https://www.tiktok.com/@u/live") })
expect("tt collection rejected", throwsInvalid { _ = try LinkParser.parse("https://www.tiktok.com/@u/collection/foo") })
expect("tt platform values", Platform.tiktok.title == "TikTok" && Platform.tiktok.short == "TT" && Platform.tiktok.tint == "tiktok")

// MARK: - TikTok service

let tiktokPhotoFixture = """
<!DOCTYPE html><html><head><title>TikTok</title></head><body>
<script id="__UNIVERSAL_DATA_FOR_REHYDRATION__" type="application/json">{"__DEFAULT_SCOPE__":{"webapp.video-detail":{"itemInfo":{"itemStruct":{"id":"7684712891978665249","desc":"#italy #dolomites\\nsecond line","author":{"uniqueId":"graci3jane","nickname":"GracieJane"},"stats":{"playCount":711700},"video":{"duration":0,"originCover":"https://example.com/cover.jpg"},"imagePost":{"images":[{"imageURL":{"urlList":["https://example.com/img1.jpg","https://example.com/img1-big.jpg"]}},{"imageURL":{"urlList":["https://example.com/img2.jpg"]}},{"imageURL":{"urlList":["https://example.com/img3.jpg"]}}]}}}}}}</script>
</body></html>
"""

let tiktokPhoto = TikTokService.parseRehydration(tiktokPhotoFixture)
expect("tt rehydration parses", tiktokPhoto != nil)
if let photo = tiktokPhoto {
    expect("tt photo album flag", photo.isPhotoAlbum == true)
    expect("tt photo image count", photo.images.count == 3)
    expect("tt photo image order", photo.images.map(\.absoluteString) == [
        "https://example.com/img1.jpg",
        "https://example.com/img2.jpg",
        "https://example.com/img3.jpg",
    ])
    expect("tt photo author", photo.author == "graci3jane")
    expect("tt photo title first line", photo.title == "#italy #dolomites")
    expect("tt photo view count", photo.viewCount == 711700)
    expect("tt photo duration", photo.duration == 0)
    expect("tt photo cover", photo.cover?.absoluteString == "https://example.com/cover.jpg")
    expect("tt photo canonical", photo.canonicalURL.absoluteString == "https://www.tiktok.com/@graci3jane/photo/7684712891978665249")
    expect("tt image URL list", TikTokService.imageURLs(from: photo).map(\.absoluteString) == photo.images.map(\.absoluteString))
}

let tiktokNoCoverFixture = tiktokPhotoFixture.replacingOccurrences(
    of: "\"video\":{\"duration\":0,\"originCover\":\"https://example.com/cover.jpg\"},",
    with: ""
)
if let photo = TikTokService.parseRehydration(tiktokNoCoverFixture) {
    expect("tt photo cover falls back to first image", photo.cover?.absoluteString == "https://example.com/img1.jpg")
} else {
    expect("tt photo without video parses", false)
}

let tiktokVideoFixture = """
<script id="__UNIVERSAL_DATA_FOR_REHYDRATION__" type="application/json">{"__DEFAULT_SCOPE__":{"webapp.video-detail":{"itemInfo":{"itemStruct":{"id":"7722780826282298644","desc":"clip title\\nmore","author":{"nickname":"nickname_only"},"stats":{"playCount":12},"video":{"duration":15,"originCover":"https://example.com/vcover.jpg"}}}}}}</script>
"""

if let video = TikTokService.parseRehydration(tiktokVideoFixture) {
    expect("tt video not album", video.isPhotoAlbum == false)
    expect("tt video no images", video.images.isEmpty)
    expect("tt video author falls back to nickname", video.author == "nickname_only")
    expect("tt video duration", video.duration == 15)
    expect("tt video title", video.title == "clip title")
    expect("tt video canonical", video.canonicalURL.absoluteString == "https://www.tiktok.com/@nickname_only/video/7722780826282298644")
} else {
    expect("tt video fixture parses", false)
}

expect("tt challenge page nil", TikTokService.parseRehydration("<html><body>verify to continue</body></html>") == nil)
expect("tt invalid json nil", TikTokService.parseRehydration("<script id=\"__UNIVERSAL_DATA_FOR_REHYDRATION__\" type=\"application/json\">{not json</script>") == nil)

// Tolerant script-tag matching: reordered / extra attributes and decoy mentions.
let reorderedScriptFixture = tiktokPhotoFixture.replacingOccurrences(
    of: "<script id=\"__UNIVERSAL_DATA_FOR_REHYDRATION__\" type=\"application/json\">",
    with: "<script type=\"application/json\" data-csp-nonce=\"abc\" id=\"__UNIVERSAL_DATA_FOR_REHYDRATION__\">"
)
let reorderedPost = TikTokService.parseRehydration(reorderedScriptFixture)
expect("tt reordered script attributes parse", reorderedPost?.images.count == 3)
expect("tt reordered script title", reorderedPost?.title == "#italy #dolomites")

let decoyFixture = "<script>var s = 'id=\"__UNIVERSAL_DATA_FOR_REHYDRATION__\"';</script>\n"
    + reorderedScriptFixture
let decoyPost = TikTokService.parseRehydration(decoyFixture)
expect("tt decoy mention before real tag parses", decoyPost?.images.count == 3)

let closedScriptFixture = "<script id=\"__UNIVERSAL_DATA_FOR_REHYDRATION__\">not json</script>\n"
    + reorderedScriptFixture
let afterBadScript = TikTokService.parseRehydration(closedScriptFixture)
expect("tt bad script before real tag parses", afterBadScript?.images.count == 3)

let hostileTitle = "a/b:c {x} 100% ..\nline2"
let albumFolder = TikTokService.albumFolderName(title: hostileTitle, id: "7684712891978665249")
expect("tt folder no slash", !albumFolder.contains("/"))
expect("tt folder no colon", !albumFolder.contains(":"))
expect("tt folder no braces", !albumFolder.contains("{") && !albumFolder.contains("}"))
expect("tt folder no newline", !albumFolder.contains("\n"))
expect("tt folder keeps single percent", albumFolder.contains("100%") && !albumFolder.contains("%%"))
expect("tt folder suffix", albumFolder.hasSuffix(" [7684712891978665249] [TikTok]"))
let longFolder = TikTokService.albumFolderName(title: String(repeating: "x", count: 300), id: "7684712891978665249")
expect("tt folder base capped", longFolder.count <= 140)

expect("tt image name 01", TikTokService.imageFileName(index: 1, ext: "jpg") == "01.jpg")
expect("tt image name 07", TikTokService.imageFileName(index: 7, ext: "jpg") == "07.jpg")
expect("tt image name 12", TikTokService.imageFileName(index: 12, ext: "jpg") == "12.jpg")
expect("tt image name normalizes ext", TikTokService.imageFileName(index: 2, ext: ".JPEG") == "02.jpeg")
expect("tt image name hostile ext", TikTokService.imageFileName(index: 3, ext: "../../x") == "03.jpg")
expect("tt image name empty ext", TikTokService.imageFileName(index: 4, ext: "") == "04.jpg")

expect("tt challenge copy", TikTokError.challenge.errorDescription == "تيك توك عرض تحققًا — أعد المحاولة بعد دقيقة.")
expect("tt unavailable copy", TikTokError.unavailable("رسالة").errorDescription == "رسالة")
expect("tt no media copy", (TikTokError.noMedia.errorDescription ?? "").isEmpty == false)

let oldHistory = #"{"id":"x","title":"t","channel":"c","duration":1,"viewCount":null,"heights":[]}"#
let decodedOld = try? JSONDecoder().decode(VideoInfo.self, from: Data(oldHistory.utf8))
expect("tt old history decodes without imageCount", decodedOld != nil && decodedOld?.imageCount == nil)

// MARK: - Gallery job (Task 4)

expect("gallery detail", DownloadRunner.galleryDetail(done: 3, total: 7) == "تم تنزيل 3 من 7 صور")
expect("gallery failure copy", DownloadRunner.galleryFailure(done: 2, total: 7) == "نُزّلت 2 من 7 صور")
expect("gallery progress", DownloadRunner.galleryProgress(done: 3, total: 4) == 0.75)
expect("gallery progress zero total", DownloadRunner.galleryProgress(done: 0, total: 0) == 0)
expect("gallery progress capped", DownloadRunner.galleryProgress(done: 5, total: 4) == 1)
expect("gallery complete", DownloadRunner.galleryComplete(done: 7, total: 7))
expect("gallery incomplete", !DownloadRunner.galleryComplete(done: 6, total: 7))
expect("gallery empty is never complete", !DownloadRunner.galleryComplete(done: 0, total: 0))

let photoVideo = VideoInfo(
    id: "7684712891978665249",
    title: "#italy #dolomites",
    channel: "graci3jane",
    duration: 0,
    thumbnail: nil,
    viewCount: 711700,
    heights: [],
    pageURL: nil,
    platform: .tiktok,
    imageCount: 7
)
let galleryJob = DownloadJob(video: photoVideo, profile: .originalMKV, quality: .maximum, speed: .fast)
expect("gallery job flagged", galleryJob.isGallery == true && galleryJob.mediaCount == 7 && galleryJob.doneCount == 0)

let plainVideo = VideoInfo(
    id: "dQw4w9WgXcQ",
    title: "clip",
    channel: "channel",
    duration: 212,
    thumbnail: nil,
    viewCount: 10,
    heights: [1080],
    pageURL: nil,
    platform: .youtube
)
let plainJob = DownloadJob(video: plainVideo, profile: .originalMKV, quality: .maximum, speed: .fast)
expect("video job not gallery", plainJob.isGallery == false && plainJob.mediaCount == nil && plainJob.doneCount == nil)

let galleryRoundTrip = try? JSONDecoder().decode(
    DownloadJob.self,
    from: JSONEncoder().encode(galleryJob)
)
expect("gallery job history round trip",
       galleryRoundTrip?.isGallery == true && galleryRoundTrip?.mediaCount == 7 && galleryRoundTrip?.doneCount == 0)

let encodedPlain = try! JSONEncoder().encode(plainJob)
if var object = try! JSONSerialization.jsonObject(with: encodedPlain) as? [String: Any] {
    object.removeValue(forKey: "isGallery")
    object.removeValue(forKey: "mediaCount")
    object.removeValue(forKey: "doneCount")
    let stripped = try! JSONSerialization.data(withJSONObject: object)
    let decodedOldJob = try? JSONDecoder().decode(DownloadJob.self, from: stripped)
    expect("old history job decodes without gallery fields",
           decodedOldJob != nil
            && decodedOldJob?.isGallery == nil
            && decodedOldJob?.mediaCount == nil
            && decodedOldJob?.doneCount == nil)
} else {
    expect("old history job fixture", false)
}

// MARK: - TikTok error classification (Task 5)

let ttChallenge = "تيك توك عرض تحققًا — أعد المحاولة بعد دقيقة."
let ttUnavailable = "هذا المنشور غير متاح أو خاص."
let ttUnsupported = "هذا الرابط غير مدعوم من تيك توك. الصق رابط منشور فيديو أو صور."
let ttGeneric = "تعذّر تنزيل منشور تيك توك. أعد المحاولة بعد قليل."

expect("tt error challenge captcha",
       Metadata.processMessage("ERROR: [TikTok] 7722780826282298644: Captcha challenge", platform: .tiktok) == ttChallenge)
expect("tt error challenge verify",
       Metadata.processMessage("ERROR: [TikTok] Verify to continue on tiktok.com", platform: .tiktok) == ttChallenge)
expect("tt error challenge login required",
       Metadata.processMessage("ERROR: login required", platform: .tiktok) == ttChallenge)
expect("tt error challenge empty media response",
       Metadata.processMessage("ERROR: empty media response", platform: .tiktok) == ttChallenge)
expect("tt error unavailable video not found",
       Metadata.processMessage("ERROR: [TikTok] 7684712891978665249: Video not found", platform: .tiktok) == ttUnavailable)
expect("tt error unavailable status 10204",
       Metadata.processMessage("ERROR: [TikTok] status code 10204", platform: .tiktok) == ttUnavailable)
expect("tt error unavailable private video",
       Metadata.processMessage("ERROR: [TikTok] This video is private", platform: .tiktok) == ttUnavailable)
expect("tt error unsupported url",
       Metadata.processMessage("ERROR: Unsupported URL: https://www.tiktok.com/@u/photo/123", platform: .tiktok) == ttUnsupported)
expect("tt error private path is generic",
       Metadata.processMessage("ERROR: unable to open output file /private" + "/var/folders/x/tmp.mp4: permission denied", platform: .tiktok) == ttGeneric)
expect("tt error ffmpeg not found is generic",
       Metadata.processMessage("ERROR: ffmpeg not found. Please install it", platform: .tiktok) == ttGeneric)
expect("tt error certificate verify is generic",
       Metadata.processMessage("ERROR: [SSL: CERTIFICATE_VERIFY_FAILED] certificate verify failed", platform: .tiktok) == ttGeneric)
expect("ig error mapping untouched",
       Metadata.processMessage("ERROR: login required", platform: .instagram).contains("إنستقرام"))
expect("generic error fallback untouched",
       Metadata.processMessage("ERROR: something broke") == "something broke")

// MARK: - Final fix wave: raw error, retry and fallback decisions

let rawFormatLine = "ERROR: [TikTok] 7722780826282298644: Requested format is not available. Use --list-formats for a list of available formats"
expect("tt mapped arabic is not a format mismatch", !DownloadRunner.isFormatMismatch(ttGeneric))
expect("tt raw format mismatch is detected", DownloadRunner.isFormatMismatch(rawFormatLine))
expect("tt raw no formats is detected", DownloadRunner.isFormatMismatch("ERROR: no video formats found"))
expect("tt raw requested format not available", DownloadRunner.isFormatMismatch("ERROR: Requested format not available"))

let emitter = UpdateEmitter(send: { _, _, _, _ in }, platform: .tiktok)
await emitter.handle(line: rawFormatLine)
let mappedAfterRaw = await emitter.lastError
let rawCarried = await emitter.lastRawError
expect("tt emitter maps error to arabic", mappedAfterRaw == ttGeneric)
expect("tt emitter carries raw error alongside mapped", rawCarried == rawFormatLine)
expect("tt retry uses raw error when mapped is arabic",
       DownloadRunner.shouldRetryWithFallback(attempt: 0, rawError: rawCarried, mappedError: mappedAfterRaw))
expect("tt retry ignores mapped arabic when raw is missing",
       !DownloadRunner.shouldRetryWithFallback(attempt: 0, rawError: nil, mappedError: ttGeneric))
expect("tt retry only once",
       !DownloadRunner.shouldRetryWithFallback(attempt: 1, rawError: rawCarried, mappedError: mappedAfterRaw))
expect("retry on plain english error still works",
       DownloadRunner.shouldRetryWithFallback(attempt: 0, rawError: nil, mappedError: "ERROR: Requested format is not available"))

let privateToolError = EngineError.tool(message: ttUnavailable, raw: "ERROR: [TikTok] 7722780826282298644: Video not found")
expect("engine tool error shows mapped message", (privateToolError as LocalizedError).errorDescription == ttUnavailable)
expect("engine tool error carries raw stderr", privateToolError.rawOutput == "ERROR: [TikTok] 7722780826282298644: Video not found")
expect("engine failed error has no raw output", EngineError.failed("x").rawOutput == nil)

expect("tt album fallback on unsupported url",
       Metadata.isTikTokAlbumFallback(rawError: "ERROR: Unsupported URL: https://www.tiktok.com/@u/photo/123"))
expect("tt album fallback on format mismatch",
       Metadata.isTikTokAlbumFallback(rawError: "ERROR: Requested format is not available"))
expect("tt album fallback on no video formats",
       Metadata.isTikTokAlbumFallback(rawError: "ERROR: no video formats found"))
expect("tt album fallback skips private video",
       !Metadata.isTikTokAlbumFallback(rawError: "ERROR: [TikTok] This video is private"))
expect("tt album fallback skips challenge",
       !Metadata.isTikTokAlbumFallback(rawError: "ERROR: [TikTok] Captcha challenge"))
expect("tt album fallback via tool error",
       Metadata.isTikTokAlbumFallback(error: EngineError.tool(message: ttUnsupported, raw: "ERROR: Unsupported URL: x"))
        && !Metadata.isTikTokAlbumFallback(error: privateToolError))
expect("tt album fallback ignores non-tool errors",
       !Metadata.isTikTokAlbumFallback(error: EngineError.failed("ERROR: Unsupported URL: x")))

// MARK: - Final fix wave: metadata decision tree (injected album/yt-dlp)

final class CallCounter: @unchecked Sendable {
    var album = 0
    var ytdlp = 0
}

func fetchOutcome(_ body: () async throws -> VideoInfo) async -> Result<VideoInfo, Error> {
    do { return .success(try await body()) } catch { return .failure(error) }
}

func failureMessage(_ result: Result<VideoInfo, Error>) -> String? {
    if case .failure(let error) = result {
        return (error as? LocalizedError)?.errorDescription
    }
    return nil
}

let ttVideoInfo = VideoInfo(
    id: "7722780826282298644",
    title: "clip",
    channel: "u",
    duration: 15,
    thumbnail: nil,
    viewCount: 12,
    heights: [1080, 720],
    pageURL: nil,
    platform: .tiktok
)
let ttAudioOnlyInfo = VideoInfo(
    id: "7722780826282298644",
    title: "clip",
    channel: "u",
    duration: 15,
    thumbnail: nil,
    viewCount: 12,
    heights: [],
    pageURL: nil,
    platform: .tiktok
)
let ttAlbumInfo = VideoInfo(
    id: "7684712891978665249",
    title: "album",
    channel: "u",
    duration: 0,
    thumbnail: nil,
    viewCount: 5,
    heights: [],
    pageURL: nil,
    platform: .tiktok,
    imageCount: 3
)
let ttVideoLink = try! LinkParser.parse("https://www.tiktok.com/@u/video/7722780826282298644")
let ttPhotoLink = try! LinkParser.parse("https://www.tiktok.com/@u/photo/7684712891978665249")

var counter = CallCounter()
let rVideo = await fetchOutcome {
    try await Metadata.fetchTikTok(link: ttVideoLink, album: {
        counter.album += 1
        return ttAlbumInfo
    }, ytdlp: {
        counter.ytdlp += 1
        return ttVideoInfo
    })
}
expect("meta video info preferred when heights exist", (try? rVideo.get()) == ttVideoInfo && counter.album == 0 && counter.ytdlp == 1)

counter = CallCounter()
let rAudioOnly = await fetchOutcome {
    try await Metadata.fetchTikTok(link: ttVideoLink, album: {
        counter.album += 1
        return ttAlbumInfo
    }, ytdlp: {
        counter.ytdlp += 1
        return ttAudioOnlyInfo
    })
}
expect("meta audio-only success tries album", (try? rAudioOnly.get()) == ttAlbumInfo && counter.album == 1 && counter.ytdlp == 1)

let rNoImages = await fetchOutcome {
    try await Metadata.fetchTikTok(link: ttVideoLink, album: {
        throw TikTokError.noMedia
    }, ytdlp: {
        return ttAudioOnlyInfo
    })
}
expect("meta audio-only success with no album keeps yt-dlp info", (try? rNoImages.get()) == ttAudioOnlyInfo)

let rChallengeOnSuccess = await fetchOutcome {
    try await Metadata.fetchTikTok(link: ttVideoLink, album: {
        throw TikTokError.challenge
    }, ytdlp: {
        return ttAudioOnlyInfo
    })
}
expect("meta audio-only success with challenge throws challenge", failureMessage(rChallengeOnSuccess) == ttChallenge)

counter = CallCounter()
let rPrivate = await fetchOutcome {
    try await Metadata.fetchTikTok(link: ttVideoLink, album: {
        counter.album += 1
        return ttAlbumInfo
    }, ytdlp: {
        counter.ytdlp += 1
        throw privateToolError
    })
}
expect("meta private video skips album and keeps mapped message",
       counter.album == 0 && failureMessage(rPrivate) == ttUnavailable)

counter = CallCounter()
let rUnsupported = await fetchOutcome {
    try await Metadata.fetchTikTok(link: ttVideoLink, album: {
        counter.album += 1
        return ttAlbumInfo
    }, ytdlp: {
        counter.ytdlp += 1
        throw EngineError.tool(message: ttUnsupported, raw: "ERROR: Unsupported URL: https://www.tiktok.com/@u/photo/123")
    })
}
expect("meta unsupported url falls back to album", (try? rUnsupported.get()) == ttAlbumInfo && counter.album == 1)

counter = CallCounter()
let rFormatFallback = await fetchOutcome {
    try await Metadata.fetchTikTok(link: ttVideoLink, album: {
        counter.album += 1
        throw TikTokError.noMedia
    }, ytdlp: {
        counter.ytdlp += 1
        throw EngineError.tool(message: ttGeneric, raw: "ERROR: Requested format is not available")
    })
}
expect("meta format mismatch tries album then rethrows yt-dlp message",
       counter.album == 1 && failureMessage(rFormatFallback) == ttGeneric)

counter = CallCounter()
let rPhotoIsVideo = await fetchOutcome {
    try await Metadata.fetchTikTok(link: ttPhotoLink, album: {
        counter.album += 1
        throw TikTokError.noMedia
    }, ytdlp: {
        counter.ytdlp += 1
        return ttVideoInfo
    })
}
expect("meta /photo/ link that is a video falls through to yt-dlp",
       (try? rPhotoIsVideo.get()) == ttVideoInfo && counter.album == 1 && counter.ytdlp == 1)

counter = CallCounter()
let rPhotoAlbum = await fetchOutcome {
    try await Metadata.fetchTikTok(link: ttPhotoLink, album: {
        counter.album += 1
        return ttAlbumInfo
    }, ytdlp: {
        counter.ytdlp += 1
        return ttVideoInfo
    })
}
expect("meta /photo/ album link never calls yt-dlp", (try? rPhotoAlbum.get()) == ttAlbumInfo && counter.ytdlp == 0)

counter = CallCounter()
let rPhotoChallenge = await fetchOutcome {
    try await Metadata.fetchTikTok(link: ttPhotoLink, album: {
        counter.album += 1
        throw TikTokError.challenge
    }, ytdlp: {
        counter.ytdlp += 1
        return ttVideoInfo
    })
}
expect("meta /photo/ challenge propagates without yt-dlp",
       failureMessage(rPhotoChallenge) == ttChallenge && counter.ytdlp == 0)

// MARK: - Final fix wave: gallery image validation

expect("image response accepts jpeg", DownloadRunner.isValidImageResponse(status: 200, contentType: "image/jpeg", byteCount: 120))
expect("image response accepts webp with params", DownloadRunner.isValidImageResponse(status: 200, contentType: "IMAGE/WEBP; charset=binary", byteCount: 120))
expect("image response rejects html", !DownloadRunner.isValidImageResponse(status: 200, contentType: "text/html", byteCount: 120))
expect("image response rejects missing content type", !DownloadRunner.isValidImageResponse(status: 200, contentType: nil, byteCount: 120))
expect("image response rejects empty body", !DownloadRunner.isValidImageResponse(status: 200, contentType: "image/jpeg", byteCount: 0))
expect("image response rejects non-2xx", !DownloadRunner.isValidImageResponse(status: 404, contentType: "image/jpeg", byteCount: 120))

// MARK: - Final fix wave: failure reasons and download folder persistence

let failedGalleryJob = DownloadJob(
    video: photoVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .failed("نُزّلت 12 من 35 صورة"),
    detail: "نُزّلت 12 من 35 صورة",
    finishedAt: Date(),
    doneCount: 12
)
expect("failed gallery job exposes reason", failedGalleryJob.outcomeDetail == "نُزّلت 12 من 35 صورة")
expect("failed job flagged", failedGalleryJob.isFailed)

let cancelledGalleryJob = DownloadJob(
    video: photoVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .cancelled,
    detail: "أُلغي التنزيل",
    finishedAt: Date(),
    doneCount: 4
)
expect("cancelled gallery row shows done of total",
       cancelledGalleryJob.outcomeDetail == "أُلغي التنزيل · 4/7")

// A cancelled job with no stored detail uses the neutral (non-Arabic) fallback;
// UI rendering goes through localizedOutcome in the current language.
let neutralCancelledJob = DownloadJob(
    video: photoVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .cancelled,
    finishedAt: Date(),
    doneCount: 4
)
expect("cancelled neutral fallback",
       neutralCancelledJob.outcomeDetail == "Download cancelled · 4/7")

let failedVideoJob = DownloadJob(
    video: plainVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .failed(ttChallenge),
    detail: "لم يكتمل",
    finishedAt: Date()
)
expect("failed video job exposes mapped reason", failedVideoJob.outcomeDetail == ttChallenge)
expect("finished job has no outcome detail", galleryJob.outcomeDetail == nil)

let folderSuiteName = "toamax-tests-folder-\(UUID().uuidString)"
let folderDefaults = UserDefaults(suiteName: folderSuiteName)!
let folderURL = FileManager.default.temporaryDirectory
    .appendingPathComponent("toamax-folder-\(UUID().uuidString)", isDirectory: true)
try! FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
DownloadFolderStore.save(folderURL, defaults: folderDefaults)
expect("download folder round trip", DownloadFolderStore.load(defaults: folderDefaults)?.path == folderURL.path)
DownloadFolderStore.save(FileManager.default.temporaryDirectory.appendingPathComponent("toamax-file-\(UUID().uuidString)"), defaults: folderDefaults)
try! Data("x".utf8).write(to: URL(fileURLWithPath: folderDefaults.string(forKey: DownloadFolderStore.defaultsKey)!))
expect("download folder must be a directory", DownloadFolderStore.load(defaults: folderDefaults) == nil)
try? FileManager.default.removeItem(at: folderURL)
folderDefaults.removePersistentDomain(forName: folderSuiteName)
expect("missing download folder ignored", DownloadFolderStore.load(defaults: folderDefaults) == nil)

// MARK: - Localization (Task 1)

extension String {
    /// True when the string contains any Arabic letter (Arabic Unicode letter blocks).
    var containsArabicLetters: Bool {
        unicodeScalars.contains { scalar in
            let v = scalar.value
            return (0x0621...0x064A).contains(v)
                || (0x0671...0x06D3).contains(v)
                || (0x06FA...0x06FF).contains(v)
                || (0x0750...0x077F).contains(v)
                || (0x08A0...0x08FF).contains(v)
                || (0xFB50...0xFDFF).contains(v)
                || (0xFE70...0xFEFF).contains(v)
        }
    }
}

let locAr = Localization(defaults: UserDefaults(suiteName: "test.loc.\(UUID())")!, preferred: ["ar-SA"])
let locEn = Localization(defaults: UserDefaults(suiteName: "test.loc.\(UUID())")!, preferred: ["en-US"])
expect("default language arabic", locAr.language == .arabic)
expect("default setting is arabic", Localization(defaults: UserDefaults(suiteName: "test.loc.default.\(UUID())")!, preferred: ["en-US"]).setting == .arabic)
expect("AppLanguage raw values", AppLanguage.allCases.map(\.rawValue) == ["system", "arabic", "english"])
locEn.setting = .english
expect("switch to english", locEn.language == .english)
expect("english copy", locEn.t(.appName) == "TOA Max" && !locEn.t(.appTagline).isEmpty)
expect("arabic copy", locAr.t(.appName) == "TOA Max" && locAr.t(.appTagline) == "تنزيل الفيديو من كل المنصات")
expect("lang system labels", L10n.text(.langSystem, .arabic) == "تلقائي (حسب لغة النظام)" && L10n.text(.langSystem, .english) == "Automatic (system language)")
expect("lang arabic labels", L10n.text(.langArabic, .arabic) == "العربية" && L10n.text(.langArabic, .english) == "Arabic")
expect("lang english labels", L10n.text(.langEnglish, .arabic) == "English" && L10n.text(.langEnglish, .english) == "English")
expect("localization table has no missing keys", L10n.missingKeys().isEmpty)
expect("every key has both languages", L10n.Key.allCases.allSatisfy { !L10n.text($0, .arabic).isEmpty && !L10n.text($0, .english).isEmpty })
expect("no arabic letters in english", L10n.Key.allCases.allSatisfy { !L10n.text($0, .english).containsArabicLetters })
expect("arabic table is mainly arabic", L10n.text(.appTagline, .arabic).containsArabicLetters)
expect("no english-only duplicate trick", L10n.text(.langEnglish, .arabic) == "English")
expect("resolve system uses first preferred only", Localization.resolve(.system, preferred: ["en-US", "ar-SA"]) == .english)
expect("resolve system first arabic wins", Localization.resolve(.system, preferred: ["ar-SA", "en-US"]) == .arabic)
expect("language picker order arabic english system", AppLanguage.pickerOrder == [.arabic, .english, .system])
expect("language allCases order unchanged", AppLanguage.allCases == [.system, .arabic, .english])
expect("resolve system ar", Localization.resolve(.system, preferred: ["ar-SA"]) == .arabic)
expect("resolve system ar prefix case-insensitive", Localization.resolve(.system, preferred: ["AR", "en-US"]) == .arabic)
expect("resolve system en", Localization.resolve(.system, preferred: ["en-US"]) == .english)
expect("resolve unknown → english", Localization.resolve(.system, preferred: ["fr-FR"]) == .english)
expect("resolve empty → english", Localization.resolve(.system, preferred: []) == .english)
expect("resolve explicit ar", Localization.resolve(.arabic, preferred: ["en-US"]) == .arabic)
expect("resolve explicit en", Localization.resolve(.english, preferred: ["ar-SA"]) == .english)
expect("ar count", locAr.downloaded(done: 3, total: 7) == "تم تنزيل 3 من 7 صور")
expect("en count", locEn.downloaded(done: 3, total: 7) == "Downloaded 3 of 7 photos")
expect("ar partial", locAr.partial(done: 3, total: 7) == "نُزّلت 3 من 7 صور")
expect("en partial", locEn.partial(done: 3, total: 7) == "Only 3 of 7 photos downloaded")
expect("ar photos count", locAr.photosCount(7) == "صور ×7")
expect("en photos count", locEn.photosCount(7) == "Photos ×7")
expect("ar locale identifier", locAr.localeIdentifier == "ar_SA@numbers=latn" && locAr.isRTL)
expect("en locale identifier", locEn.localeIdentifier == "en_US" && !locEn.isRTL)
let fixed = Date(timeIntervalSince1970: 1798369200) // 2026-12-25 03:00 UTC
expect("ar stamp has arabic month", fixed.stamp(.arabic).contains("ديسمبر") && fixed.stamp(.arabic).contains("2026"))
expect("en stamp", fixed.stamp(.english).contains("Dec") && fixed.stamp(.english).contains("2026"))
expect("toaStamp wrapper matches arabic stamp", fixed.toaStamp == fixed.stamp(.arabic))
expect("en stamp format", fixed.stamp(.english).range(of: #"^\d{1,2} [A-Z][a-z]{2} 2026 · \d{1,2}:\d{2} (AM|PM)$"#, options: .regularExpression) != nil)
// persistence
let suite = UserDefaults(suiteName: "test.loc.persist.\(UUID())")!
let first = Localization(defaults: suite, preferred: ["en-US"]); first.setting = .english
expect("persisted", Localization(defaults: suite, preferred: ["ar-SA"]).language == .english)
expect("persistence key", suite.string(forKey: Localization.defaultsKey) == "english")
first.setting = .system
expect("persisted system resolves via preferred", Localization(defaults: suite, preferred: ["en-US"]).language == .english)
expect("shared exposes defaultsKey", Localization.defaultsKey == "appLanguage")

// MARK: - Localized failure model and pipeline (Task 2)

// Legacy v1.6 JSON (no failureKind / technicalDetail keys) still decodes.
let plainEncoded = try! JSONEncoder().encode(plainJob)
if var v16Dict = try! JSONSerialization.jsonObject(with: plainEncoded) as? [String: Any] {
    v16Dict.removeValue(forKey: "failureKind")
    v16Dict.removeValue(forKey: "technicalDetail")
    let v16Data = try! JSONSerialization.data(withJSONObject: v16Dict)
    let legacyDecoded = try? JSONDecoder().decode(DownloadJob.self, from: v16Data)
    expect("legacy v1.6 job decodes without failure fields",
           legacyDecoded != nil
            && legacyDecoded?.failureKind == nil
            && legacyDecoded?.technicalDetail == nil)
} else {
    expect("v1.6 job fixture", false)
}

// Round trip with a failure kind.
var challengeJob = DownloadJob(
    video: plainVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .failed("نص عربي قديم"),
    detail: "لم يكتمل",
    finishedAt: Date()
)
challengeJob.failureKind = .challenge
challengeJob.technicalDetail = "ERROR: [TikTok] Captcha challenge"
let failureRoundTrip = try? JSONDecoder().decode(DownloadJob.self, from: JSONEncoder().encode(challengeJob))
expect("failure kind round trip",
       failureRoundTrip?.failureKind == .challenge
        && failureRoundTrip?.technicalDetail == "ERROR: [TikTok] Captcha challenge")

// Localized outcome uses the kind, not the stored Arabic sentence.
expect("localized outcome ar uses kind",
       challengeJob.localizedOutcome(locAr) == "تيك توك عرض تحققًا — أعد المحاولة بعد دقيقة.")
expect("localized outcome en uses kind",
       challengeJob.localizedOutcome(locEn) == "TikTok asked for verification — try again in a minute.")

// Legacy failed job (no kind) shows its stored detail unchanged in both languages.
let legacyFailedJob = DownloadJob(
    video: plainVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .failed("سبب قديم"),
    detail: "سبب قديم",
    finishedAt: Date()
)
expect("legacy failed outcome ar unchanged", legacyFailedJob.localizedOutcome(locAr) == "سبب قديم")
expect("legacy failed outcome en unchanged", legacyFailedJob.localizedOutcome(locEn) == "سبب قديم")

// Failed gallery job without a kind falls to the localized partial count.
let partialGalleryFailed = DownloadJob(
    video: photoVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .failed("نُزّلت 3 من 7 صورة"),
    detail: "نُزّلت 3 من 7 صورة",
    finishedAt: Date(),
    doneCount: 3
)
expect("gallery failed localized partial ar",
       partialGalleryFailed.localizedOutcome(locAr) == locAr.partial(done: 3, total: 7))
expect("gallery failed localized partial en",
       partialGalleryFailed.localizedOutcome(locEn) == locEn.partial(done: 3, total: 7))

// Cancelled outcome localizes, including the gallery count.
let cancelledGalleryEn = DownloadJob(
    video: photoVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .cancelled,
    detail: "أُلغي التنزيل",
    finishedAt: Date(),
    doneCount: 3
)
expect("cancelled gallery localized ar",
       cancelledGalleryEn.localizedOutcome(locAr) == "أُلغي التنزيل · 3 من 7 صور")
expect("cancelled gallery localized en",
       cancelledGalleryEn.localizedOutcome(locEn) == "Download cancelled · 3 of 7 photos")
let cancelledVideo = DownloadJob(
    video: plainVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .cancelled,
    detail: "أُلغي التنزيل",
    finishedAt: Date()
)
expect("cancelled video localized ar", cancelledVideo.localizedOutcome(locAr) == "أُلغي التنزيل")
expect("cancelled video localized en", cancelledVideo.localizedOutcome(locEn) == "Download cancelled")
expect("finished localized outcome is nil", galleryRoundTrip?.localizedOutcome(locEn) == nil)

// Failure copy for every kind in both languages.
expect("failure copy ar challenge", locAr.failure(.challenge) == "تيك توك عرض تحققًا — أعد المحاولة بعد دقيقة.")
expect("failure copy en challenge", locEn.failure(.challenge) == "TikTok asked for verification — try again in a minute.")
expect("failure copy ar unavailable", locAr.failure(.unavailable) == "هذا المنشور غير متاح أو خاص.")
expect("failure copy en unavailable", locEn.failure(.unavailable) == "This post is unavailable or private.")
expect("failure copy ar unsupported", locAr.failure(.unsupported) == "هذا الرابط غير مدعوم. الصق رابط منشور فيديو أو صور.")
expect("failure copy en unsupported", locEn.failure(.unsupported) == "This link isn't supported. Paste a video or photo post link.")
expect("failure copy ar missingTool", locAr.failure(.missingTool) == "الأداة غير مثبتة. ثبّتها بالأمر brew install yt-dlp ffmpeg deno.")
expect("failure copy en missingTool", locEn.failure(.missingTool) == "A required tool is missing. Install it with: brew install yt-dlp ffmpeg deno.")
expect("failure copy ar timeout", locAr.failure(.timeout) == "انتهت مهلة الاتصال. تحقق من الشبكة وحاول مرة أخرى.")
expect("failure copy en timeout", locEn.failure(.timeout) == "The connection timed out. Check your network and try again.")
expect("failure copy ar network", locAr.failure(.network) == "تعذّر إكمال التنزيل. أعد المحاولة.")
expect("failure copy en network", locEn.failure(.network) == "The download couldn't finish. Try again.")
expect("failure copy ar formatMismatch", locAr.failure(.formatMismatch) == "تغيّرت صيغة الموقع، نعيد المحاولة بصيغة بديلة…")
expect("failure copy en formatMismatch", locEn.failure(.formatMismatch) == "The site's formats changed; retrying with a fallback format…")
expect("failure kind raw values",
       FailureKind.allCases.map(\.rawValue) == ["challenge", "unavailable", "unsupported", "missingTool", "timeout", "network", "formatMismatch"])

// Classifier from raw yt-dlp stderr / message.
expect("classifier format mismatch",
       Metadata.failureKind(for: "Requested format is not available", platform: nil) == .formatMismatch)
expect("classifier no video formats",
       Metadata.failureKind(for: "ERROR: no video formats found", platform: nil) == .formatMismatch)
expect("classifier unsupported url",
       Metadata.failureKind(for: "unsupported url", platform: .tiktok) == .unsupported)
expect("classifier tiktok challenge",
       Metadata.failureKind(for: "ERROR: [TikTok] 7722780826282298644: Captcha challenge", platform: .tiktok) == .challenge)
expect("classifier tiktok verify",
       Metadata.failureKind(for: "ERROR: [TikTok] Verify to continue on tiktok.com", platform: .tiktok) == .challenge)
expect("classifier tiktok unavailable",
       Metadata.failureKind(for: "ERROR: [TikTok] status code 10204", platform: .tiktok) == .unavailable)
expect("classifier tiktok certificate is not challenge",
       Metadata.failureKind(for: "ERROR: [SSL: CERTIFICATE_VERIFY_FAILED] certificate verify failed", platform: .tiktok) != .challenge)
expect("classifier timeout",
       Metadata.failureKind(for: "ERROR: The read operation timed out", platform: nil) == .timeout)
expect("classifier missing tool",
       Metadata.failureKind(for: "ERROR: ffmpeg not found. Please install it", platform: nil) == .missingTool)
expect("classifier empty is nil", Metadata.failureKind(for: "   ", platform: nil) == nil)

// processMessage still equals the pinned Arabic copy (single source via L10n keys).
expect("processMessage tiktok challenge matches failure key",
       Metadata.processMessage("ERROR: Captcha challenge", platform: .tiktok) == L10n.text(.failureChallenge, .arabic))
expect("processMessage tiktok generic still pinned",
       Metadata.processMessage("ERROR: ffmpeg not found. Please install it", platform: .tiktok) == ttGeneric)
expect("processMessage tiktok unsupported still pinned",
       Metadata.processMessage("ERROR: Unsupported URL: https://www.tiktok.com/@u/photo/123", platform: .tiktok) == ttUnsupported)

// UpdateEmitter records the failure kind from raw stderr.
let kindEmitter = UpdateEmitter(send: { _, _, _, _ in }, platform: .tiktok)
await kindEmitter.handle(line: "ERROR: [TikTok] 7722780826282298644: Captcha challenge")
let trackedKind = await kindEmitter.lastFailureKind
expect("emitter records failure kind", trackedKind == .challenge)

// DownloadUpdate keeps old call sites compiling and exposes the new fields.
let plainUpdate = DownloadUpdate(id: UUID(), state: .failed("x"), progress: 0, detail: nil, outputPath: nil)
expect("download update failure fields default nil",
       plainUpdate.failureKind == nil && plainUpdate.technicalDetail == nil)

// MARK: - Fix round 1: legacy gallery failures and terminal format mismatch

// A legacy failed gallery job with zero progress must show its stored reason,
// not a partial count.
let legacyGalleryFailedZero = DownloadJob(
    video: photoVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .failed("سبب قديم"),
    detail: "سبب قديم",
    finishedAt: Date(),
    doneCount: 0
)
expect("legacy gallery failed zero progress ar keeps stored reason",
       legacyGalleryFailedZero.localizedOutcome(locAr) == "سبب قديم")
expect("legacy gallery failed zero progress en keeps stored reason",
       legacyGalleryFailedZero.localizedOutcome(locEn) == "سبب قديم")

// Empty state message falls back to the stored detail, then to network copy.
let legacyGalleryEmptyMessage = DownloadJob(
    video: photoVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .failed(""),
    detail: "سبب قديم",
    finishedAt: Date(),
    doneCount: 0
)
expect("legacy gallery failed empty message falls back to detail",
       legacyGalleryEmptyMessage.localizedOutcome(locEn) == "سبب قديم")
let legacyGalleryNoReason = DownloadJob(
    video: photoVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .failed(""),
    detail: "",
    finishedAt: Date(),
    doneCount: 0
)
expect("legacy gallery failed with no reason falls back to network",
       legacyGalleryNoReason.localizedOutcome(locAr) == locAr.failure(.network))

// Partial gallery failure with progress still renders the localized partial count.
let partialGalleryStillPartial = DownloadJob(
    video: photoVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .failed("نُزّلت 3 من 7 صورة"),
    detail: "نُزّلت 3 من 7 صورة",
    finishedAt: Date(),
    doneCount: 3
)
expect("partial gallery with progress still uses partial ar",
       partialGalleryStillPartial.localizedOutcome(locAr) == locAr.partial(done: 3, total: 7))
expect("partial gallery with progress still uses partial en",
       partialGalleryStillPartial.localizedOutcome(locEn) == locEn.partial(done: 3, total: 7))

// A terminal `.formatMismatch` must not show the "retrying…" copy.
let terminalFormatJob = DownloadJob(
    video: plainVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .failed("الرسالة الأصلية"),
    detail: "لم يكتمل",
    finishedAt: Date(),
    failureKind: .formatMismatch
)
expect("failed format mismatch renders network ar",
       terminalFormatJob.localizedOutcome(locAr) == locAr.failure(.network)
        && terminalFormatJob.localizedOutcome(locAr) != locAr.failure(.formatMismatch))
expect("failed format mismatch renders network en",
       terminalFormatJob.localizedOutcome(locEn) == locEn.failure(.network)
        && terminalFormatJob.localizedOutcome(locEn) != locEn.failure(.formatMismatch))
expect("terminal failure kind maps format mismatch to network and keeps nil",
       DownloadRunner.terminalFailureKind(.formatMismatch) == .network
        && DownloadRunner.terminalFailureKind(nil) == nil
        && DownloadRunner.terminalFailureKind(.challenge) == .challenge)

// MARK: - Task 3: Drop card model (firstURL, mapping, capture, sync)

expect("firstURL extracts from prose",
       LinkParser.firstURL(in: "شوف هذا المقطع https://www.tiktok.com/@u/photo/7684712891978665249?_r=1 جميل")
        == "https://www.tiktok.com/@u/photo/7684712891978665249?_r=1")
expect("firstURL none", LinkParser.firstURL(in: "no link here") == nil)
expect("firstURL plain url", LinkParser.firstURL(in: "https://vm.tiktok.com/ZMabc123/") == "https://vm.tiktok.com/ZMabc123/")
expect("firstURL short in text", LinkParser.firstURL(in: "https://vm.tiktok.com/ZMabc123/ ok") == "https://vm.tiktok.com/ZMabc123/")
expect("firstURL trims trailing paren and period",
       LinkParser.firstURL(in: "(شاهد https://www.tiktok.com/@u/video/7722780826282298644).") == "https://www.tiktok.com/@u/video/7722780826282298644")
expect("firstURL trims arabic comma",
       LinkParser.firstURL(in: "https://vm.tiktok.com/ZMabc123/، ثم") == "https://vm.tiktok.com/ZMabc123/")
expect("firstURL picks first of several",
       LinkParser.firstURL(in: "https://vm.tiktok.com/ZMabc123/ https://vt.tiktok.com/ZSdef456/") == "https://vm.tiktok.com/ZMabc123/")
expect("firstURL keeps http scheme", LinkParser.firstURL(in: "http://example.com/a") == "http://example.com/a")

expect("card choice best maps apple mp4", CardProfileChoice.best.profile == .appleMP4)
expect("card choice best quality maps max mp4", CardProfileChoice.bestQuality.profile == .maxMP4)
expect("card choice audio only maps m4a", CardProfileChoice.audioOnly.profile == .audioM4A)

struct DropCardStubError: Error {}

let cardFixedInfo = VideoInfo(
    id: "7622222222222222222",
    title: "Card Fixture",
    channel: "tester",
    duration: 20,
    thumbnail: nil,
    viewCount: 100,
    heights: [1080],
    pageURL: URL(string: "https://www.tiktok.com/@u/photo/7622222222222222222"),
    platform: .tiktok,
    imageCount: 3
)

let card = DropCardModel(localization: locAr) { link in
    if link.id.hasPrefix("88") { throw DropCardStubError() }
    return cardFixedInfo
}
expect("card starts hidden", card.phase == .hidden && card.info == nil && card.jobID == nil && card.message == nil)

await card.capture("https://www.tiktok.com/@u/photo/7622222222222222222")
expect("card capture ready", card.phase == .ready)
expect("card capture info", card.info == cardFixedInfo)
expect("card capture link", card.link?.platform == .tiktok && card.link?.isPhotoPost == true)
expect("card capture default choice best", card.choice == .best)
expect("card capture clears message", card.message == nil)
expect("card capture keeps jobID nil", card.jobID == nil)

await card.capture("hello no link")
expect("card capture without url hides", card.phase == .hidden)
expect("card capture without url keeps info", card.info == cardFixedInfo)

await card.capture("https://www.tiktok.com/@u/photo/8822222222222222222")
expect("card capture fetch failure phase", card.phase == .failed)
expect("card capture fetch failure message", card.message == locAr.failure(.network))
expect("card capture failure clears info", card.info == nil)

await card.capture("https://example.com/not-a-post")
expect("card capture unsupported link fails", card.phase == .failed)
expect("card capture invalid link specific message", card.message == locAr.t(.errorInvalidLink))

let cardEn = DropCardModel(localization: locEn) { _ in throw DropCardStubError() }
await cardEn.capture("https://www.tiktok.com/@u/photo/7622222222222222222")
expect("card english failure message", cardEn.phase == .failed && cardEn.message == locEn.failure(.network))

// AppModel test seam: isolated defaults, no history, no real download runner.
let cardDefaults = UserDefaults(suiteName: "test.card.appmodel.\(UUID())")!
var launchedJobs: [DownloadJob] = []
let cardModel = AppModel(defaults: cardDefaults, usesHistory: false, jobLauncher: { launchedJobs.append($0) })
cardModel.urlText = "keep-this-text"
cardModel.quality = .k1080
cardModel.speed = .turbo

await card.capture("https://www.tiktok.com/@u/photo/7622222222222222222")
card.choose(.bestQuality)
expect("card choose updates choice", card.choice == .bestQuality)
card.startDownload(using: cardModel)
let firstJobID = card.jobID
expect("card start sets phase downloading", card.phase == .downloading)
expect("card start stores job id", firstJobID != nil)
expect("card start enqueues one job", cardModel.jobs.count == 1)
expect("card start launches job", launchedJobs.count == 1 && launchedJobs.first?.id == firstJobID)
if let firstJob = cardModel.jobs.first {
    expect("card job id matches", firstJob.id == firstJobID)
    expect("card job profile override", firstJob.profile == .maxMP4)
    expect("card job uses saved quality and speed", firstJob.quality == .k1080 && firstJob.speed == .turbo)
}
expect("card start does not touch model fields",
       cardModel.urlText == "keep-this-text" && cardModel.info == nil
        && cardModel.selectedJobID == nil && cardModel.profile == .originalMKV
        && cardModel.quality == .k1080 && cardModel.speed == .turbo)
expect("card start does not write saved defaults",
       cardDefaults.string(forKey: "defaultProfile") == nil)

// A new capture while downloading resets the card; the old job keeps running in AppModel.
let firstJobSnapshot = cardModel.jobs[0]
await card.capture("https://www.tiktok.com/@u/video/7722780826282298644")
expect("card new capture replaces card state", card.phase == .ready)
expect("card new capture link id", card.link?.id == "7722780826282298644")
expect("card new capture clears job id", card.jobID == nil)
expect("card new capture info updated", card.info == cardFixedInfo)
expect("card new capture resets choice", card.choice == .best)
expect("old job keeps running in model",
       cardModel.jobs.count == 1 && cardModel.jobs[0].id == firstJobSnapshot.id
        && cardModel.jobs[0].state == firstJobSnapshot.state)

card.startDownload(using: cardModel)
let secondJobID = card.jobID
expect("card second download enqueues at front",
       cardModel.jobs.count == 2 && cardModel.jobs[0].id == secondJobID && secondJobID != firstJobID)

func syncJob(_ id: UUID, _ state: DownloadJob.State, failureKind: FailureKind? = nil) -> DownloadJob {
    DownloadJob(id: id, video: plainVideo, profile: .appleMP4, quality: .k1080, speed: .turbo,
                state: state, failureKind: failureKind)
}
card.sync(with: syncJob(firstJobSnapshot.id, .failed("قديم")))
expect("card sync ignores foreign job", card.phase == .downloading)
card.sync(with: syncJob(secondJobID!, .preparing))
expect("card sync preparing is downloading", card.phase == .downloading)
card.sync(with: syncJob(secondJobID!, .processing))
expect("card sync processing is downloading", card.phase == .downloading)
card.sync(with: syncJob(secondJobID!, .finished))
expect("card sync finished", card.phase == .finished && card.message == nil)
card.sync(with: nil)
expect("card sync nil keeps phase", card.phase == .finished)
card.sync(with: syncJob(secondJobID!, .failed("legacy text"), failureKind: .challenge))
expect("card sync failed localizes message", card.phase == .failed && card.message == locAr.failure(.challenge))
card.sync(with: syncJob(secondJobID!, .cancelled))
expect("card sync cancelled", card.phase == .cancelled && card.message == locAr.t(.outcomeCancelled))
card.dismiss()
expect("card dismiss hides and keeps job id", card.phase == .hidden && card.jobID == secondJobID)

await card.capture("https://www.tiktok.com/@u/video/7722780826282298644")
expect("card ready before handoff", card.phase == .ready)
let handedInfo = card.handOff()
expect("card handoff hides and returns info", card.phase == .hidden && handedInfo == cardFixedInfo)
expect("card handoff with no info returns nil", DropCardModel(localization: locAr).handOff() == nil)

// Existing AppModel.enqueue() behavior is preserved by the refactor.
cardModel.info = cardFixedInfo
cardModel.profile = .audioM4A
cardModel.enqueue()
expect("legacy enqueue inserts and selects",
       cardModel.jobs.count == 3 && cardModel.selectedJobID == cardModel.jobs[0].id)
expect("legacy enqueue clears info and uses profile",
       cardModel.info == nil && cardModel.jobs[0].profile == .audioM4A)

// MARK: - Task 3 fix round 1: dismissed / handed-off card stays hidden

// After dismiss, sync updates for the still-running job must not resurrect the card.
let hiddenCard = DropCardModel(localization: locAr) { _ in cardFixedInfo }
let hiddenDefaults = UserDefaults(suiteName: "test.card.hidden.\(UUID())")!
var hiddenLaunched: [UUID] = []
let hiddenModel = AppModel(defaults: hiddenDefaults, usesHistory: false, jobLauncher: { hiddenLaunched.append($0.id) })

await hiddenCard.capture("https://www.tiktok.com/@u/photo/7622222222222222222")
expect("hidden card ready before start", hiddenCard.phase == .ready)
hiddenCard.startDownload(using: hiddenModel)
let hiddenJobID = hiddenCard.jobID
expect("hidden card downloading with job", hiddenCard.phase == .downloading && hiddenJobID != nil)

hiddenCard.dismiss()
expect("hidden card dismiss hides", hiddenCard.phase == .hidden && hiddenCard.jobID == hiddenJobID)
hiddenCard.sync(with: syncJob(hiddenJobID!, .downloading))
expect("hidden card sync downloading keeps hidden", hiddenCard.phase == .hidden)
hiddenCard.sync(with: syncJob(hiddenJobID!, .finished))
expect("hidden card sync finished keeps hidden", hiddenCard.phase == .hidden)
hiddenCard.sync(with: syncJob(hiddenJobID!, .failed("x"), failureKind: .challenge))
expect("hidden card sync failed keeps hidden", hiddenCard.phase == .hidden && hiddenCard.message == nil)

// A later capture after dismiss still works and can start a new download.
await hiddenCard.capture("https://www.tiktok.com/@u/video/7722780826282298644")
expect("hidden card new capture after dismiss ready", hiddenCard.phase == .ready)
hiddenCard.startDownload(using: hiddenModel)
let secondHiddenJobID = hiddenCard.jobID
expect("hidden card new download resumes downloading",
       hiddenCard.phase == .downloading && secondHiddenJobID != nil && secondHiddenJobID != hiddenJobID)

// After handOff, sync updates for the old job also keep the card hidden.
expect("hidden card handoff returns info", hiddenCard.handOff() == cardFixedInfo)
expect("hidden card handoff hides", hiddenCard.phase == .hidden)
hiddenCard.sync(with: syncJob(secondHiddenJobID!, .downloading))
hiddenCard.sync(with: syncJob(secondHiddenJobID!, .finished))
expect("hidden card sync after handoff keeps hidden", hiddenCard.phase == .hidden)

// A new capture after handOff still works.
await hiddenCard.capture("https://www.tiktok.com/@u/photo/7622222222222222222")
expect("hidden card capture after handoff ready", hiddenCard.phase == .ready)

// MARK: - Task 4: dismissing while capturing keeps the card hidden

let slowCard = DropCardModel(localization: locAr) { _ in
    try await Task.sleep(for: .milliseconds(150))
    return cardFixedInfo
}
let slowTask = Task { await slowCard.capture("https://www.tiktok.com/@u/photo/7622222222222222222") }
try? await Task.sleep(for: .milliseconds(40))
expect("slow capture reports capturing", slowCard.phase == .capturing)
slowCard.dismiss()
await slowTask.value
expect("dismiss during capturing keeps card hidden", slowCard.phase == .hidden && slowCard.info == nil)

let slowFailCard = DropCardModel(localization: locAr) { _ in
    try await Task.sleep(for: .milliseconds(150))
    throw DropCardStubError()
}
let slowFailTask = Task { await slowFailCard.capture("https://www.tiktok.com/@u/photo/7622222222222222222") }
try? await Task.sleep(for: .milliseconds(40))
slowFailCard.dismiss()
await slowFailTask.value
expect("dismiss during capturing hides late failure", slowFailCard.phase == .hidden && slowFailCard.message == nil)

await slowCard.capture("https://www.tiktok.com/@u/photo/7622222222222222222")
expect("capture works again after cancelled capture", slowCard.phase == .ready && slowCard.info == cardFixedInfo)

// MARK: - Task 6: language change clears transient state

let langDefaults = UserDefaults(suiteName: "test.langchange.\(UUID())")!
let langModel = AppModel(defaults: langDefaults, usesHistory: false, jobLauncher: { _ in })
langModel.inspectError = "old error"
langModel.inspectFailureKind = .network
langModel.showPalette = true
langModel.languageChanged()
expect("language change clears inspect error and palette",
       langModel.inspectError == nil && langModel.inspectFailureKind == nil && langModel.showPalette == false)

// MARK: - Task 6: bilingual source audit

/// Strips Swift comments (line, block, nested-free; keeps string literal contents
/// and blank lines so reported line numbers match the source file).
func stripSwiftComments(_ source: String) -> [(line: Int, code: String)] {
    var result: [(Int, String)] = []
    var line = 1
    var current = ""
    var state = 0 // 0 code, 1 line comment, 2 block comment, 3 string, 4 multiline string
    let chars = Array(source)
    var i = 0
    while i < chars.count {
        let c = chars[i]
        let next: Character? = i + 1 < chars.count ? chars[i + 1] : nil
        switch state {
        case 0:
            if c == "/", next == "/" { state = 1; i += 2; continue }
            if c == "/", next == "*" { state = 2; i += 2; continue }
            if c == "\"", i + 2 < chars.count, chars[i + 1] == "\"", chars[i + 2] == "\"" {
                current += "\"\"\""; state = 4; i += 3; continue
            }
            if c == "\"" { state = 3; current.append(c); i += 1; continue }
            if c == "\n" { result.append((line, current)); current = ""; line += 1; i += 1; continue }
            current.append(c); i += 1
        case 1:
            if c == "\n" { result.append((line, current)); current = ""; line += 1; state = 0 }
            i += 1
        case 2:
            if c == "*", next == "/" { state = 0; i += 2; continue }
            if c == "\n" { result.append((line, current)); current = ""; line += 1 }
            i += 1
        case 3:
            if c == "\\", let n = next { current.append(c); current.append(n); i += 2; continue }
            if c == "\"" { state = 0 }
            if c == "\n" { result.append((line, current)); current = ""; line += 1; i += 1; continue }
            current.append(c); i += 1
        default: // 4: multiline string
            if c == "\"", i + 2 < chars.count, chars[i + 1] == "\"", chars[i + 2] == "\"" {
                current += "\"\"\""; state = 0; i += 3; continue
            }
            if c == "\\", let n = next, n == "\n" { i += 2; result.append((line, current)); current = ""; line += 1; continue }
            if c == "\n" { result.append((line, current)); current = ""; line += 1; i += 1; continue }
            current.append(c); i += 1
        }
    }
    result.append((line, current))
    return result
}

let sourcesDir = FileManager.default.currentDirectoryPath + "/Sources"
let swiftFiles = ((try? FileManager.default.contentsOfDirectory(atPath: sourcesDir)) ?? [])
    .filter { $0.hasSuffix(".swift") && $0 != "Localization.swift" }
    .sorted()
expect("audit finds source files", swiftFiles.count > 10)
var offenders: [String] = []
for name in swiftFiles {
    let path = sourcesDir + "/" + name
    guard let source = try? String(contentsOfFile: path, encoding: .utf8) else {
        offenders.append("\(name): unreadable source file")
        continue
    }
    for (line, code) in stripSwiftComments(source) where code.containsArabicLetters {
        offenders.append("\(name):\(line): \(code.trimmingCharacters(in: .whitespaces))")
    }
}
if !offenders.isEmpty {
    print("FAIL - Arabic letters found outside Localization.swift:")
    for offender in offenders { print("  \(offender)") }
}
expect("no arabic letters in Sources outside Localization.swift", offenders.isEmpty)

// MARK: - Final fix wave: specific localized errors vs neutral failure kinds

expect("classifier tiktok challenge error nil",
       FailureClassification.kind(of: TikTokError.challenge, platform: .tiktok) == nil)
expect("classifier tiktok unavailable error nil",
       FailureClassification.kind(of: TikTokError.unavailable("x"), platform: .tiktok) == nil)
expect("classifier tiktok noMedia error nil",
       FailureClassification.kind(of: TikTokError.noMedia, platform: .tiktok) == nil)
expect("classifier link invalid nil",
       FailureClassification.kind(of: LinkError.invalid, platform: nil) == nil)
expect("classifier link unsupported nil",
       FailureClassification.kind(of: LinkError.unsupportedPlatform("Facebook"), platform: .facebook) == nil)
expect("classifier link login required nil",
       FailureClassification.kind(of: LinkError.loginRequired(.instagram), platform: .instagram) == nil)
expect("classifier engine failed nil",
       FailureClassification.kind(of: EngineError.failed(locAr.t(.errorXNotPublic)), platform: .x) == nil)
expect("classifier engine failed english X nil",
       FailureClassification.kind(of: EngineError.failed("This X post isn't publicly available."), platform: .x) == nil)
expect("classifier engine badMetadata nil",
       FailureClassification.kind(of: EngineError.badMetadata, platform: nil) == nil)
expect("classifier engine notAVideo nil",
       FailureClassification.kind(of: EngineError.notAVideo, platform: nil) == nil)
expect("classifier engine missingTool nil",
       FailureClassification.kind(of: EngineError.missingTool("yt-dlp"), platform: nil) == nil)
expect("classifier unknown error falls back network",
       FailureClassification.kind(of: DropCardStubError(), platform: nil) == .network)

let unsupportedToolError = EngineError.tool(message: "localized", raw: "ERROR: Unsupported URL: https://x.com/a/status/1")
expect("classifier tool raw unsupported url",
       FailureClassification.kind(of: unsupportedToolError, platform: .tiktok) == .unsupported)
let formatToolError = EngineError.tool(message: "localized", raw: "ERROR: Requested format is not available")
expect("classifier tool raw format mismatch",
       FailureClassification.kind(of: formatToolError, platform: .youtube) == .formatMismatch)
let rawCookiesLine = "ERROR: could not find chrome cookies database"
expect("classifier raw cookies database nil instagram",
       Metadata.failureKind(for: rawCookiesLine, platform: .instagram) == nil)
expect("classifier raw cookies database nil tiktok",
       Metadata.failureKind(for: rawCookiesLine, platform: .tiktok) == nil)
expect("classifier raw cookies database never unavailable",
       Metadata.failureKind(for: rawCookiesLine, platform: .youtube) != .unavailable)
expect("classifier X isn't publicly available phrase",
       Metadata.failureKind(for: "This X post isn't publicly available.", platform: .x) == .unavailable)
expect("ig cookies processMessage specific",
       Metadata.processMessage(rawCookiesLine, platform: .instagram) == L10n.text(.errorCookiesDatabase, .arabic))
expect("tt cookies processMessage generic not unavailable",
       Metadata.processMessage(rawCookiesLine, platform: .tiktok) == ttGeneric)

// Message selection: specific localized copy reachable when kind is nil.
let igCookiesTool = EngineError.tool(message: locEn.t(.errorCookiesDatabase), raw: rawCookiesLine)
let igCookiesKind = FailureClassification.kind(of: igCookiesTool, platform: .instagram)
expect("ig cookies tool kind nil", igCookiesKind == nil)
expect("ig cookies specific copy shown",
       FailureClassification.message(kind: igCookiesKind,
                                    specific: (igCookiesTool as LocalizedError).errorDescription,
                                    loc: locEn) == locEn.t(.errorCookiesDatabase))
let shortLinkError = TikTokError.unavailable(locEn.t(.errorTikTokShortLink))
expect("tiktok short link error kind nil",
       FailureClassification.kind(of: shortLinkError, platform: .tiktok) == nil)
expect("tiktok short link specific copy shown",
       FailureClassification.message(kind: nil, specific: shortLinkError.errorDescription, loc: locEn)
        == locEn.t(.errorTikTokShortLink))
expect("tiktok post not found copy distinct",
       TikTokError.unavailable(locEn.t(.errorTikTokPostNotFound)).errorDescription == "This TikTok post doesn't exist or was deleted.")
expect("x not public specific copy arabic",
       FailureClassification.message(kind: nil, specific: locAr.t(.errorXNotPublic), loc: locAr) == locAr.t(.errorXNotPublic))
expect("x not public specific copy english",
       FailureClassification.message(kind: nil, specific: locEn.t(.errorXNotPublic), loc: locEn) == "This X post isn't publicly available.")
expect("failure message kind wins when present",
       FailureClassification.message(kind: .challenge, specific: "specific", loc: locEn) == locEn.failure(.challenge))
expect("failure message fallback network",
       FailureClassification.message(kind: nil, specific: nil, loc: locAr) == locAr.failure(.network))
expect("inspector quality label matches in both languages",
       L10n.text(.inspectorQuality, .arabic) == "الجودة" && L10n.text(.inspectorQuality, .english) == "Quality")

// Inspect path keeps specific localized message.
let inspectDefaults = UserDefaults(suiteName: "test.inspect.\(UUID())")!
let inspectModel = AppModel(defaults: inspectDefaults, usesHistory: false, jobLauncher: { _ in })
inspectModel.setInspectFailure(TikTokError.unavailable(locEn.t(.errorTikTokPostNotFound)), platform: .tiktok)
expect("inspect tiktok specific has nil kind",
       inspectModel.inspectFailureKind == nil && inspectModel.inspectError == locEn.t(.errorTikTokPostNotFound))
expect("inspect message resolves specific copy",
       FailureClassification.message(kind: inspectModel.inspectFailureKind, specific: inspectModel.inspectError, loc: locEn)
        == locEn.t(.errorTikTokPostNotFound))
inspectModel.setInspectFailure(EngineError.failed(locEn.t(.errorXNotPublic)), platform: .x)
expect("inspect X not public keeps english specific copy",
       inspectModel.inspectFailureKind == nil && inspectModel.inspectError == "This X post isn't publicly available.")
inspectModel.setInspectFailure(igCookiesTool, platform: .instagram)
expect("inspect IG cookies keeps specific copy",
       inspectModel.inspectFailureKind == nil && inspectModel.inspectError == locEn.t(.errorCookiesDatabase))
inspectModel.setInspectFailure(privateToolError, platform: .tiktok)
expect("inspect raw stderr tool still classified",
       inspectModel.inspectFailureKind == .unavailable)
inspectModel.setInspectFailure(LinkError.invalid, platform: nil)
expect("inspect invalid link specific copy",
       inspectModel.inspectFailureKind == nil && inspectModel.inspectError == locAr.t(.errorInvalidLink))

// Card capture-time failure keeps specific copy and re-localizes neutral kinds.
let specificCard = DropCardModel(localization: locEn) { _ in
    throw TikTokError.unavailable(locEn.t(.errorTikTokShortLink))
}
await specificCard.capture("https://www.tiktok.com/@u/video/7722780826282298644")
expect("card specific failure message",
       specificCard.phase == .failed && specificCard.message == locEn.t(.errorTikTokShortLink)
        && specificCard.failureKind == nil)

let cardLoc = Localization(defaults: UserDefaults(suiteName: "test.card.loc.\(UUID())")!, preferred: ["ar-SA"])
let rerenderCard = DropCardModel(localization: cardLoc) { _ in throw DropCardStubError() }
await rerenderCard.capture("https://www.tiktok.com/@u/photo/7622222222222222222")
expect("card capture kind message arabic", rerenderCard.message == cardLoc.failure(.network))
cardLoc.setting = .english
expect("card capture kind re-localizes on language switch",
       rerenderCard.message == cardLoc.failure(.network) && cardLoc.t(.failureNetwork) == "The download couldn't finish. Try again.")

// Retry keeps the chosen chip for the same link; a fresh capture resets it.
final class FailToggle: @unchecked Sendable { var fail = false }
let retryToggle = FailToggle()
let retryCard = DropCardModel(localization: locAr) { _ in
    if retryToggle.fail { throw DropCardStubError() }
    return cardFixedInfo
}
let retryURL = "https://www.tiktok.com/@u/photo/7622222222222222222"
await retryCard.capture(retryURL)
retryCard.choose(.bestQuality)
retryToggle.fail = true
await retryCard.capture(retryURL, preservingChoice: true)
expect("retry failure preserves chosen chip",
       retryCard.phase == .failed && retryCard.choice == .bestQuality)
retryToggle.fail = false
await retryCard.capture(retryURL, preservingChoice: true)
expect("retry success preserves chosen chip",
       retryCard.phase == .ready && retryCard.choice == .bestQuality)
await retryCard.capture("https://www.tiktok.com/@u/video/7722780826282298644", preservingChoice: true)
expect("preserving choice new link resets chip",
       retryCard.phase == .ready && retryCard.choice == .best)
await retryCard.capture(retryURL)
expect("fresh capture resets chip",
       retryCard.phase == .ready && retryCard.choice == .best)

// Selecting a job clears any pending inspected link.
let selectDefaults = UserDefaults(suiteName: "test.select.\(UUID())")!
let selectModel = AppModel(defaults: selectDefaults, usesHistory: false, jobLauncher: { _ in })
let selectJob = DownloadJob(video: plainVideo, profile: .appleMP4, quality: .maximum, speed: .fast)
selectModel.info = cardFixedInfo
selectModel.inspectorVisible = false
selectModel.select(selectJob)
expect("select clears pending inspected link and shows inspector",
       selectModel.info == nil && selectModel.selectedJobID == selectJob.id && selectModel.inspectorVisible)

// Gallery failure with zero progress carries .network so it re-localizes.
let failedGalleryZeroKind = DownloadJob(
    video: photoVideo,
    profile: .originalMKV,
    quality: .maximum,
    speed: .fast,
    state: .failed("نُزّلت 0 من 7 صور"),
    detail: "نُزّلت 0 من 7 صور",
    finishedAt: Date(),
    doneCount: 0,
    failureKind: .network
)
expect("gallery zero failure kind renders network ar",
       failedGalleryZeroKind.localizedOutcome(locAr) == locAr.failure(.network))
expect("gallery zero failure kind renders network en",
       failedGalleryZeroKind.localizedOutcome(locEn) == locEn.failure(.network))

print("\(passed) passed")
