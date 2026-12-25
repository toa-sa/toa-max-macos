import Foundation
import Observation

/// The three quick format chips offered on the drop card. They are a per-capture
/// override only and never change the saved defaults in Settings.
enum CardProfileChoice: Equatable, Sendable {
    case best
    case bestQuality
    case audioOnly

    /// Maps the chip to the media profile used for the download.
    /// `.best` → Apple-MP4, `.bestQuality` → Max-MP4, `.audioOnly` → Audio-M4A.
    var profile: MediaProfile {
        switch self {
        case .best: return .appleMP4
        case .bestQuality: return .maxMP4
        case .audioOnly: return .audioM4A
        }
    }
}

/// Visual state of the drop card.
enum DropCardPhase: Equatable, Sendable {
    case hidden
    case capturing
    case ready
    case downloading
    case finished
    case failed
    case cancelled
}

/// Pure, testable state machine behind the drop card (the floating capture panel).
/// It never writes the Shelf's `AppModel` fields or saved defaults; the only
/// `AppModel` mutation it performs is enqueueing a new download.
@Observable
@MainActor
final class DropCardModel {
    var phase: DropCardPhase = .hidden
    var info: VideoInfo?
    var link: ParsedLink?
    var choice: CardProfileChoice = .best
    var jobID: UUID?
    /// Language-neutral failure kind when the error has no specific copy.
    var failureKind: FailureKind?
    /// Specific localized failure / cancellation text captured with the error.
    var failureText: String?

    /// Localized failure / cancellation text for `.failed` / `.cancelled`,
    /// resolved in the CURRENT language on every render: a neutral kind is
    /// re-localized, a specific message is shown as captured.
    var message: String? {
        guard failureKind != nil || failureText != nil else { return nil }
        return FailureClassification.message(kind: failureKind, specific: failureText, loc: localization)
    }

    @ObservationIgnored private let localization: Localization
    @ObservationIgnored private let fetcher: @Sendable (ParsedLink) async throws -> VideoInfo
    /// Guards against a stale fetch overwriting a newer capture.
    @ObservationIgnored private var captureToken = 0

    init(
        localization: Localization = .shared,
        fetcher: @escaping @Sendable (ParsedLink) async throws -> VideoInfo = { try await Metadata.fetch(link: $0) }
    ) {
        self.localization = localization
        self.fetcher = fetcher
    }

    /// Extracts the first URL from arbitrary text (paste, drop, hotkey) and loads its metadata.
    /// `preservingChoice` keeps the selected chip when retrying the same link.
    func capture(_ rawText: String, preservingChoice: Bool = false) async {
        guard let raw = LinkParser.firstURL(in: rawText) else {
            // No URL → hide the card and leave everything else (including any running job) alone.
            phase = .hidden
            return
        }

        captureToken += 1
        let token = captureToken
        let previousChoice = choice
        let previousURL = link?.url.absoluteString

        // A new capture always replaces whatever the card was showing; the previous
        // job keeps running in AppModel and the card forgets its id.
        phase = .capturing
        info = nil
        link = nil
        choice = .best
        jobID = nil
        failureKind = nil
        failureText = nil

        let parsed: ParsedLink
        do {
            parsed = try LinkParser.parse(raw)
        } catch {
            guard token == captureToken else { return }
            phase = .failed
            recordFailure(error, platform: nil)
            return
        }
        if preservingChoice, let previousURL, previousURL == parsed.url.absoluteString {
            choice = previousChoice
        }
        link = parsed

        do {
            let result = try await fetcher(parsed)
            // A dismiss (or handoff) during the fetch keeps the card hidden.
            guard token == captureToken, phase == .capturing else { return }
            info = result
            phase = .ready
            failureKind = nil
            failureText = nil
        } catch {
            guard token == captureToken, phase == .capturing else { return }
            phase = .failed
            recordFailure(error, platform: parsed.platform)
        }
    }

    /// Selects a format chip for this capture only (does not touch Settings defaults).
    func choose(_ choice: CardProfileChoice) {
        self.choice = choice
    }

    /// Enqueues the captured item using the chip's profile plus the user's saved
    /// quality and speed. Does not touch the Shelf's own fields or saved defaults.
    func startDownload(using model: AppModel) {
        guard let info else { return }
        jobID = model.enqueue(
            video: info,
            profile: choice.profile,
            quality: model.quality,
            speed: model.speed
        )
        phase = .downloading
        failureKind = nil
        failureText = nil
    }

    /// Mirrors the tracked job's lifecycle onto the card. Updates for any other
    /// job are ignored, and a hidden card (dismissed or handed off) is never
    /// resurrected by a still-running job.
    func sync(with job: DownloadJob?) {
        guard phase != .hidden, let job, job.id == jobID else { return }
        switch job.state {
        case .queued, .preparing, .downloading, .processing:
            phase = .downloading
            failureKind = nil
            failureText = nil
        case .finished:
            phase = .finished
            failureKind = nil
            failureText = nil
        case .failed:
            phase = .failed
            failureKind = job.failureKind
            failureText = job.failureKind == nil ? job.localizedOutcome(localization) : nil
        case .cancelled:
            phase = .cancelled
            failureKind = nil
            failureText = job.localizedOutcome(localization)
        }
    }

    /// Hides the card; a running job keeps going in the Shelf.
    func dismiss() {
        phase = .hidden
    }

    /// Hides the card and hands the captured item to the Shelf's inspector;
    /// nil when there is nothing captured.
    func handOff() -> VideoInfo? {
        let result = info
        phase = .hidden
        return result
    }

    /// Stores the neutral info behind a capture-time failure. Neutral kinds are
    /// resolved in the current language at render time; specific localized
    /// messages are kept as captured.
    private func recordFailure(_ error: Error, platform: Platform?) {
        if let kind = FailureClassification.kind(of: error, platform: platform) {
            failureKind = kind
            failureText = nil
            return
        }
        let description = (error as? LocalizedError)?.errorDescription ?? ""
        if !description.isEmpty {
            failureKind = nil
            failureText = description
        } else {
            failureKind = .network
            failureText = nil
        }
    }
}
