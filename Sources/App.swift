import SwiftUI
import AppKit

@main
struct TOAMaxApp: App {
    @State private var model = AppModel()
    @AppStorage("appTheme") private var appTheme = AppTheme.system.rawValue

    private var preferredScheme: ColorScheme? {
        switch AppTheme(rawValue: appTheme) ?? .system {
        case .system: nil
        case .light: .light
        case .charcoal: .dark
        }
    }

    init() { TOAFont.register() }

    var body: some Scene {
        WindowGroup(id: "main") {
            RootView()
                .environment(model)
                .toaDark(.charcoal)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, TOALocale.arabicLatin)
                .frame(minWidth: 980, minHeight: 620)
                .tint(ToaColor.brandGold)
                .preferredColorScheme(preferredScheme)
        }
        .defaultSize(width: 1120, height: 700)
        .windowToolbarStyle(.unified)
        .commands { AppCommands(model: model) }

        Settings {
            SettingsView()
                .environment(model)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, TOALocale.arabicLatin)
                .preferredColorScheme(preferredScheme)
        }

        MenuBarExtra("TOA Max", systemImage: "arrow.down.circle") {
            QuickCaptureView()
                .environment(model)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, TOALocale.arabicLatin)
                .frame(width: 330)
        }
        .menuBarExtraStyle(.window)
    }
}

enum SidebarSection: String, CaseIterable, Identifiable {
    case queue, library
    var id: String { rawValue }
    var title: String {
        switch self {
        case .queue: "التنزيلات"
        case .library: "المكتبة"
        }
    }
    var symbol: String {
        switch self {
        case .queue: "arrow.down.circle"
        case .library: "square.stack"
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings
    @SceneStorage("sidebar.visible") private var sidebarVisible = true
    @State private var section: SidebarSection = .queue
    @State private var dropTarget = false

    var body: some View {
        @Bindable var model = model
        NavigationSplitView(columnVisibility: Binding(
            get: { sidebarVisible ? .all : .detailOnly },
            set: { sidebarVisible = ($0 != .detailOnly) }
        )) {
            SidebarView(section: $section)
                .navigationSplitViewColumnWidth(min: 210, ideal: 232, max: 280)
        } detail: {
            Group {
                switch section {
                case .queue: QueueView()
                case .library: LibraryView()
                }
            }
            .navigationTitle(section.title)
            .toolbar(removing: .sidebarToggle)
        }
        .navigationSplitViewStyle(.balanced)
        .background {
            ZStack {
                ToaCharcoal.surfaceSunken
                DataTraceTile()
            }
            .ignoresSafeArea()
        }
        .toolbarBackground(ToaCharcoal.background, for: .windowToolbar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("لوحة الأوامر") { model.showPalette.toggle() }
                    Button(model.inspectorVisible ? "إخفاء المفتش" : "إظهار المفتش") {
                        withAnimation(.smooth(duration: 0.2)) { model.inspectorVisible.toggle() }
                    }
                    Divider()
                    Button("فتح مجلد التنزيلات") { model.openFolder() }
                    Button("الإعدادات") { openSettings() }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .help("أوامر التطبيق")
            }
        }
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
                        Text("أفلت الرابط هنا")
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(ToaCharcoal.surface, in: .capsule)
                    }
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.url, .fileURL, .plainText], isTargeted: $dropTarget) { providers in
            handleDrop(providers)
        }
        .sheet(isPresented: $model.showPalette) {
            CommandPaletteView()
                .environment(model)
                .environment(\.layoutDirection, .rightToLeft)
        }
        .task { await model.start() }
        .onReceive(NotificationCenter.default.publisher(for: .openLibrary)) { _ in
            section = .library
        }
        .onReceive(NotificationCenter.default.publisher(for: .openQueue)) { _ in
            section = .queue
        }
    }

    @State private var libraryQuery = ""

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            if let url, url.scheme?.hasPrefix("http") == true {
                Task { @MainActor in
                    model.urlText = url.absoluteString
                    await model.inspect()
                }
            } else {
                provider.loadItem(forTypeIdentifier: "public.plain-text", options: nil) { item, _ in
                    guard let data = item as? Data, let text = String(data: data, encoding: .utf8) else { return }
                    Task { @MainActor in
                        model.urlText = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        await model.inspect()
                    }
                }
            }
        }
        return true
    }
}

