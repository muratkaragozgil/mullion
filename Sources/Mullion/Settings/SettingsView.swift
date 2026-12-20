import AppKit
import Combine
import MullionCore
import ServiceManagement
import SwiftUI

/// The Settings window, laid out like the system's own: one toolbar button per pane, the window
/// titled after the pane shown. Each pane is SwiftUI, hosted in a tab of an NSTabViewController:
/// since macOS 26 a SwiftUI TabView moves its tabs into the title bar as one segmented control.
@MainActor
final class SettingsWindowController {
    static let paneSize = NSSize(width: 620, height: 560)
    private var window: NSWindow?

    func show(app: AppController) {
        if window == nil {
            window = Self.makeWindow(app: app)
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    static func makeWindow(app: AppController) -> NSWindow {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        tabs.transitionOptions = []
        addPane(GeneralPane(app: app, settings: app.settings, status: app.status), title: "General", symbol: "gearshape", to: tabs)
        addPane(ShortcutsPane(app: app, settings: app.settings, status: app.status), title: "Shortcuts", symbol: "command", to: tabs)
        addPane(AboutPane(), title: "About", symbol: "info.circle", to: tabs)

        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.setContentSize(paneSize)
        window.center()
        window.setFrameAutosaveName("MullionSettings")
        return window
    }

    private static func addPane<Pane: View>(_ pane: Pane, title: String, symbol: String, to tabs: NSTabViewController) {
        let host = NSHostingController(rootView: pane.frame(width: paneSize.width, height: paneSize.height))
        host.title = title
        host.preferredContentSize = paneSize
        let item = NSTabViewItem(viewController: host)
        item.label = title
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        tabs.addTabViewItem(item)
    }
}

// MARK: - General

struct GeneralPane: View {
    let app: AppController
    @ObservedObject var settings: AppSettings
    @ObservedObject var status: AppStatus
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginNote: String?

    var body: some View {
        Form {
            Section {
                if status.accessibilityGranted {
                    Label("Mullion can move windows.", systemImage: "checkmark.circle").foregroundStyle(.green)
                } else {
                    HStack {
                        Label("Mullion needs Accessibility access to move other apps’ windows.", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                        Spacer()
                        Button("Allow…") {
                            AccessibilityPermission.request()
                            AccessibilityPermission.openSettings()
                        }
                    }
                }
            } header: {
                Text("Accessibility")
            } footer: {
                Text("Mullion reads and sets the position and size of the window in front when you press one of its shortcuts, and nothing else: no window contents, no keystrokes.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            if !status.takenShortcuts.isEmpty {
                Section {
                    ForEach(status.takenShortcuts) { action in
                        HStack {
                            Image(nsImage: ActionIcon.image(for: action))
                            Text(action.title)
                            Spacer()
                            Text(settings.shortcuts[action]?.display ?? "").foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Label("Held by another app", systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                } footer: {
                    Text("Another app already uses these shortcuts, so they don’t reach Mullion. Remove them there (in Raycast: Settings → Extensions → Window Management) or choose others under Shortcuts.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section {
                Toggle("Pressing a half or a corner again steps through ½, ⅔ and ⅓", isOn: $settings.cycleSizes)
                Picker("Gap between windows", selection: $settings.gap) {
                    Text("None").tag(0)
                    ForEach([4, 8, 12, 16, 24], id: \.self) { Text("\($0) pt").tag($0) }
                }
            } header: {
                Text("Layout")
            }

            Section {
                Toggle("Open Mullion at login", isOn: Binding(get: { launchAtLogin }, set: { setLaunchAtLogin($0) }))
                if let loginNote {
                    Text(loginNote).font(.caption).foregroundStyle(.secondary)
                }
                Toggle("Show Mullion in the menu bar", isOn: Binding(get: { status.menuBarIconVisible }, set: { app.setMenuBarIconVisible($0) }))
            } footer: {
                Text("With the icon hidden, the shortcuts keep working. To come back here, open Mullion again from Spotlight, Raycast or the Applications folder. You can also ⌘-drag the icon out of the menu bar.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginNote = SMAppService.mainApp.status == .requiresApproval
                ? "Approve Mullion in System Settings → General → Login Items."
                : nil
        } catch {
            loginNote = "Couldn’t change the login item: \(error.localizedDescription)"
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}

// MARK: - Shortcuts

struct ShortcutsPane: View {
    let app: AppController
    @ObservedObject var settings: AppSettings
    @ObservedObject var status: AppStatus

    var body: some View {
        Form {
            ForEach(Action.Group.allCases, id: \.self) { group in
                Section(group.rawValue) {
                    ForEach(Action.allCases.filter { $0.group == group }) { action in
                        row(action)
                    }
                }
            }
            Section {
                HStack {
                    Text("The defaults are Spectacle’s shortcuts, which Rectangle and Raycast offer too.")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Restore Defaults") { settings.restoreDefaultShortcuts() }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func row(_ action: Action) -> some View {
        HStack {
            Image(nsImage: ActionIcon.image(for: action))
                .foregroundStyle(.secondary)
                .frame(width: 24)
            Text(action.title)
            if status.takenShortcuts.contains(action) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help("Another app is using this shortcut")
            }
            Spacer()
            HotKeyRecorderView(
                combo: Binding(get: { settings.shortcuts[action] }, set: { settings.setShortcut($0, for: action) }),
                onRecordingChange: { app.suspendHotKeys($0) })
                .frame(width: 150, height: 24)
            Button {
                settings.setShortcut(nil, for: action)
            } label: {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .disabled(settings.shortcuts[action] == nil)
            .help("Remove the shortcut")
        }
    }
}

// MARK: - About

struct AboutPane: View {
    /// Set by the screenshot renderer, which runs outside the app bundle.
    static var infoOverride: [String: Any]?

    private var version: String {
        let info = Self.infoOverride ?? Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "development"
        let build = info?["CFBundleVersion"] as? String ?? "0"
        return "\(short) (\(build))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 72, height: 72)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Mullion").font(.title.bold())
                    Text("Version \(version)").foregroundStyle(.secondary)
                    Text("Keyboard window management for the Mac.").foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                promise("network.slash", "No network access. Mullion has no networking code, and the build fails if any appears.")
                promise("shippingbox", "No third-party code. Apple’s frameworks only.")
                promise("macwindow", "It moves the window in front only when you press a shortcut, and reads no window contents.")
                promise("keyboard", "No keystroke monitoring: each shortcut is registered with macOS, which tells Mullion about that key combination and no other.")
                promise("chart.bar.xaxis", "No updater, no analytics, no crash reports, no files besides its settings.")
            }
            Spacer()
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func promise(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).foregroundStyle(.tint)
        }
    }
}
