import SwiftUI
import AppKit

struct LightingPanel: View {
    @ObservedObject var model: LightingController
    var compact = false
    var navigate: (Pane) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ordinaryLevel: Double?
    @State private var ringExpanded = false
    @State private var editing = false
    @State private var dragStart: Double?
    @State private var onScene = false
    @Namespace private var modeSelection

    private var accent: Color { Studio.accent(model.mode, scheme) }
    private var intensity: Double { model.mode == .off ? (ordinaryLevel ?? 0.5) : model.level }
    private var enabled: Bool { !model.screens.isEmpty && (model.mode != .off || ordinaryLevel != nil) }
    private var label: String {
        switch model.mode {
        case .off: return "Brightness"
        case .boost: return "Extra brightness"
        case .eclipse: return "Dimming"
        }
    }
    private var duration: Animation? { reduceMotion ? nil : .easeOut(duration: 0.2) }
    private var value: Binding<Double> {
        Binding(get: { intensity }, set: { update($0) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            scene
            modes.padding(.top, compact ? 12 : 18)
            levelControl.padding(.top, compact ? 15 : 21)
            if let message = model.notice ?? model.displayError ?? model.keyWarning {
                errorRow(message).padding(.top, 8)
            }
            Divider().padding(.top, compact ? 9 : 15)
            areaRow
            Divider()
            ringRow
            if !compact && !ringExpanded {
                Divider()
                keyTips.padding(.top, 16)
            }
        }
        .onAppear(perform: syncLevel)
        .onChange(of: model.revision) { _ in syncLevel() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in syncLevel() }
        .onChange(of: model.ring) { lit in
            withAnimation(duration) { ringExpanded = lit }
        }
        .onChange(of: model.mode) { _ in
            dragStart = nil
            editing = false
            syncLevel()
        }
    }

    private func syncLevel() {
        guard model.mode == .off, !editing, dragStart == nil else { return }
        ordinaryLevel = model.systemLevel()
    }

    private func update(_ level: Double) {
        guard enabled else { return }
        if model.adjustFromPanel(level.unit), model.mode == .off { ordinaryLevel = level.unit }
    }

    private var scene: some View {
        let height: CGFloat = compact ? 122 : 194
        return Landscape(light: model.mode.phase, intensity: model.mode == .eclipse ? 1 - intensity : intensity)
            .animation(reduceMotion || editing || dragStart != nil ? nil : .easeOut(duration: 0.4), value: model.mode)
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottomLeading) {
                if model.mode == .boost || model.mode == .eclipse {
                    HStack(spacing: 5) {
                        Image(systemName: model.hasError ? "exclamationmark.triangle.fill" : model.mode.symbol)
                        Text(model.mode == .boost && model.isReady
                             ? String(format: "%.2f× gain", model.activeGain)
                             : model.mode == .eclipse ? "Eclipse" : model.status)
                            .monospacedDigit()
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 10).frame(height: 27)
                    .foregroundStyle(.white)
                    .background(Color.black.opacity(0.54), in: Capsule())
                    .padding(compact ? 10 : 14)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if enabled && (onScene || dragStart != nil) {
                    Label(dragStart == nil ? "Drag to adjust" : percentage, systemImage: "arrow.up.and.down")
                        .font(.system(size: 11, weight: .medium)).monospacedDigit()
                        .foregroundStyle(.white).padding(.horizontal, 9).frame(height: 24)
                        .background(.black.opacity(0.55), in: Capsule())
                        .padding(compact ? 10 : 14).transition(.opacity)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: compact ? 12 : 16, style: .continuous))
            .contentShape(Rectangle())
            .onHover { inside in withAnimation(duration) { onScene = inside } }
            .gesture(DragGesture(minimumDistance: 3)
                .onChanged { drag in
                    guard enabled else { return }
                    if dragStart == nil { dragStart = intensity }
                    let fraction = -drag.translation.height / (height * 0.82)
                    let delta = model.mode == .eclipse ? -fraction : fraction
                    update((dragStart ?? intensity) + delta)
                }
                .onEnded { _ in dragStart = nil; syncLevel() })
    }

    private var modes: some View {
        HStack(spacing: 3) {
            ForEach([LightMode.off, .boost, .eclipse], id: \.self) { mode in
                let selected = model.mode == mode
                Button {
                    model.setMode(mode)
                } label: {
                    HStack(spacing: compact ? 5 : 8) {
                        Image(systemName: mode.symbol)
                            .font(.system(size: compact ? 13 : 15, weight: .medium))
                            .foregroundStyle(selected ? Studio.accent(mode, scheme) : Color.secondary)
                        Text(mode.name).lineLimit(1)
                            .font(.system(size: compact ? 12 : 14, weight: selected ? .semibold : .medium))
                    }
                    .frame(maxWidth: .infinity).frame(height: compact ? 31 : 37)
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(scheme == .dark ? Color(hex: 0x45464E) : .white)
                                .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                                .matchedGeometryEffect(id: "selection", in: modeSelection)
                        }
                    }
                }
                .buttonStyle(QuietButton())
                .accessibilityLabel(mode.name)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .help(mode == .off ? "Restore standard brightness" : mode == .boost
                      ? "Use the extended brightness range" : "Dim below normal brightness")
            }
        }
        .padding(3)
        .background(Color.primary.opacity(scheme == .dark ? 0.075 : 0.065),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .animation(duration, value: model.mode)
    }

    private var percentage: String { "\(Int((intensity * 100).rounded()))%" }

