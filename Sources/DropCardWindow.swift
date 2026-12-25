import SwiftUI
import AppKit
import Carbon.HIToolbox

// MARK: - Panel

/// Borderless, non-activating floating panel that hosts the drop card.
/// It can become key (so Enter/Esc work) without activating the app.
@MainActor
final class DropCardPanel: NSPanel {
    var onEscape: (() -> Void)?
    /// Returns true when the card consumed Enter; otherwise the event continues to SwiftUI.
    var onConfirm: (() -> Bool)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53: // Esc
            onEscape?()
        case 36, 76: // Return / keypad Enter
            if onConfirm?() != true { super.keyDown(with: event) }
        default:
            super.keyDown(with: event)
        }
    }
}

// MARK: - Panel controller

/// Owns the single drop-card panel, the shared `DropCardModel`, and the global ⌥⌘V hot key.
@MainActor
final class DropCardPanelController {
    /// Process-wide controller shared by the app delegate, menu bar item and main-window bridge.
    static let shared = DropCardPanelController()

    let card: DropCardModel
    /// Last clipboard text that contained a link; lets Retry re-run a failed capture.
    private(set) var lastCapturedText: String?
    /// Injected by the live main-window bridge so a closed Shelf window can be recreated.
    var openMainWindow: (() -> Void)?

    private let model: AppModel
    private let loc: Localization

    /// Weak reference to the main Shelf window while it exists.
    private weak var mainWindow: NSWindow?

    private let cardWidth: CGFloat = 360
    private let margin: CGFloat = 18

    private var panel: DropCardPanel?
    private var hostingView: NSHostingView<AnyView>?
    private var hotKeyRef: EventHotKeyRef?
    private var hotKeyHandlerRef: EventHandlerRef?
    private var hideGeneration = 0

    init(
        model: AppModel? = nil,
        localization: Localization = .shared,
        card: DropCardModel? = nil
    ) {
        self.model = model ?? .shared
        self.loc = localization
        self.card = card ?? DropCardModel(localization: localization)
        observeState()
    }

    deinit {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let hotKeyHandlerRef { RemoveEventHandler(hotKeyHandlerRef) }
    }

    // MARK: Global hot key (Carbon, no accessibility permission)

