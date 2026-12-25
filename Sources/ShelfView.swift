import SwiftUI

// MARK: - Drop handling

/// Shared link-drop extraction used by the Shelf window, the drop tiles, the
/// empty drop zone and the Drop Card. Delivers the raw URL or plain text.
@MainActor
enum LinkDrop {
    static func handle(
        _ providers: [NSItemProvider],
        onText: @escaping @MainActor (String) -> Void
    ) -> Bool {
        guard let provider = providers.first else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            if let url, url.scheme?.hasPrefix("http") == true {
                let text = url.absoluteString
                Task { @MainActor in onText(text) }
            } else {
                provider.loadItem(forTypeIdentifier: "public.plain-text", options: nil) { item, _ in
                    let text: String?
                    if let data = item as? Data {
                        text = String(data: data, encoding: .utf8)
                    } else if let string = item as? NSString {
                        text = string as String
                    } else if let url = item as? URL {
                        text = url.absoluteString
                    } else {
                        text = nil
                    }
                    guard let text else { return }
                    Task { @MainActor in onText(text) }
                }
            }
        }
        return true
    }
}

/// Shared link-drop handler used by the window, the drop tiles and the empty drop zone.
@MainActor
enum ShelfDrop {
    static func handle(_ providers: [NSItemProvider], model: AppModel) -> Bool {
        LinkDrop.handle(providers) { text in
            model.urlText = text.trimmingCharacters(in: .whitespacesAndNewlines)
            Task { @MainActor in await model.inspect() }
        }
    }
}

// MARK: - Shelf

