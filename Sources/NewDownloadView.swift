import SwiftUI

enum QueueFilter: String, CaseIterable, Identifiable {
    case all, active, done
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: "الكل"
        case .active: "جارٍ التنزيل"
        case .done: "مكتمل"
        }
    }
}

struct QueueView: View {
    @Environment(AppModel.self) private var model
    @State private var filter: QueueFilter = .all
    @State private var pendingDelete: DownloadJob?

    private var activeJobs: [DownloadJob] {
        model.jobs.filter(\.isActive).sorted { $0.startedAt > $1.startedAt }
    }

    private var doneJobs: [DownloadJob] {
        model.jobs.filter { !$0.isActive }.sorted {
            ($0.finishedAt ?? $0.startedAt) > ($1.finishedAt ?? $1.startedAt)
        }
    }

    private var isEmpty: Bool {
        model.jobs.isEmpty && model.info == nil && !model.isInspecting
    }

    var body: some View {
        Group {
            if isEmpty {
                EmptyState()
            } else {
                VStack(spacing: 0) {
                    filterBar
                    list
                    footer
                }
            }
        }
        .sheet(item: $pendingDelete) { job in
            DeleteSheet(job: job)
        }
    }

    private var filterBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(ToaColor.brandGold)
                    .frame(width: 3, height: 18)
                Text("التنزيلات")
                    .font(TOAFont.font(15, .bold))
                    .foregroundStyle(ToaColor.brandHeading)
                Text("\(model.jobs.count)")
                    .font(TOAFont.latin(9, .semibold))
                    .foregroundStyle(ToaColor.brandGoldInk)
                    .padding(.horizontal, 6)
                    .frame(height: 18)
                    .background(ToaColor.brandGold.opacity(0.14), in: .capsule)
            }

            TextField("الصق رابط الفيديو", text: Binding(
                get: { model.urlText },
                set: { model.urlText = $0 }
            ))
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 11.5))
            .frame(maxWidth: 340)
            .focusEffectDisabled()
            .onSubmit { Task { await model.inspect() } }

            Button {
                if model.info != nil { model.enqueue() } else { Task { await model.inspect() } }
            } label: {
                Label(model.info != nil ? "تنزيل" : "تحقق",
                      systemImage: model.info != nil ? "arrow.down.to.line.compact" : "magnifyingglass")
                    .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(.borderedProminent)
            .tint(ToaColor.brandGold)
            .foregroundStyle(ToaColor.brandUiGreen)
            .disabled(model.urlText.isEmpty || model.isInspecting)

            Spacer()

            Picker("", selection: $filter) {
                ForEach(QueueFilter.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 240)
            .font(TOAFont.font(10.5))
            .focusEffectDisabled()

            if let active = activeJobs.first {
                HStack(spacing: 6) {
                    Circle()
                        .fill(ToaColor.brandGold)
                        .frame(width: 6, height: 6)
                    Text("جارٍ التنزيل")
                        .font(TOAFont.font(9.5, .semibold))
                        .foregroundStyle(ToaColor.brandGoldInk)
                    Text(active.video.title)
                        .font(TOAFont.font(9.5))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                        .lineLimit(1)
                        .frame(maxWidth: 170, alignment: .leading)
                    ProgressView(value: active.progress)
                        .tint(ToaColor.brandGold)
                        .controlSize(.small)
                        .frame(width: 96)
                    Text("\(Int(active.progress * 100))%")
                        .font(TOAFont.latin(9, .bold))
                        .foregroundStyle(ToaColor.brandGoldInk)
                        .monospacedDigit()
                }
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(ToaColor.brandGold.opacity(0.1), in: .capsule)
                .overlay { Capsule().strokeBorder(ToaColor.brandGold.opacity(0.35), lineWidth: 1) }
            }

        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(ToaCharcoal.surface)
        .overlay(alignment: .bottom) {
            LinearGradient(colors: [.clear, ToaColor.brandGold.opacity(0.55), ToaColor.brandGold.opacity(0.55), .clear],
                           startPoint: .leading, endPoint: .trailing)
                .frame(height: 1)
        }
    }

    private var list: some View {
        List {
            if filter != .done && !activeJobs.isEmpty {
                Section("جارٍ التنزيل") {
                    ForEach(activeJobs) { job in
                        QueueRow(job: job) { pendingDelete = $0 }
                            .listRowBackground(model.selectedJobID == job.id ? ToaColor.brandGold.opacity(0.13) : Color.clear)
                            .contextMenu { rowMenu(job) }
                    }
                }
            }

            if model.isInspecting {
                Section {
                    TOALoaderMini(label: "جارٍ قراءة بيانات الفيديو…")
                }
            } else if let error = model.inspectError {
                Section {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(ToaCharcoal.warning)
                        Text(error)
                            .font(.system(size: 11))
                            .textSelection(.enabled)
                    }
                }
            }

            if filter != .active && !doneJobs.isEmpty {
                ForEach(doneJobs.prefix(200)) { job in
                    QueueRow(job: job) { pendingDelete = $0 }
                        .listRowBackground(model.selectedJobID == job.id ? ToaColor.brandGold.opacity(0.13) : Color.clear)
                        .contextMenu { rowMenu(job) }
                }
            }
        }
        .listStyle(.inset)
        .scrollContentBackground(.hidden)
        .background(ToaCharcoal.surface)
        .tint(ToaColor.brandGold)
        .focusEffectDisabled()
    }

    private func rowMenu(_ job: DownloadJob) -> some View {
        Group {
            if job.state == .finished {
                Button("فتح") { model.open(job) }
                Button("إظهار في Finder") { model.reveal(job) }
            }
            if case .failed = job.state {
                Button("إعادة المحاولة") { model.retry(job) }
            }
            Divider()
            Button("نقل الملف إلى سلة المهملات", role: .destructive) { pendingDelete = job }
            Button("إزالة من القائمة") { model.remove(job) }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Text("⌥⌘V")
                .font(.system(size: 9, weight: .medium))
                .padding(.horizontal, 5)
                .frame(height: 16)
                .background(ToaCharcoal.surface, in: .rect(cornerRadius: 4))
                .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(ToaCharcoal.border, lineWidth: 0.8) }
            Text("الصق من أي مكان")
            Divider().frame(height: 12)
            Text("⌘K")
                .font(.system(size: 9, weight: .medium))
                .padding(.horizontal, 5)
                .frame(height: 16)
                .background(ToaCharcoal.surface, in: .rect(cornerRadius: 4))
                .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(ToaCharcoal.border, lineWidth: 0.8) }
            Text("لوحة الأوامر")
            Spacer()
            Text("الحفظ في مجلد الأفلام")
        }
        .font(.system(size: 10))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .frame(height: 30)
        .background(.bar)
    }
}

