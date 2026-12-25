import SwiftUI
import AppKit

@main
struct TOAMaxApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.shared
    @State private var loc = Localization.shared
    @AppStorage("appTheme") private var appTheme = AppTheme.system.rawValue

    private var preferredScheme: ColorScheme? {
        switch AppTheme(rawValue: appTheme) ?? .system {
        case .system: nil
        case .light: .light
        case .charcoal: .dark
        }
    }

    private var layoutDirection: LayoutDirection {
        loc.isRTL ? .rightToLeft : .leftToRight
    }

    private var locale: Locale {
        Locale(identifier: loc.localeIdentifier)
    }

    init() { TOAFont.register() }

    var body: some Scene {
        WindowGroup(id: "main") {
            RootView()
                .environment(model)
                .environment(loc)
                .background { DropCardMainWindowBridge() }
                .toaDark(.charcoal)
                .environment(\.layoutDirection, layoutDirection)
                .environment(\.locale, locale)
                .frame(minWidth: 980, minHeight: 620)
                .tint(ToaColor.brandGold)
                .preferredColorScheme(preferredScheme)
        }
        .defaultSize(width: 1120, height: 700)
        .windowToolbarStyle(.unified)
        .commands { AppCommands(model: model, loc: loc) }

        Settings {
            SettingsView()
                .environment(model)
                .environment(loc)
                .environment(\.layoutDirection, layoutDirection)
                .environment(\.locale, locale)
                .preferredColorScheme(preferredScheme)
        }

        MenuBarExtra("TOA Max", systemImage: "arrow.down.circle") {
            QuickCaptureView()
                .environment(model)
                .environment(loc)
                .environment(\.layoutDirection, layoutDirection)
                .environment(\.locale, locale)
                .frame(width: 330)
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - Root

/// Main window content: the Shelf plus window toolbar (omnibox + actions),
/// the inspector column, drop target overlay and command palette.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localization.self) private var loc
    @State private var dropTarget = false

    var body: some View {
        @Bindable var model = model
        ShelfView()
            .navigationTitle(loc.t(.shelfTitle))
            .background {
                ZStack {
                    ToaCharcoal.surfaceSunken
                    DataTraceTile()
                }
                .ignoresSafeArea()
            }
            .toolbarBackground(ToaCharcoal.background, for: .windowToolbar)
            .toolbar { shelfToolbar }
            .toolbar(removing: .sidebarToggle)
            .inspector(isPresented: $model.inspectorVisible) {
                InspectorView()
                    .inspectorColumnWidth(min: 280, ideal: 300, max: 340)
            }
            .overlay(alignment: .top) {
                if dropTarget {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(ToaColor.brandGold, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .background(ToaColor.brandGold.opacity(0.05), in: .rect(cornerRadius: 10))
                        .padding(10)
                        .overlay {
                            Text(loc.t(.shelfDropOverlay))
                                .font(TOAFont.font(13, .semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(ToaCharcoal.surface, in: .capsule)
                        }
                        .allowsHitTesting(false)
                }
            }
            .onDrop(of: [.url, .fileURL, .plainText], isTargeted: $dropTarget) { providers in
                ShelfDrop.handle(providers, model: model)
            }
            .sheet(isPresented: $model.showPalette) {
                CommandPaletteView()
                    .environment(model)
                    .environment(loc)
                    .environment(\.layoutDirection, loc.isRTL ? .rightToLeft : .leftToRight)
                    .environment(\.locale, Locale(identifier: loc.localeIdentifier))
            }
            .task { await model.start() }
            .onChange(of: loc.setting) { _, _ in
                model.languageChanged()
            }
    }

    @ToolbarContentBuilder
    private var shelfToolbar: some ToolbarContent {
        @Bindable var model = model
        ToolbarItemGroup(placement: .primaryAction) {
            TextField(loc.t(.shelfSearchPlaceholder), text: $model.urlText)
                .textFieldStyle(.roundedBorder)
                .font(TOAFont.font(11.5))
                .frame(width: 320)
                .focusEffectDisabled()
                .environment(\.layoutDirection, .leftToRight)
                .onSubmit { submitOmnibox() }

            Button {
                if model.info != nil { model.enqueue() } else { Task { await model.inspect() } }
            } label: {
                Label(model.info != nil ? loc.t(.shelfDownload) : loc.t(.shelfCheck),
                      systemImage: model.info != nil ? "arrow.down.to.line.compact" : "magnifyingglass")
                    .font(TOAFont.font(11, .semibold))
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.borderedProminent)
            .tint(ToaColor.brandGold)
            .foregroundStyle(ToaColor.brandUiGreen)
            .disabled(omniboxText.isEmpty || model.isInspecting)

            Button {
                model.showPalette.toggle()
            } label: {
                Image(systemName: "command")
            }
            .help(loc.t(.actionPalette))
            .accessibilityLabel(loc.t(.actionPalette))

            Button {
                withAnimation(.smooth(duration: 0.2)) { model.inspectorVisible.toggle() }
            } label: {
                Image(systemName: "sidebar.right")
            }
            .help(model.inspectorVisible ? loc.t(.actionHideInspector) : loc.t(.actionShowInspector))
            .accessibilityLabel(model.inspectorVisible ? loc.t(.actionHideInspector) : loc.t(.actionShowInspector))
        }
    }

    private var omniboxText: String {
        model.urlText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Enter in the omnibox inspects a pasted link; plain search text is left to filter the grid.
    private func submitOmnibox() {
        let text = omniboxText
        guard !text.isEmpty else { return }
        let isLink = (try? LinkParser.parse(text)) != nil || text.lowercased().hasPrefix("http")
        guard isLink else { return }
        Task { await model.inspect() }
    }
}

// MARK: - Commands

@MainActor
struct AppCommands: Commands {
    let model: AppModel
    let loc: Localization
    @AppStorage("appTheme") private var appTheme = AppTheme.system.rawValue

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button(loc.t(.actionPasteAndDownload)) { model.pasteFromClipboard() }
                .keyboardShortcut("v", modifiers: [.command, .option])

            Button(loc.t(.actionStartDownload)) { model.enqueue() }
                .keyboardShortcut(.return, modifiers: [.command])
                .disabled(model.info == nil)

            Button(loc.t(.actionRetry)) { model.retrySelected() }
                .keyboardShortcut("r", modifiers: .command)

            Button(loc.t(.actionRemove)) {
                if let job = model.selectedJob { model.remove(job) }
            }
            .keyboardShortcut(.delete, modifiers: .command)
            .disabled(model.selectedJob == nil)
        }

        CommandMenu(loc.t(.menuAppearance)) {
            Button(loc.t(.themeSystem)) { appTheme = AppTheme.system.rawValue }
            Button(loc.t(.themeLight)) { appTheme = AppTheme.light.rawValue }
            Button(loc.t(.themeCharcoal)) { appTheme = AppTheme.charcoal.rawValue }
        }

        CommandGroup(after: .sidebar) {
            Button(loc.t(.actionPalette)) { model.showPalette.toggle() }
                .keyboardShortcut("k", modifiers: .command)
            Button(model.inspectorVisible ? loc.t(.actionHideInspector) : loc.t(.actionShowInspector)) {
                model.inspectorVisible.toggle()
            }
            .keyboardShortcut("i", modifiers: [.command, .option])
            Divider()
            Button(loc.t(.actionOpenDownloadsFolder)) { model.openFolder() }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            Button(loc.t(.actionCheckTools)) { Task { await model.checkTools() } }
                .keyboardShortcut("r", modifiers: [.command, .shift])
        }
    }
}

// MARK: - Menu bar quick capture

struct QuickCaptureView: View {
    @Environment(AppModel.self) private var model
    @Environment(Localization.self) private var loc
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                TOASymbol(size: 18)
                Text(loc.t(.appName))
                    .font(TOAFont.latin(12, .bold))
                Spacer()
                Text(verbatim: "⌥⌘V")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }

            Button {
                dismiss()
                DropCardPanelController.shared.captureFromPasteboard()
            } label: {
                Label(loc.t(.captureFromClipboard), systemImage: "doc.on.clipboard")
                    .font(TOAFont.font(12, .bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .foregroundStyle(ToaColor.brandUiGreen)
                    .background(ToaColor.brandGold, in: .rect(cornerRadius: 8))
                    .contentShape(.rect(cornerRadius: 8))
            }
            .buttonStyle(.plain)

            if let job = model.jobs.first(where: \.isActive) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(job.video.title)
                            .font(TOAFont.font(10, .semibold))
                            .lineLimit(1)
                        Spacer()
                        Text("\(Int(job.progress * 100))%")
                            .font(TOAFont.latin(9))
                            .monospacedDigit()
                    }
                    ProgressView(value: min(max(job.progress, 0), 1))
                        .tint(ToaColor.brandGold)
                        .controlSize(.small)
                    Text(activeDetail(job))
                        .font(TOAFont.font(9))
                        .foregroundStyle(ToaCharcoal.textSecondary)
                        .lineLimit(1)
                }
            }

            Divider()

            HStack {
                Button(loc.t(.actionOpenApp)) {
                    dismiss()
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "main")
                }
                .buttonStyle(.link)
                .font(TOAFont.font(10.5))
                Spacer()
                Button(loc.t(.actionSettings)) {
                    dismiss()
                    NSApp.activate(ignoringOtherApps: true)
                    openSettings()
                }
                .buttonStyle(.link)
                .font(TOAFont.font(10.5))
            }
        }
        .padding(12)
    }

    private func activeDetail(_ job: DownloadJob) -> String {
        if job.isGallery == true, let done = job.doneCount, let total = job.mediaCount, total > 0 {
            return loc.downloaded(done: done, total: total)
        }
        if !job.detail.isEmpty { return job.detail }
        return loc.t(.statusPreparing)
    }
}
