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
    /// Localized failure / cancellation text for `.failed` / `.cancelled`.
    var message: String?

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
    func capture(_ rawText: String) async {
        guard let raw = LinkParser.firstURL(in: rawText) else {
            // No URL → hide the card and leave everything else (including any running job) alone.
            phase = .hidden
            return
        }

        captureToken += 1
        let token = captureToken

        // A new capture always replaces whatever the card was showing; the previous
        // job keeps running in AppModel and the card forgets its id.
        phase = .capturing
        info = nil
        link = nil
        choice = .best
        jobID = nil
        message = nil

        let parsed: ParsedLink
        do {
            parsed = try LinkParser.parse(raw)
        } catch {
            guard token == captureToken else { return }
            phase = .failed
            message = failureMessage(for: error, platform: nil)
            return
        }
        link = parsed

        do {
            let result = try await fetcher(parsed)
            // A dismiss (or handoff) during the fetch keeps the card hidden.
            guard token == captureToken, phase == .capturing else { return }
            info = result
            phase = .ready
            message = nil
        } catch {
            guard token == captureToken, phase == .capturing else { return }
            phase = .failed
            message = failureMessage(for: error, platform: parsed.platform)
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
        message = nil
    }

    /// Mirrors the tracked job's lifecycle onto the card. Updates for any other
    /// job are ignored, and a hidden card (dismissed or handed off) is never
    /// resurrected by a still-running job.
    func sync(with job: DownloadJob?) {
        guard phase != .hidden, let job, job.id == jobID else { return }
        switch job.state {
        case .queued, .preparing, .downloading, .processing:
            phase = .downloading
            message = nil
        case .finished:
            phase = .finished
            message = nil
        case .failed:
            phase = .failed
            message = job.localizedOutcome(localization)
        case .cancelled:
            phase = .cancelled
            message = job.localizedOutcome(localization)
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

    private func failureMessage(for error: Error, platform: Platform?) -> String {
        if let kind = FailureClassification.kind(of: error, platform: platform) {
            // `.formatMismatch` is progress-only ("retrying…"); a card failure is terminal.
            return localization.failure(kind == .formatMismatch ? .network : kind)
        }
        if let description = (error as? LocalizedError)?.errorDescription, !description.isEmpty {
            return description
        }
        return localization.failure(.network)
    }
}