    private var levelControl: some View {
        VStack(spacing: compact ? 4 : 7) {
            HStack {
                Text(label).font(.system(size: compact ? 13 : 14, weight: .semibold))
                Spacer()
                Text(enabled ? percentage : "Unavailable")
                    .font(.system(size: compact ? 13 : 15, weight: .semibold, design: .rounded))
                    .monospacedDigit().foregroundStyle(enabled ? accent : Color.secondary)
            }
            HStack(spacing: 12) {
                Image(systemName: model.mode == .eclipse ? "moon" : "sun.min")
                    .font(.system(size: 15))
                IntensitySlider(label: label, value: value, tint: accent, editing: $editing)
                    .disabled(!enabled).opacity(enabled ? 1 : 0.45)
                Image(systemName: model.mode == .eclipse ? "moon.stars.fill" : "sun.max.fill")
                    .font(.system(size: 17))
            }
            .foregroundStyle(.secondary)
        }
    }

    private var areaRow: some View {
        HStack(spacing: 11) {
            Image(systemName: "rectangle.dashed").frame(width: 19).foregroundStyle(.secondary)
            Text("Boost area")
            Spacer()
            Picker("Boost area", selection: Binding(get: { model.settings.area },
                                                     set: { choice in model.configure { $0.area = choice } })) {
                ForEach(Area.allCases, id: \.self) { area in
                    Label(area.rawValue, systemImage: area.symbol).tag(area)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .controlSize(.regular)
            .fixedSize()
            .help("Choose the part of the screen brightened by Boost.")
        }
        .font(.system(size: compact ? 13 : 14, weight: .medium))
        .frame(height: compact ? 43 : 51)
    }

    private var ringRow: some View {
        VStack(spacing: 0) {
            HStack(spacing: 11) {
                Button {
                    withAnimation(duration) { ringExpanded.toggle() }
                } label: {
                    HStack(spacing: 11) {
                        Image(systemName: "circle.dotted.circle.fill")
                            .frame(width: 19).foregroundStyle(model.ring ? accent : Color.secondary)
                        Text("Ring Light")
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary).rotationEffect(.degrees(ringExpanded ? 90 : 0))
                    }
                    .font(.system(size: compact ? 13 : 14, weight: .medium))
                    .padding(.vertical, 7)
                }.buttonStyle(QuietButton()).accessibilityLabel("Ring Light adjustments")
                Spacer()
                Toggle("Ring Light", isOn: Binding(get: { model.ring }, set: { model.setRing($0) }))
                    .labelsHidden().toggleStyle(.switch).controlSize(.small).tint(accent)
                    .accessibilityLabel("Ring Light")
                    .disabled(model.screens.isEmpty && !model.ring)
            }
            .frame(height: compact ? 43 : 51)
            if ringExpanded {
                HStack(spacing: compact ? 17 : 30) {
                    ringSlider("Size", \.ringSize, accent)
                    ringSlider("Warmth", \.ringTone, .orange)
                }
                .padding(.bottom, 10)
                .transition(.opacity)
            }
        }
    }

    private func ringSlider(_ title: String, _ path: WritableKeyPath<Settings, Double>, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text("\(Int((model.settings[keyPath: path] * 100).rounded()))%").monospacedDigit()
            }.font(.caption).foregroundStyle(.secondary)
            Slider(value: Binding(get: { model.settings[keyPath: path] },
                                  set: { value in model.configure { $0[keyPath: path] = value } }))
                .accessibilityLabel(title).controlSize(.small).tint(color)
        }
    }

    private var keyTips: some View {
        HStack(spacing: 5) {
            Keycap("F1")
            Keycap("F2")
            Text("Adjust brightness").padding(.leading, 2)
            Spacer()
            Keycap("⇧")
            Keycap("⌥")
            Text("Hold for finer steps").padding(.leading, 2)
        }.font(.system(size: 12)).foregroundStyle(.secondary)
    }

    private func errorRow(_ message: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(message).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if model.hasError { Button("Retry") { model.retry() } }
            else { Button("Dismiss") { model.dismissNotice() } }
        }.font(.callout).controlSize(.small)
    }
}

private struct IntensitySlider: View {
    let label: String
    @Binding var value: Double
    let tint: Color
    @Binding var editing: Bool
    @Environment(\.isEnabled) private var enabled
    @FocusState private var focused: Bool
    @State private var hovering = false

    var body: some View {
        GeometryReader { geo in
            let length = max(1, geo.size.width - 18)
            let x = length * value
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.12)).frame(height: 7)
                Capsule().fill(tint).frame(width: x + 9, height: 7)
                Circle().fill(.white).frame(width: 18, height: 18)
                    .shadow(color: .black.opacity(0.22), radius: 2.5, y: 1)
                    .scaleEffect(editing || hovering ? 1.13 : 1)
                    .offset(x: x)
            }
            .frame(height: geo.size.height)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .gesture(DragGesture(minimumDistance: 0).onChanged {
                guard enabled else { return }
                editing = true
                value = (($0.location.x - 9) / length).unit
            }.onEnded { _ in editing = false })
        }
        .frame(height: 26)
        .focusable()
        .focused($focused)
        .onMoveCommand { direction in
            guard enabled else { return }
            let fine = NSEvent.modifierFlags.contains([.shift, .option])
            let step: Double = fine ? 1 / 64 : 1 / 16
            value = (value + ((direction == .left || direction == .down) ? -step : step)).unit
        }
        .accessibilityRepresentation {
            Slider(value: $value, in: 0...1) { Text(label) }
        }
    }
}
