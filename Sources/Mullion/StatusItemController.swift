import AppKit
import MullionCore

/// The menu bar icon and its menu: every action with its shortcut, for when a shortcut slips the
/// mind. Choosing one acts on the window in front, as the shortcut would.
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private unowned let app: AppController
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private var visibility: NSKeyValueObservation?

    init(app: AppController) {
        self.app = app
        super.init()
        // The name lets macOS remember where the icon sits and whether it is shown; removalAllowed
        // lets the user ⌘-drag it out of the menu bar.
        item.autosaveName = "Mullion"
        item.behavior = .removalAllowed
        item.button?.image = MenuBarIcon.image
        menu.delegate = self
        item.menu = menu
        visibility = item.observe(\.isVisible, options: [.initial, .new]) { [weak app] item, _ in
            let visible = item.isVisible
            DispatchQueue.main.async { MainActor.assumeIsolated { app?.status.menuBarIconVisible = visible } }
        }
        refresh()
    }

    /// Shows or hides the icon. With it hidden the shortcuts still work, and opening Mullion again
    /// brings up its settings.
    var isVisible: Bool {
        get { item.isVisible }
        set { item.isVisible = newValue }
    }

    func refresh() {
        item.button?.appearsDisabled = !app.status.accessibilityGranted
        item.button?.toolTip = app.status.accessibilityGranted ? "Mullion" : "Mullion needs Accessibility access"
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if !app.status.accessibilityGranted {
            let warning = NSMenuItem(title: "Mullion needs Accessibility access to move windows", action: nil, keyEquivalent: "")
            warning.isEnabled = false
            menu.addItem(warning)
            menu.addItem(entry("Allow Accessibility…", #selector(allowAccessibility)))
            menu.addItem(.separator())
        }
        for group in Action.Group.allCases {
            let actions = Action.allCases.filter { $0.group == group }
            for action in actions {
                let menuItem = NSMenuItem(title: action.title, action: #selector(performAction(_:)), keyEquivalent: "")
                menuItem.target = self
                menuItem.representedObject = action.rawValue
                menuItem.image = ActionIcon.image(for: action)
                if let combo = app.settings.shortcuts[action] {
                    menuItem.keyEquivalent = combo.keyEquivalent
                    menuItem.keyEquivalentModifierMask = combo.modifierFlags
                }
                menuItem.isEnabled = app.status.accessibilityGranted
                menu.addItem(menuItem)
            }
            menu.addItem(.separator())
        }
        if !app.status.takenShortcuts.isEmpty {
            let warning = NSMenuItem(title: "⚠︎ \(app.status.takenShortcuts.count) shortcuts are held by another app", action: #selector(openSettings), keyEquivalent: "")
            warning.target = self
            menu.addItem(warning)
        }
        let settings = entry("Settings…", #selector(openSettings))
        settings.keyEquivalent = ","
        menu.addItem(settings)
        let quit = entry("Quit Mullion", #selector(quit))
        quit.keyEquivalent = "q"
        menu.addItem(quit)
    }

    private func entry(_ title: String, _ action: Selector) -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: action, keyEquivalent: "")
        menuItem.target = self
        return menuItem
    }

    @objc private func performAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let action = Action(rawValue: raw) else { return }
        // The menu closes first, so the window in front is the user's again.
        DispatchQueue.main.async { [app] in
            MainActor.assumeIsolated { app.perform(action) }
        }
    }

    @objc private func allowAccessibility() {
        AccessibilityPermission.request()
        AccessibilityPermission.openSettings()
    }

    @objc private func openSettings() { app.openSettings() }
    @objc private func quit() { NSApp.terminate(nil) }
}

/// The menu bar icon: Mullion's app icon in one colour. The tall pane is filled, the two beside it
/// are outlined. Drawn in code on a 0.25 pt grid so it stays sharp at 2×.
enum MenuBarIcon {
    static let image: NSImage = {
        let image = NSImage(size: NSSize(width: 20, height: 16), flipped: false) { _ in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 1, y: 1, width: 8.5, height: 14), xRadius: 2.5, yRadius: 2.5).fill()
            for y: CGFloat in [8.75, 1] {
                let pane = NSBezierPath(roundedRect: NSRect(x: 11, y: y, width: 8, height: 6.25), xRadius: 2.25, yRadius: 2.25)
                pane.append(NSBezierPath(roundedRect: NSRect(x: 12.5, y: y + 1.5, width: 5, height: 3.25), xRadius: 0.75, yRadius: 0.75))
                pane.windingRule = .evenOdd
                pane.fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Mullion"
        return image
    }()
}

/// A small picture of where an action puts the window, drawn from the same layout code that moves
/// windows, so the menu and the settings can never disagree with what happens.
@MainActor
enum ActionIcon {
    private static var cache: [Action: NSImage] = [:]

    static func image(for action: Action) -> NSImage {
        if let cached = cache[action] { return cached }
        let image = symbol(for: action) ?? drawn(for: action)
        image.isTemplate = true
        cache[action] = image
        return image
    }

    private static func symbol(for action: Action) -> NSImage? {
        let name: String? = switch action {
        case .larger: "arrow.up.left.and.arrow.down.right"
        case .smaller: "arrow.down.right.and.arrow.up.left"
        case .nextDisplay: "arrow.right.square"
        case .previousDisplay: "arrow.left.square"
        case .restore: "arrow.uturn.backward"
        default: nil
        }
        return name.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: action.title) }
    }

    /// Where the action puts a window on a little screen.
    static func region(for action: Action) -> CGRect {
        let screen = CGRect(x: 0, y: 0, width: 100, height: 64)
        let sample = CGRect(x: 20, y: 14, width: 56, height: 36)
        let shown: Action = switch action {
        case .nextThird: .lastThird
        case .previousThird: .firstThird
        default: action
        }
        return Layout.frame(for: shown, window: sample, screen: screen, step: 0, gap: 0) ?? screen
    }

    private static func drawn(for action: Action) -> NSImage {
        let region = region(for: action)
        return NSImage(size: NSSize(width: 20, height: 14), flipped: true) { rect in
            let scaleX = rect.width / 100
            let scaleY = rect.height / 64
            let outline = NSBezierPath(roundedRect: rect.insetBy(dx: 0.75, dy: 0.75), xRadius: 2.5, yRadius: 2.5)
            NSColor.black.setStroke()
            outline.lineWidth = 1.2
            outline.stroke()
            let fill = CGRect(x: region.minX * scaleX, y: region.minY * scaleY,
                              width: region.width * scaleX, height: region.height * scaleY).insetBy(dx: 2.2, dy: 2.2)
            NSColor.black.setFill()
            NSBezierPath(roundedRect: fill, xRadius: 1.2, yRadius: 1.2).fill()
            return true
        }
    }
}
