import AppKit
import Carbon.HIToolbox
import MullionCore

/// A global shortcut: a virtual key code and a Carbon modifier mask.
struct HotKeyCombo: Codable, Hashable, Sendable {
    var keyCode: UInt32
    var modifiers: UInt32

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var mask: UInt32 = 0
        if flags.contains(.command) { mask |= UInt32(cmdKey) }
        if flags.contains(.option) { mask |= UInt32(optionKey) }
        if flags.contains(.control) { mask |= UInt32(controlKey) }
        if flags.contains(.shift) { mask |= UInt32(shiftKey) }
        return mask
    }

    var modifierFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers & UInt32(cmdKey) != 0 { flags.insert(.command) }
        if modifiers & UInt32(optionKey) != 0 { flags.insert(.option) }
        if modifiers & UInt32(controlKey) != 0 { flags.insert(.control) }
        if modifiers & UInt32(shiftKey) != 0 { flags.insert(.shift) }
        return flags
    }

    @MainActor var display: String {
        var text = ""
        if modifiers & UInt32(controlKey) != 0 { text += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { text += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { text += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { text += "⌘" }
        return text + KeyboardLayout.keyName(for: UInt16(keyCode))
    }

    /// The menu's key equivalent for this shortcut, so the menu shows it the system's way.
    @MainActor var keyEquivalent: String {
        switch Int(keyCode) {
        case kVK_LeftArrow: String(UnicodeScalar(UInt16(NSLeftArrowFunctionKey))!)
        case kVK_RightArrow: String(UnicodeScalar(UInt16(NSRightArrowFunctionKey))!)
        case kVK_UpArrow: String(UnicodeScalar(UInt16(NSUpArrowFunctionKey))!)
        case kVK_DownArrow: String(UnicodeScalar(UInt16(NSDownArrowFunctionKey))!)
        case kVK_Return: "\r"
        default: KeyboardLayout.character(for: UInt16(keyCode))?.lowercased() ?? ""
        }
    }
}

extension HotKeyCombo {
    private static func combo(_ key: Int, _ modifiers: Int) -> HotKeyCombo {
        HotKeyCombo(keyCode: UInt32(key), modifiers: UInt32(modifiers))
    }

    /// Spectacle's shortcuts, which Rectangle and Raycast also offer: the ones most hands know.
    static let defaults: [Action: HotKeyCombo] = [
        .leftHalf: combo(kVK_LeftArrow, optionKey | cmdKey),
        .rightHalf: combo(kVK_RightArrow, optionKey | cmdKey),
        .topHalf: combo(kVK_UpArrow, optionKey | cmdKey),
        .bottomHalf: combo(kVK_DownArrow, optionKey | cmdKey),
        .topLeft: combo(kVK_LeftArrow, controlKey | cmdKey),
        .topRight: combo(kVK_RightArrow, controlKey | cmdKey),
        .bottomLeft: combo(kVK_LeftArrow, controlKey | shiftKey | cmdKey),
        .bottomRight: combo(kVK_RightArrow, controlKey | shiftKey | cmdKey),
        .nextThird: combo(kVK_RightArrow, controlKey | optionKey),
        .previousThird: combo(kVK_LeftArrow, controlKey | optionKey),
        .maximize: combo(kVK_ANSI_F, optionKey | cmdKey),
        .center: combo(kVK_ANSI_C, optionKey | cmdKey),
        .larger: combo(kVK_RightArrow, controlKey | optionKey | shiftKey),
        .smaller: combo(kVK_LeftArrow, controlKey | optionKey | shiftKey),
        .nextDisplay: combo(kVK_RightArrow, controlKey | optionKey | cmdKey),
        .previousDisplay: combo(kVK_LeftArrow, controlKey | optionKey | cmdKey),
        .restore: combo(kVK_ANSI_Z, optionKey | cmdKey),
    ]
}

/// Looks keys up in the current keyboard layout, so a shortcut shows the letter the key types.
@MainActor
enum KeyboardLayout {
    static func character(for keyCode: UInt16) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let layoutData = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(layoutData) else { return nil }
        return bytes.withMemoryRebound(to: UCKeyboardLayout.self, capacity: 1) { layout in
            var deadKeyState: UInt32 = 0
            var length = 0
            var characters = [UniChar](repeating: 0, count: 4)
            let status = UCKeyTranslate(
                layout, keyCode, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeyState, characters.count, &length, &characters)
            guard status == noErr, length > 0 else { return nil }
            return String(utf16CodeUnits: characters, count: length)
        }
    }

    private static let names: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_Escape: "⎋", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18",
        kVK_F19: "F19", kVK_F20: "F20",
    ]

    static func keyName(for keyCode: UInt16) -> String {
        if let name = names[Int(keyCode)] { return name }
        return character(for: keyCode)?.uppercased() ?? "#\(keyCode)"
    }
}

/// A system-wide shortcut through Carbon's RegisterEventHotKey, which needs no permission and sees
/// only its own key combination, never anything else that is typed.
@MainActor
final class GlobalHotKey {
    private static var actions: [UInt32: () -> Void] = [:]
    private static var nextID: UInt32 = 1
    private static var handler: EventHandlerRef?

    private let id: UInt32
    private var reference: EventHotKeyRef?

    init(action: @escaping () -> Void) {
        id = Self.nextID
        Self.nextID += 1
        Self.actions[id] = action
        Self.installHandler()
    }

    /// False when another app already holds this combination.
    @discardableResult
    func register(_ combo: HotKeyCombo) -> Bool {
        unregister()
        let hotKeyID = EventHotKeyID(signature: OSType(0x4D55_4C4C), id: id) // 'MULL'
        var newReference: EventHotKeyRef?
        let status = RegisterEventHotKey(combo.keyCode, combo.modifiers, hotKeyID, GetApplicationEventTarget(), 0, &newReference)
        guard status == noErr, let newReference else { return false }
        reference = newReference
        return true
    }

    func unregister() {
        if let reference {
            UnregisterEventHotKey(reference)
        }
        reference = nil
    }

    private static func installHandler() {
        guard handler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ -> OSStatus in
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            guard status == noErr else { return status }
            let id = hotKeyID.id
            MainActor.assumeIsolated { GlobalHotKey.actions[id]?() }
            return noErr
        }, 1, &spec, nil, &handler)
    }
}
