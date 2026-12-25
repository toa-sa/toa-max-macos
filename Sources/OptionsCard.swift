import SwiftUI

struct InspectorView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localization.self) private var loc
    @State private var pendingDelete: DownloadJob?
    @Environment(\.colorScheme) private var scheme

    private var charcoal: Bool { scheme == .dark }
    private var selectedFill: Color { charcoal ? ToaColor.brandGold.opacity(0.16) : ToaColor.brandUiGreen }
    private var selectedBorder: Color { charcoal ? ToaColor.brandGold.opacity(0.45) : .clear }

    private var selectedJob: DownloadJob? { model.selectedJob }
    private var info: VideoInfo? { model.info ?? selectedJob?.video }
    private var isNew: Bool { model.info != nil }

    var body: some View {
        Group {
            if let info {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        header(info)
                        preview(info)
                        meta(info)
                        goldLine
                        if isNew {
                            if info.imageCount != nil {
                                galleryNote
                            } else {
                                formats
                                if !model.profile.isAudio {
                                    quality
                                    speed
                                }
                            }
                        } else if let job = selectedJob {
                            jobSummary(job)
                        }
                        folderLine
                        Spacer(minLength: 6)
                        actions
                    }
                    .padding(14)
                }
                .background(ToaCharcoal.surface)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "sidebar.right")
                        .font(.system(size: 20, weight: .light))
                        .foregroundStyle(ToaCharcoal.textSecondary.opacity(0.5))
                    Text(loc.t(.inspectorEmptyTitle))
                        .font(TOAFont.font(13, .semibold))
                    Text(loc.t(.inspectorEmptyHint))
                        .font(TOAFont.font(10.5))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(ToaCharcoal.surface)
            }
        }
        .sheet(item: $pendingDelete) { job in
            DeleteSheet(job: job)
        }
    }

    private func header(_ info: VideoInfo) -> some View {
        HStack(spacing: 6) {
            Text(loc.t(.inspectorDetails))
                .font(TOAFont.font(12, .bold))
                .foregroundStyle(ToaColor.brandHeading)
            Spacer()
            if isNew {
                Text(loc.t(.inspectorNew))
                    .font(TOAFont.font(9, .semibold))
                    .foregroundStyle(ToaColor.brandGoldInk)
                    .padding(.horizontal, 7)
                    .frame(height: 18)
                    .background(ToaColor.brandGold.opacity(0.15), in: .capsule)
            } else if let job = selectedJob {
                StateBadge(state: job.state)
            }
            Button {
                model.info = nil
                model.selectedJobID = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(ToaCharcoal.textSecondary)
                    .frame(width: 20, height: 20)
                    .background(ToaCharcoal.textPrimary.opacity(0.05), in: .circle)
            }
            .buttonStyle(.plain)
            .help(loc.t(.inspectorClose))
            .accessibilityLabel(loc.t(.inspectorClose))
        }
    }

    private func preview(_ info: VideoInfo) -> some View {
        Thumbnail(url: info.thumbnail, platform: info.resolvedPlatform)
            .frame(height: 150)
            .frame(maxWidth: .infinity)
            .clipShape(.rect(cornerRadius: 9))
            .overlay(alignment: .bottomLeading) {
                PlatformBadge(platform: info.resolvedPlatform)
                    .padding(7)
            }
    }

    private func meta(_ info: VideoInfo) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(info.title)
                .font(TOAFont.font(12, .semibold))
                .foregroundStyle(ToaCharcoal.textPrimary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 6) {
                Text(info.channel)
                    .lineLimit(1)
                if info.duration > 0 {
                    Text("·")
                    Text(info.duration.videoClock)
                        .font(TOAFont.latin(9))
                }
                if let views = info.viewCount {
                    Text("·")
                    Text(views.shortCount)
                        .font(TOAFont.latin(9))
                }
            }
            .font(TOAFont.font(9.5))
            .foregroundStyle(ToaCharcoal.textSecondary)
        }
    }

    private var goldLine: some View {
        LinearGradient(colors: [.clear, ToaColor.brandGold.opacity(0.65), ToaColor.Gold.s200, ToaColor.brandGold.opacity(0.65), .clear],
                       startPoint: .leading, endPoint: .trailing)
            .frame(height: 1.5)
            .padding(.vertical, 1)
    }

    private var formats: some View {
        VStack(alignment: .leading, spacing: 6) {
            label(loc.t(.inspectorFormat))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                ForEach(MediaProfile.allCases) { profile in
                    Button {
                        model.profile = profile
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: profile.symbol)
                                .font(.system(size: 10, weight: .medium))
                                .frame(width: 13)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(profile.name)
                                    .font(TOAFont.latin(9.5, .semibold))
                                    .lineLimit(1)
                                Text(loc.profileHint(profile))
                                    .font(TOAFont.font(8))
                                    .foregroundStyle(model.profile == profile ? ToaColor.Gold.s200.opacity(0.8) : ToaCharcoal.textSecondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(model.profile == profile ? ToaColor.Gold.s200 : ToaCharcoal.textPrimary)
                        .padding(.horizontal, 7)
                        .frame(height: 38)
                        .background(model.profile == profile ? selectedFill : ToaCharcoal.background.opacity(0.55), in: .rect(cornerRadius: 8))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(model.profile == profile ? selectedBorder : ToaCharcoal.border, lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var quality: some View {
        VStack(alignment: .leading, spacing: 6) {
            label(loc.t(.inspectorQuality))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 4), spacing: 4) {
                ForEach(QualityCap.allCases) { cap in
                    let available = cap == .maximum || (info?.heights.contains(cap.rawValue) ?? false)
                    Button {
                        model.quality = cap
                    } label: {
                        Text(loc.qualityShortLabel(cap))
                            .font(cap == .maximum ? TOAFont.font(9.5, model.quality == cap ? .semibold : .regular)
                                                  : TOAFont.latin(9, model.quality == cap ? .semibold : .regular))
                            .foregroundStyle(model.quality == cap ? ToaColor.Gold.s200
                                             : (available ? ToaCharcoal.textSecondary : ToaCharcoal.textSecondary.opacity(0.35)))
                            .frame(maxWidth: .infinity)
                            .frame(height: 22)
                            .background(model.quality == cap ? selectedFill : ToaCharcoal.background.opacity(0.55), in: .capsule)
                            .overlay { Capsule().strokeBorder(model.quality == cap ? selectedBorder : ToaCharcoal.border, lineWidth: 0.9) }
                    }
                    .buttonStyle(.plain)
                    .disabled(!available)
                }
            }
        }
    }

    private var speed: some View {
        VStack(alignment: .leading, spacing: 6) {
            label(loc.t(.inspectorSpeed))
            HStack(spacing: 4) {
                ForEach(DownloadSpeed.allCases) { item in
                    Button {
                        model.speed = item
                    } label: {
                        Text(loc.speedTitle(item))
                            .font(TOAFont.font(9.5, model.speed == item ? .semibold : .regular))
                            .foregroundStyle(model.speed == item ? ToaColor.Gold.s200 : ToaCharcoal.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 22)
                            .background(model.speed == item ? selectedFill : ToaCharcoal.background.opacity(0.55), in: .capsule)
                            .overlay { Capsule().strokeBorder(model.speed == item ? selectedBorder : ToaCharcoal.border, lineWidth: 0.9) }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var galleryNote: some View {
        HStack(spacing: 6) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 10))
            Text(loc.t(.inspectorGalleryNote))
                .font(TOAFont.font(9.5))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(ToaCharcoal.textSecondary)
        .padding(.horizontal, 9)
        .frame(minHeight: 28)
        .background(ToaCharcoal.background.opacity(0.55), in: .rect(cornerRadius: 6))
    }

    private func jobSummary(_ job: DownloadJob) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            label(loc.t(.inspectorSettings))
            if job.isGallery == true {
                summaryRow(loc.t(.inspectorType), loc.t(.inspectorPhotos))
                summaryRow(loc.t(.inspectorCount), "\(job.mediaCount ?? job.video.imageCount ?? job.doneCount ?? 0)")
            } else {
                summaryRow(loc.t(.inspectorFormat), job.profile.name)
                summaryRow(loc.t(.inspectorQuality), loc.qualityLabel(job.quality))
                summaryRow(loc.t(.inspectorSpeed), loc.speedTitle(job.speed))
            }
            if let finished = job.finishedAt {
                summaryRow(loc.t(.inspectorDate), finished.stamp(loc.language))
            }
            if let reason = job.localizedOutcome(loc), !reason.isEmpty {
                reasonRow(job, reason)
            }
            if let technical = job.technicalDetail, !technical.isEmpty {
                technicalDetails(technical)
            }
        }
    }

    /// Failure/cancel reason block; wraps so the full sentence is readable.
    private func reasonRow(_ job: DownloadJob, _ reason: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(loc.t(.inspectorReason))
                .font(TOAFont.font(10))
                .foregroundStyle(ToaCharcoal.textSecondary)
            Text(reason)
                .font(TOAFont.font(10, .medium))
                .foregroundStyle(job.isFailed ? ToaCharcoal.error : ToaCharcoal.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(ToaCharcoal.background.opacity(0.55), in: .rect(cornerRadius: 6))
    }

    /// Raw tool output for a failed job; collapsed, monospaced and left-to-right.
    private func technicalDetails(_ text: String) -> some View {
        DisclosureGroup {
            Text(text)
                .font(ToaFont.mono(9.5))
                .foregroundStyle(ToaCharcoal.textSecondary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
                .environment(\.layoutDirection, .leftToRight)
        } label: {
            Text(loc.t(.inspectorTechnicalDetails))
                .font(TOAFont.font(9.5, .semibold))
                .foregroundStyle(ToaCharcoal.textSecondary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(ToaCharcoal.background.opacity(0.55), in: .rect(cornerRadius: 6))
        .overlay {
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(ToaCharcoal.border.opacity(0.6), lineWidth: 0.8)
        }
    }

    private func summaryRow(_ name: String, _ value: String) -> some View {
        HStack {
            Text(name)
                .font(TOAFont.font(10))
                .foregroundStyle(ToaCharcoal.textSecondary)
            Spacer()
            Text(value)
                .font(TOAFont.font(10, .medium))
                .foregroundStyle(ToaCharcoal.textPrimary)
        }
        .padding(.horizontal, 9)
        .frame(height: 26)
        .background(ToaCharcoal.background.opacity(0.55), in: .rect(cornerRadius: 6))
    }

    private var folderLine: some View {
        HStack(spacing: 5) {
            Image(systemName: "folder")
                .font(.system(size: 9))
            Text(model.downloadFolder.path.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                .font(TOAFont.latin(9))
                .lineLimit(1)
                .truncationMode(.middle)
                .environment(\.layoutDirection, .leftToRight)
        }
        .foregroundStyle(ToaCharcoal.textSecondary.opacity(0.9))
    }

    @ViewBuilder
    private var actions: some View {
        if isNew {
            Button {
                model.enqueue()
            } label: {
                Label(loc.t(.actionStartDownload), systemImage: "arrow.down.to.line.compact")
                    .font(TOAFont.font(12, .bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .foregroundStyle(ToaColor.brandUiGreen)
                    .background(ToaColor.brandGold, in: .rect(cornerRadius: 8))
            }
            .buttonStyle(.plain)
        } else if let job = selectedJob {
            HStack(spacing: 6) {
                if job.state == .finished {
                    Button {
                        model.open(job)
                    } label: {
                        Label(loc.t(.actionOpen), systemImage: "play.fill")
                            .font(TOAFont.font(10.5, .bold))
                            .padding(.horizontal, 12)
                            .frame(height: 28)
                            .foregroundStyle(ToaColor.brandUiGreen)
                            .background(ToaColor.brandGold, in: .rect(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)

                    Button {
                        model.reveal(job)
                    } label: {
                        Label(loc.t(.actionReveal), systemImage: "folder")
                            .font(TOAFont.font(10.5))
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(ToaCharcoal.background.opacity(0.6), in: .rect(cornerRadius: 7))
                            .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(ToaCharcoal.border, lineWidth: 1) }
                    }
                    .buttonStyle(.plain)
                } else if case .failed = job.state {
                    Button(loc.t(.actionRetry)) { model.retry(job) }
                        .font(TOAFont.font(10.5, .bold))
                }

                Spacer()

                Button {
                    pendingDelete = job
                } label: {
                    Label(loc.t(.actionDelete), systemImage: "trash")
                        .font(TOAFont.font(10.5))
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .foregroundStyle(ToaCharcoal.error)
                        .background(ToaCharcoal.error.opacity(0.06), in: .rect(cornerRadius: 7))
                        .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(ToaCharcoal.error.opacity(0.25), lineWidth: 1) }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(TOAFont.font(9.5, .bold))
            .foregroundStyle(ToaCharcoal.textSecondary)
    }
}
