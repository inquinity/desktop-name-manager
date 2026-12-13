import AppKit
import DesktopNameApp
import DesktopNameCore
import SwiftUI

/// The one Style and Preview window (spec 018, research R1, R2, R5, R7): an ordinary window on every Space, opened
/// by every way in. The decisions are in `EditorSession`; this turns AppKit events into calls on it.
@MainActor
final class EditorWindowController: NSObject, NSWindowDelegate {
    let session: EditorSession
    private let labeler: DesktopLabeler
    private let dock: DockPresence
    private var window: NSWindow?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var watcher: StoreWatcher?
    /// Counts Space switches, so only the newest one's timed re-reads run.
    private var switchGeneration = 0
    private static let topLeftKey = "styleAndPreviewTopLeft"

    init(controller: LabelingController, labelDefaults: LabelDefaultsModel, dock: DockPresence) {
        labeler = controller.labeler
        self.dock = dock
        let labeler = controller.labeler
        session = EditorSession(controller: controller, labelDefaults: labelDefaults,
                                readDisplays: { EditorWindowController.readDisplays(labeler: labeler) })
    }

    /// The connected displays with their frames, the aliases, and whether Desktops are separate (research R4).
    static func readDisplays(labeler: DesktopLabeler) -> EditorDisplays {
        let displays = (try? labeler.system.displays()) ?? []
        let pairs: [(display: Display, frame: CGRect)] = NSScreen.screens.compactMap { screen in
            let uuid = SystemWallpaperSystem.display(for: screen).uuid
            return displays.first { $0.uuid == uuid }.map { ($0, screen.frame) }
        }
        return EditorDisplays(displays: pairs, aliases: (try? labeler.aliases()) ?? [],
                              separateSpaces: NSScreen.screensHaveSeparateSpaces)
    }

    var isOpen: Bool { window != nil }

    // MARK: - Ways in (FR-010)

    /// Opens the window for `display`, or, when open, chooses it and brings the window forward.
    func show(for display: Display?) {
        Task {
            await session.open(for: display)
            present(near: display)
        }
    }

    /// For a screen: the display it shows (the main one when Desktops span the displays).
    func show(forScreen screen: NSScreen?) {
        show(for: ActiveDisplay.display(for: screen, system: labeler.system))
    }

    /// The editor hotkey (FR-011): closed, opens for the active display; open, steps to the next display in the menu
    /// and comes forward without moving.
    func hotkey() {
        guard isOpen, session.isOpen else { show(forScreen: ActiveDisplay.forHotkey()); return }
        Task {
            await session.chooseNext()
            bringForward()
        }
    }

    /// Window › Style and Preview: for the display of the frontmost window; when that is this window, it only comes
    /// forward, since moving the window never chooses a display (FR-007).
    func showFromWindowMenu() {
        if let key = NSApp.keyWindow, key === window { bringForward(); return }
        show(forScreen: NSApp.keyWindow?.screen ?? ActiveDisplay.forHotkey())
    }

    // MARK: - The window

    private func present(near display: Display?) {
        guard session.draft != nil else { return }
        if window == nil { makeWindow(near: display) }
        bringForward()
    }

    private func bringForward() {
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    private func makeWindow(near display: Display?) {
        let hosting = NSHostingController(rootView: EditorWindowContent(session: session) { [weak self] in self?.window?.close() })
        hosting.sizingOptions = [.preferredContentSize]
        let window = NSWindow(contentViewController: hosting)
        window.title = "Style and Preview"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isReleasedWhenClosed = false
        window.delegate = self
        self.window = window
        dock.windowOpened()
        place(window, near: display)
        // Once SwiftUI has sized the content, keep the top where it was put.
        let top = window.frame.origin.y + window.frame.height
        let left = window.frame.minX
        DispatchQueue.main.async { [weak window] in window?.setFrameTopLeftPoint(NSPoint(x: left, y: top)) }
        startObserving()
    }

    /// Where it was last closed, if that is still on a connected display; else near the top centre of the display it
    /// is opened for (FR-005, research R7).
    private func place(_ window: NSWindow, near display: Display?) {
        if let saved = UserDefaults.standard.string(forKey: Self.topLeftKey) {
            let point = NSPointFromString(saved)
            if NSScreen.screens.contains(where: { $0.visibleFrame.insetBy(dx: -1, dy: -1).contains(point) }) {
                window.setFrameTopLeftPoint(point)
                return
            }
        }
        let screen = display.flatMap { shown in
            NSScreen.screens.first { SystemWallpaperSystem.display(for: $0).uuid == shown.uuid }
        } ?? NSScreen.main
        guard let frame = screen?.visibleFrame else { window.center(); return }
        window.setFrameTopLeftPoint(NSPoint(x: frame.midX - window.frame.width / 2, y: frame.maxY - 40))
    }

    func windowWillClose(_ notification: Notification) {
        guard let window else { return }
        UserDefaults.standard.set(NSStringFromPoint(NSPoint(x: window.frame.minX, y: window.frame.maxY)), forKey: Self.topLeftKey)
        stopObserving()
        self.window = nil
        session.closed()
        dock.windowClosed()
    }

    // MARK: - Following Spaces, displays and the store (FR-009, FR-016)

    private func startObserving() {
        let workspace = NSWorkspace.shared.notificationCenter
        observers.append((workspace, workspace.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil,
                                                           queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.spaceChanged() }
        }))
        let center = NotificationCenter.default
        observers.append((center, center.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil,
                                                     queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.displaysChanged() }
        }))
        watcher = try? StoreWatcher(store: labeler.store) { [weak self] in
            // A label set elsewhere, or an alias changed in Settings.
            Task { @MainActor [weak self] in
                guard let self else { return }
                await self.session.displaysChanged(windowDisplay: self.windowDisplay)
                await self.session.refresh()
            }
        }
    }

    private func stopObserving() {
        for (center, token) in observers { center.removeObserver(token) }
        observers = []
        watcher?.stop()
        watcher = nil
        switchGeneration += 1
    }

    /// macOS reports a new Desktop's wallpaper up to about 1.6 s after a switch (spec 014 spike S1), so read it at
    /// once and again at 0.5, 1, 1.5 and 2 s; a read that finds nothing new changes nothing on screen.
    private func spaceChanged() {
        switchGeneration += 1
        let wanted = switchGeneration
        for delay in [0.0, 0.5, 1.0, 1.5, 2.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.switchGeneration == wanted, self.isOpen else { return }
                Task { await self.session.refresh() }
            }
        }
    }

    private func displaysChanged() {
        Task { await session.displaysChanged(windowDisplay: windowDisplay) }
    }

    /// The display the window sits on, as macOS reports it.
    private var windowDisplay: Display? {
        window?.screen.map(SystemWallpaperSystem.display(for:))
    }
}
