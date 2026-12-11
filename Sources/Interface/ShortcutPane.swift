import SwiftUI

private extension KeyAction {
    var title: String {
        switch self {
        case .boost: return "Toggle Boost"
        case .eclipse: return "Toggle Eclipse"
        case .increase: return "Increase Brightness"
        case .decrease: return "Decrease Brightness"
        case .ring: return "Toggle Ring Light"
        case .focus: return "Toggle Active Window"
        }
    }
}

struct ShortcutPane: View {
    @ObservedObject var model: LightingController
    @State private var recording: KeyAction?
    @State private var monitor: Any?
    @State private var error: String?
    @State private var version = 0

    var body: some View {
        Form {
            Section {
                ForEach(KeyAction.allCases, id: \.self) { action in
                    HStack {
                        Text(action.title)
                        Spacer()
                        let key = model.keyboard.shortcut(for: action)
                        Button(recording == action ? "Press keys…" : key?.label ?? "Record Shortcut") {
                            if recording == action { cancel() } else { record(action) }
                        }
                        .frame(minWidth: 140).id("\(action.rawValue)-\(version)")
                        .accessibilityLabel("Record \(action.title)")
                        Button {
                            cancel()
                            assign(nil, to: action)
                        } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain)
                            .disabled(key == nil)
                            .accessibilityLabel("Clear \(action.title)")
                    }
                }
            } footer: {
                if let error { Text(error).foregroundStyle(.red) }
                else if recording != nil { Text("Use Command, Control or Option with a key. Press Escape to cancel.") }
                else { Text("Hold Shift and Option with a brightness key for finer adjustments.") }
            }
        }
        .formStyle(.grouped)
        .onDisappear(perform: cancel)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in cancel() }
    }

    private func record(_ action: KeyAction) {
        cancel()
        error = nil
        recording = action
        model.keyboard.stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.isARepeat { return nil }
            if event.keyCode == 53 { cancel(); return nil }
            guard let binding = KeyBinding(event: event) else {
                error = KeyboardError.invalidBinding.localizedDescription
                return nil
            }
            cancel()
            assign(binding, to: action)
            return nil
        }
    }

    private func assign(_ binding: KeyBinding?, to action: KeyAction) {
        do {
            try model.keyboard.set(binding, for: action)
            version += 1
            model.dismissNotice()
            error = nil
        } catch { self.error = error.localizedDescription }
    }

    private func cancel() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        recording = nil
        model.keyboard.start()
    }
}
