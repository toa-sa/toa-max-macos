import SwiftUI

struct LibraryView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var pendingDelete: DownloadJob?

    private var items: [DownloadJob] {
        let base = model.jobs.filter { !$0.isActive }.sorted {
            ($0.finishedAt ?? $0.startedAt) > ($1.finishedAt ?? $1.startedAt)
        }
        guard !query.isEmpty else { return base }
        return base.filter {
            $0.video.title.localizedCaseInsensitiveContains(query)
                || $0.video.channel.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            header
            if items.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(items) { job in
                            row(job)
                                .padding(.horizontal, 16)
                                .background(model.selectedJobID == job.id ? ToaColor.brandGold.opacity(0.13) : Color.clear)
                                .overlay(alignment: .bottom) {
                                    Rectangle().fill(ToaCharcoal.border.opacity(0.6)).frame(height: 1)
                                }
                                .contextMenu { menu(job) }
                        }
                    }
                }
                .background(ToaCharcoal.surface)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(ToaCharcoal.surface)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    model.openFolder()
                } label: {
                    Label("فتح المجلد", systemImage: "folder")
                }
                if let job = items.first(where: { $0.id == model.selectedJobID }) {
                    Button(role: .destructive) {
                        pendingDelete = job
                    } label: {
                        Label("حذف", systemImage: "trash")
                    }
                }
            }
        }
        .sheet(item: $pendingDelete) { job in
            DeleteSheet(job: job)
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 10))
                .foregroundStyle(ToaCharcoal.textSecondary)
            TextField("بحث بالعنوان أو القناة", text: $query)
                .textFieldStyle(.plain)
                .font(TOAFont.font(11))
                .frame(width: 220)
            Spacer()
            Text("\(items.count) عنصر")
                .font(TOAFont.font(10))
                .foregroundStyle(ToaCharcoal.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(ToaCharcoal.surface)
        .overlay(alignment: .bottom) {
            Rectangle().fill(ToaCharcoal.border).frame(height: 1)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("العنوان")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("المنصة").frame(width: 54, alignment: .leading)
            Text("الصيغة").frame(width: 78, alignment: .leading)
            Text("الجودة").frame(width: 46, alignment: .leading)
            Text("الحالة").frame(width: 62, alignment: .leading)
            Text("التاريخ").frame(width: 112, alignment: .leading)
            Color.clear.frame(width: 22, height: 1)
        }
        .font(TOAFont.font(9.5, .bold))
        .foregroundStyle(ToaCharcoal.textSecondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
        .background(ToaCharcoal.background.opacity(0.6))
        .overlay(alignment: .bottom) {
            Rectangle().fill(ToaCharcoal.border).frame(height: 1)
        }
    }

    private func row(_ job: DownloadJob) -> some View {
        HStack(spacing: 8) {
            Text(job.video.title)
                .font(TOAFont.font(11.5, .medium))
                .foregroundStyle(ToaCharcoal.textPrimary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            PlatformBadge(platform: job.video.resolvedPlatform)
                .frame(width: 54, alignment: .leading)

            if job.isGallery == true {
                Text("صور ×\(job.mediaCount ?? job.video.imageCount ?? job.doneCount ?? 0)")
                    .font(TOAFont.font(9.5))
                    .foregroundStyle(ToaCharcoal.textSecondary)
                    .frame(width: 78, alignment: .leading)

                Text("—")
                    .font(TOAFont.font(9.5))
                    .foregroundStyle(ToaCharcoal.textSecondary)
                    .frame(width: 46, alignment: .leading)
            } else {
                Text(job.profile.name)
                    .font(TOAFont.latin(9.5))
                    .foregroundStyle(ToaCharcoal.textSecondary)
                    .frame(width: 78, alignment: .leading)

                Text(job.quality == .maximum ? "الأقصى" : "\(job.quality.rawValue)p")
                    .font(TOAFont.font(9.5))
                    .foregroundStyle(ToaCharcoal.textSecondary)
                    .frame(width: 46, alignment: .leading)
            }

            StateBadge(state: job.state)
                .frame(width: 62, alignment: .leading)

            Text((job.finishedAt ?? job.startedAt).toaStamp)
                .font(TOAFont.font(9.5))
                .foregroundStyle(ToaCharcoal.textSecondary)
                .frame(width: 112, alignment: .leading)

            Button {
                pendingDelete = job
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(ToaCharcoal.error.opacity(0.9))
                    .frame(width: 22)
            }
            .buttonStyle(.borderless)
            .help("حذف")
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        .onTapGesture {
            model.selectedJobID = job.id
            if !model.inspectorVisible { model.inspectorVisible = true }
        }
    }

    private func menu(_ job: DownloadJob) -> some View {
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

    private var emptyState: some View {
        ContentUnavailableView {
            Label(query.isEmpty ? "لا توجد تنزيلات بعد" : "لا نتائج", systemImage: "square.stack")
        } description: {
            Text(query.isEmpty ? "ابدأ من التنزيلات وستظهر الملفات هنا." : "جرّب كلمة أخرى.")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
