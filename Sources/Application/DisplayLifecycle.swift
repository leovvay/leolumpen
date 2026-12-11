import AppKit

@MainActor
final class DisplayLifecycle {
    enum Event { case pause, resume, reconfigure, headroom }
    private let handler: (Event) -> Void
    private var tokens: [(NotificationCenter, NSObjectProtocol)] = []
    private var pauses: Set<String> = []
    private var pending: DispatchWorkItem?
    private var topology: [CGDirectDisplayID: CGRect] = [:]

    init(_ handler: @escaping (Event) -> Void) { self.handler = handler }

    func start() {
        topology = currentTopology
        let workspace = NSWorkspace.shared.notificationCenter
        for (off, on, reason) in [
            (NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification, "sleep"),
            (NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification, "screen"),
            (NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification, "user")
        ] {
            observe(workspace, off) { $0.pause(reason) }
            observe(workspace, on) { $0.resume(reason) }
        }
        let distributed = DistributedNotificationCenter.default()
        observe(distributed, .init("com.apple.screenIsLocked")) { $0.pause("locked") }
        observe(distributed, .init("com.apple.screenIsUnlocked")) { $0.resume("locked") }
        observe(.default, NSApplication.didChangeScreenParametersNotification) { $0.screenChanged() }
    }

    func stop() {
        pending?.cancel()
        for (center, token) in tokens { center.removeObserver(token) }
        tokens.removeAll()
    }

    private var currentTopology: [CGDirectDisplayID: CGRect] {
        Dictionary(NSScreen.screens.map { ($0.displayID, $0.frame) }, uniquingKeysWith: { first, _ in first })
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name,
                         _ action: @escaping (DisplayLifecycle) -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if let self { action(self) } }
        }
        tokens.append((center, token))
    }

    private func pause(_ reason: String) {
        pending?.cancel()
        pending = nil
        let wasActive = pauses.isEmpty
        pauses.insert(reason)
        if wasActive { handler(.pause) }
    }

    private func resume(_ reason: String) {
        guard pauses.remove(reason) != nil, pauses.isEmpty else { return }
        settle(.resume)
    }

    private func screenChanged() {
        guard pauses.isEmpty else { return }
        if currentTopology != topology { settle(.reconfigure) }
        else if pending == nil { handler(.headroom) }
    }

    private func settle(_ event: Event) {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.pauses.isEmpty else { return }
            self.pending = nil
            self.topology = self.currentTopology
            self.handler(event)
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55, execute: work)
    }
}
