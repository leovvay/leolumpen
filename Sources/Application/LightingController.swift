import AppKit
import Combine

@MainActor
final class LightingController: NSObject, ObservableObject {
    static let shared = LightingController()

    @Published private(set) var settings = Settings.load()
    @Published private(set) var mode: LightMode = .off
    @Published private(set) var ring = false
    @Published private(set) var notice: String?
    @Published private(set) var keyWarning: String?
    @Published private(set) var revision = 0
    var onChange: (() -> Void)?
    var onIndicator: ((String, Double, String) -> Void)?
    let keyboard = KeyboardController()
    let power = PowerMonitor()
    private let focus = FocusTracker()
    private let overlays = LightOverlays()
    private let hardware = HardwareControl()
    private var sessions: [CGDirectDisplayID: HDRSession] = [:]
    private var pendingRestore: [CGDirectDisplayID: HDRSession] = [:]
    private var refreshQueued = false
    private var saveWork: DispatchWorkItem?
    private var activeSince: Date?
    private var expiry: Timer?
    private var resumeOnAC = false
    private var lastOnBattery = false
    private var suspended = false
    private var started = false
    private var trackingFocus = false
    private lazy var lifecycle = DisplayLifecycle { [weak self] event in
        self?.handle(event)
    }

    var screens: [NSScreen] { NSScreen.screens.filter { settings.selects($0) } }
    var capable: [NSScreen] { screens.filter(\.supportsBoost) }
    var activeGain: Double { sessions.values.map(\.gain).max() ?? 1 }
    var isReady: Bool { sessions.values.contains(where: \.isReady) }
    var hasError: Bool { sessions.values.contains { $0.error != nil } || !pendingRestore.isEmpty }
    var displayError: String? { pendingRestore.values.first?.error ?? sessions.values.compactMap(\.error).first }
    var level: Double { mode == .eclipse ? settings.dimming : settings.boost }
    var isTrackingWithFallback: Bool { trackingFocus && !AXIsProcessTrusted() }

    var status: String {
        if !pendingRestore.isEmpty { return "Display restoration pending" }
        if suspended { return "Paused while the screen is locked or asleep" }
        if screens.isEmpty { return "No displays selected" }
        switch mode {
        case .off:
            if ring { return "Ring Light is on" }
            return capable.isEmpty ? "No compatible HDR display" : "Standard brightness"
        case .eclipse: return "Eclipse · \(Int((settings.dimming * 100).rounded()))% dimming"
        case .boost:
            if capable.isEmpty { return "No compatible HDR display" }
            if settings.boost == 0 { return "Standard range · boost is armed" }
            if isReady { return "Boost active · " + String(format: "%.2f×", activeGain) + " gain" }
            if hasError { return "Boost unavailable" }
            return "Waiting for HDR…"
        }
    }

    func displayStatus(_ screen: NSScreen) -> String {
        if !settings.selects(screen) { return "Excluded" }
        if !screen.supportsBoost { return "No HDR headroom. Check the display preset." }
        guard let session = sessions[screen.displayID] else { return "HDR available" }
        if let message = session.error { return message }
        if !session.isReady { return "Waiting for stable HDR headroom…" }
        return String(format: "%.2f× gain", session.gain)
    }

    func start() {
        guard !started else { return }
        started = true
        keyboard.onAction = { [weak self] action, fine in self?.perform(action, fine: fine) }
        keyboard.onError = { [weak self] message in
            self?.keyWarning = message
            self?.changed()
        }
        keyboard.start()
        lastOnBattery = power.onBattery
        power.onChange = { [weak self] in self?.powerChanged() }
        power.start()
        focus.onChange = { [weak self] _ in self?.drawEffects() }
        lifecycle.start()
        if settings.launch == .enable && mode == .off { setMode(.boost) }
        else { reconcile() }
    }

    func stop() {
        started = false
        suspended = true
        lifecycle.stop()
        keyboard.stop()
        power.stop()
        expiry?.invalidate()
        saveWork?.cancel()
        settings.save()
        releaseOutput()
    }

    func configure(_ edit: (inout Settings) -> Void) {
        let old = settings
        var next = old
        edit(&next)
        guard next != old else { return }
        if next.launch != old.launch {
            do {
                try LoginService.setEnabled(next.launch != .manual)
                notice = nil
            } catch {
                notice = "Login Items could not be updated. " + error.localizedDescription
                return
            }
        }
        settings = next
        saveWork?.cancel()
        let save = DispatchWorkItem { next.save() }
        saveWork = save
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: save)

