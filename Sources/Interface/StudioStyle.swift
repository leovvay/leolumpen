import SwiftUI

enum Studio {
    @MainActor static let appIcon: NSImage = {
        guard let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
              let image = NSImage(contentsOf: url) else { return NSApp.applicationIconImage }
        return image
    }()

    static func warm(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xFFAD74) : Color(hex: 0xB24416)
    }

    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x202126) : Color(hex: 0xFBFAF9)
    }

    static func rail(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x191A1F) : Color(hex: 0xF0EFEE)
    }

    static func accent(_ mode: LightMode, _ scheme: ColorScheme) -> Color {
        if mode == .eclipse { return Color(hex: scheme == .dark ? 0xB6A9FF : 0x6651C4) }
        return warm(scheme)
    }
}

extension Color {
    init(hex: Int) {
        self.init(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

struct QuietButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Content(configuration: configuration)
    }

    private struct Content: View {
        let configuration: ButtonStyle.Configuration
        @State private var hovering = false
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            configuration.label
                .contentShape(Rectangle())
                .background(Color.primary.opacity(configuration.isPressed ? 0.13 : (hovering && enabled ? 0.065 : 0)),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .opacity(enabled ? 1 : 0.62)
                .onHover { hovering = $0 }
        }
    }
}

struct Keycap: View {
    let key: String
    init(_ key: String) { self.key = key }
    var body: some View {
        Text(key)
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .frame(height: 20)
            .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.primary.opacity(0.11)))
    }
}

extension LightMode {
    var name: String {
        switch self {
        case .off: return "Standard"
        case .boost: return "Boost"
        case .eclipse: return "Eclipse"
        }
    }
    var symbol: String {
        switch self {
        case .off: return "sun.horizon.fill"
        case .boost: return "sun.max.fill"
        case .eclipse: return "moon.stars.fill"
        }
    }
    var phase: Double {
        switch self {
        case .off: return 0
        case .boost: return 1
        case .eclipse: return -1
        }
    }
}

extension Area {
    var symbol: String {
        switch self {
        case .full: return "rectangle"
        case .split: return "rectangle.lefthalf.filled"
        case .focus: return "macwindow.on.rectangle"
        }
    }
}
