import AppKit
import os

/// Owns only the HDR trigger and gamma table. Call stop() before releasing a session.
/// The application supplies screen/power events through refresh() and owns hardware brightness.
@MainActor
final class HDRSession {
    private(set) var isReady = false
    private(set) var error: String?
    private(set) var gain: Double = 1

    private let displayID: CGDirectDisplayID
    private let fallback: Bool
    private let onChange: () -> Void
    private var trigger: HDRTrigger?
    private var baseline: GammaTable?
    private var lastApplied: GammaTable?
    private var driverCurve: GammaTable?
    private var scratch: GammaTable?
    private var activationTask: Task<Void, Never>?
    private var generation = 0
    private var level: Double = 0
    private var active = false
    private var deadline: TimeInterval = 0
    private var stableSince: TimeInterval?
    private var stableHeadroom: Double = 1

    init(screen: NSScreen, fallback: Bool, onChange: @escaping () -> Void) {
        displayID = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
        self.fallback = fallback
        self.onChange = onChange
    }

    func start(level: Double) {
        stop()
        guard lastApplied == nil else { return } // A failed restoration must not become a new baseline.
        self.level = Self.normalized(level)
        guard self.level > 0 else { return }
        error = nil
        guard let screen = currentScreen else { fail("The display is no longer connected."); return }
        guard screen.maximumPotentialExtendedDynamicRangeColorComponentValue > 1.05 else {
            fail("This display does not report extra HDR headroom."); return
        }
        guard let table = GammaTable.read(displayID: displayID), table.isNeutral else {
            fail("The display has an unavailable or already modified gamma table."); return
        }
        baseline = table
        driverCurve = table.forExtendedOutput()
        scratch = driverCurve
        guard let surface = HDRTrigger(screen: screen, fallback: fallback) else {
            fail("Metal could not create the HDR trigger."); return
        }
        trigger = surface
        active = true
        generation += 1
        let token = generation
        guard surface.show(onFailure: { [weak self] message in
            guard let self, self.generation == token, self.active else { return }
            self.fail(message)
        }) else { fail("Metal could not render the HDR trigger."); return }
        beginWaiting()
        onChange()
    }

    func update(level: Double) {
        self.level = Self.normalized(level)
        if self.level == 0 { stop(); return }
        guard active else { start(level: self.level); return }
        if isReady { refresh() }
    }

    /// Event-driven revalidation. No recurring work survives successful activation.
    func refresh() {
        guard active else { return }
        guard let screen = currentScreen else { fail("The display disconnected."); return }
        guard ownsCurrentTable() else { fail("Another display adjustment changed the gamma table."); return }
        let headroom = Double(screen.maximumExtendedDynamicRangeColorComponentValue)
        guard headroom.isFinite, headroom > 1.05 else {
            stableSince = nil
            if isReady {
                guard restoreOwnedTable() else { fail("The previous gamma table could not be restored."); return }
                isReady = false
                gain = 1
                beginWaiting()
                onChange()
            }
            return
        }
        if isReady {
            apply(headroom: headroom)
        } else {
            let now = ProcessInfo.processInfo.systemUptime
            if stableSince == nil || abs(headroom - stableHeadroom) > 0.05 {
                stableHeadroom = headroom
                stableSince = now
            }
            if let stableSince, now - stableSince >= 2 {
                activationTask?.cancel()
                activationTask = nil
                isReady = true
                apply(headroom: headroom, notifyReadiness: true)
            }
        }
    }

    func stop() {
        let changed = active || isReady || gain != 1 || error != nil || lastApplied != nil
        active = false
        generation += 1
        activationTask?.cancel()
        activationTask = nil
        let restored = restoreOwnedTable()
        trigger?.close()
        trigger = nil
        isReady = false
        stableSince = nil
        if restored {
            baseline = nil
            driverCurve = nil
            scratch = nil
            gain = 1
            error = nil
        } else {
            error = "The previous gamma table could not be restored. Retry when the display is available."
        }
        if changed { onChange() }
    }

