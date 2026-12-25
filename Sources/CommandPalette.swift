import SwiftUI

struct CommandPaletteView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openSettings) private var openSettings
    @State private var query = ""
    @FocusState private var focused: Bool

    struct PaletteAction: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String?
        let symbol: String
        let shortcut: String?
        let run: () -> Void
    }

    private var actions: [PaletteAction] {
        [
            .init(title: "لصق وتنزيل", subtitle: "من الحافظة", symbol: "doc.on.clipboard", shortcut: "⌘V") {
                model.pasteFromClipboard()
            },
            .init(title: "تنزيل بصيغة", subtitle: gallerySubtitle, symbol: "arrow.down.to.line.compact", shortcut: "⌘↩") {
                model.enqueue()
            },
            .init(title: "فتح مجلد التنزيلات", subtitle: nil, symbol: "folder", shortcut: "⌘⇧F") {
                model.openFolder()
            },
            .init(title: "إعادة المحاولة", subtitle: "لآخر تنزيل فاشل", symbol: "arrow.clockwise", shortcut: "⌘R") {
                model.retrySelected()
            },
            .init(title: model.sidebarVisible ? "إخفاء الشريط الجانبي" : "إظهار الشريط الجانبي",
                  subtitle: nil, symbol: "sidebar.left", shortcut: "⌘⌥S") {
                model.sidebarVisible.toggle()
            },
            .init(title: model.inspectorVisible ? "إخفاء المفتش" : "إظهار المفتش",
                  subtitle: nil, symbol: "sidebar.right", shortcut: "⌘⌥I") {
                model.inspectorVisible.toggle()
            },
            .init(title: "التحقق من الأدوات", subtitle: "yt-dlp · FFmpeg · Deno", symbol: "wrench.and.screwdriver", shortcut: "⌘⇧R") {
                Task { await model.checkTools() }
            },
            .init(title: "الإعدادات", subtitle: nil, symbol: "gearshape", shortcut: "⌘,") {
                openSettings()
                NSApp.activate(ignoringOtherApps: true)
            }
        ]
    }

    private var gallerySubtitle: String {
        if let count = model.info?.imageCount {
            return "تنزيل \(count) صور"
        }
        return "\(model.profile.name) · \(model.quality.label)"
    }

    private var filtered: [PaletteAction] {
        guard !query.isEmpty else { return actions }
        return actions.filter {
            $0.title.localizedCaseInsensitiveContains(query)
                || ($0.subtitle?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(ToaCharcoal.accentText)
                TextField("اكتب أمرًا أو رابطًا…", text: $query)
                    .textFieldStyle(.plain)
                    .font(TOAFont.font(14))
                    .focused($focused)
                    .onSubmit(runFirst)
                Text("esc")
                    .font(TOAFont.latin(8.5))
                    .foregroundStyle(ToaCharcoal.textSecondary)
                    .padding(.horizontal, 5)
                    .frame(height: 17)
                    .background(ToaCharcoal.textPrimary.opacity(0.05), in: .rect(cornerRadius: 4))
            }
            .padding(.horizontal, 14)
            .frame(height: 50)

            Divider().opacity(0.6)

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    Text("الإجراءات")
                        .font(TOAFont.font(9, .bold))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                        .padding(.horizontal, 14)
                        .padding(.top, 8)
                        .padding(.bottom, 4)

                    ForEach(Array(filtered.enumerated()), id: \.element.id) { index, action in
                        PaletteRow(action: action, selected: index == 0) {
                            action.run()
                            dismiss()
                        }
                    }

                    if filtered.isEmpty {
                        Text("لا يوجد أمر بهذا الاسم.")
                            .font(TOAFont.font(11))
                            .foregroundStyle(ToaCharcoal.textSecondary)
                            .padding(14)
                    }
                }
                .padding(.bottom, 10)
            }
        }
        .frame(width: 540)
        .frame(maxHeight: 420)
        .background(ToaCharcoal.surface)
        .onAppear { focused = true }
        .onExitCommand { dismiss() }
    }

    private func runFirst() {
        guard let first = filtered.first else { return }
        first.run()
        dismiss()
    }
}

private struct PaletteRow: View {
    let action: CommandPaletteView.PaletteAction
    let selected: Bool
    var run: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: run) {
            HStack(spacing: 9) {
                Image(systemName: action.symbol)
                    .font(.system(size: 11, weight: .medium))
                    .frame(width: 22, height: 22)
                    .background(selected ? ToaColor.brandIvory.opacity(0.14) : ToaColor.brandUiGreen.opacity(0.07), in: .rect(cornerRadius: 6))
                Text(action.title)
                    .font(TOAFont.font(12, .medium))
                if let subtitle = action.subtitle {
                    Text(subtitle)
                        .font(TOAFont.font(9.5))
                        .foregroundStyle(selected ? ToaColor.brandIvory.opacity(0.65) : ToaCharcoal.textSecondary)
                }
                Spacer()
                if let shortcut = action.shortcut {
                    Text(shortcut)
                        .font(TOAFont.latin(8.5))
                        .foregroundStyle(selected ? ToaColor.brandIvory.opacity(0.8) : ToaCharcoal.textSecondary)
                        .padding(.horizontal, 5)
                        .frame(height: 16)
                        .background(selected ? ToaColor.brandIvory.opacity(0.12) : ToaCharcoal.textPrimary.opacity(0.04), in: .rect(cornerRadius: 4))
                }
            }
            .foregroundStyle(selected ? ToaColor.Gold.s200 : ToaCharcoal.textPrimary)
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(selected || hover ? (selected ? ToaColor.brandUiGreen : ToaColor.brandUiGreen.opacity(0.06)) : .clear,
                        in: .rect(cornerRadius: 7))
            .padding(.horizontal, 8)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
