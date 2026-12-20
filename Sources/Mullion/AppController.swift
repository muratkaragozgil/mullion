import AppKit
import MullionCore

/// What the menu and the settings window show about the app's state.
@MainActor
final class AppStatus: ObservableObject {
    @Published var accessibilityGranted = false
    /// Actions whose shortcut another app already holds.
    @Published var takenShortcuts: [Action] = []
    /// Whether the menu bar icon is shown (the user can also ⌘-drag it away).
    @Published var menuBarIconVisible = true
}

@MainActor
final class AppController {
    static let bundleID = "io.target1m.mullion"

    let settings: AppSettings
    let status = AppStatus()
    private let memories = WindowMemories()
    private var hotKeys: [Action: GlobalHotKey] = [:]
    private var statusItem: StatusItemController?
    private let settingsWindow = SettingsWindowController()
    private var permissionTimer: Timer?

    init(settings: AppSettings) {
        self.settings = settings
    }

    func start() {
        for action in Action.allCases {
            hotKeys[action] = GlobalHotKey { [weak self] in self?.perform(action) }
        }
        registerHotKeys()
        settings.onChange = { [weak self] in
            self?.registerHotKeys()
            self?.statusItem?.refresh()
        }
        // Read the permission before the menu bar icon is drawn: the icon looks disabled without it.
        status.accessibilityGranted = AccessibilityPermission.isGranted
        statusItem = StatusItemController(app: self)

        if !status.accessibilityGranted {
            AccessibilityPermission.request()
            openSettings()
        }
        // Accessibility is granted in System Settings, outside the app: notice when it changes.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkPermission() }
        }
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
    }

    private func checkPermission() {
        let granted = AccessibilityPermission.isGranted
        guard granted != status.accessibilityGranted else { return }
        status.accessibilityGranted = granted
        statusItem?.refresh()
    }

    // MARK: Shortcuts

    func registerHotKeys() {
        var taken: [Action] = []
        for action in Action.allCases {
            guard let hotKey = hotKeys[action] else { continue }
            if let combo = settings.shortcuts[action] {
                if !hotKey.register(combo) { taken.append(action) }
            } else {
                hotKey.unregister()
            }
        }
        status.takenShortcuts = taken
    }

    /// While a shortcut is being recorded, none of Mullion's own may fire (or the key press would
    /// move a window instead of being recorded).
    func suspendHotKeys(_ suspended: Bool) {
        if suspended {
            hotKeys.values.forEach { $0.unregister() }
        } else {
            registerHotKeys()
        }
    }

    // MARK: Actions

    func perform(_ action: Action) {
        guard AccessibilityPermission.isGranted else {
            AccessibilityPermission.request()
            return
        }
        guard let window = AXWindow.focused() else {
            NSSound.beep()
            return
        }
        let outcome = WindowMover.perform(action, on: window, memories: memories, options: settings.layoutOptions,
                                          screens: Screens.visibleFrames())
        if case .moved = outcome { return }
        NSSound.beep()
    }

    func openSettings() {
        settingsWindow.show(app: self)
    }

    func setMenuBarIconVisible(_ visible: Bool) {
        statusItem?.isVisible = visible
    }
}
