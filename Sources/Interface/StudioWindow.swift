import SwiftUI

struct StudioWindow: View {
    @ObservedObject var model: LightingController
    @ObservedObject var navigation: StudioNavigation
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var accent: Color { Studio.accent(model.mode, scheme) }
    private func navigate(_ pane: Pane) { navigation.pane = pane }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Text(navigation.pane.rawValue)
                        .font(.system(size: 23, weight: .bold)).tracking(-0.5)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if navigation.pane == .lighting {
                        Button { navigate(.displays) } label: {
                            HStack(spacing: 7) {
                                Image(systemName: model.screens.first?.isInternal == true ? "laptopcomputer" : "display")
                                Text(displayTitle).lineLimit(1).truncationMode(.middle)
                                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                            }
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 9).frame(height: 27)
                        }
                        .buttonStyle(QuietButton())
                        .help("Choose displays")
                    } else if model.mode != .off || model.ring {
                        Button("Turn All Off") { model.stopAll() }
                            .controlSize(.small)
                    }
                }
                .frame(height: 35)
                .padding(.horizontal, 28).padding(.top, 21).padding(.bottom, 15)
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .id(navigation.pane)
                    .transition(.opacity)
            }
            .background(Studio.surface(scheme))
        }
        .background(Studio.rail(scheme))
        .ignoresSafeArea()
        .tint(accent)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.13), value: navigation.pane)
    }

    @ViewBuilder private var content: some View {
        switch navigation.pane {
        case .lighting:
            ScrollView {
                LightingPanel(model: model, navigate: navigate)
                    .padding(.horizontal, 28).padding(.bottom, 20)
            }
        case .guide: Guide(model: model, navigate: navigate)
        case .shortcuts: ShortcutPane(model: model).scrollContentBackground(.hidden)
        default: Preferences(model: model, pane: navigation.pane, navigate: navigate)
        }
    }

    private var displayTitle: String {
        let displays = model.screens
        switch displays.count {
        case 0: return "Select a display"
        case 1: return displays[0].localizedName
        default: return "\(displays.count) displays"
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 7) {
                Image(nsImage: Studio.appIcon).resizable().frame(width: 38, height: 38)
                Text("LeoLumpen").font(.system(size: 17, weight: .bold, design: .rounded)).tracking(-0.3)
            }
            .padding(.leading, 5).padding(.bottom, 16)
            ForEach([Pane.lighting, .displays, .shortcuts, .automations, .general], id: \.self) { item in
                destination(item)
            }
            Spacer(minLength: 18)
            if model.mode != .off || model.ring {
                Button { model.stopAll() } label: {
                    row("Turn All Off", "power", selected: false)
                }
                .buttonStyle(QuietButton())
            }
            Button {
                if let anchor = navigation.previewAnchor { navigation.showQuickControls?(anchor) }
            } label: {
                row("Quick Controls", "menubar.rectangle", selected: false)
            }
            .buttonStyle(QuietButton())
            .background(PopoverAnchor(navigation: navigation))
            .help("Preview the menu bar controls")
            Divider().padding(.horizontal, 9).padding(.vertical, 7)
            destination(.guide)
            destination(.help)
            destination(.about)
        }
        .padding(.horizontal, 12).padding(.top, 44).padding(.bottom, 15)
        .frame(width: 194)
    }

    private func destination(_ item: Pane) -> some View {
        let selected = item == navigation.pane
        return Button { navigate(item) } label: {
            row(item.rawValue, item.symbol, selected: selected)
        }
        .buttonStyle(QuietButton())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func row(_ title: String, _ symbol: String, selected: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .frame(width: 20)
                .foregroundStyle(selected ? accent : .secondary)
            Text(title)
                .font(.system(size: 13, weight: selected ? .semibold : .medium))
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(height: 35)
        .background(selected ? accent.opacity(0.145) : .clear,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct PopoverAnchor: NSViewRepresentable {
    let navigation: StudioNavigation
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        navigation.previewAnchor = view
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {}
}

struct QuickPanel: View {
    @ObservedObject var model: LightingController
    let navigate: (Pane) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(nsImage: Studio.appIcon).resizable().frame(width: 27, height: 27)
                Text("LeoLumpen").font(.system(size: 15, weight: .bold, design: .rounded))
                Spacer()
                icon("arrow.up.left.and.arrow.down.right", title: "Open Lighting") { navigate(.lighting) }
                icon("gearshape", title: "Settings") { navigate(.general) }
            }
            .padding(.bottom, 12)
            LightingPanel(model: model, compact: true, navigate: navigate)
            Divider()
            HStack(spacing: 4) {
                Button { navigate(.displays) } label: {
                    Label(model.screens.first.map { model.screens.count == 1 ? $0.localizedName : "\(model.screens.count) displays" }
                          ?? "Select a display", systemImage: "display")
                        .lineLimit(1).padding(5)
                }.buttonStyle(QuietButton())
                Spacer()
                if model.mode != .off || model.ring {
                    Button("Turn All Off") { model.stopAll() }
                        .controlSize(.small).fixedSize()
                }
                icon("rectangle.portrait.and.arrow.right", title: "Quit LeoLumpen") { NSApp.terminate(nil) }
            }
            .foregroundStyle(.secondary).font(.system(size: 12))
            .padding(.top, 7)
        }
        .frame(width: 326)
        .padding(.horizontal, 16).padding(.top, 13).padding(.bottom, 9)
        .fixedSize(horizontal: false, vertical: true)
        .tint(Studio.accent(model.mode, scheme))
    }

    private func icon(_ symbol: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 26, height: 26).font(.system(size: 14))
        }.buttonStyle(QuietButton()).accessibilityLabel(title).help(title)
    }
}
