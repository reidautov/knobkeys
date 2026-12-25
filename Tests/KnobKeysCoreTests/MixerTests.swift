import CoreAudio
import XCTest
@testable import KnobKeysCore

final class MixerTests: XCTestCase {
    /// Runs one buffer through the mixer. Each input or output is (channels, samples).
    func render(_ mixer: Mixer, inputs: [(Int, [Float])], outputs: [(Int, Int)]) -> [[Float]] {
        func list(_ buffers: [(Int, [Float])]) -> UnsafeMutableAudioBufferListPointer {
            let l = AudioBufferList.allocate(maximumBuffers: max(1, buffers.count))
            l.count = buffers.count
            for (i, b) in buffers.enumerated() {
                let data = UnsafeMutablePointer<Float>.allocate(capacity: max(1, b.1.count))
                data.initialize(repeating: 0, count: max(1, b.1.count))
                for (j, s) in b.1.enumerated() { data[j] = s }
                l[i] = AudioBuffer(mNumberChannels: UInt32(b.0), mDataByteSize: UInt32(b.1.count * 4), mData: data)
            }
            return l
        }
        let i = list(inputs)
        let o = list(outputs.map { ($0.0, [Float](repeating: 99, count: $0.1)) })   // 99 stands for leftover garbage
        mixer.render(input: i.unsafePointer, output: o.unsafeMutablePointer)
        let result = o.map { b in Array(UnsafeBufferPointer(start: b.mData!.assumingMemoryBound(to: Float.self), count: Int(b.mDataByteSize) / 4)) }
        for b in Array(i) + Array(o) { b.mData?.deallocate() }
        free(i.unsafeMutablePointer)
        free(o.unsafeMutablePointer)
        return result
    }

    func testFullVolumeIsUntouched() {
        let sound: [Float] = [0.1, -0.2, 0.3, -0.4]
        XCTAssertEqual(render(Mixer(tapChannels: 2, gain: 1), inputs: [(2, sound)], outputs: [(2, 4)]), [sound])
    }

    func testMuteIsTrueSilence() {
        XCTAssertEqual(render(Mixer(tapChannels: 2, gain: 0), inputs: [(2, [1, -1, 1, -1])], outputs: [(2, 4)]), [[0, 0, 0, 0]])
    }

    func testChangeGlidesAcrossOneBufferThenHolds() {
        let mixer = Mixer(tapChannels: 1, gain: 1)
        mixer.setGain(0)
        let ones = [Float](repeating: 1, count: 4)
        XCTAssertEqual(render(mixer, inputs: [(1, ones)], outputs: [(1, 4)]), [[0.75, 0.5, 0.25, 0]])
        XCTAssertEqual(render(mixer, inputs: [(1, ones)], outputs: [(1, 4)]), [[0, 0, 0, 0]])
    }

    func testTakesTheTapAndNotTheMicrophone() {
        let mic: [Float] = [0.9, 0.9], tap: [Float] = [0.1, 0.2, 0.3, 0.4]
        XCTAssertEqual(render(Mixer(tapChannels: 2, gain: 1), inputs: [(1, mic), (2, tap)], outputs: [(2, 4)]), [tap])
        // Same channel count on both: the tap is still the last one.
        XCTAssertEqual(render(Mixer(tapChannels: 2, gain: 1), inputs: [(2, [9, 9, 9, 9]), (2, tap)], outputs: [(2, 4)]), [tap])
    }

    func testNeverPlaysTheMicrophoneWhenTheTapIsMissing() {
        XCTAssertEqual(render(Mixer(tapChannels: 2, gain: 1), inputs: [(1, [0.9, 0.9])], outputs: [(2, 4)]), [[0, 0, 0, 0]])
        XCTAssertEqual(render(Mixer(tapChannels: 2, gain: 1), inputs: [], outputs: [(2, 4)]), [[0, 0, 0, 0]])
    }

    func testShortInputAndExtraOutputsAreFilledWithSilence() {
        let out = render(Mixer(tapChannels: 2, gain: 1), inputs: [(2, [0.5, 0.5])], outputs: [(2, 6), (2, 4)])
        XCTAssertEqual(out, [[0.5, 0.5, 0, 0, 0, 0], [0, 0, 0, 0]])
    }

    func testSurroundKeepsEveryChannel() {
        let six: [Float] = [0.1, 0.2, 0.3, 0.4, 0.5, 0.6]
        XCTAssertEqual(render(Mixer(tapChannels: 6, gain: 1), inputs: [(2, [9, 9]), (6, six)], outputs: [(6, 6)]), [six])
    }
}
