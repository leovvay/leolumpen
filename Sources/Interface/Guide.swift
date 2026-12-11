import SwiftUI

struct Guide: View {
    @ObservedObject var model: LightingController
    let navigate: (Pane) -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var preview: LightMode = .boost
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            Landscape(light: preview.phase, intensity: preview == .eclipse ? 0.2 : 0.72)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.38), value: preview)
                .frame(height: 155)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            VStack(spacing: 5) {
                choice(.off, "Use your display’s normal brightness range.")
                choice(.boost, "Go beyond standard white on an HDR display.")
                choice(.eclipse, "Dim the screen below its usual minimum.")
            }
            Text("Select a mode here to preview the scene. The display stays unchanged until you apply it.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Divider()
            HStack {
                Button("Brightness keys") { navigate(.shortcuts) }
                Spacer()
                Button("Apply \(preview.name)") {
                    model.setMode(preview)
                    navigate(.lighting)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(preview == .boost && model.capable.isEmpty)
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 22)
    }

    private func choice(_ option: LightMode, _ detail: String) -> some View {
        Button {
            preview = option
        } label: {
            HStack(spacing: 12) {
                Image(systemName: option.symbol)
                    .font(.system(size: 18)).frame(width: 26)
                    .foregroundStyle(Studio.accent(option, scheme))
                VStack(alignment: .leading, spacing: 3) {
                    Text(option.name).fontWeight(.semibold)
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if preview == option {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Studio.accent(option, scheme))
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(preview == option ? Color.primary.opacity(0.06) : .clear,
                        in: RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(QuietButton())
        .accessibilityAddTraits(preview == option ? .isSelected : [])
    }
}
