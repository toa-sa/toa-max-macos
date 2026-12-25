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

let hostileTitle = "a/b:c {x} 100% ..\nline2"
let albumFolder = TikTokService.albumFolderName(title: hostileTitle, id: "7684712891978665249")
expect("tt folder no slash", !albumFolder.contains("/"))
expect("tt folder no colon", !albumFolder.contains(":"))
expect("tt folder no braces", !albumFolder.contains("{") && !albumFolder.contains("}"))
expect("tt folder no newline", !albumFolder.contains("\n"))
expect("tt folder escapes percent", albumFolder.contains("%%"))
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

expect("gallery detail", DownloadRunner.galleryDetail(done: 3, total: 7) == "تم تنزيل 3 من 7 صورة")
expect("gallery failure copy", DownloadRunner.galleryFailure(done: 2, total: 7) == "نُزّلت 2 من 7 صورة")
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

print("\(passed) passed")
