import SwiftUI

struct Preferences: View {
    @ObservedObject var model: LightingController
    let pane: Pane
    let navigate: (Pane) -> Void

    private func binding<Value>(_ key: WritableKeyPath<Settings, Value>) -> Binding<Value> {
        Binding(get: { model.settings[keyPath: key] },
                set: { value in model.configure { $0[keyPath: key] = value } })
    }

    var body: some View {
        Group {
            if pane == .about {
                about
            } else {
                Form {
                    switch pane {
                    case .displays: displays
                    case .automations: automations
                    case .general: general
                    case .help: help
                    default: EmptyView()
                    }
                }
                .formStyle(.grouped)
                .scrollContentBackground(.hidden)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var displays: some View {
        Section {
            Picker("Use displays", selection: binding(\.scope)) {
                ForEach(DisplayScope.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            ForEach(NSScreen.screens, id: \.displayID) { screen in
                let selected = Binding(get: { !model.settings.excluded.contains(screen.displayKey) },
                                       set: { enabled in
                    model.configure {
                        if enabled { $0.excluded.remove(screen.displayKey) }
                        else { $0.excluded.insert(screen.displayKey) }
                    }
                })
                HStack(spacing: 13) {
                    Image(systemName: screen.isInternal ? "laptopcomputer" : "display")
                        .font(.system(size: 24)).foregroundStyle(.secondary).frame(width: 34)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(screen.localizedName).fontWeight(.semibold)
                        Text(model.displayStatus(screen)).font(.callout).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Toggle("Include \(screen.localizedName)", isOn: selected)
                        .labelsHidden().disabled(!model.settings.scope.includes(screen))
                }.padding(.vertical, 3)
            }
        }
        Section {
            Toggle(isOn: binding(\.sync)) {
                Text("Sync brightness")
                Text("Adjust all selected displays with supported hardware controls.")
            }
            Toggle(isOn: binding(\.fallback)) {
                Text("Fallback HDR mode")
                Text("Try the alternate HDR trigger if Boost cannot start.")
            }
        }
        HStack {
            Button("Display Settings…") { WindowManager.displaySettings() }
            Spacer()
            if model.hasError { Button("Retry Boost") { model.retry() } }
            Button("Troubleshoot…") { navigate(.help) }
        }
    }

    @ViewBuilder private var general: some View {
        Section {
            Picker("Launch at login", selection: binding(\.launch)) {
                Text("Off").tag(LaunchMode.manual)
                Text("Launch only").tag(LaunchMode.idle)
                Text("Launch and enable Boost").tag(LaunchMode.enable)
            }
            if model.settings.launch != .manual && !LoginService.enabled {
                HStack {
                    Text(LoginService.needsApproval ? "Waiting for approval in Login Items." : "Login is disabled in System Settings.")
                    Spacer()
                    Button("Login Items…") { LoginService.openSettings() }
                }
            }
            if let message = model.notice {
                HStack {
                    Text(message).font(.callout).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Dismiss") { model.dismissNotice() }
                }
            }
        }
        Section {
            Toggle(isOn: binding(\.showDock)) {
                Text("Show Dock icon")
                Text("Open Lighting and toggle modes from the Dock.")
            }
            Toggle(isOn: Binding(get: { !model.settings.hideIndicator }, set: { value in
                model.configure { $0.hideIndicator = !value }
            })) {
                Text("Show brightness indicator")
                Text("Display a brief readout when you use a brightness key.")
            }
        }
        Section {
            Button("Open display controls") { navigate(.displays) }
            Button("Edit keyboard shortcuts") { navigate(.shortcuts) }
        }
        HStack {
            Button("Quit LeoLumpen") { NSApp.terminate(nil) }
            Spacer()
            Button("About LeoLumpen") { navigate(.about) }
        }
    }

    @ViewBuilder private var automations: some View {
        Section {
            Toggle("Turn off Boost below a battery level", isOn: binding(\.batteryRule))
            Stepper(value: binding(\.batteryLimit), in: 1...100) {
                HStack {
                    Text("Battery threshold")
                    Spacer()
                    Text("\(model.settings.batteryLimit)%").monospacedDigit()
                }
            }.disabled(!model.settings.batteryRule)
            Toggle("Disable Boost in Low Power Mode", isOn: binding(\.lowPowerRule))
            Toggle("Disable Boost on battery power", isOn: binding(\.disableUnplugged))
            Toggle("Resume after plugging in", isOn: binding(\.resumePlugged))
                .disabled(!model.settings.disableUnplugged && !model.settings.batteryRule && !model.settings.lowPowerRule)
        } header: {
            Text(model.power.percent.map { "Power · \($0)% · " + (model.power.onBattery ? "On battery" : "Plugged in") } ?? "Power")
        }
        Section {
            Toggle("Turn off Boost after a time limit", isOn: binding(\.timeRule))
            Stepper(value: binding(\.minutes), in: 1...1440) {
                HStack {
                    Text("Time limit")
                    Spacer()
                    Text("\(model.settings.minutes) \(model.settings.minutes == 1 ? "minute" : "minutes")").monospacedDigit()
                }
            }.disabled(!model.settings.timeRule)
        } header: { Text("Timer") }
    }

    private var about: some View {
        VStack(spacing: 12) {
            Image(nsImage: Studio.appIcon).resizable().frame(width: 126, height: 126)
            Text("LeoLumpen").font(.system(size: 28, weight: .bold, design: .rounded))
            let info = Bundle.main.infoDictionary
            Text("Version \(info?["CFBundleShortVersionString"] as? String ?? "1.0") (Build \(info?["CFBundleVersion"] as? String ?? "1"))")
                .foregroundStyle(.secondary)
            Text("Brightness and lighting for Mac.")
            HStack(spacing: 10) {
                Button("Getting Started") { navigate(.guide) }
                Link("View on GitHub", destination: URL(string: "https://github.com/leovvay/leolumpen")!)
            }.padding(.top, 12)
        }.padding(.bottom, 45)
    }

    @ViewBuilder private var help: some View {
        Section {
            HStack {
                Text(model.status).fontWeight(.medium)
                Spacer()
                Button("Displays") { navigate(.displays) }
            }
            if let problem = model.displayError {
                Text(problem)
                Button("Retry Boost") { model.retry() }
            }
        }
        Section("Frequently asked questions") {
            answer("How do I adjust the light?", "Drag the landscape up or down, move the slider, or use your brightness keys. Hold Shift and Option with a brightness key for finer steps.")
            answer("Why won’t Boost start?", "Use an XDR preset. Disable automatic brightness, raise ordinary brightness to maximum and retry. Low power or heat can limit HDR.")
            answer("Why do colors look different?", "Turn off Boost before viewing HDR video. If another app or Night Shift changes colors, disable it before retrying.")
            answer("Where is the menu bar icon?", "Reopen LeoLumpen in Finder and select Quick Controls. You can also enable the Dock icon in Settings.")
            answer("How does Active Window work?", "LeoLumpen uses the front window’s bounds. Accessibility access improves tracking when apps move windows automatically.")
            Button("Accessibility Settings…") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }

    private func answer(_ title: String, _ detail: String) -> some View {
        DisclosureGroup(title) {
            Text(detail).fixedSize(horizontal: false, vertical: true).foregroundStyle(.secondary).padding(.vertical, 5)
        }
    }
}
