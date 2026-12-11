import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = LightingController.shared
    private lazy var windows = WindowManager(model: model)
    private lazy var controls = MenuController(model: model, windows: windows)
    private let indicator = BrightnessIndicator()
    private var signals: [DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.onChange = { [weak self] in self?.controls.update() }
        model.onIndicator = { [weak self] title, value, symbol in
            self?.indicator.show(title: title, value: value, symbol: symbol)
        }
        controls.install()
        model.start()
        controls.update()
        for number in [SIGTERM, SIGINT, SIGHUP] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { NSApp.terminate(nil) }
            source.resume()
            signals.append(source)
        }
        if !UserDefaults.standard.bool(forKey: "studioShown") {
            UserDefaults.standard.set(true, forKey: "studioShown")
            windows.preferences()
        } else if model.settings.launch == .manual && controls.isHidden {
            windows.preferences()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        windows.preferences()
        return true
    }

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? { controls.dockMenu() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) {
        for source in signals { source.cancel() }
        model.stop()
        indicator.hide()
    }
}