/// The main window content: «الآن» active downloads, the «آخر ما نزّلت» grid, an empty
/// drop zone and the shortcut footer. The omnibox and actions live in the window toolbar.
struct ShelfView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localization.self) private var loc
    @State private var pendingDelete: DownloadJob?
    @State private var dropTileTargeted = false
    @State private var emptyTargeted = false

    private var query: String {
        model.urlText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isLinkQuery: Bool {
        query.lowercased().hasPrefix("http")
    }

    private var isFiltering: Bool {
        !query.isEmpty && !isLinkQuery
    }

    private var activeJobs: [DownloadJob] {
        model.jobs.filter(\.isActive).sorted { $0.startedAt > $1.startedAt }
    }

    private var recentJobs: [DownloadJob] {
        let base = model.jobs.filter { !$0.isActive }.sorted {
            ($0.finishedAt ?? $0.startedAt) > ($1.finishedAt ?? $1.startedAt)
        }
        guard isFiltering else { return base }
        return base.filter {
            $0.video.title.localizedCaseInsensitiveContains(query)
                || $0.video.channel.localizedCaseInsensitiveContains(query)
        }
    }

    private var inspectFailed: Bool {
        model.inspectError != nil && model.info == nil
    }

    private var showNow: Bool {
        model.isInspecting || inspectFailed || !activeJobs.isEmpty
            || (model.info == nil && !model.jobs.isEmpty)
    }

    private var isEmptyShelf: Bool {
        model.jobs.isEmpty && model.info == nil && model.inspectError == nil && !model.isInspecting
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if isEmptyShelf {
                emptyDropZone
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if showNow { nowSection }
                        recentSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .sheet(item: $pendingDelete) { job in
            DeleteSheet(job: job)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2)
                .fill(ToaColor.brandGold)
                .frame(width: 3, height: 20)
            Text(loc.t(.shelfTitle))
                .font(TOAFont.font(17, .bold))
                .foregroundStyle(ToaColor.brandHeading)
            countChip(model.jobs.count)
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    private func countChip(_ count: Int) -> some View {
        Text(verbatim: "\(count)")
            .font(TOAFont.latin(9, .semibold))
            .foregroundStyle(ToaColor.brandGoldInk)
            .padding(.horizontal, 6)
            .frame(height: 18)
            .background(ToaColor.brandGold.opacity(0.14), in: .capsule)
    }

    private func sectionHeader(_ title: String, count: Int? = nil) -> some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(ToaColor.brandGold)
                .frame(width: 2.5, height: 13)
            Text(title)
                .font(TOAFont.font(12.5, .bold))
                .foregroundStyle(ToaColor.brandHeading)
            if let count {
                countChip(count)
            }
        }
    }

    // MARK: Now

    private var nowSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(loc.t(.shelfNow), count: activeJobs.isEmpty ? nil : activeJobs.count)
            if model.isInspecting {
                inspectingCard
            }
            if inspectFailed {
                inspectErrorCard
            }
            if !activeJobs.isEmpty {
                ForEach(activeJobs) { job in
                    activeCard(job)
                }
            } else if !model.isInspecting && !inspectFailed && model.info == nil {
                dropTiles
            }
        }
    }

    private var inspectingCard: some View {
        HStack(spacing: 8) {
            TOALoaderMini(label: loc.t(.shelfReading), size: 20)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ToaCharcoal.surface, in: .rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(ToaCharcoal.border, lineWidth: 1) }
    }

    private var inspectErrorText: String {
        if model.inspectFailureKind == nil, let error = model.inspectError, !error.isEmpty {
            return error
        }
        if model.inspectFailureKind != nil || model.inspectError != nil {
            return FailureClassification.message(kind: model.inspectFailureKind, specific: model.inspectError, loc: loc)
        }
        return ""
    }

    private var inspectErrorCard: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(ToaCharcoal.warning)
            Text(inspectErrorText)
                .font(TOAFont.font(11))
                .foregroundStyle(ToaCharcoal.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Spacer(minLength: 4)
            Button {
                model.inspectError = nil
                model.inspectFailureKind = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(ToaCharcoal.textSecondary)
                    .frame(width: 22, height: 22)
                    .background(ToaCharcoal.textPrimary.opacity(0.06), in: .circle)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .help(loc.t(.cardCancel))
            .accessibilityLabel(loc.t(.cardCancel))
        }
        .padding(12)
        .background(ToaCharcoal.warningSoft, in: .rect(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(ToaCharcoal.warningBorder, lineWidth: 1) }
    }

    private var dropTiles: some View {
        HStack(spacing: 12) {
            dashTile(symbol: "arrow.down.doc", title: loc.t(.shelfDropHere), targeted: dropTileTargeted)
                .onDrop(of: [.url, .fileURL, .plainText], isTargeted: $dropTileTargeted) { providers in
                    ShelfDrop.handle(providers, model: model)
                }
            Button {
                model.pasteFromClipboard()
            } label: {
                dashTile(symbol: "doc.on.clipboard", title: loc.t(.shelfPasteAnywhere), targeted: false)
            }
            .buttonStyle(.plain)
        }
    }

    private func dashTile(symbol: String, title: String, targeted: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(targeted ? ToaColor.brandGold : ToaCharcoal.textSecondary)
            Text(title)
                .font(TOAFont.font(11.5, .semibold))
                .foregroundStyle(targeted ? ToaColor.brandGold : ToaCharcoal.textPrimary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .frame(height: 48)
        .background(targeted ? ToaColor.brandGold.opacity(0.08) : ToaCharcoal.surface.opacity(0.65), in: .rect(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(targeted ? ToaColor.brandGold : ToaCharcoal.border,
                              style: StrokeStyle(lineWidth: 1.2, dash: [6, 4]))
        }
        .contentShape(.rect(cornerRadius: 10))
    }

    private func activeCard(_ job: DownloadJob) -> some View {
        let progress = min(max(job.progress, 0), 1)
        let selected = model.selectedJobID == job.id
        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: 12) {
                Thumbnail(url: job.video.thumbnail, platform: job.video.resolvedPlatform)
                    .frame(width: 128, height: 72)
                    .clipShape(.rect(cornerRadius: 8))
                    .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(ToaCharcoal.border, lineWidth: 1) }
                    .overlay(alignment: .topLeading) {
                        PlatformBadge(platform: job.video.resolvedPlatform)
                            .padding(4)
                    }
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(job.video.title)
                            .font(TOAFont.font(12.5, .semibold))
                            .foregroundStyle(ToaCharcoal.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(verbatim: "\(Int(progress * 100))%")
                            .font(TOAFont.latin(10.5, .bold))
                            .monospacedDigit()
                            .foregroundStyle(ToaCharcoal.textPrimary)
                            .environment(\.layoutDirection, .leftToRight)
                        Button {
                            model.cancel(job)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(ToaCharcoal.textSecondary)
                                .frame(width: 22, height: 22)
                                .background(ToaCharcoal.textPrimary.opacity(0.06), in: .circle)
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .help(loc.t(.actionCancelDownload))
                        .accessibilityLabel(loc.t(.actionCancelDownload))
                    }
                    HStack(spacing: 6) {
                        StateBadge(state: job.state)
                        Text(activeDetail(job))
                            .font(TOAFont.font(9.5))
                            .foregroundStyle(ToaCharcoal.textSecondary)
                            .lineLimit(1)
                    }
                    activeProgressBar(progress)
                }
            }
        }
        .padding(10)
        .background(ToaCharcoal.surface, in: .rect(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(selected ? ToaColor.brandGold : ToaCharcoal.border, lineWidth: selected ? 1.5 : 1)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            model.select(job)
        }
    }

    private func activeProgressBar(_ progress: Double) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(ToaCharcoal.background.opacity(0.75))
                Capsule()
                    .fill(
                        LinearGradient(colors: [ToaColor.Gold.s500, ToaColor.brandGold],
                                       startPoint: .leading, endPoint: .trailing)
                    )
                    .frame(width: max(4, geo.size.width * progress))
            }
        }
        .frame(height: 6)
        .environment(\.layoutDirection, .leftToRight)
        .animation(.linear(duration: 0.2), value: progress)
    }

    private func activeDetail(_ job: DownloadJob) -> String {
        if job.isGallery == true, let done = job.doneCount, let total = job.mediaCount, total > 0 {
            return loc.downloaded(done: done, total: total)
        }
        if !job.detail.isEmpty { return job.detail }
        return loc.t(.statusPreparing)
    }

    // MARK: Recent

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(loc.t(.shelfRecent), count: recentJobs.count)
            if recentJobs.isEmpty {
                Text(loc.t(isFiltering ? .shelfNoResults : .shelfRecentEmpty))
                    .font(TOAFont.font(10.5))
                    .foregroundStyle(ToaCharcoal.textSecondary)
                    .padding(.vertical, 12)
            } else {
                LazyVGrid(columns: recentColumns, alignment: .leading, spacing: 14) {
                    ForEach(recentJobs) { job in
                        RecentCard(job: job) { pendingDelete = $0 }
                    }
                }
            }
        }
    }

    private var recentColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: 3)
    }

    // MARK: Empty shelf

    private var emptyDropZone: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(emptyTargeted ? ToaColor.brandGold.opacity(0.09) : ToaCharcoal.surface.opacity(0.7))
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(emptyTargeted ? ToaColor.brandGold : ToaCharcoal.border,
                              style: StrokeStyle(lineWidth: 1.5, dash: [8, 6]))
            VStack(spacing: 10) {
                TOASymbol(size: 46)
                Text(loc.t(.shelfEmptyTitle))
                    .font(TOAFont.font(18, .bold))
                    .foregroundStyle(ToaColor.brandHeading)
                Text(verbatim: "YouTube · X · Facebook · Instagram · TikTok")
                    .font(TOAFont.latin(10.5))
                    .foregroundStyle(ToaCharcoal.textSecondary)
                Text(loc.t(.shelfEmptyHint))
                    .font(TOAFont.font(10.5))
                    .foregroundStyle(ToaCharcoal.textSecondary)
            }
            .multilineTextAlignment(.center)
            .padding(28)
        }
        .frame(maxWidth: 600)
        .frame(maxHeight: 330)
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onDrop(of: [.url, .fileURL, .plainText], isTargeted: $emptyTargeted) { providers in
            ShelfDrop.handle(providers, model: model)
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 7) {
            keyCap("⌥⌘V")
            Text(loc.t(.shelfPasteHint))
            footerDivider
            keyCap("⌘K")
            Text(loc.t(.shelfPaletteHint))
            footerDivider
            keyCap("⌘⇧F")
            Text(loc.t(.shelfFolderHint))
            Spacer(minLength: 10)
            Text(loc.t(.shelfSavedTo))
            Text(verbatim: abbreviatedFolder)
                .font(TOAFont.latin(9))
                .lineLimit(1)
                .truncationMode(.middle)
                .environment(\.layoutDirection, .leftToRight)
        }
        .font(TOAFont.font(10))
        .foregroundStyle(ToaCharcoal.textSecondary)
        .padding(.horizontal, 16)
        .frame(height: 30)
        .background(.bar)
        .overlay(alignment: .top) {
            Rectangle().fill(ToaCharcoal.border).frame(height: 1)
        }
    }

    private var footerDivider: some View {
        Rectangle().fill(ToaCharcoal.border).frame(width: 1, height: 12)
    }

    private func keyCap(_ text: String) -> some View {
        Text(verbatim: text)
            .font(TOAFont.latin(8.5, .medium))
            .foregroundStyle(ToaCharcoal.textPrimary)
            .padding(.horizontal, 5)
            .frame(height: 16)
            .background(ToaCharcoal.surface, in: .rect(cornerRadius: 4))
            .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(ToaCharcoal.border, lineWidth: 0.8) }
    }

    private var abbreviatedFolder: String {
        model.downloadFolder.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
    }
}

