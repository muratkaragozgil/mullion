import AppKit
import MullionCore

/// The user's settings, kept in the app's own preferences. None of them is secret.
@MainActor
final class AppSettings: ObservableObject {
    private enum Key {
        static let shortcuts = "shortcuts"
        static let gap = "gap"
        static let cycleSizes = "cycleSizes"
    }

    private let defaults: UserDefaults
    /// Called after a setting changed and was saved.
    var onChange: (() -> Void)?

    /// The shortcut for each action; an action missing here has none.
    @Published private(set) var shortcuts: [Action: HotKeyCombo]
    @Published var gap: Int {
        didSet { defaults.set(gap, forKey: Key.gap); onChange?() }
    }
    @Published var cycleSizes: Bool {
        didSet { defaults.set(cycleSizes, forKey: Key.cycleSizes); onChange?() }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [Key.gap: 0, Key.cycleSizes: true])
        if let data = defaults.data(forKey: Key.shortcuts),
           let stored = try? JSONDecoder().decode([String: HotKeyCombo].self, from: data) {
            shortcuts = Dictionary(uniqueKeysWithValues: stored.compactMap { key, combo in Action(rawValue: key).map { ($0, combo) } })
        } else {
            shortcuts = HotKeyCombo.defaults
        }
        gap = defaults.integer(forKey: Key.gap)
        cycleSizes = defaults.bool(forKey: Key.cycleSizes)
    }

    var layoutOptions: LayoutOptions {
        LayoutOptions(gap: CGFloat(gap), cycleSizes: cycleSizes)
    }

    /// Sets or clears an action's shortcut. A combination can belong to one action only: giving it to
    /// this one takes it from any other.
    func setShortcut(_ combo: HotKeyCombo?, for action: Action) {
        var updated = shortcuts
        if let combo {
            for (other, existing) in updated where existing == combo && other != action {
                updated[other] = nil
            }
        }
        updated[action] = combo
        shortcuts = updated
        saveShortcuts()
    }

    func restoreDefaultShortcuts() {
        shortcuts = HotKeyCombo.defaults
        saveShortcuts()
    }

    private func saveShortcuts() {
        let stored = Dictionary(uniqueKeysWithValues: shortcuts.map { ($0.key.rawValue, $0.value) })
        defaults.set(try? JSONEncoder().encode(stored), forKey: Key.shortcuts)
        onChange?()
    }
}
