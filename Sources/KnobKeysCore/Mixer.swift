import CoreAudio
import Foundation

/// Copies tapped sound to the output at the current gain. Runs on the audio thread, so
/// `render` must not allocate, lock or call out to anything.
public final class Mixer {
    private let target: UnsafeMutablePointer<Float>     // set by the main thread, read by the audio thread
    private let current: UnsafeMutablePointer<Float>    // touched only by the audio thread
    private let tapChannels: Int

    public init(tapChannels: Int, gain: Float) {
        self.tapChannels = max(1, tapChannels)
        target = .allocate(capacity: 1)
        current = .allocate(capacity: 1)
        target.initialize(to: gain)
        current.initialize(to: gain)
    }

    deinit {
        target.deallocate()
        current.deallocate()
    }

    /// An aligned Float store is a single write on every Mac, so the audio thread sees the old or the new value.
    public func setGain(_ gain: Float) { target.pointee = gain }

    public func render(input: UnsafePointer<AudioBufferList>, output: UnsafeMutablePointer<AudioBufferList>) {
        let ins = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        let outs = UnsafeMutableAudioBufferListPointer(output)

        // A device's own microphone comes first; the tap is the last input.
        var source = -1
        var i = ins.count - 1
        while i >= 0 {
            if Int(ins[i].mNumberChannels) == tapChannels { source = i; break }
            i -= 1
        }

        let from = current.pointee
        let to = target.pointee

        for k in 0..<outs.count {
            guard let outData = outs[k].mData else { continue }
            let outSamples = Int(outs[k].mDataByteSize) / MemoryLayout<Float>.size
            // The tap covers the device's first stream only. Anything else gets silence from us.
            guard k == 0, source >= 0, let inData = ins[source].mData else {
                memset(outData, 0, Int(outs[k].mDataByteSize))
                continue
            }
            let o = outData.assumingMemoryBound(to: Float.self)
            let s = inData.assumingMemoryBound(to: Float.self)
            let outChannels = max(1, Int(outs[k].mNumberChannels))
            let inChannels = max(1, Int(ins[source].mNumberChannels))
            let inSamples = Int(ins[source].mDataByteSize) / MemoryLayout<Float>.size
            let frames = min(outSamples / outChannels, inSamples / inChannels)

            // Slide to the new level across this buffer, so a key press never clicks.
            let slope = frames > 0 ? (to - from) / Float(frames) : 0
            for f in 0..<frames {
                let g = from + slope * Float(f + 1)
                for c in 0..<outChannels {
                    o[f * outChannels + c] = c < inChannels ? s[f * inChannels + c] * g : 0
                }
            }
            let written = frames * outChannels
            if written < outSamples { memset(o + written, 0, (outSamples - written) * MemoryLayout<Float>.size) }
        }
        current.pointee = to
    }
}