// MARK: - Recent card

private struct RecentCard: View {
    @Environment(AppModel.self) private var model
    @Environment(Localization.self) private var loc
    @Environment(\.colorScheme) private var scheme
    let job: DownloadJob
    var onDelete: (DownloadJob) -> Void
    @State private var hover = false

    private var isSelected: Bool { model.selectedJobID == job.id }
    private var isGallery: Bool { job.isGallery == true }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            thumb
            Text(job.video.title)
                .font(TOAFont.font(11.5, .semibold))
                .foregroundStyle(ToaCharcoal.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 34, alignment: .topLeading)
            metaLine
            if let reason = job.localizedOutcome(loc), !reason.isEmpty {
                Text(reason)
                    .font(TOAFont.font(9))
                    .foregroundStyle(job.isFailed ? ToaCharcoal.error : ToaCharcoal.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(reason)
            }
        }
        .padding(8)
        .background(cardFill, in: .rect(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isSelected ? ToaColor.brandGold : ToaCharcoal.border,
                              lineWidth: isSelected ? 1.5 : 1)
        }
        .shadow(color: .black.opacity(hover && !isSelected && scheme != .dark ? 0.10 : 0), radius: 10, y: 4)
        .contentShape(.rect(cornerRadius: 12))
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.15)) { hover = hovering }
        }
        .onTapGesture {
            model.select(job)
        }
        .contextMenu { menu }
    }

    private var cardFill: Color {
        if isSelected {
            return scheme == .dark ? ToaColor.brandGold.opacity(0.14) : ToaColor.brandUiGreen.opacity(0.07)
        }
        return ToaCharcoal.surface
    }

    private var thumb: some View {
        Color.clear
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .overlay {
                Thumbnail(url: job.video.thumbnail, platform: job.video.resolvedPlatform)
            }
            .clipShape(.rect(cornerRadius: 9))
            .overlay {
                RoundedRectangle(cornerRadius: 9).strokeBorder(ToaCharcoal.border, lineWidth: 1)
            }
            .overlay(alignment: .topLeading) {
                PlatformBadge(platform: job.video.resolvedPlatform)
                    .padding(5)
            }
            .overlay(alignment: .bottomTrailing) {
                if let badge {
                    Text(badge.text)
                        .font(isGallery ? TOAFont.font(8.5, .semibold) : TOAFont.latin(8.5, .semibold))
                        .foregroundStyle(ToaColor.brandIvory)
                        .padding(.horizontal, 5)
                        .frame(height: 16)
                        .background(ToaColor.brandUiGreen.opacity(0.85), in: .capsule)
                        .padding(5)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if hover {
                    hoverActions.padding(5)
                }
            }
    }

    private var badge: (text: String, isDuration: Bool)? {
        if isGallery {
            return (loc.photosCount(job.mediaCount ?? job.video.imageCount ?? job.doneCount ?? 0), false)
        }
        return job.video.duration > 0 ? (job.video.duration.videoClock, true) : nil
    }

    private var hoverActions: some View {
        HStack(spacing: 4) {
            if job.state == .finished {
                cardAction(isGallery ? "photo.on.rectangle" : "play.fill",
                           help: isGallery ? loc.t(.cardOpenFolder) : loc.t(.actionOpenFile),
                           tint: ToaColor.brandGoldInk) {
                    model.open(job)
                }
                cardAction("folder", help: loc.t(.actionRevealFinder), tint: ToaCharcoal.textPrimary) {
                    model.reveal(job)
                }
            } else if job.isFailed {
                cardAction("arrow.clockwise", help: loc.t(.actionRetry), tint: ToaColor.brandGoldInk) {
                    model.retry(job)
                }
            }
            cardAction("trash", help: loc.t(.actionDelete), tint: ToaCharcoal.error) {
                onDelete(job)
            }
        }
    }

    private func cardAction(_ symbol: String, help: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 22, height: 22)
                .background(ToaCharcoal.surface.opacity(0.95), in: .circle)
                .overlay { Circle().strokeBorder(ToaCharcoal.border, lineWidth: 0.8) }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }

    private var metaLine: some View {
        HStack(spacing: 4) {
            if isGallery {
                Text(loc.t(.inspectorPhotos))
                    .font(TOAFont.font(8.5))
                metaDot
            } else {
                Text(verbatim: job.profile.name)
                    .font(TOAFont.latin(8.5))
                metaDot
                Text(verbatim: loc.qualityLabel(job.quality))
                    .font(job.quality == .maximum ? TOAFont.font(8.5) : TOAFont.latin(8.5))
                metaDot
            }
            Text(verbatim: (job.finishedAt ?? job.startedAt).stamp(loc.language))
                .font(TOAFont.font(8.5))
        }
        .foregroundStyle(ToaCharcoal.textSecondary)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }

    private var metaDot: some View {
        Text(verbatim: "·")
            .font(TOAFont.font(8.5))
            .foregroundStyle(ToaCharcoal.textSecondary.opacity(0.7))
    }

    @ViewBuilder
    private var menu: some View {
        if job.state == .finished {
            Button(loc.t(.actionOpen)) { model.open(job) }
            Button(loc.t(.actionRevealFinder)) { model.reveal(job) }
        }
        if job.isFailed {
            Button(loc.t(.actionRetry)) { model.retry(job) }
        }
        Divider()
        Button(loc.t(.actionTrash), role: .destructive) { onDelete(job) }
        Button(loc.t(.actionRemove)) { model.remove(job) }
    }
}

