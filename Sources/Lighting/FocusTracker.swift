import AppKit
import ApplicationServices

/// Event-driven foreground-window geometry in global AppKit coordinates.
/// A false start() result means reduced, permission-free tracking is still running.
@MainActor
final class FocusTracker {
    var onChange: ((CGRect?) -> Void)?
    private(set) var frame: CGRect?

    private final class ObserverContext {
        weak var tracker: FocusTracker?
        init(_ tracker: FocusTracker) { self.tracker = tracker }
    }

    private var running = false
    private var workspaceTokens: [NSObjectProtocol] = []
    private var screenToken: NSObjectProtocol?
    private var mouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var pendingRefresh: Task<Void, Never>?
    private var observer: AXObserver?
    private var context: ObserverContext?
    private var application: AXUIElement?
    private var observedPID: pid_t?
    private var focusedWindow: AXUIElement?
    private var appNotifications: [String] = []
    private var windowNotifications: [String] = []

    init() {}

    deinit {
        pendingRefresh?.cancel()
        for token in workspaceTokens { NSWorkspace.shared.notificationCenter.removeObserver(token) }
        if let screenToken { NotificationCenter.default.removeObserver(screenToken) }
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
        if let observer {
            // Disconnect delivery before the unretained callback context is released.
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
    }

    /// Does not request permission. Returns whether AX notification tracking is available
    /// for the current foreground app. Window-list fallback remains active on false.
    @discardableResult
    func start() -> Bool {
        if running {
            refresh()
            return observer != nil
        }
        running = true
        let center = NSWorkspace.shared.notificationCenter
        let names: [Notification.Name] = [
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification,
            NSWorkspace.activeSpaceDidChangeNotification
        ]
        workspaceTokens = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.requestRefresh() }
            }
        }
        screenToken = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.requestRefresh() }
        }
        // Mouse monitoring does not request keyboard/Input Monitoring permission. It also
        // catches movement between AX notifications, which some apps emit only at drag end.
        let mask: NSEvent.EventTypeMask = [.leftMouseDragged, .leftMouseUp, .rightMouseUp, .otherMouseUp]
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            Task { @MainActor in self?.requestRefresh() }
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            Task { @MainActor in self?.requestRefresh() }
            return event
        }
        refresh()
        return observer != nil
    }

    func stop() {
        running = false
        pendingRefresh?.cancel()
        pendingRefresh = nil
        for token in workspaceTokens { NSWorkspace.shared.notificationCenter.removeObserver(token) }
        workspaceTokens.removeAll()
        if let screenToken { NotificationCenter.default.removeObserver(screenToken) }
        screenToken = nil
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
        mouseMonitor = nil
        localMouseMonitor = nil
        detachAccessibility()
        publish(nil)
    }

    private func requestRefresh() {
        guard running, pendingRefresh == nil else { return }
        // One coalesced read per event burst; nothing is scheduled without an event.
        pendingRefresh = Task { @MainActor [weak self] in
            do { try await Task.sleep(nanoseconds: 50_000_000) } catch { return }
            guard let self, self.running else { return }
            self.pendingRefresh = nil
            self.refresh()
        }
    }

    private func refresh() {
        guard running else { return }
        guard let app = NSWorkspace.shared.frontmostApplication, !app.isTerminated else {
            detachAccessibility()
            publish(nil)
            return
        }
        let trusted = AXIsProcessTrusted()
        if observedPID != app.processIdentifier || (!trusted && observer != nil) || (trusted && observer == nil) {
            detachAccessibility()
            observedPID = app.processIdentifier
            if trusted { attachAccessibility(pid: app.processIdentifier) }
        }
        if let application, let window = Self.elementAttribute(application, kAXFocusedWindowAttribute) {
            observeWindow(window)
            if let rect = Self.accessibilityBounds(window) {
                publish(Self.appKitRect(rect))
                return
            }
        } else {
            removeWindowNotifications()
        }
        publish(Self.frontWindowBounds(pid: app.processIdentifier).map(Self.appKitRect))
    }

    private func attachAccessibility(pid: pid_t) {
        var result: AXObserver?
        let callback: AXObserverCallback = { _, _, _, pointer in
            guard let pointer else { return }
            let context = Unmanaged<ObserverContext>.fromOpaque(pointer).takeUnretainedValue()
            let tracker = context.tracker
            Task { @MainActor [weak tracker] in tracker?.requestRefresh() }
        }
        guard AXObserverCreate(pid, callback, &result) == .success, let result else { return }
        let app = AXUIElementCreateApplication(pid)
        // Bound synchronous requests to a hung foreground app.
        AXUIElementSetMessagingTimeout(app, 0.15)
        let context = ObserverContext(self)
        let pointer = Unmanaged.passUnretained(context).toOpaque()
        let names = [kAXFocusedWindowChangedNotification, kAXMainWindowChangedNotification,
                     kAXWindowCreatedNotification, kAXApplicationHiddenNotification,
                     kAXApplicationShownNotification]
        for name in names {
            if AXObserverAddNotification(result, app, name as CFString, pointer) == .success {
                appNotifications.append(name)
            }
        }
        guard !appNotifications.isEmpty else { return }
        self.context = context
        application = app
        observer = result
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(result), .commonModes)
    }

    private func observeWindow(_ window: AXUIElement) {
        if let focusedWindow, CFEqual(focusedWindow, window) { return }
        removeWindowNotifications()
        guard let observer, let context else { return }
        focusedWindow = window
        AXUIElementSetMessagingTimeout(window, 0.15)
        let names = [kAXMovedNotification, kAXResizedNotification, kAXWindowMovedNotification,
                     kAXWindowResizedNotification, kAXWindowMiniaturizedNotification,
                     kAXWindowDeminiaturizedNotification, kAXUIElementDestroyedNotification]
        for name in names {
            if AXObserverAddNotification(observer, window, name as CFString,
                                         Unmanaged.passUnretained(context).toOpaque()) == .success {
                windowNotifications.append(name)
            }
        }
    }

    private func removeWindowNotifications() {
        if let observer, let focusedWindow {
            for name in windowNotifications { AXObserverRemoveNotification(observer, focusedWindow, name as CFString) }
        }
        windowNotifications.removeAll()
        focusedWindow = nil
    }

    private func detachAccessibility() {
        removeWindowNotifications()
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
            if let application {
                for name in appNotifications { AXObserverRemoveNotification(observer, application, name as CFString) }
            }
        }
        appNotifications.removeAll()
        observer = nil
        application = nil
        context = nil
        observedPID = nil
    }

    private func publish(_ value: CGRect?) {
        guard value != frame else { return }
        frame = value
        onChange?(value)
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }

    private static func elementAttribute(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        guard let value = attribute(element, name), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func accessibilityBounds(_ window: AXUIElement) -> CGRect? {
        if let minimized = attribute(window, kAXMinimizedAttribute) as? Bool, minimized { return nil }
        guard let position = attribute(window, kAXPositionAttribute), CFGetTypeID(position) == AXValueGetTypeID(),
              let size = attribute(window, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        let positionValue = position as! AXValue
        let sizeValue = size as! AXValue
        guard AXValueGetType(positionValue) == .cgPoint, AXValueGetType(sizeValue) == .cgSize else { return nil }
        var point = CGPoint.zero
        var dimensions = CGSize.zero
        guard AXValueGetValue(positionValue, .cgPoint, &point), AXValueGetValue(sizeValue, .cgSize, &dimensions) else { return nil }
        let rect = CGRect(origin: point, size: dimensions)
        return usable(rect) ? rect : nil
    }

    private static func frontWindowBounds(pid: pid_t) -> CGRect? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] else { return nil }
        for window in list {
            guard (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid,
                  (window[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  (window[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1 > 0,
                  let bounds = window[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary), usable(rect) else { continue }
            return rect
        }
        return nil
    }

    private static func usable(_ rect: CGRect) -> Bool {
        rect.origin.x.isFinite && rect.origin.y.isFinite && rect.width.isFinite && rect.height.isFinite
            && rect.width > 0 && rect.height > 0
    }

    private static func appKitRect(_ rect: CGRect) -> CGRect {
        // NSScreen.main follows keyboard focus, so it is wrong for this conversion on multiple displays.
        let primary = NSScreen.screens.first {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == CGMainDisplayID()
        } ?? NSScreen.screens.first
        let top = primary?.frame.maxY ?? 0
        return CGRect(x: rect.minX, y: top - rect.maxY, width: rect.width, height: rect.height)
    }
}