// MARK: - Toolbar paste field

struct PasteField: View {
    @Environment(AppModel.self) private var model
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var model = model
        TextField("الصق رابط الفيديو", text: $model.urlText)
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 11.5))
            .environment(\.layoutDirection, .leftToRight)
            .focused($focused)
            .onSubmit { Task { await model.inspect() } }
            .frame(width: 300)
    }
}

// MARK: - Sidebar

struct SidebarView: View {
    @Environment(AppModel.self) private var model
    @Binding var section: SidebarSection
    @Environment(\.openSettings) private var openSettings
    @Environment(\.colorScheme) private var scheme

    private var charcoal: Bool { scheme == .dark }
    private var sideColor: Color {
        charcoal ? ToaCharcoal.surface : ToaColor.brandUiGreen
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 6) {
                TOADigitalLogo(height: 48, onGreen: !charcoal)
                Text("TOA Max")
                    .font(TOAFont.latin(14, .bold))
                    .foregroundStyle(ToaColor.brandIvory)
                Text("تنزيل الفيديو من كل المنصات")
                    .font(TOAFont.font(9.5))
                    .foregroundStyle(ToaColor.brandIvory.opacity(0.62))
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 14)
            .padding(.bottom, 16)

            navRow(.queue, badge: model.jobs.filter(\.isActive).count)
            navRow(.library, badge: model.jobs.filter { !$0.isActive }.count)

            Text("المجلدات")
                .font(TOAFont.font(9.5, .bold))
                .foregroundStyle(ToaColor.Gold.s200.opacity(0.7))
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 6)

            folderRow("مجلد الأفلام", symbol: "folder") { model.openFolder() }
            folderRow("الإعدادات", symbol: "gearshape") {
                openSettings()
                NSApp.activate(ignoringOtherApps: true)
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Circle()
                    .fill(model.toolsReady ? ToaColor.Gold.s300 : ToaCharcoal.warning)
                    .frame(width: 6, height: 6)
                Text(model.toolsReady ? "الأدوات جاهزة" : "تحقق من الأدوات")
                    .font(TOAFont.font(9.5))
                    .foregroundStyle(ToaColor.brandIvory.opacity(0.6))
                Spacer()
                Text(verbatim: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                    .font(TOAFont.latin(9))
                    .foregroundStyle(ToaColor.brandIvory.opacity(0.4))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .overlay(alignment: .top) {
                Rectangle().fill(ToaColor.Gold.s200.opacity(0.15)).frame(height: 1)
            }
        }
        .background(sideColor)
    }

    private func navRow(_ item: SidebarSection, badge: Int) -> some View {
        let on = section == item
        return Button {
            withAnimation(.smooth(duration: 0.18)) { section = item }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: item.symbol)
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 16)
                Text(item.title)
                    .font(TOAFont.font(12, on ? .semibold : .regular))
                Spacer(minLength: 0)
                if badge > 0 {
                    Text("\(badge)")
                        .font(TOAFont.latin(9, .semibold))
                        .foregroundStyle(on ? ToaColor.brandUiGreen : ToaColor.Gold.s200)
                        .padding(.horizontal, 6)
                        .frame(height: 18)
                        .background(on ? ToaColor.Gold.s200 : ToaColor.brandIvory.opacity(0.08), in: .capsule)
                }
            }
            .foregroundStyle(on ? ToaColor.Gold.s200 : ToaColor.brandIvory.opacity(0.85))
            .padding(.horizontal, 9)
            .frame(height: 32)
            .background(on ? (charcoal ? ToaColor.brandGold.opacity(0.16) : ToaColor.brandIvory.opacity(0.1)) : .clear, in: .rect(cornerRadius: 8))
            .overlay(alignment: .leading) {
                if on {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(ToaColor.brandGold)
                        .frame(width: 2.5)
                        .padding(.vertical, 7)
                }
            }
            .contentShape(.rect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .padding(.vertical, 1)
    }

    private func folderRow(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 16)
                Text(title)
                    .font(TOAFont.font(12))
                Spacer(minLength: 0)
            }
            .foregroundStyle(ToaColor.brandIvory.opacity(0.8))
            .padding(.horizontal, 9)
            .frame(height: 30)
            .contentShape(.rect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
    }
}