// MARK: - Row

struct QueueRow: View {
    @Environment(AppModel.self) private var model
    let job: DownloadJob
    var onDelete: ((DownloadJob) -> Void)? = nil

    var body: some View {
        HStack(spacing: 10) {
            Thumbnail(url: job.video.thumbnail, platform: job.video.resolvedPlatform)
                .frame(width: job.isActive ? 56 : 48, height: job.isActive ? 56 : 27)
                .clipShape(.rect(cornerRadius: job.isActive ? 8 : 6))

            VStack(alignment: .leading, spacing: 2) {
                Text(job.video.title)
                    .font(TOAFont.font(12, .medium))
                    .lineLimit(1)

                HStack(spacing: 5) {
                    PlatformBadge(platform: job.video.resolvedPlatform)
                    if job.isActive {
                        Text(job.detail.isEmpty ? "…" : job.detail)
                    } else if let finished = job.finishedAt {
                        Text(finished.toaStamp)
                    }
                }
                .font(TOAFont.font(9.5))
                .foregroundStyle(.secondary)

                if job.isActive {
                    ProgressView(value: job.progress)
                        .tint(ToaColor.brandGold)
                        .controlSize(.small)
                } else if let reason = job.outcomeDetail {
                    Text(reason)
                        .font(TOAFont.font(9.5))
                        .foregroundStyle(job.isFailed ? ToaCharcoal.error : ToaCharcoal.textSecondary)
                        .lineLimit(2)
                        .help(reason)
                }
            }

            Spacer(minLength: 8)

            if job.isGallery == true {
                // Galleries have no format or quality: one chip spans both cells.
                Text("صور ×\(job.mediaCount ?? job.video.imageCount ?? job.doneCount ?? 0)")
                    .font(TOAFont.font(8.5, .semibold))
                    .foregroundStyle(ToaColor.brandGoldInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 4)
                    .frame(height: 16)
                    .background(ToaColor.brandGold.opacity(0.14), in: .capsule)
                    .frame(width: 128, alignment: .leading)
            } else {
                Text(job.profile.name)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                    .frame(width: 76, alignment: .leading)

                Text(job.quality == .maximum ? "الأقصى" : "\(job.quality.rawValue)p")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                    .frame(width: 42, alignment: .leading)
            }

            if job.isActive {
                Text("\(Int(job.progress * 100))%")
                    .font(.system(size: 10, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 34, alignment: .trailing)
                Button {
                    model.cancel(job)
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
                .help("إلغاء التنزيل")
            } else {
                StateBadge(state: job.state)
                if job.state == .finished {
                    Button { model.open(job) } label: { Image(systemName: "play.fill") }
                        .buttonStyle(.borderless)
                        .help("فتح الملف")
                    Button { model.reveal(job) } label: { Image(systemName: "folder") }
                        .buttonStyle(.borderless)
                        .help("إظهار في Finder")
                } else if case .failed = job.state {
                    Button("إعادة المحاولة") { model.retry(job) }
                        .buttonStyle(.borderless)
                        .font(.system(size: 10))
                }
                if let onDelete {
                    Button { onDelete(job) } label: { Image(systemName: "trash") }
                        .buttonStyle(.borderless)
                        .foregroundStyle(ToaCharcoal.error)
                        .help("حذف")
                }
            }
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .onTapGesture {
            model.selectedJobID = job.id
            if !model.inspectorVisible { model.inspectorVisible = true }
        }
    }
}

// MARK: - Empty state

struct EmptyState: View {
    @Environment(AppModel.self) private var model
    @State private var pendingDelete: DownloadJob?
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var model = model
        ContentUnavailableView {
            VStack(spacing: 10) {
                TOADigitalLogo(height: 64)
                Text("الصق رابطًا لتبدأ")
                    .font(.title2.weight(.semibold))
            }
        } description: {
            Text("يوتيوب، إكس، فيسبوك، إنستقرام، تيك توك — أو أفلت الرابط على النافذة.")
        } actions: {
            HStack(spacing: 8) {
                TextField("الصق رابط الفيديو", text: $model.urlText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 320)
                    .focused($focused)
                    .onSubmit { Task { await model.inspect() } }

                Button("تنزيل") {
                    Task {
                        await model.inspect()
                        if model.info != nil { model.enqueue() }
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(ToaColor.brandGold)
                .foregroundStyle(ToaColor.brandUiGreen)
                .disabled(model.urlText.isEmpty || model.isInspecting)
            }
        }
        .onAppear { focused = true }
        .sheet(item: $pendingDelete) { job in
            DeleteSheet(job: job)
        }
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
    let state: DownloadJob.State

    var body: some View {
        Text(label)
            .font(.system(size: 9, weight: .medium))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .frame(height: 18)
            .background(color.opacity(0.1), in: .capsule)
    }

    private var label: String {
        switch state {
        case .queued: "في الانتظار"
        case .preparing: "تجهيز"
        case .downloading: "تنزيل"
        case .processing: "معالجة"
        case .finished: "مكتمل"
        case .failed: "تعذّر"
        case .cancelled: "ملغى"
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

extension Notification.Name {
    static let openLibrary = Notification.Name("toa.openLibrary")
    static let openQueue = Notification.Name("toa.openQueue")
}

struct RowButtonStyle: ButtonStyle {
    var accent = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 10, weight: .medium))
            .padding(.horizontal, 8)
            .frame(height: 22)
            .foregroundStyle(accent ? ToaColor.brandGoldInk : ToaCharcoal.textPrimary)
            .background(ToaCharcoal.surface.opacity(configuration.isPressed ? 0.5 : 0.8), in: .rect(cornerRadius: 5))
            .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(ToaCharcoal.border, lineWidth: 1) }
    }
}
