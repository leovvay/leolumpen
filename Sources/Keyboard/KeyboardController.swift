import AppKit
import Carbon

enum KeyboardError: LocalizedError {
    case duplicate(KeyAction)
    case registration(OSStatus)
    case invalidBinding

    var errorDescription: String? {
        switch self {
        case .duplicate(let action): return "This shortcut is already assigned to \(action.rawValue)."
        case .registration(let status):
            return "The shortcut could not be registered (macOS error \(status)). It may be in use by another app or the system."
        case .invalidBinding: return "Choose a key with Control, Option or Command."
        }
    }
}

/// Owns Carbon registrations only; it never changes display state or system preferences.
@MainActor
final class KeyboardController {
    var onAction: ((KeyAction, Bool) -> Void)?
    var onError: ((String) -> Void)?
    private(set) var registrationErrors: [String] = []

    var captureBrightness = false {
        didSet {
            guard started, captureBrightness != oldValue else { return }
            updateBrightnessRegistrations()
        }
    }

    private let defaults = UserDefaults.standard
    private let storageKey = "keyboard.bindings.v1"
    private let signature: OSType = 0x5844524B // XDRK
    private var bindings: [String: KeyBinding] = [:]
    private var registrations: [UInt32: EventHotKeyRef] = [:]
    private var handler: EventHandlerRef?
    private var started = false
    private var heldID: UInt32?
    private var repeatTimer: Timer?
    private var pressedIDs: Set<UInt32> = []

    init() {
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([String: KeyBinding].self, from: data) {
            bindings = saved
        } else {
            bindings = [
                KeyAction.boost.rawValue: KeyBinding(keyCode: 9, modifiers: 6400, keyLabel: "V"),
                KeyAction.eclipse.rawValue: KeyBinding(keyCode: 2, modifiers: 6400, keyLabel: "D")
            ]
        }
    }

    func shortcut(for action: KeyAction) -> KeyBinding? { bindings[action.rawValue] }

    /// Registration succeeds before the previous binding is removed or persisted.
    func set(_ binding: KeyBinding?, for action: KeyAction) throws {
        if let binding {
            try validate(binding)
            if let conflict = KeyAction.allCases.first(where: {
                $0 != action && bindings[$0.rawValue]?.matches(binding) == true
            }) { throw KeyboardError.duplicate(conflict) }
        }
        let old = bindings[action.rawValue]
        if binding == old { return }
        // A label change for the same physical shortcut needs no registration.
        if let binding, let old, binding.matches(old) {
            bindings[action.rawValue] = binding
            persist()
            return
        }
        let id = actionID(action)
        let newReference = try binding.map { try register($0, id: id) }
        removeRegistration(id)
        if let newReference {
            if started { registrations[id] = newReference }
            else { UnregisterEventHotKey(newReference) }
        }
        bindings[action.rawValue] = binding
        persist()
    }

