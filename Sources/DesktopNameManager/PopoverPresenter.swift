import AppKit
import DesktopNameApp
import DesktopNameCore
import Observation
import SwiftUI

/// What the panel under the menu-bar item shows: the main window. Style and Preview has its own window (spec 018).
@MainActor
@Observable
final class PanelContent {
    var page: MainWindowModel?
}

struct PanelView: View {
    let content: PanelContent

    var body: some View {
        if let model = content.page {
            MainView(model: model).id(ObjectIdentifier(model))
        }
    }
}

/// Shows the main window (spec 014, T034, T040, T045, T063): in an `NSPopover` under the menu-bar item, or, when the
/// main hotkey opens it and the item is hidden or not on the display chosen, in a floating panel near the top of that
/// display. Escape and a click outside close it with no change. Its "Style and Preview…" closes it and opens the
/// Style and Preview window for the same display (spec 018).
@MainActor
final class PopoverPresenter: NSObject, NSPopoverDelegate, NSWindowDelegate {
    private let controller: LabelingController
    private let settings: AppSettings
    private let openSettings: (SettingsPane) -> Void
    private let openStyleAndPreview: (Display, String?) -> Void
    private let content = PanelContent()
    /// A new host for each popover or panel, so no view is ever in two windows.
    private func makeHosting() -> NSHostingController<PanelView> {
        let hosting = NSHostingController(rootView: PanelView(content: content))
        hosting.sizingOptions = [.preferredContentSize]
        return hosting
    }
    private var popover: NSPopover?
    /// When a click outside last closed the popover: a click on the item itself closes it on mouse-down, and its
    /// action must not then open it again.
    private var closedByClickAt = Date.distantPast
    private var panel: NSPanel?
    private var watcher: StoreWatcher?
    private var display: Display?
    /// While the floating panel is shown: a switch to another app closes it, even after the color panel took the
    /// keyboard (the panel then gets no resign-key of its own).
    private var deactivation: NSObjectProtocol?

    init(controller: LabelingController, settings: AppSettings, openSettings: @escaping (SettingsPane) -> Void,
         openStyleAndPreview: @escaping (Display, String?) -> Void) {
        self.controller = controller
        self.settings = settings
        self.openSettings = openSettings
        self.openStyleAndPreview = openStyleAndPreview
    }

    private var isShown: Bool { popover?.isShown == true || panel?.isVisible == true }

    // MARK: - Opening

    /// A click on the menu-bar item: the main window for the display whose menu bar was clicked, or closes it.
    func toggle(from button: NSStatusBarButton) {
        if isShown { close(); return }
        guard Date().timeIntervalSince(closedByClickAt) > 0.3 else { return }
        showMain(about: button.window?.screen, under: button)
    }

    /// The main hotkey (FR-014, the table in spec 018 contracts/app-ui.md). Nothing open: the main window for the
    /// active display. Open: it moves to the next display (it stays with one display). A hotkey never hides the
    /// window. The editor hotkey goes to the Style and Preview window instead.
    func mainHotkey(itemButton: NSStatusBarButton?) {
        guard isShown, let display else {
            open(on: ActiveDisplay.forHotkey(), itemButton: itemButton)
            return
        }
        if let next = ActiveDisplay.nextScreen(after: display),
           ActiveDisplay.display(for: next, system: controller.labeler.system) != nil {   // never a hide
            close()
            open(on: next, itemButton: itemButton)
        } else {
            focus()
        }
    }

    /// The display the main window is about, while it is open (the editor hotkey opens Style and Preview for it).
    var shownDisplay: Display? { isShown ? display : nil }

    /// Text typed in the open main window's field, carried into Style and Preview (spec 019 FR-003).
    var typedText: String? { isShown ? content.page?.textForStyleAndPreview : nil }

    /// Window › Main Window (spec 019 FR-004): for the display of `screen`, placed as the main hotkey places it.
    func showFromWindowMenu(screen: NSScreen?, itemButton: NSStatusBarButton?) {
        if isShown { close() }
        open(on: screen, itemButton: itemButton)
    }

    /// Under the item when it is shown on `screen`; else (hidden, or on another display's menu bar) in the panel.
    private func open(on screen: NSScreen?, itemButton: NSStatusBarButton?) {
        let button = itemButton.flatMap { ActiveDisplay.same($0.window?.screen, screen) ? $0 : nil }
        showMain(about: screen, under: button)
    }

    private func focus() {
        NSApp.activate()
        (popover?.contentViewController?.view.window ?? panel)?.makeKey()
    }

