import AppKit

/// Adjust only screens that expose a real hardware control. Restore only our own values.
@MainActor
final class HardwareControl {
    private struct Edit {
        let initial: Double
        var latest: Double
    }

    private var edits: [CGDirectDisplayID: Edit] = [:]

    func value(_ screens: [NSScreen]) -> Double? {
        ordered(screens).lazy.compactMap { HardwareBrightness.read($0.displayID) }.first
    }

    @discardableResult
    func set(_ value: Double, screens: [NSScreen], sync: Bool, temporary: Bool) -> Bool {
        var changed = false
        for screen in ordered(screens) {
            let id = screen.displayID
            guard let before = HardwareBrightness.read(id) else { continue }
            let existing = edits[id].flatMap { abs($0.latest - before) < 0.015 ? $0 : nil }
            guard HardwareBrightness.write(value.unit, to: id) else { continue }
            if temporary {
                edits[id] = Edit(initial: existing?.initial ?? before, latest: value.unit)
            } else {
                edits[id] = nil
            }
            changed = true
            if !sync { break }
        }
        return changed
    }

    func restore() {
        for (id, edit) in edits {
            guard let now = HardwareBrightness.read(id) else { continue }
            if abs(now - edit.latest) > 0.015 || HardwareBrightness.write(edit.initial, to: id) {
                edits[id] = nil
            }
        }
    }

    private func ordered(_ screens: [NSScreen]) -> [NSScreen] {
        let cursor = NSEvent.mouseLocation
        guard screens.count > 1, let screen = screens.first(where: { $0.frame.contains(cursor) }) else {
            return screens
        }
        return [screen] + screens.filter { $0.displayID != screen.displayID }
    }
}