// MARK: - Atoms

struct Thumbnail: View {
    let url: URL?
    var platform: Platform = .youtube
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            Rectangle().fill(ToaCharcoal.textPrimary.opacity(0.06))
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: fallbackIcon)
                    .font(.system(size: 11, weight: .light))
                    .foregroundStyle(ToaCharcoal.textSecondary.opacity(0.55))
            }
        }
        .clipped()
        .task(id: url) {
            guard let url else { return }
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Safari/605.1.15",
                             forHTTPHeaderField: "User-Agent")
            request.setValue(url.absoluteString, forHTTPHeaderField: "Referer")
            guard let (data, _) = try? await URLSession.shared.data(for: request) else { return }
            image = NSImage(data: data)
        }
    }

    private var fallbackIcon: String {
        switch platform {
        case .youtube: "play.rectangle"
        case .x: "at"
        case .facebook: "video"
        case .instagram: "camera"
        case .tiktok: "music.note"
        }
    }
}

struct PlatformBadge: View {
    let platform: Platform

    var body: some View {
        Text(platform.short)
            .font(.system(size: 8, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 4)
            .frame(height: 15)
            .background(color.opacity(0.1), in: .capsule)
    }

    private var color: Color {
        switch platform {
        case .youtube: Color(red: 0.80, green: 0.16, blue: 0.14)
        case .x: ToaCharcoal.textPrimary
        case .facebook: Color(red: 0.09, green: 0.36, blue: 0.75)
        case .instagram: Color(red: 0.60, green: 0.24, blue: 0.55)
        case .tiktok: Color(red: 0.15, green: 0.15, blue: 0.17)
        }
    }
}

struct StateBadge: View {
    @Environment(Localization.self) private var loc
    let state: DownloadJob.State

    var body: some View {
        Text(label)
            .font(TOAFont.font(9, .medium))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .frame(height: 18)
            .background(color.opacity(0.1), in: .capsule)
    }

    private var label: String {
        switch state {
        case .queued: loc.t(.stateQueued)
        case .preparing: loc.t(.statePreparing)
        case .downloading: loc.t(.stateDownloading)
        case .processing: loc.t(.stateProcessing)
        case .finished: loc.t(.stateFinished)
        case .failed: loc.t(.stateFailed)
        case .cancelled: loc.t(.stateCancelled)
        }
    }

    private var color: Color {
        switch state {
        case .finished: ToaCharcoal.success
        case .failed: ToaCharcoal.error
        case .cancelled: ToaCharcoal.textSecondary
        default: ToaCharcoal.accentText
        }
    }
}