    private func showMain(about screen: NSScreen?, under button: NSStatusBarButton?) {
        guard let display = ActiveDisplay.display(for: screen, system: controller.labeler.system) else { return }
        self.display = display
        showMainPage(for: display)
        watch()
        rereadAfterSwitch()
        if let button {
            let popover = NSPopover()
            popover.behavior = .transient
            popover.animates = false
            popover.contentViewController = makeHosting()
            popover.delegate = self
            self.popover = popover
            NSApp.activate()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        } else {
            showPanel(on: screen ?? NSScreen.main)
        }
    }

    private func showMainPage(for display: Display) {
        var model: MainWindowModel?
        // The actions act only while their own main window is the page shown: one a hotkey swapped out does nothing.
        let isCurrent: () -> Bool = { [unowned self] in
            if let shown = content.page, let model { return shown === model }
            return false
        }
        model = MainWindowModel(display: display, controller: controller, settings: settings, actions: MainWindowActions(
            openEditor: { [unowned self] in
                guard isCurrent() else { return }
                let text = model?.textForStyleAndPreview
                close()
                openStyleAndPreview(display, text)
            },
            openSettings: { [unowned self] pane in if isCurrent() { close(); openSettings(pane) } },
            quit: { NSApp.terminate(nil) },
            close: { [unowned self] in if isCurrent() { close() } }))
        setPage(model)
    }

    /// Shows `page` and lets the one it replaces go: a pending change in it is not made.
    private func setPage(_ page: MainWindowModel?) {
        let old = content.page
        content.page = page
        old?.close()
    }

    // MARK: - The floating panel (item hidden)

    private func showPanel(on screen: NSScreen?) {
        let panel = KeyPanel(contentRect: NSRect(x: 0, y: 0, width: 320, height: 400),
                             styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentViewController = makeHosting()
        panel.delegate = self
        self.panel = panel
        let place: @MainActor () -> Void = { [weak panel] in
            guard let panel, let frame = screen?.visibleFrame else { return }
            panel.setFrameTopLeftPoint(NSPoint(x: frame.midX - panel.frame.width / 2, y: frame.maxY - 40))
        }
        place()
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
        deactivation = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil,
                                                              queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
        // Once SwiftUI has sized the content, keep the top where it belongs.
        DispatchQueue.main.async { place() }
    }

    /// A click outside the floating panel closes it, as for the popover.
    func windowDidResignKey(_ notification: Notification) {
        guard let resigned = notification.object as? NSPanel, resigned === panel else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.panel === resigned, NSApp.keyWindow !== resigned else { return }
            self.close()
        }
    }

    // MARK: - Closing

    func close() {
        // `close()`, not `performClose`: nothing may then refuse it and leave a popover on screen that nothing refers
        // to any more.
        popover?.close()
        popover = nil
        if let panel {
            self.panel = nil
            panel.orderOut(nil)
        }
        finish()
    }

    /// A click outside closed the popover. A popover closed by `close()` was already let go.
    func popoverDidClose(_ notification: Notification) {
        guard let closed = notification.object as? NSPopover, closed === popover else { return }
        closedByClickAt = Date()
        popover = nil
        if panel == nil { finish() }
    }

    private func finish() {
        if let deactivation { NotificationCenter.default.removeObserver(deactivation) }
        deactivation = nil
        watcher?.stop()
        watcher = nil
        display = nil   // a late main-window callback then shows nothing
        setPage(nil)
    }

    // MARK: - Following the store

    /// macOS reports a new Desktop's wallpaper up to about 1.6 s after a switch (spike S1, research R5), so a window
    /// opened soon after one would name the previous Desktop's label. While the main window is open, read again at
    /// 0.5, 1, 1.5 and 2 s; the model keeps text the person has already typed.
    private func rereadAfterSwitch() {
        for delay in [0.5, 1.0, 1.5, 2.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.content.page?.storeChanged()
            }
        }
    }

    /// While the main window is open, a change from `dnm` or another run updates its label and Undo (T040). A store
    /// that does not exist yet is not watched; nothing can change it but this window.
    private func watch() {
        watcher?.stop()
        watcher = try? StoreWatcher(store: controller.labeler.store) { [weak self] in
            self?.content.page?.storeChanged()
        }
        // No store yet: `dnm` may create it while the window is open, so look again until the window closes.
        if watcher == nil, isShown {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                guard let self, self.isShown, self.watcher == nil else { return }
                self.watch()
                // The store was made after the window opened: read it once, as a change would.
                if self.watcher != nil { self.content.page?.storeChanged() }
            }
        }
    }
}

/// A panel that can become key, so its field takes typing.
private final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}
