import AppKit
import DesktopNameApp

/// The app's menu bar, shown while one of its windows is open (spec 018 FR-012, research R6, contracts/app-ui.md):
/// the app menu, the standard Edit menu (so ⌘C, ⌘V and ⌘A work in text fields) and the Window menu with "Style and
/// Preview…" and "Settings…" (spec 019 FR-004). The menu-bar panel is not in it: the item and the hotkeys open that. Set once at launch; an accessory app shows no menu bar, so it appears only while the Dock icon does.
@MainActor
enum MainMenu {
    static func install(about: @escaping () -> Void, settings: @escaping () -> Void,
                        styleAndPreview: @escaping () -> Void) {
        let bar = NSMenu()
        let name = AppInfo.displayName

        let app = NSMenu(title: name)
        app.addItem(ActionItem("About \(name)", action: about))
        app.addItem(.separator())
        app.addItem(ActionItem("Settings…", key: ",", action: settings))
        app.addItem(.separator())
        app.addItem(withTitle: "Hide \(name)", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let others = app.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)),
                                 keyEquivalent: "h")
        others.keyEquivalentModifierMask = [.command, .option]
        app.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Quit \(name)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        add(app, to: bar)

        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        add(edit, to: bar)

        let window = NSMenu(title: "Window")
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        window.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        window.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        window.addItem(.separator())
        window.addItem(ActionItem("Style and Preview…", action: styleAndPreview))
        window.addItem(ActionItem("Settings…", action: settings))
        window.addItem(.separator())
        window.addItem(withTitle: "Bring All to Front", action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
        add(window, to: bar)

        NSApp.mainMenu = bar
        NSApp.windowsMenu = window
    }

    private static func add(_ menu: NSMenu, to bar: NSMenu) {
        let item = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
        item.submenu = menu
        bar.addItem(item)
    }
}

/// A menu item that runs a closure.
@MainActor
private final class ActionItem: NSMenuItem {
    private let run: () -> Void

    init(_ title: String, key: String = "", action: @escaping () -> Void) {
        run = action
        super.init(title: title, action: #selector(runAction), keyEquivalent: key)
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func runAction() { run() }
}