    func start() {
        guard !started else { return }
        registrationErrors.removeAll()
        var types = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))
        ]
        let status = InstallEventHandler(GetEventDispatcherTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            return MainActor.assumeIsolated {
                Unmanaged<KeyboardController>.fromOpaque(context).takeUnretainedValue().handle(event)
            }
        }, types.count, &types, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else { report(KeyboardError.registration(status)); return }
        started = true
        for action in KeyAction.allCases {
            guard let binding = shortcut(for: action) else { continue }
            do {
                try validate(binding)
                registrations[actionID(action)] = try register(binding, id: actionID(action))
            } catch { report(error) }
        }
        updateBrightnessRegistrations()
    }

    func stop() {
        cancelRepeat()
        pressedIDs.removeAll()
        for reference in registrations.values { UnregisterEventHotKey(reference) }
        registrations.removeAll()
        if let handler { RemoveEventHandler(handler) }
        handler = nil
        started = false
    }

    deinit {
        repeatTimer?.invalidate()
        for reference in registrations.values { UnregisterEventHotKey(reference) }
        if let handler { RemoveEventHandler(handler) }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(bindings) { defaults.set(data, forKey: storageKey) }
    }

    private func validate(_ binding: KeyBinding) throws {
        let allowed = UInt32(cmdKey | controlKey | optionKey | shiftKey)
        guard binding.keyCode < 128,
              binding.carbonModifiers & UInt32(cmdKey | controlKey | optionKey) != 0,
              binding.carbonModifiers & ~allowed == 0 else { throw KeyboardError.invalidBinding }
    }

    private func register(_ binding: KeyBinding, id: UInt32) throws -> EventHotKeyRef {
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(binding.keyCode, binding.carbonModifiers,
                                        EventHotKeyID(signature: signature, id: id),
                                        GetEventDispatcherTarget(), OptionBits(kEventHotKeyExclusive), &reference)
        guard status == noErr, let reference else { throw KeyboardError.registration(status) }
        return reference
    }

    private func actionID(_ action: KeyAction) -> UInt32 {
        UInt32(KeyAction.allCases.firstIndex(of: action)!) + 1
    }

    private func removeRegistration(_ id: UInt32) {
        if heldID == id { cancelRepeat() }
        pressedIDs.remove(id)
        if let reference = registrations.removeValue(forKey: id) { UnregisterEventHotKey(reference) }
    }

    private func updateBrightnessRegistrations() {
        for id in UInt32(1000)...1003 { removeRegistration(id) }
        guard captureBrightness else { return }
        // 0x90/0x91 are the system brightness virtual keys used by the reference.
        // Register fine-adjustment variants as well as unmodified brightness keys.
        do {
            for offset in UInt32(0)...3 {
                let binding = KeyBinding(keyCode: 144 + offset % 2,
                                         modifiers: offset < 2 ? 0 : UInt32(shiftKey | optionKey), keyLabel: "")
                registrations[1000 + offset] = try register(binding, id: 1000 + offset)
            }
        } catch {
            // Avoid leaving a partially captured brightness keyboard behind.
            for id in UInt32(1000)...1003 { removeRegistration(id) }
            report(error)
        }
    }

    private func handle(_ event: EventRef) -> OSStatus {
        var hotKey = EventHotKeyID()
        let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                      EventParamType(typeEventHotKeyID), nil,
                                      MemoryLayout<EventHotKeyID>.size, nil, &hotKey)
        guard status == noErr, hotKey.signature == signature,
              registrations[hotKey.id] != nil else { return OSStatus(eventNotHandledErr) }
        if GetEventKind(event) == UInt32(kEventHotKeyReleased) {
            pressedIDs.remove(hotKey.id)
            if heldID == hotKey.id { cancelRepeat() }
            return noErr
        }
        guard pressedIDs.insert(hotKey.id).inserted else { return noErr }
        dispatch(hotKey.id)
        if let action = action(for: hotKey.id), action == .increase || action == .decrease {
            beginRepeat(hotKey.id)
        }
        return noErr
    }

    private func action(for id: UInt32) -> KeyAction? {
        if (1000...1003).contains(id) { return id % 2 == 0 ? .increase : .decrease }
        guard id > 0, id <= KeyAction.allCases.count else { return nil }
        return KeyAction.allCases[Int(id - 1)]
    }

    private func dispatch(_ id: UInt32) {
        guard let action = action(for: id), registrations[id] != nil else { return }
        let fine = NSEvent.modifierFlags.contains([.shift, .option])
        onAction?(action, fine)
    }

    private func beginRepeat(_ id: UInt32) {
        cancelRepeat()
        // The action callback can disable capture and remove this registration.
        guard registrations[id] != nil else { return }
        heldID = id
        let timer = Timer(timeInterval: 0.06, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.heldID == id else { return }
                self.dispatch(id)
            }
        }
        timer.fireDate = Date(timeIntervalSinceNow: 0.35)
        RunLoop.main.add(timer, forMode: .common)
        repeatTimer = timer
    }

    private func cancelRepeat() {
        repeatTimer?.invalidate()
        repeatTimer = nil
        heldID = nil
    }

    private func report(_ error: Error) {
        registrationErrors.append(error.localizedDescription)
        onError?(error.localizedDescription)
    }
}