    func installHotKey() {
        guard hotKeyRef == nil else { return }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let event, let userData else { return noErr }
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard status == noErr, hotKeyID.signature == dropCardHotKeySignature else { return noErr }
                let controller = Unmanaged<DropCardPanelController>.fromOpaque(userData).takeUnretainedValue()
                Task { @MainActor in controller.captureFromPasteboard() }
                return noErr
            },
            1,
            &eventType,
            userData,
            &hotKeyHandlerRef
        )

        let hotKeyID = EventHotKeyID(signature: dropCardHotKeySignature, id: 1)
        RegisterEventHotKey(
            UInt32(kVK_ANSI_V),
            UInt32(cmdKey | optionKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    // MARK: Capture

    /// Reads the clipboard, captures the first link in it, and shows the card.
    /// Non-link clipboard text is ignored (the card stays hidden).
    func captureFromPasteboard() {
        guard let raw = NSPasteboard.general.string(forType: .string) else { return }
        guard LinkParser.firstURL(in: raw) != nil else { return }
        lastCapturedText = raw
        Task { await card.capture(raw) }
    }

    // MARK: Show / hide

    /// Shows the card if it has something to show.
    func show() {
        guard card.phase != .hidden else { return }
        showPanel(makeKey: true)
    }

    /// Hides the card and resets it to the hidden phase.
    func hide() {
        card.dismiss()
    }

    /// True when the pointer is currently over the visible card.
    var mouseIsInsideCard: Bool {
        guard let panel, panel.isVisible else { return false }
        return panel.frame.contains(NSEvent.mouseLocation)
    }

    // MARK: Observation

    private func observeState() {
        withObservationTracking {
            _ = card.phase
            _ = loc.language
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.syncPanel()
                self.observeState()
            }
        }
    }

    private func syncPanel() {
        guard card.phase != .hidden else {
            hidePanel()
            return
        }
        let needsKey = card.phase == .capturing || card.phase == .ready
        showPanel(makeKey: needsKey)
    }

    private func showPanel(makeKey: Bool) {
        guard card.phase != .hidden else { return }
        hideGeneration += 1
        let panel = ensurePanel()
        refit(force: true)

        if !panel.isVisible {
            panel.alphaValue = 0
            if makeKey {
                panel.makeKeyAndOrderFront(nil)
            } else {
                panel.orderFrontRegardless()
            }
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.15
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1
            }
        } else {
            panel.alphaValue = 1
            if makeKey { panel.makeKey() }
        }

        // SwiftUI lays out the new state after the state change; fit once more after that.
        DispatchQueue.main.async { [weak self] in self?.refit() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.refit() }
    }

    private func hidePanel() {
        guard let panel, panel.isVisible else { return }
        hideGeneration += 1
        let generation = hideGeneration
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.hideGeneration == generation else { return }
                panel.orderOut(nil)
                panel.alphaValue = 1
            }
        })
    }

    // MARK: Panel construction & placement

    private func ensurePanel() -> DropCardPanel {
        if let panel { return panel }

        let panel = DropCardPanel(
            contentRect: NSRect(x: 0, y: 0, width: cardWidth, height: 120),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.isRestorable = false
        panel.animationBehavior = .none
        panel.onEscape = { [weak self] in self?.card.dismiss() }
        panel.onConfirm = { [weak self] in
            guard let self, self.card.phase == .ready else { return false }
            self.card.startDownload(using: self.model)
            return true
        }

        let root = DropCardView(onOpenShelf: { [weak self] info in self?.openShelf(with: info) })
            .environment(card)
            .environment(model)
            .environment(loc)
        let hosting = DropCardHostingView(rootView: AnyView(root))
        hosting.sizingOptions = [.preferredContentSize]
        panel.contentView = hosting

        self.panel = panel
        self.hostingView = hosting

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(panelDidResize(_:)),
            name: NSWindow.didResizeNotification,
            object: panel
        )
        return panel
    }

    @objc private func panelDidResize(_ notification: Notification) {
        guard let panel, panel.isVisible else { return }
        let target = anchorOrigin(for: panel.frame.size)
        if abs(panel.frame.origin.x - target.x) > 0.5 || abs(panel.frame.origin.y - target.y) > 0.5 {
            panel.setFrameOrigin(target)
        }
    }

    private func refit(force: Bool = false) {
        guard let panel, let hostingView, card.phase != .hidden else { return }
        hostingView.layoutSubtreeIfNeeded()
        let fit = hostingView.fittingSize
        let height = fit.height > 40 ? fit.height : max(panel.frame.height, 80)
        let size = NSSize(width: cardWidth, height: height)
        let target = NSRect(origin: anchorOrigin(for: size), size: size)
        let frame = panel.frame
        if force
            || abs(frame.width - target.width) > 0.5
            || abs(frame.height - target.height) > 0.5
            || abs(frame.origin.x - target.origin.x) > 0.5
            || abs(frame.origin.y - target.origin.y) > 0.5 {
            panel.setFrame(target, display: true)
        }
    }

    private func targetVisibleFrame() -> NSRect {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        return screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    }

    /// Top-right of the active screen in Arabic (RTL), mirrored top-left in English (LTR).
    private func anchorOrigin(for size: NSSize) -> NSPoint {
        let vf = targetVisibleFrame()
        let x = loc.isRTL ? vf.maxX - size.width - margin : vf.minX + margin
        let y = vf.maxY - size.height - margin
        return NSPoint(x: x, y: y)
    }

    // MARK: Main window bridge

    /// Called from the SwiftUI bridge hosted by the main window; `nil` when the window closes.
    func attach(mainWindow window: NSWindow?) {
        mainWindow = window
    }

    // MARK: Handoff to the Shelf

    private func openShelf(with info: VideoInfo?) {
        if let info {
            model.info = info
            model.urlText = info.resolvedURL.absoluteString
            model.inspectorVisible = true
        }
        NSApp.activate(ignoringOtherApps: true)

        if let window = mainWindow, window.isVisible {
            window.makeKeyAndOrderFront(nil)
            return
        }
        if let openMainWindow {
            openMainWindow()
        } else if let fallback = NSApp.windows.first(where: {
            $0.canBecomeMain && !($0 is DropCardPanel) && $0.isVisible
        }) {
            fallback.makeKeyAndOrderFront(nil)
            return
        }
        // A recreated window attaches its bridge view on the next runloop turn.
        DispatchQueue.main.async { [weak self] in
            self?.presentMainWindow()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.presentMainWindow()
        }
    }

    private func presentMainWindow() {
        mainWindow?.makeKeyAndOrderFront(nil)
    }

    /// Dock-icon reopen: bring the Shelf front, recreating it when its window was closed.
    func reopenMainWindow() {
        if let mainWindow, mainWindow.isVisible {
            mainWindow.makeKeyAndOrderFront(nil)
            return
        }
        if let openMainWindow {
            openMainWindow()
            DispatchQueue.main.async { [weak self] in
                self?.presentMainWindow()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.presentMainWindow()
            }
        }
    }
}

