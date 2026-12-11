import AppKit
import SwiftUI

enum Pane: String, CaseIterable {
    case lighting = "Lighting", displays = "Displays", shortcuts = "Shortcuts"
    case automations = "Automations", general = "Settings"
    case guide = "Getting Started", help = "Help", about = "About"

    var symbol: String {
        switch self {
        case .lighting: return "sun.max"
        case .displays: return "display.2"
        case .shortcuts: return "keyboard"
        case .automations: return "bolt.badge.clock"
        case .general: return "gearshape"
        case .guide: return "book"
        case .help: return "questionmark.circle"
        case .about: return "info.circle"
        }
    }
}

@MainActor
final class StudioNavigation: ObservableObject {
    @Published var pane: Pane = .lighting
    var showQuickControls: ((NSView) -> Void)?
    weak var previewAnchor: NSView?
}

@MainActor
final class WindowManager: NSObject, NSWindowDelegate, NSPopoverDelegate {
    private let model: LightingController
    private var window: NSWindow?
    private var popover: NSPopover?
    let navigation = StudioNavigation()

    init(model: LightingController) {
        self.model = model
        super.init()
        navigation.showQuickControls = { [weak self] view in self?.showControls(from: view) }
    }

    private func studioWindow() -> NSWindow {
        if let window { return window }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 796, height: 594),
                              styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = "LeoLumpen"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        let host = NSHostingView(rootView: StudioWindow(model: model, navigation: navigation))
        host.sizingOptions = []
        window.contentView = host
        window.center()
        self.window = window
        return window
    }

    func preferences(_ destination: Pane = .lighting) {
        popover?.performClose(nil)
        navigation.pane = destination
        let target = studioWindow()
        NSApp.activate(ignoringOtherApps: true)
        if target.isMiniaturized { target.deminiaturize(nil) }
        target.makeKeyAndOrderFront(nil)
    }

    func showControls(from view: NSView) {
        if let popover, popover.isShown {
            popover.performClose(nil)
            return
        }
        let root = QuickPanel(model: model) { [weak self] pane in
            self?.preferences(pane)
        }
        let controller = NSHostingController(rootView: root)
        controller.sizingOptions = [.preferredContentSize]
        let panel = NSPopover()
        panel.contentViewController = controller
        panel.behavior = .transient
        panel.animates = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panel.delegate = self
        popover = panel
        panel.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
    }

    func popoverDidClose(_ notification: Notification) {
        guard let closed = notification.object as? NSPopover, closed === popover else { return }
        popover = nil
    }

    func popoverDidShow(_ notification: Notification) {
        guard !NSApp.isFullKeyboardAccessEnabled, !NSWorkspace.shared.isVoiceOverEnabled else { return }
        popover?.contentViewController?.view.window?.makeFirstResponder(nil)
    }

    func guide() { preferences(.guide) }
    func help() { preferences(.help) }

    func message(_ text: String) {
        let alert = NSAlert()
        alert.messageText = "LeoLumpen"
        alert.informativeText = text
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Help")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertSecondButtonReturn { help() }
        model.dismissNotice()
    }

    static func displaySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.displays") {
            NSWorkspace.shared.open(url)
        }
    }

    func windowWillClose(_ notification: Notification) {
        if (notification.object as? NSWindow) === window { window = nil }
    }
}