// MARK: - Commands

@MainActor
struct AppCommands: Commands {
    let model: AppModel
    @AppStorage("appTheme") private var appTheme = AppTheme.system.rawValue

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("لصق وتنزيل") { model.pasteFromClipboard() }
                .keyboardShortcut("v", modifiers: [.command, .option])

            Button("ابدأ التنزيل") { model.enqueue() }
                .keyboardShortcut(.return, modifiers: [.command])
                .disabled(model.info == nil)

            Button("إعادة المحاولة") { model.retrySelected() }
                .keyboardShortcut("r", modifiers: .command)

            Button("إزالة من القائمة") {
                if let job = model.selectedJob { model.remove(job) }
            }
            .keyboardShortcut(.delete, modifiers: .command)
            .disabled(model.selectedJob == nil)
        }

        CommandMenu("المظهر") {
            Button("تلقائي") { appTheme = AppTheme.system.rawValue }
            Button("فاتح") { appTheme = AppTheme.light.rawValue }
            Button("فحمي") { appTheme = AppTheme.charcoal.rawValue }
        }

        CommandGroup(after: .sidebar) {
            Button("التنزيلات") { NotificationCenter.default.post(name: .openQueue, object: nil) }
                .keyboardShortcut("1", modifiers: .command)
            Button("المكتبة") { NotificationCenter.default.post(name: .openLibrary, object: nil) }
                .keyboardShortcut("2", modifiers: .command)
            Divider()
            Button("لوحة الأوامر") { model.showPalette.toggle() }
                .keyboardShortcut("k", modifiers: .command)
            Button("إظهار المفتش") { model.inspectorVisible.toggle() }
                .keyboardShortcut("i", modifiers: [.command, .option])
            Divider()
            Button("فتح مجلد التنزيلات") { model.openFolder() }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            Button("التحقق من الأدوات") { Task { await model.checkTools() } }
                .keyboardShortcut("r", modifiers: [.command, .shift])
        }
    }
}

// MARK: - Menu bar quick capture

struct QuickCaptureView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                TOASymbol(size: 18)
                Text("TOA Max")
                    .font(TOAFont.latin(12, .bold))
                Spacer()
                Text("⌥⌘V")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 6) {
                TextField("الصق الرابط…", text: $model.urlText)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11))
                    .environment(\.layoutDirection, .leftToRight)
                    .focused($focused)
                    .onSubmit { start() }

                Button {
                    start()
                } label: {
                    Image(systemName: "arrow.down.to.line.compact")
                }
                .buttonStyle(.borderedProminent)
                .tint(ToaColor.brandGold)
                .foregroundStyle(ToaColor.brandUiGreen)
                .disabled(model.urlText.isEmpty)
            }

            if let job = model.jobs.first(where: \.isActive) {
                HStack(spacing: 8) {
                    ProgressView(value: job.progress)
                        .tint(ToaColor.brandGold)
                        .controlSize(.small)
                    Text("\(Int(job.progress * 100))%")
                        .font(.system(size: 9))
                        .monospacedDigit()
                }
            }

            Divider()

            HStack {
                Button("فتح التطبيق") {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "main")
                }
                .buttonStyle(.link)
                .font(.system(size: 10.5))
                Spacer()
                Button("الإعدادات") {
                    NSApp.activate(ignoringOtherApps: true)
                    openSettings()
                }
                .buttonStyle(.link)
                .font(.system(size: 10.5))
            }
        }
        .padding(12)
        .onAppear { focused = true }
    }

    private func start() {
        Task {
            await model.inspect()
            if model.info != nil { model.enqueue() }
        }
    }
}
