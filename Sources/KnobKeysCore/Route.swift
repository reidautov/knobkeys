import CoreAudio
import Foundation

/// Sits in front of one output: takes the sound headed to it, mutes the original, and plays it
/// back at our level. macOS removes all of this by itself if the app quits or crashes.
final class Route {
    let device: OutputDevice
    private let mixer: Mixer
    private var tap = AudioObjectID(kAudioObjectUnknown)
    private var aggregate = AudioObjectID(kAudioObjectUnknown)
    private var proc: AudioDeviceIOProcID?

    init?(device: OutputDevice, gain: Float) {
        self.device = device

        // Leave our own sound out of the tap, or we would hear ourselves in a loop.
        var excluded: [AudioObjectID] = []
        var pid = getpid(), me = AudioObjectID(kAudioObjectUnknown), size = UInt32(MemoryLayout<AudioObjectID>.size)
        var a = AudioSystem.address(kAudioHardwarePropertyTranslatePIDToProcessObject)
        if AudioObjectGetPropertyData(AudioSystem.system, &a, UInt32(MemoryLayout<pid_t>.size), &pid, &size, &me) == noErr,
           me != kAudioObjectUnknown { excluded = [me] }

        let description = CATapDescription(excludingProcesses: excluded, deviceUID: device.uid, stream: 0)
        description.uuid = UUID()
        description.name = "KnobKeys"
        description.isPrivate = true
        description.muteBehavior = .muted
        var newTap = AudioObjectID(kAudioObjectUnknown)
        guard AudioHardwareCreateProcessTap(description, &newTap) == noErr else { return nil }

        let format = AudioSystem.read(newTap, kAudioTapPropertyFormat, into: AudioStreamBasicDescription())
        mixer = Mixer(tapChannels: Int(format?.mChannelsPerFrame ?? 2), gain: gain)
        tap = newTap

        let settings: [String: Any] = [
            kAudioAggregateDeviceNameKey: "KnobKeys",
            kAudioAggregateDeviceUIDKey: "KnobKeys.\(UUID().uuidString)",
            kAudioAggregateDeviceMainSubDeviceKey: device.uid,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: device.uid]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapDriftCompensationKey: true,
                                               kAudioSubTapUIDKey: description.uuid.uuidString]],
        ]
        guard AudioHardwareCreateAggregateDevice(settings as CFDictionary, &aggregate) == noErr else { stop(); return nil }

        let mixer = self.mixer
        let block: AudioDeviceIOBlock = { _, input, _, output, _ in mixer.render(input: input, output: output) }
        guard AudioDeviceCreateIOProcIDWithBlock(&proc, aggregate, nil, block) == noErr,
              AudioDeviceStart(aggregate, proc) == noErr else { stop(); return nil }
    }

    func setGain(_ gain: Float) { mixer.setGain(gain) }

    func stop() {
        if let proc {
            AudioDeviceStop(aggregate, proc)
            AudioDeviceDestroyIOProcID(aggregate, proc)
            self.proc = nil
        }
        if aggregate != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(aggregate)
            aggregate = AudioObjectID(kAudioObjectUnknown)
        }
        if tap != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tap)
            tap = AudioObjectID(kAudioObjectUnknown)
        }
    }
}