        let changedDisplays = old.scope != next.scope || old.excluded != next.excluded || old.fallback != next.fallback
        if changedDisplays {
            releaseOutput()
            notice = nil
        }
        if old.timeRule != next.timeRule || old.minutes != next.minutes { scheduleExpiry() }
        if enforcePowerPolicy() { return }
        if changedDisplays || old.area != next.area || old.sync != next.sync
            || (mode == .boost && (old.boost == 0) != (next.boost == 0)) {
            reconcile()
        } else if old.boost != next.boost && mode == .boost {
            updateSessions()
        }
        changed()
    }

    func perform(_ action: KeyAction, fine: Bool = false) {
        switch action {
        case .boost: setMode(mode == .boost ? .off : .boost)
        case .eclipse: setMode(mode == .eclipse ? .off : .eclipse)
        case .increase, .decrease: step(action == .increase ? 1 : -1, fine: fine)
        case .ring: setRing(!ring)
        case .focus: selectArea(settings.area == .focus && mode == .boost ? .full : .focus)
        }
    }

    func setMode(_ next: LightMode) {
        resumeOnAC = false
        notice = nil
        if next == .boost, let reason = blockedReason {
            notice = reason
            changed()
            return
        }
        if next == .boost && capable.isEmpty {
            notice = "Select a compatible XDR display and check its preset in System Settings."
            changed()
            return
        }
        guard next != mode else {
            if next == .boost && hasError { retry() }
            return
        }
        releaseOutput()
        mode = next
        if next == .boost && settings.boost <= 0 { configure { $0.boost = 0.45 } }
        if next == .eclipse && settings.dimming <= 0 { configure { $0.dimming = 0.44 } }
        activeSince = next == .boost ? Date() : nil
        scheduleExpiry()
        reconcile()
        showLevel()
    }

    func setRing(_ enabled: Bool) {
        ring = enabled
        changed()
    }

    func selectArea(_ area: Area) {
        configure { $0.area = area }
        if mode != .boost { setMode(.boost) }
    }

    func setLevel(_ value: Double) {
        switch mode {
        case .boost: configure { $0.boost = value.unit }
        case .eclipse: configure { $0.dimming = value.unit }
        case .off: return
        }
        showLevel()
    }

    /// Read on presentation, selection changes and keyboard edits only. Keeping
    /// DisplayServices out of view rendering avoids a hardware query per frame.
    func systemLevel() -> Double? {
        guard !suspended else { return nil }
        return hardware.value(screens)
    }

    @discardableResult
    func adjustFromPanel(_ value: Double) -> Bool {
        guard !suspended else { return false }
        switch mode {
        case .boost: configure { $0.boost = value.unit }
        case .eclipse: configure { $0.dimming = value.unit }
        case .off:
            guard hardware.set(value.unit, screens: screens, sync: settings.sync, temporary: false) else {
                notice = "This display uses its own brightness controls."
                changed()
                return false
            }
            changed()
        }
        return true
    }

    func retry() {
        if mode == .off { setMode(.boost); return }
        notice = nil
        releaseOutput()
        reconcile()
    }

    func stopAll() {
        setRing(false)
        setMode(.off)
        if !pendingRestore.isEmpty { releaseOutput() }
    }

    func step(_ direction: Int, fine: Bool) {
        guard !suspended else { return }
        let delta = Double(direction) / (fine ? 64 : 16)
        if mode == .boost, settings.boost > 0 {
            setLevel(settings.boost + delta)
            return
        }
        if mode == .eclipse, settings.dimming > 0 {
            setLevel(settings.dimming - delta)
            return
        }
        let selected = screens
        let native = hardware.value(selected)
        if mode == .boost, direction > 0 && (native ?? 1) >= 0.999 {
            setLevel(delta)
            return
        }
        if mode == .eclipse, direction < 0 && (native ?? 0) <= 0.001 {
            setLevel(-delta)
            return
        }
        guard let native, hardware.set(native + delta, screens: selected, sync: settings.sync,
                                         temporary: mode != .off) else {
            notice = "Hardware brightness is unavailable for this display. Use its own controls."
            changed()
            return
        }
        if !settings.hideIndicator { onIndicator?("Brightness", (native + delta).unit, "sun.max.fill") }
        changed()
    }

    func dismissNotice() {
        notice = nil
        keyWarning = nil
        changed()
    }

    private func showLevel() {
        guard !settings.hideIndicator, !suspended, mode != .off else { return }
        if mode == .eclipse { onIndicator?("Eclipse", settings.dimming, "moon.fill") }
        else { onIndicator?("Boost", settings.boost, "sun.max.fill") }
    }

    private func reconcile() {
        guard !suspended else { return }
        if mode == .boost { updateSessions() }
        changed()
    }

    private func updateMonitoring() {
        guard !suspended else { return }
        let boosting = mode == .boost && (settings.boost == 0 ? !capable.isEmpty : sessions.values.contains { $0.error == nil })
        keyboard.captureBrightness = !screens.isEmpty && (mode == .eclipse || boosting || settings.sync)
        let needsFocus = boosting && settings.area == .focus && isReady
        if trackingFocus != needsFocus {
            trackingFocus = needsFocus
            if needsFocus { focus.start() } else { focus.stop() }
        }
    }

    private func updateSessions() {
        guard !suspended else { return }
        if settings.boost == 0 {
            closeSessions()
            return
        }
        for screen in capable {
            let id = screen.displayID
            if let session = sessions[id] {
                session.update(level: settings.boost)
            } else if pendingRestore[id] == nil {
                let session = HDRSession(screen: screen, fallback: settings.fallback) { [weak self] in
                    self?.changed()
                }
                sessions[id] = session
                session.start(level: settings.boost)
            }
        }
    }

    private func drawEffects() {
        guard !suspended, ring || mode == .eclipse || (isReady && settings.area != .full) else {
            overlays.close()
            return
        }
        overlays.update(screens: screens, gains: sessions.mapValues(\.gain), eclipse: mode == .eclipse,
                        ring: ring, focus: focus.frame, settings: settings)
    }

    private func closeSessions() {
        let stopping = pendingRestore.merging(sessions) { existing, _ in existing }
        sessions.removeAll()
        pendingRestore.removeAll()
        for (id, session) in stopping {
            session.stop()
            if session.error != nil { pendingRestore[id] = session }
        }
    }

    private func releaseOutput() {
        keyboard.captureBrightness = false
        trackingFocus = false
        focus.stop()
        closeSessions()
        overlays.close()
        hardware.restore()
    }

    private func changed() {
        guard !refreshQueued else { return }
        refreshQueued = true
        DispatchQueue.main.async { [weak self] in
            guard let self, self.started else { return }
            self.refreshQueued = false
            self.updateMonitoring()
            self.drawEffects()
            self.revision &+= 1
            self.onChange?()
        }
    }

    private func handle(_ event: DisplayLifecycle.Event) {
        switch event {
        case .pause:
            suspended = true
            releaseOutput()
        case .resume, .reconfigure:
            releaseOutput()
            suspended = false
            if !enforcePowerPolicy() { reconcile() }
        case .headroom:
            guard !suspended else { return }
            for session in sessions.values { session.refresh() }
            return
        }
        changed()
    }

    private var blockedReason: String? {
        if settings.lowPowerRule && power.lowPower { return "Boost is disabled in Low Power Mode." }
        if settings.disableUnplugged && power.onBattery { return "Boost is disabled on battery power." }
        if settings.batteryRule, power.onBattery, let percent = power.percent,
           percent < settings.batteryLimit { return "Battery is below \(settings.batteryLimit)%." }
        return nil
    }

    private func powerChanged() {
        let pluggedIn = lastOnBattery && !power.onBattery
        lastOnBattery = power.onBattery
        if enforcePowerPolicy() { return }
        if pluggedIn && settings.resumePlugged && resumeOnAC && mode == .off {
            setMode(.boost)
        }
        changed()
    }

    private func enforcePowerPolicy() -> Bool {
        guard mode == .boost, let reason = blockedReason else { return false }
        setMode(.off)
        resumeOnAC = power.onBattery
        notice = reason
        return true
    }

    private func scheduleExpiry() {
        expiry?.invalidate()
        expiry = nil
        guard settings.timeRule, let activeSince else { return }
        let deadline = activeSince.addingTimeInterval(Double(settings.minutes) * 60)
        let timer = Timer(fire: deadline, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.mode == .boost else { return }
                self.setMode(.off)
                let minutes = self.settings.minutes
                self.notice = "Boost stopped after \(minutes) \(minutes == 1 ? "minute" : "minutes")."
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        expiry = timer
    }
}
