import AppKit

enum DisplayScope: String, Codable, CaseIterable {
    case all = "All Displays"
    case builtIn = "Only MacBook Display"
    case external = "Only External Displays"

    func includes(_ screen: NSScreen) -> Bool {
        self == .all || (self == .builtIn) == screen.isInternal
    }
}

enum LaunchMode: String, Codable, CaseIterable {
    case manual = "Do not Launch"
    case idle = "Launch without Enabling"
    case enable = "Launch and Enable"
}

enum Area: String, Codable, CaseIterable {
    case full = "Entire Screen"
    case split = "Split Screen"
    case focus = "Active Window"
}

enum LightMode: String {
    case off, boost, eclipse
}

struct Settings: Codable, Equatable {
    var launch = LaunchMode.manual
    var scope = DisplayScope.all
    var area = Area.full
    var excluded = Set<String>()
    var showDock = false
    var sync = false
    var hideIndicator = false
    var fallback = false
    var boost = 0.45
    var dimming = 0.44
    var ringSize = 0.45
    var ringTone = 0.0
    var batteryRule = false
    var batteryLimit = 10
    var timeRule = false
    var minutes = 20
    var lowPowerRule = false
    var disableUnplugged = false
    var resumePlugged = false

    private static let key = "lighting.preferences.v1"

    static func load() -> Self {
        guard let data = UserDefaults.standard.data(forKey: key),
              var stored = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        stored.boost = stored.boost.unit
        stored.dimming = stored.dimming.unit
        stored.ringSize = stored.ringSize.unit
        stored.ringTone = stored.ringTone.unit
        stored.batteryLimit = min(100, max(1, stored.batteryLimit))
        stored.minutes = min(1440, max(1, stored.minutes))
        return stored
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }

    func selects(_ screen: NSScreen) -> Bool {
        scope.includes(screen) && (excluded.isEmpty || !excluded.contains(screen.displayKey))
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }

    var displayKey: String {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else {
            return "display-\(displayID)"
        }
        return CFUUIDCreateString(nil, uuid) as String
    }

    var isInternal: Bool { CGDisplayIsBuiltin(displayID) != 0 }

    var supportsBoost: Bool {
        displayID != 0 && maximumPotentialExtendedDynamicRangeColorComponentValue > 1.05
    }
}

extension Double {
    var unit: Double { isFinite ? min(1, max(0, self)) : 0 }
}
