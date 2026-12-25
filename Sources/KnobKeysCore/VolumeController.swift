import CoreAudio
import Foundation

/// Follows the current output and keeps a route in front of it whenever macOS can't control it.
/// Main thread only.
public final class VolumeController {
    public enum State: Equatable {
        case off                        // turned off in the menu
        case notNeeded(String)          // macOS controls this output fine
        case needsPermission(String)
        case failed(String)
        case active(String)
    }

    public private(set) var state: State = .off { didSet { if state != oldValue { onChange?() } } }
    public private(set) var volume = Volume()
    public var onChange: (() -> Void)?

    public var enabled: Bool {
        didSet { defaults.set(enabled, forKey: "enabled"); refresh() }
    }

    private let defaults: UserDefaults
    private var routes: [Route] = []
    private var routed: [OutputDevice] = []     // what `routes` was built for, including any that failed
    private var group: String?
    private var asked = false
    private var rateListeners: [(AudioObjectID, AudioObjectPropertyListenerBlock)] = []

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = defaults.object(forKey: "enabled") as? Bool ?? true
    }

    public func start() {
        // Our own private devices also fire these, so refresh() does nothing unless something really changed.
        for selector in [kAudioHardwarePropertyDefaultOutputDevice, kAudioHardwarePropertyDevices] {
            var a = AudioSystem.address(selector)
            AudioObjectAddPropertyListenerBlock(AudioSystem.system, &a, .main) { [weak self] _, _ in self?.refresh() }
        }
        refresh()
    }

    public var isActive: Bool { if case .active = state { return true } else { return false } }

    public func press(up: Bool, fine: Bool) { volume.press(up: up, fine: fine); apply() }
    public func set(_ level: Double) { volume.set(level); apply() }
    public func toggleMute() { volume.muted.toggle(); apply() }

    public func refresh() {
        guard enabled else { stop(); state = .off; return }
        let current = AudioSystem.currentOutput()
        let wanted = outputsToControl(current: current, all: AudioSystem.outputs())
        guard let current, let first = wanted.first else {
            stop()
            state = .notNeeded(current?.name ?? "No output")
            return
        }
        switch AudioPermission.current {
        case .granted: break
        case .notAsked:
            stop()
            state = .needsPermission(current.name)
            if !asked { asked = true; AudioPermission.request { [weak self] in self?.refresh() } }
            return
        case .denied, .unknown:
            stop()
            state = .needsPermission(current.name)
            return
        }

        // Compared with what was asked for, not what worked: an output that fails must not make this
        // rebuild forever, since building a route fires the device listener again.
        if routed != wanted {
            stop()
            routed = wanted
            group = first.group
            volume = Volume(level: levels[first.group] ?? 1)
            routes = wanted.compactMap { Route(device: $0, gain: volume.gain) }
            listenForRateChanges()
        }
        // The current output is the one that matters; a headset's second output is a bonus.
        state = routes.contains { $0.device.uid == current.uid } ? .active(current.name) : .failed(current.name)
    }

    /// Hands the sound back to macOS, which plays it at full volume.
    public func stop() {
        for (id, listener) in rateListeners {
            var a = AudioSystem.address(kAudioDevicePropertyNominalSampleRate)
            AudioObjectRemovePropertyListenerBlock(id, &a, .main, listener)
        }
        rateListeners = []
        routes.forEach { $0.stop() }
        routes = []
        routed = []
    }

    private func apply() {
        routes.forEach { $0.setGain(volume.gain) }
        if let group {
            var all = levels
            all[group] = volume.level
            defaults.set(all, forKey: "levels")
        }
        onChange?()
    }

    private var levels: [String: Double] { defaults.dictionary(forKey: "levels") as? [String: Double] ?? [:] }

    private func listenForRateChanges() {
        for route in routes {
            var a = AudioSystem.address(kAudioDevicePropertyNominalSampleRate)
            let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.refresh() }
            if AudioObjectAddPropertyListenerBlock(route.device.id, &a, .main, listener) == noErr {
                rateListeners.append((route.device.id, listener))
            }
        }
    }
}
