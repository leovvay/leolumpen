import AppKit

@MainActor
private final class CommandItem: NSMenuItem {
    private var run: () -> Void
    init(_ title: String, key: String = "", action: @escaping () -> Void) {
        run = action
        super.init(title: title, action: #selector(invoke), keyEquivalent: key)
        target = self
    }
    required init(coder: NSCoder) { fatalError("Programmatic menu") }
    @objc private func invoke() { run() }
}

@MainActor
private extension NSMenu {
    @discardableResult
    func action(_ label: String, key: String = "", checked: Bool = false,
                _ run: @escaping () -> Void) -> NSMenuItem {
        let item = CommandItem(label, key: key, action: run)
        item.state = checked ? .on : .off
        addItem(item)
        return item
    }

    func info(_ label: String) {
        let item = NSMenuItem()
        let text = NSTextField(wrappingLabelWithString: label)
        text.font = .systemFont(ofSize: 12, weight: .medium)
        text.textColor = .labelColor
        text.preferredMaxLayoutWidth = 264
        text.setAccessibilityLabel(label)
        let width = min(264, max(196, text.intrinsicContentSize.width.rounded(.up)))
        let height = max(17, text.intrinsicContentSize.height.rounded(.up))
        let row = NSView(frame: NSRect(x: 0, y: 0, width: width + 34, height: height + 10))
        text.frame = NSRect(x: 17, y: 5, width: width, height: height)
        text.autoresizingMask = .width
        row.addSubview(text)
        item.view = row
        addItem(item)
    }

    func branch(_ label: String) -> NSMenu {
        let item = NSMenuItem(title: label, action: nil, keyEquivalent: "")
        let menu = NSMenu(title: label)
        item.submenu = menu
        addItem(item)
        return menu
    }

    func slider(_ label: String, value: Double, change: @escaping (Double) -> Void) {
        let item = NSMenuItem()
        item.view = MenuSlider(label: label, value: value, change: change)
        addItem(item)
    }
}

@MainActor
private final class MenuSlider: NSView {
    private let readout = NSTextField(labelWithString: "")
    private let change: (Double) -> Void

    init(label: String, value: Double, change: @escaping (Double) -> Void) {
        self.change = change
        super.init(frame: NSRect(x: 0, y: 0, width: 240, height: 51))
        let title = NSTextField(labelWithString: label)
        title.font = .systemFont(ofSize: 12, weight: .medium)
        title.textColor = .secondaryLabelColor
        title.frame = NSRect(x: 17, y: 29, width: 147, height: 17)
        addSubview(title)
        readout.alignment = .right
        readout.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        readout.textColor = .secondaryLabelColor
        readout.frame = NSRect(x: 161, y: 29, width: 62, height: 17)
        readout.autoresizingMask = .minXMargin
        addSubview(readout)
        let slider = NSSlider(value: value, minValue: 0, maxValue: 1, target: self, action: #selector(moved))
        slider.frame = NSRect(x: 17, y: 4, width: 206, height: 24)
        slider.autoresizingMask = .width
        slider.setAccessibilityLabel(label)
        slider.isContinuous = true
        addSubview(slider)
        display(value)
    }

    required init?(coder: NSCoder) { nil }
    private func display(_ value: Double) { readout.stringValue = "\(Int((value * 100).rounded()))%" }
    @objc private func moved(_ sender: NSSlider) {
        display(sender.doubleValue)
        change(sender.doubleValue)
    }
}

@MainActor
final class MenuController: NSObject, NSMenuDelegate {
    private let model: LightingController
    private let windows: WindowManager
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var lastSymbol = ""

    init(model: LightingController, windows: WindowManager) {
        self.model = model
        self.windows = windows
    }

    var isHidden: Bool {
        guard let frame = status.button?.window?.frame else { return true }
        return !NSScreen.screens.contains { $0.frame.intersects(frame) }
    }

    func install() {
        status.button?.target = self
        status.button?.action = #selector(openPanel)
        status.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        let main = NSMenu()
        let app = main.branch("LeoLumpen")
        app.action("About LeoLumpen") { [weak self] in self?.windows.preferences(.about) }
        app.action("Settings…", key: ",") { [weak self] in self?.windows.preferences(.general) }
        app.addItem(.separator())
        app.action("Quit LeoLumpen", key: "q") { NSApp.terminate(nil) }
        let edit = main.branch("Edit")
        for (name, action, key) in [("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
                                    ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")] {
            edit.addItem(withTitle: name, action: NSSelectorFromString(action), keyEquivalent: key)
        }
        main.branch("Window").addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        main.branch("Help").action("LeoLumpen Help") { [weak self] in self?.windows.help() }
        NSApp.mainMenu = main
    }

    @objc private func openPanel() {
        guard let button = status.button else { return }
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            let menu = NSMenu()
            menu.delegate = self
            status.menu = menu
            button.performClick(nil)
        } else {
            windows.showControls(from: button)
        }
    }

    func menuDidClose(_ menu: NSMenu) {
        if status.menu === menu { status.menu = nil }
    }

