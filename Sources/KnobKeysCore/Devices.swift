import CoreAudio
import Foundation

public struct OutputDevice: Equatable {
    public let id: AudioObjectID
    public let uid: String
    public let name: String
    public let hasVolumeControl: Bool
    public let isAggregate: Bool
    public let sampleRate: Double

    public init(id: AudioObjectID, uid: String, name: String, hasVolumeControl: Bool, isAggregate: Bool, sampleRate: Double) {
        self.id = id
        self.uid = uid
        self.name = name
        self.hasVolumeControl = hasVolumeControl
        self.isAggregate = isAggregate
        self.sampleRate = sampleRate
    }

    /// True for outputs macOS cannot turn up or down. Aggregate devices can't be nested, so they are left alone.
    public var needsHelp: Bool { !hasVolumeControl && !isAggregate && !uid.isEmpty }

    /// Outputs that are the same physical thing share a group. Gaming headsets often show up twice,
    /// once for game sound and once for voice chat. macOS names USB outputs
    /// "AppleUSBAudioEngine:maker:product:serial or port:interface", so all but the last part match.
    public var group: String {
        guard uid.hasPrefix("AppleUSBAudioEngine:"), let cut = uid.lastIndex(of: ":") else { return uid }
        return String(uid[..<cut])
    }
}

/// The outputs to control: the current one if macOS can't, plus the rest of the same physical device.
public func outputsToControl(current: OutputDevice?, all: [OutputDevice]) -> [OutputDevice] {
    guard let current, current.needsHelp else { return [] }
    return all.filter { $0.needsHelp && $0.group == current.group }
}

public enum AudioSystem {
    static let system = AudioObjectID(kAudioObjectSystemObject)

    static func address(_ selector: AudioObjectPropertySelector,
                        _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                        _ element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    }

    static func read<T>(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, into value: T) -> T? {
        var a = address(selector), v = value, size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(id, &a, 0, nil, &size, &v) == noErr ? v : nil
    }

    static func string(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String {
        var a = address(selector), size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var s: Unmanaged<CFString>?
        guard AudioObjectGetPropertyData(id, &a, 0, nil, &size, &s) == noErr else { return "" }
        return s?.takeRetainedValue() as String? ?? ""
    }

    static func hasSettableVolume(_ id: AudioObjectID) -> Bool {
        // Element 0 is a main volume; 1 and 2 are left and right on devices without one.
        for element: AudioObjectPropertyElement in 0...2 {
            var a = address(kAudioDevicePropertyVolumeScalar, kAudioObjectPropertyScopeOutput, element)
            var settable: DarwinBoolean = false
            if AudioObjectHasProperty(id, &a), AudioObjectIsPropertySettable(id, &a, &settable) == noErr, settable.boolValue { return true }
        }
        return false
    }

    static func hasOutput(_ id: AudioObjectID) -> Bool {
        var a = address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput), size: UInt32 = 0
        return AudioObjectGetPropertyDataSize(id, &a, 0, nil, &size) == noErr && size > 0
    }

    static func describe(_ id: AudioObjectID) -> OutputDevice {
        let transport = read(id, kAudioDevicePropertyTransportType, into: UInt32(0)) ?? 0
        return OutputDevice(
            id: id,
            uid: string(id, kAudioDevicePropertyDeviceUID),
            name: string(id, kAudioObjectPropertyName),
            hasVolumeControl: hasSettableVolume(id),
            isAggregate: transport == kAudioDeviceTransportTypeAggregate || transport == kAudioDeviceTransportTypeAutoAggregate,
            sampleRate: read(id, kAudioDevicePropertyNominalSampleRate, into: Float64(0)) ?? 0)
    }

    public static func outputs() -> [OutputDevice] {
        var a = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.size).filter(hasOutput).map(describe)
    }

    public static func currentOutput() -> OutputDevice? {
        guard let id = read(system, kAudioHardwarePropertyDefaultOutputDevice, into: AudioObjectID(0)), id != 0 else { return nil }
        return describe(id)
    }
}