private let dropCardHotKeySignature = OSType(0x544F414D) // 'TOAM'

// MARK: - Main window bridge

/// Lives inside the main `WindowGroup`. Hands the SwiftUI `openWindow(id: "main")`
/// action and the hosted `NSWindow` to the drop-card controller, so «…» can reopen
/// the Shelf even after the user closed its window.
struct DropCardMainWindowBridge: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        MainWindowReader { window in
            DropCardPanelController.shared.attach(mainWindow: window)
        }
        .frame(width: 0, height: 0)
        .onAppear { installOpener() }
        .task { installOpener() }
    }

    private func installOpener() {
        let action = openWindow
        DropCardPanelController.shared.openMainWindow = { action(id: "main") }
    }
}

private struct MainWindowReader: NSViewRepresentable {
    let onWindow: (NSWindow?) -> Void

    func makeNSView(context: Context) -> WindowReaderView {
        let view = WindowReaderView()
        view.onWindow = onWindow
        return view
    }

    func updateNSView(_ nsView: WindowReaderView, context: Context) {
        nsView.onWindow = onWindow
    }
}

final class WindowReaderView: NSView {
    var onWindow: ((NSWindow?) -> Void)?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        onWindow?(window)
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Hosting view that accepts the first mouse click while another app is
/// frontmost, so format chips and Download respond on the first click.
final class DropCardHostingView: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// MARK: - App delegate

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var dropCardController: DropCardPanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = DropCardPanelController.shared
        controller.installHotKey()
        dropCardController = controller
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            DropCardPanelController.shared.reopenMainWindow()
        }
        return true
    }
}

// MARK: - SwiftUI drop card

struct DropCardView: View {
    @Environment(DropCardModel.self) private var card
    @Environment(AppModel.self) private var model
    @Environment(Localization.self) private var loc
    @Environment(\.colorScheme) private var scheme
    @AppStorage("appTheme") private var appTheme = AppTheme.system.rawValue

    var onOpenShelf: (VideoInfo?) -> Void

    @State private var hovering = false
    @State private var dropTargeted = false

    private var charcoal: Bool { scheme == .dark }
    private var selectedFill: Color { charcoal ? ToaColor.brandGold.opacity(0.16) : ToaColor.brandUiGreen }
    private var selectedBorder: Color { charcoal ? ToaColor.brandGold.opacity(0.45) : .clear }