    func update() {
        let desired: NSApplication.ActivationPolicy = model.settings.showDock ? .regular : .accessory
        if NSApp.activationPolicy() != desired { NSApp.setActivationPolicy(desired) }
        let symbol: String
        if model.hasError { symbol = "exclamationmark.triangle" }
        else if model.mode == .eclipse { symbol = "moon.fill" }
        else if model.mode == .boost { symbol = model.isReady ? "sun.max.fill" : "sun.min" }
        else { symbol = model.ring ? "lightbulb.fill" : "sun.max" }
        if symbol != lastSymbol {
            lastSymbol = symbol
            let icon = NSImage(systemSymbolName: symbol, accessibilityDescription: "LeoLumpen")
            icon?.isTemplate = true
            status.button?.image = icon
        }
        status.button?.setAccessibilityLabel("LeoLumpen")
        status.button?.toolTip = "LeoLumpen · " + model.status
    }

    func dockMenu() -> NSMenu {
        let menu = NSMenu()
        addQuickActions(to: menu, shortcuts: false)
        menu.addItem(.separator())
        menu.action("Open Lighting") { [weak self] in self?.windows.preferences() }
        menu.action("Settings…") { [weak self] in self?.windows.preferences(.general) }
        return menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.info(model.status)
        menu.addItem(.separator())
        if let message = model.notice ?? model.keyWarning {
            menu.action("View Message…") { [weak self] in self?.windows.message(message) }
        }
        addQuickActions(to: menu, shortcuts: true)
        if model.mode != .off {
            let name = model.mode == .boost ? "Extra brightness" : "Dimming"
            menu.slider(name, value: model.level) { [weak model] in model?.setLevel($0) }
        }
        if model.hasError {
            menu.action("Retry Display Setup") { [weak model] in model?.retry() }
        }
        menu.addItem(.separator())
        let area = menu.branch("Boost Area")
        for choice in Area.allCases {
            area.action(choice.rawValue, checked: model.settings.area == choice) { [weak model] in
                model?.selectArea(choice)
            }
        }
        if model.isTrackingWithFallback {
            area.action("Improve Tracking…") { [weak self] in self?.windows.help() }
        }
        let ring = menu.branch("Ring Light")
        ring.action(model.ring ? "Disable Ring Light" : "Enable Ring Light") { [weak model] in model?.perform(.ring) }
        ring.addItem(.separator())
        ring.slider("Size", value: model.settings.ringSize) { [weak model] value in
            model?.configure { $0.ringSize = value }
        }
        ring.slider("Tone", value: model.settings.ringTone) { [weak model] value in
            model?.configure { $0.ringTone = value }
        }

        let displays = menu.branch("Displays")
        for scope in DisplayScope.allCases {
            displays.action(scope.rawValue, checked: model.settings.scope == scope) { [weak model] in
                model?.configure { $0.scope = scope }
            }
        }
        for screen in NSScreen.screens {
            displays.addItem(.separator())
            let id = screen.displayKey
            let included = !model.settings.excluded.contains(id)
            let item = displays.action(screen.localizedName, checked: included) { [weak model] in
                model?.configure {
                    if included { $0.excluded.insert(id) } else { $0.excluded.remove(id) }
                }
            }
            item.toolTip = included ? "Disable for this display" : "Enable for this display"
            displays.info(model.displayStatus(screen))
        }
        displays.addItem(.separator())
        displays.action("Display Settings…") { WindowManager.displaySettings() }
        menu.addItem(.separator())
        menu.action("Getting Started…") { [weak self] in self?.windows.guide() }
        menu.action("Support…") { [weak self] in self?.windows.help() }
        menu.action("Open Lighting…") { [weak self] in self?.windows.preferences() }
        menu.action("Settings…", key: ",") { [weak self] in self?.windows.preferences(.general) }
        menu.addItem(.separator())
        if model.ring || model.mode != .off {
            menu.action("Turn Everything Off") { [weak model] in model?.stopAll() }
        }
        menu.action("Quit LeoLumpen", key: "q") { NSApp.terminate(nil) }
    }

    private func addQuickActions(to menu: NSMenu, shortcuts: Bool) {
        for (action, name, enabled) in [(KeyAction.boost, "Boost", model.mode == .boost),
                                        (.eclipse, "Eclipse", model.mode == .eclipse)] {
            let item = menu.action((enabled ? "Disable " : "Enable ") + name) { [weak model] in model?.perform(action) }
            if shortcuts, let shortcut = model.keyboard.shortcut(for: action) {
                let key = shortcut.label.last.map(String.init) ?? ""
                if key.count == 1, key.first?.isLetter == true, shortcut.keyCode < 50 {
                    item.keyEquivalent = key.lowercased()
                    var flags: NSEvent.ModifierFlags = []
                    if shortcut.carbonModifiers & 256 != 0 { flags.insert(.command) }
                    if shortcut.carbonModifiers & 512 != 0 { flags.insert(.shift) }
                    if shortcut.carbonModifiers & 2048 != 0 { flags.insert(.option) }
                    if shortcut.carbonModifiers & 4096 != 0 { flags.insert(.control) }
                    item.keyEquivalentModifierMask = flags
                }
            }
        }
    }
}