    private var currentScreen: NSScreen? {
        NSScreen.screens.first {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == displayID
        }
    }

    private static func normalized(_ value: Double) -> Double {
        value.isFinite ? min(1, max(0, value)) : 0
    }

    private func beginWaiting() {
        activationTask?.cancel()
        stableSince = nil
        deadline = ProcessInfo.processInfo.systemUptime + 12
        let token = generation
        activationTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 250_000_000) } catch { return }
                guard let self, self.active, self.generation == token, !self.isReady else { return }
                self.refresh()
                guard self.active, !self.isReady else { return }
                if ProcessInfo.processInfo.systemUptime >= self.deadline {
                    self.fail("HDR headroom did not stabilize. Try the alternate HDR trigger or retry.")
                    return
                }
            }
        }
    }

    private func ownsCurrentTable() -> Bool {
        guard let expected = lastApplied ?? baseline,
              let current = GammaTable.read(displayID: displayID) else { return false }
        return current.matches(expected)
    }

    private func apply(headroom: Double, notifyReadiness: Bool = false) {
        // Avoid unbounded private-driver values. The control covers only the extra HDR range.
        let target = 1 + level * (min(headroom, 2) - 1)
        if abs(target - gain) < 0.0001 {
            if notifyReadiness { onChange() }
            return
        }
        // refresh() already checked ownership synchronously on the main actor.
        guard let baseline, let driverCurve, var output = scratch else {
            fail("The gamma baseline changed before the adjustment could be applied."); return
        }
        // Release the extra reference before mutating so repeated key presses reuse the buffers.
        scratch = nil
        output.scale(from: driverCurve, gain: target)
        // Values above 1 reproduce the observed EDR driver path, beyond Apple's documented
        // table range. Treat rejection/clamping as unsupported, never as successful boost.
        guard output.write(displayID: displayID) else {
            fail("The display rejected its extended gamma table."); return
        }
        scratch = output
        guard let measured = GammaTable.read(displayID: displayID) else {
            var expected = baseline
            expected.scale(from: baseline, gain: target)
            lastApplied = expected
            fail("The extended gamma table could not be verified."); return
        }
        guard measured.matches(baseline, gain: Float(target)) else {
            let peak = measured.red.last ?? -1
            Logger(subsystem: "dev.leovvay.LeoLumpen", category: "Display").notice("Readback mismatch. Target \(target), peak \(peak)")
            // Some drivers clamp extended values. Recognize only that known transformation;
            // unknown output may be an external writer, which restoration must preserve.
            if measured.matches(baseline, gain: Float(target), clamped: true) { lastApplied = measured }
            fail("The display did not retain the requested HDR gain.")
            return
        }
        lastApplied = measured
        gain = target
        error = nil
        onChange()
    }

    /// Compare before restoring: never globally reset or overwrite a newer external table.
    /// A failed read/write retains ownership information for a later explicit stop() retry.
    private func restoreOwnedTable() -> Bool {
        guard let lastApplied else { return true }
        guard let current = GammaTable.read(displayID: displayID) else { return false }
        guard current.matches(lastApplied) else {
            self.lastApplied = nil
            return true
        }
        guard let baseline, baseline.write(displayID: displayID),
              let verified = GammaTable.read(displayID: displayID), verified.matches(baseline) else { return false }
        self.lastApplied = nil
        return true
    }

    private func fail(_ message: String) {
        active = false
        generation += 1
        activationTask?.cancel()
        activationTask = nil
        let restored = restoreOwnedTable()
        trigger?.close()
        trigger = nil
        isReady = false
        stableSince = nil
        if restored {
            baseline = nil
            driverCurve = nil
            scratch = nil
            gain = 1
        }
        error = restored ? message : message + " Restoration is pending; retry when the display is available."
        onChange()
    }
}