    private var preferredScheme: ColorScheme? {
        switch AppTheme(rawValue: appTheme) ?? .system {
        case .system: nil
        case .light: .light
        case .charcoal: .dark
        }
    }

    private var trackedJob: DownloadJob? {
        guard let id = card.jobID else { return nil }
        return model.jobs.first { $0.id == id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
                .padding(14)
        }
        .frame(width: 360, alignment: .leading)
        .background(ToaCharcoal.surface)
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(dropTargeted ? ToaColor.brandGold : ToaCharcoal.border,
                              lineWidth: dropTargeted ? 1.5 : 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .background {
            Button(action: { card.dismiss() }) {
                Text(verbatim: "")
            }
            .keyboardShortcut(.cancelAction)
            .opacity(0)
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
        }
        .environment(\.layoutDirection, loc.isRTL ? .rightToLeft : .leftToRight)
        .environment(\.locale, Locale(identifier: loc.localeIdentifier))
        .toaDark(.charcoal)
        .preferredColorScheme(preferredScheme)
        .onDrop(of: [.url, .fileURL, .plainText], isTargeted: $dropTargeted) { providers in
            LinkDrop.handle(providers) { text in
                Task { await card.capture(text) }
            }
        }
        .onHover { hovering = $0 }
        .onChange(of: model.jobs) { _, jobs in
            card.sync(with: jobs.first { $0.id == card.jobID })
        }
        .onChange(of: card.jobID) { _, id in
            card.sync(with: id.flatMap { jobID in model.jobs.first { $0.id == jobID } })
        }
        .onAppear {
            card.sync(with: trackedJob)
        }
        .task(id: AutoDismissKey(finished: card.phase == .finished, hovering: hovering, jobID: card.jobID)) {
            guard card.phase == .finished, !hovering else { return }
            do {
                try await Task.sleep(for: .seconds(8))
            } catch {
                return
            }
            // Hover tracking can be silent while another app is active; keep the card
            // while the pointer still rests over it, then dismiss once it leaves.
            while DropCardPanelController.shared.mouseIsInsideCard == true {
                try? await Task.sleep(for: .milliseconds(300))
                if Task.isCancelled { return }
            }
            guard !Task.isCancelled, !hovering, card.phase == .finished else { return }
            card.dismiss()
        }
    }

    // MARK: States

    @ViewBuilder
    private var content: some View {
        switch card.phase {
        case .hidden:
            EmptyView()
        case .capturing:
            capturing
        case .ready:
            if let info = card.info {
                ready(info)
            } else {
                capturing
            }
        case .downloading:
            downloading
        case .finished:
            finished
        case .failed, .cancelled:
            failedOrCancelled
        }
    }

    private var capturing: some View {
        HStack(spacing: 10) {
            TOASymbol(size: 22)
            TOALoaderMini(label: loc.t(.cardReading), size: 18)
            Spacer(minLength: 4)
            closeButton { card.dismiss() }
        }
        .frame(minHeight: 30)
    }

    private func ready(_ info: VideoInfo) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top, spacing: 10) {
                Thumbnail(url: info.thumbnail, platform: info.resolvedPlatform)
                    .frame(width: 92, height: 58)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(alignment: .topLeading) {
                        PlatformBadge(platform: info.resolvedPlatform)
                            .padding(4)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(ToaCharcoal.border, lineWidth: 1)
                    }

                VStack(alignment: .leading, spacing: 5) {
                    Text(info.title)
                        .font(TOAFont.font(13, .semibold))
                        .foregroundStyle(ToaCharcoal.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    metaLine(info)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 5) {
                chip(.best, title: loc.t(.cardBest))
                chip(.bestQuality, title: loc.t(.cardBestQuality))
                chip(.audioOnly, title: loc.t(.cardAudioOnly))
                Spacer(minLength: 2)
                moreButton()
            }

            Button {
                card.startDownload(using: model)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.to.line.compact")
                        .font(.system(size: 11, weight: .bold))
                    Text(loc.t(.cardDownload))
                        .font(TOAFont.font(12, .bold))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 32)
                .foregroundStyle(ToaColor.brandUiGreen)
                .background(ToaColor.brandGold, in: .rect(cornerRadius: 8))
                .contentShape(.rect(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
        }
    }

    private func metaLine(_ info: VideoInfo) -> some View {
        HStack(spacing: 4) {
            if !info.channel.isEmpty {
                Text(info.channel)
                    .font(TOAFont.font(10))
                    .lineLimit(1)
            }
            if info.duration > 0 {
                if !info.channel.isEmpty { metaDot }
                Text(info.duration.videoClock)
                    .font(TOAFont.latin(9.5))
            }
            if let count = info.imageCount, count > 0 {
                if !info.channel.isEmpty || info.duration > 0 { metaDot }
                Text(loc.photosCount(count))
                    .font(TOAFont.font(9.5))
            }
        }
        .foregroundStyle(ToaCharcoal.textSecondary)
    }

    private var metaDot: some View {
        Text(verbatim: "·")
            .font(TOAFont.font(9.5))
            .foregroundStyle(ToaCharcoal.textSecondary.opacity(0.7))
    }

    private func chip(_ choice: CardProfileChoice, title: String) -> some View {
        let selected = card.choice == choice
        return Button {
            card.choose(choice)
        } label: {
            Text(title)
                .font(TOAFont.font(9.5, selected ? .semibold : .regular))
                .foregroundStyle(selected ? ToaColor.Gold.s200 : ToaCharcoal.textSecondary)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background(selected ? selectedFill : ToaCharcoal.background.opacity(0.55), in: .capsule)
                .overlay {
                    Capsule().strokeBorder(selected ? selectedBorder : ToaCharcoal.border, lineWidth: 0.9)
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }

    private var downloading: some View {
        let job = trackedJob
        let progress = min(max(job?.progress ?? 0, 0), 1)
        let title = job?.video.title ?? card.info?.title ?? ""
        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(TOAFont.font(12.5, .semibold))
                        .foregroundStyle(ToaCharcoal.textPrimary)
                        .lineLimit(1)
                    if let detail = activeDetail(job), !detail.isEmpty {
                        Text(detail)
                            .font(TOAFont.font(9.5))
                            .foregroundStyle(ToaCharcoal.textSecondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 4)
                Text("\(Int(progress * 100))%")
                    .font(TOAFont.latin(11, .bold))
                    .monospacedDigit()
                    .foregroundStyle(ToaCharcoal.textPrimary)
                    .environment(\.layoutDirection, .leftToRight)
                closeButton {
                    if let job {
                        model.cancel(job)
                    } else {
                        card.dismiss()
                    }
                }
            }
            progressBar(progress)
        }
    }

    private func progressBar(_ progress: Double) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(ToaCharcoal.background.opacity(0.75))
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [ToaColor.Gold.s500, ToaColor.brandGold],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(4, geo.size.width * progress))
            }
        }
        .frame(height: 6)
        .environment(\.layoutDirection, .leftToRight)
        .animation(.linear(duration: 0.2), value: progress)
    }

    private func activeDetail(_ job: DownloadJob?) -> String? {
        guard let job else { return nil }
        if job.isGallery == true, let done = job.doneCount, let total = job.mediaCount, total > 0 {
            return loc.downloaded(done: done, total: total)
        }
        if !job.detail.isEmpty { return job.detail }
        if job.state == .queued { return loc.t(.statusPreparing) }
        return nil
    }

    private var finished: some View {
        let job = trackedJob
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(ToaCharcoal.success)
                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.t(.cardDone))
                        .font(TOAFont.font(13, .bold))
                        .foregroundStyle(ToaCharcoal.textPrimary)
                    if let job {
                        Text(job.video.title)
                            .font(TOAFont.font(9.5))
                            .foregroundStyle(ToaCharcoal.textSecondary)
                            .lineLimit(1)
                        if job.isGallery == true,
                           let done = job.doneCount, let total = job.mediaCount, total > 0 {
                            Text(loc.downloaded(done: done, total: total))
                                .font(TOAFont.font(9))
                                .foregroundStyle(ToaCharcoal.textSecondary)
                        }
                    }
                }
                Spacer(minLength: 0)
                closeButton { card.dismiss() }
            }
            HStack(spacing: 6) {
                if let job {
                    actionButton(title: loc.t(.cardReveal), symbol: "folder", primary: false) {
                        model.reveal(job)
                    }
                    if job.isGallery == true {
                        actionButton(title: loc.t(.cardOpenFolder), symbol: "photo.on.rectangle", primary: true) {
                            model.open(job)
                        }
                    } else {
                        actionButton(title: loc.t(.cardPlay), symbol: "play.fill", primary: true) {
                            model.open(job)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var failedOrCancelled: some View {
        let failed = card.phase == .failed
        let reason = localReason(failed: failed)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: failed ? "exclamationmark.triangle.fill" : "xmark.circle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(failed ? ToaCharcoal.error : ToaCharcoal.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    if failed {
                        Text(loc.t(.cardFailed))
                            .font(TOAFont.font(12.5, .bold))
                            .foregroundStyle(ToaCharcoal.textPrimary)
                    }
                    if let reason, !reason.isEmpty {
                        Text(reason)
                            .font(TOAFont.font(10))
                            .foregroundStyle(ToaCharcoal.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 6) {
                actionButton(title: loc.t(.cardRetry), symbol: "arrow.clockwise", primary: true) {
                    retry()
                }
                .keyboardShortcut(.defaultAction)
                moreButton(height: 28)
                Spacer(minLength: 0)
            }
        }
    }

    private func localReason(failed: Bool) -> String? {
        if let job = trackedJob, let outcome = job.localizedOutcome(loc), !outcome.isEmpty {
            return outcome
        }
        if let message = card.message, !message.isEmpty { return message }
        return failed ? loc.failure(.network) : loc.t(.outcomeCancelled)
    }

    // MARK: Controls

    private func closeButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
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

    private func moreButton(height: CGFloat = 24) -> some View {
        Button {
            let info = card.handOff()
            onOpenShelf(info)
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(ToaCharcoal.textSecondary)
                .frame(width: 28, height: height)
                .background(ToaCharcoal.background.opacity(0.55), in: .capsule)
                .overlay {
                    Capsule().strokeBorder(ToaCharcoal.border, lineWidth: 0.9)
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .help(loc.t(.cardOpenShelf))
        .accessibilityLabel(loc.t(.cardMore))
    }

    private func actionButton(
        title: String,
        symbol: String,
        primary: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 9.5, weight: .semibold))
                Text(title)
                    .font(TOAFont.font(10.5, .semibold))
            }
            .foregroundStyle(primary ? ToaColor.brandUiGreen : ToaCharcoal.textPrimary)
            .padding(.horizontal, 11)
            .frame(height: 28)
            .background(primary ? ToaColor.brandGold : ToaCharcoal.background.opacity(0.55), in: .rect(cornerRadius: 7))
            .overlay {
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(primary ? .clear : ToaCharcoal.border, lineWidth: 1)
            }
            .contentShape(.rect(cornerRadius: 7))
        }
        .buttonStyle(.plain)
    }

    private func retry() {
        if let link = card.link?.url.absoluteString {
            Task { await card.capture(link, preservingChoice: true) }
        } else if let raw = DropCardPanelController.shared.lastCapturedText {
            Task { await card.capture(raw, preservingChoice: true) }
        } else {
            DropCardPanelController.shared.captureFromPasteboard()
        }
    }
}

private struct AutoDismissKey: Equatable {
    let finished: Bool
    let hovering: Bool
    let jobID: UUID?
}
