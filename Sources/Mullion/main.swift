import AppKit

let arguments = CommandLine.arguments

// `Mullion --self-test`: checks this very binary (sandbox, entitlements, shortcuts and, once
// Accessibility is granted, moving a window of a helper it starts itself), then exits.
if arguments.contains("--self-test") {
    let code = MainActor.assumeIsolated {
        _ = NSApplication.shared
        return SelfTest.run()
    }
    exit(code)
}

// `Mullion --test-window`: the helper the self-test starts: one window to move, nothing else.
if arguments.contains("--test-window") {
    MainActor.assumeIsolated { TestWindow.run() }
}

// `Mullion --snapshot <folder>`: draws the README's pictures into PNG files, then exits.
if let flag = arguments.firstIndex(of: "--snapshot"), arguments.indices.contains(flag + 1) {
    let folder = arguments[flag + 1]
    let code = MainActor.assumeIsolated {
        _ = NSApplication.shared
        return Snapshot.render(to: folder)
    }
    exit(code)
}

MainActor.assumeIsolated {
    let application = NSApplication.shared
    let delegate = AppDelegate()
    application.delegate = delegate
    application.setActivationPolicy(.accessory)
    application.run()
}
