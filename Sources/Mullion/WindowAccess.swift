import AppKit
import ApplicationServices
import MullionCore

/// Accessibility is how one app moves another app's windows; macOS asks the user to allow it.
/// Mullion uses it for one thing only: reading and setting the position and size of the window in
/// front, when one of its shortcuts is pressed. It never reads window contents or keystrokes.
@MainActor
enum AccessibilityPermission {
    static var isGranted: Bool { AXIsProcessTrusted() }

    /// Shows macOS's own prompt, which leads to System Settings.
    static func request() {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// One window of another app, reached through Accessibility.
struct AXWindow {
    let element: AXUIElement
    let application: AXUIElement

    /// The focused window of the app in front.
    @MainActor
    static func focused() -> AXWindow? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        return focused(in: app.processIdentifier)
    }

    static func focused(in pid: pid_t) -> AXWindow? {
        let application = AXUIElementCreateApplication(pid)
        guard let window = copyElement(application, kAXFocusedWindowAttribute) ?? copyElement(application, kAXMainWindowAttribute) else {
            return nil
        }
        return AXWindow(element: window, application: application)
    }

    /// Every window of an app (for the self-test, which moves a window of its own helper).
    static func windows(of pid: pid_t) -> [AXWindow] {
        let application = AXUIElementCreateApplication(pid)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(application, kAXWindowsAttribute as CFString, &value) == .success,
              let array = value as? [AnyObject] else { return [] }
        return array.compactMap { item in
            guard CFGetTypeID(item) == AXUIElementGetTypeID() else { return nil }
            return AXWindow(element: item as! AXUIElement, application: application)
        }
    }

    private static func copyElement(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success, let value,
              CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    // MARK: Reading

    /// Position and size, in the Accessibility space (top-left origin, y down).
    var frame: CGRect? {
        guard let position = axValue(kAXPositionAttribute), let sizeValue = axValue(kAXSizeAttribute) else { return nil }
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(position, .cgPoint, &origin), AXValueGetValue(sizeValue, .cgSize, &size) else { return nil }
        return CGRect(origin: origin, size: size)
    }

    var isFullScreen: Bool {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, "AXFullScreen" as CFString, &value) == .success else { return false }
        return (value as? Bool) ?? false
    }

    var isResizable: Bool {
        var settable: DarwinBoolean = false
        guard AXUIElementIsAttributeSettable(element, kAXSizeAttribute as CFString, &settable) == .success else { return false }
        return settable.boolValue
    }

    private func axValue(_ attribute: String) -> AXValue? {
        var raw: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &raw) == .success, let raw,
              CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        return (raw as! AXValue)
    }

    // MARK: Writing

    /// Size, then position, then size again: an app may refuse a size that does not fit where the
    /// window is now, and accept it once the window has moved.
    func setFrame(_ frame: CGRect) {
        withEnhancedUserInterfaceOff {
            setSize(frame.size)
            setPosition(frame.origin)
            setSize(frame.size)
        }
    }

    private func setPosition(_ point: CGPoint) {
        var point = point
        guard let value = AXValueCreate(.cgPoint, &point) else { return }
        AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, value)
    }

    private func setSize(_ size: CGSize) {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else { return }
        AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, value)
    }

    /// With "enhanced user interface" on (VoiceOver and some utilities turn it on), apps animate and
    /// second-guess every move. It is switched off for the move and back on afterwards.
    private func withEnhancedUserInterfaceOff(_ body: () -> Void) {
        let attribute = "AXEnhancedUserInterface" as CFString
        var value: CFTypeRef?
        let wasOn = AXUIElementCopyAttributeValue(application, attribute, &value) == .success && (value as? Bool) == true
        if wasOn { AXUIElementSetAttributeValue(application, attribute, kCFBooleanFalse) }
        body()
        if wasOn { AXUIElementSetAttributeValue(application, attribute, kCFBooleanTrue) }
    }
}

@MainActor
enum Screens {
    /// The visible frame (no menu bar, no Dock) of every display, in the Accessibility space.
    static func visibleFrames() -> [CGRect] {
        guard let main = NSScreen.screens.first else { return [] }
        return NSScreen.screens.map { Coordinates.flip($0.visibleFrame, mainDisplayHeight: main.frame.height) }
    }
}

/// What Mullion remembers about the windows it has placed, keyed by their Accessibility element.
@MainActor
final class WindowMemories {
    private var entries: [(element: AXUIElement, memory: WindowMemory)] = []
    private let limit = 64

    func memory(for element: AXUIElement) -> WindowMemory? {
        entries.first { CFEqual($0.element, element) }?.memory
    }

    func set(_ memory: WindowMemory?, for element: AXUIElement) {
        entries.removeAll { CFEqual($0.element, element) }
        if let memory {
            entries.append((element, memory))
            if entries.count > limit { entries.removeFirst(entries.count - limit) }
        }
    }
}

/// Applies an action to a window: plan, move, read back what the app actually allowed, remember.
@MainActor
enum WindowMover {
    enum Outcome: Equatable {
        case moved(CGRect)
        case noWindow
        case fullScreen
        case notResizable
        case nothingToDo
    }

    @discardableResult
    static func perform(_ action: Action, on window: AXWindow, memories: WindowMemories, options: LayoutOptions,
                        screens: [CGRect]) -> Outcome {
        guard let frame = window.frame else { return .noWindow }
        if window.isFullScreen { return .fullScreen }
        if action.resizes, !window.isResizable { return .notResizable }
        guard let plan = Planner.plan(action, window: frame, screens: screens, memory: memories.memory(for: window.element),
                                      options: options) else { return .nothingToDo }
        window.setFrame(plan.target)
        let result = window.frame ?? plan.target
        if var memory = plan.memory {
            memory.lastResult = result
            memories.set(memory, for: window.element)
        } else {
            memories.set(nil, for: window.element)
        }
        return .moved(result)
    }
}
