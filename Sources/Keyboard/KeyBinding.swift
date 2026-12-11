import AppKit
import Carbon

enum KeyAction: String, CaseIterable, Codable {
    case boost, eclipse, increase, decrease, ring, focus
}

struct KeyBinding: Codable, Equatable {
    let keyCode: UInt32
    let carbonModifiers: UInt32
    private let keyLabel: String

    init?(event: NSEvent) {
        guard event.type == .keyDown else { return nil }
        let flags = event.modifierFlags
        // Avoid stealing ordinary typing, navigation or media keys globally.
        guard !flags.intersection([.command, .control, .option]).isEmpty,
              event.keyCode < 128,
              ![54, 55, 56, 57, 58, 59, 60, 61, 62, 63].contains(event.keyCode)
        else { return nil }
        var modifiers: UInt32 = 0
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        self.init(keyCode: UInt32(event.keyCode), modifiers: modifiers,
                  keyLabel: Self.specialLabels[event.keyCode]
                    ?? event.charactersIgnoringModifiers?.uppercased() ?? "Key \(event.keyCode)")
    }

    init(keyCode: UInt32, modifiers: UInt32, keyLabel: String) {
        self.keyCode = keyCode
        self.carbonModifiers = modifiers
        self.keyLabel = keyLabel
    }

    var label: String {
        var result = ""
        if carbonModifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if carbonModifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if carbonModifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if carbonModifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        return result + keyLabel
    }

    func matches(_ other: KeyBinding) -> Bool {
        keyCode == other.keyCode && carbonModifiers == other.carbonModifiers
    }

    private static let specialLabels: [UInt16: String] = [
        36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋", 76: "⌤",
        115: "↖", 116: "⇞", 117: "⌦", 119: "↘", 121: "⇟",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
        105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17",
        79: "F18", 80: "F19", 90: "F20"
    ]
}
