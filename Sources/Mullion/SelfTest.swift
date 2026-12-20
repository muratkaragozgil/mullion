import AppKit
import Carbon.HIToolbox
import MullionCore
import Security

/// Checks, from inside the signed app, what the unit tests cannot: the entitlements it really runs
/// with, that shortcuts register, and, once Accessibility is granted, that it really moves a
/// window. The window it moves belongs to a helper it starts itself: the user's own windows are
/// never touched.
@MainActor
enum SelfTest {
    private static var failures = 0

    static func run() -> Int32 {
        print("Mullion self-test")
        checkEntitlements()
        checkShortcuts()
        checkWindows()
        print(failures == 0 ? "\nAll checks passed." : "\n\(failures) checks failed.")
        return failures == 0 ? 0 : 1
    }

    private static func check(_ passed: Bool, _ message: String) {
        print(passed ? "  ✓" : "  ✗", message)
        if !passed { failures += 1 }
    }

    private static func note(_ message: String) {
        print("  •", message)
    }

    private static func entitlement(_ name: String) -> CFTypeRef? {
        guard let task = SecTaskCreateFromSelf(kCFAllocatorDefault) else { return nil }
        return SecTaskCopyValueForEntitlement(task, name as CFString, nil)
    }

    private static func checkEntitlements() {
        print("Entitlements")
        let names = ["com.apple.security.app-sandbox", "com.apple.security.network.client", "com.apple.security.network.server",
                     "com.apple.security.automation.apple-events", "com.apple.security.cs.disable-library-validation",
                     "com.apple.security.cs.allow-dyld-environment-variables"]
        let held = names.filter { entitlement($0) != nil }
        check(held.isEmpty, held.isEmpty ? "Runs with no entitlements" : "Runs with entitlements: \(held.joined(separator: ", "))")
        note("Not sandboxed: the sandbox blocks moving other apps’ windows (AXError -25204), so scripts/audit.sh keeps networking code out instead")
    }

    private static func checkShortcuts() {
        print("Shortcuts")
        let hotKey = GlobalHotKey {}
        let unlikely = HotKeyCombo(keyCode: UInt32(kVK_F19), modifiers: UInt32(cmdKey | optionKey | controlKey | shiftKey))
        check(hotKey.register(unlikely), "A shortcut registers with macOS")
        hotKey.unregister()
        let names = [HotKeyCombo.defaults[.leftHalf], HotKeyCombo.defaults[.center]].compactMap { $0?.display }
        check(names == ["⌥⌘←", "⌥⌘C"], "The defaults are Spectacle’s (\(names.joined(separator: ", ")))")
    }

    private static func checkWindows() {
        print("Moving a window")
        guard AccessibilityPermission.isGranted else {
            note("Accessibility is not granted to this binary, so moving windows was not checked")
            return
        }
        guard let executable = Bundle.main.executablePath else {
            check(false, "Found my own executable")
            return
        }
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: executable)
        helper.arguments = ["--test-window"]
        do {
            try helper.run()
        } catch {
            check(false, "Started the helper window: \(error)")
            return
        }
        defer { helper.terminate() }

        var found: AXWindow?
        for _ in 0..<50 {
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            if let window = AXWindow.windows(of: helper.processIdentifier).first, window.frame != nil {
                found = window
                break
            }
        }
        guard let window = found, let start = window.frame else {
            check(false, "Reached the helper’s window through Accessibility")
            note("Helper running: \(helper.isRunning)")
            var value: CFTypeRef?
            let helperError = AXUIElementCopyAttributeValue(
                AXUIElementCreateApplication(helper.processIdentifier), kAXWindowsAttribute as CFString, &value)
            note("Reading the helper’s windows: AXError \(helperError.rawValue)")
            if let front = NSWorkspace.shared.frontmostApplication {
                let frontError = AXUIElementCopyAttributeValue(
                    AXUIElementCreateApplication(front.processIdentifier), kAXFocusedWindowAttribute as CFString, &value)
                note("Reading the focused window of the app in front: AXError \(frontError.rawValue)")
            }
            return
        }
        check(true, "Reached another process’s window through Accessibility")

        let screens = Screens.visibleFrames()
        guard let index = Planner.screenIndex(for: start, in: screens) else { return }
        let screen = screens[index]
        let memories = WindowMemories()
        func run(_ action: Action) -> CGRect? {
            let outcome = WindowMover.perform(action, on: window, memories: memories, options: LayoutOptions(), screens: screens)
            RunLoop.main.run(until: Date().addingTimeInterval(0.15))
            if case .moved(let frame) = outcome { return frame }
            return nil
        }
        func near(_ frame: CGRect?, _ expected: CGRect?) -> Bool {
            guard let frame, let expected else { return false }
            return Planner.isClose(frame, expected)
        }

        check(near(run(.leftHalf), Layout.region(0, 0, 0.5, 1, in: screen, gap: 0)), "Left Half")
        check(near(run(.leftHalf), Layout.region(0, 0, 2.0 / 3, 1, in: screen, gap: 0)), "Left Half again: two thirds")
        check(near(run(.rightHalf), Layout.region(0.5, 0, 1, 1, in: screen, gap: 0)), "Right Half")
        let centered = run(.center)
        check(centered.map { abs($0.midX - screen.midX) <= 2 && abs($0.midY - screen.midY) <= 2 } ?? false, "Center")
        check(near(run(.maximize), screen), "Maximize")
        check(near(run(.restore), start), "Restore brings back the frame before the first move")
    }
}

/// The helper window the self-test moves around.
@MainActor
enum TestWindow {
    static func run() -> Never {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 400),
            styleMask: [.titled, .resizable, .closable], backing: .buffered, defer: false)
        window.title = "Mullion self-test"
        let label = NSTextField(wrappingLabelWithString: "Mullion is moving this window around to check itself. It closes on its own.")
        label.alignment = .center
        window.contentView = label
        if let screen = NSScreen.screens.first {
            window.setFrameOrigin(NSPoint(x: screen.visibleFrame.minX + 120, y: screen.visibleFrame.maxY - 520))
        }
        window.orderFrontRegardless()
        // If the self-test dies before it can close this, close anyway.
        Timer.scheduledTimer(withTimeInterval: 30, repeats: false) { _ in exit(0) }
        application.run()
        exit(0)
    }
}
