import XCTest
@testable import KnobKeysCore

final class DeviceTests: XCTestCase {
    func device(_ uid: String, volume: Bool = false, aggregate: Bool = false) -> OutputDevice {
        OutputDevice(id: 1, uid: uid, name: uid, hasVolumeControl: volume, isAggregate: aggregate, sampleRate: 48000)
    }

    func testHeadsetWithTwoOutputsIsTakenAsOne() {
        let game = device("AppleUSBAudioEngine:Maker:Headset:3110000:5,4")
        let voice = device("AppleUSBAudioEngine:Maker:Headset:3110000:2")
        let other = device("AppleUSBAudioEngine:Maker:Headset:9990000:2")
        let hdmi = device("04693129-0000-0000-1A17-010380431C78")
        XCTAssertEqual(outputsToControl(current: game, all: [voice, hdmi, game, other]), [voice, game])
        XCTAssertEqual(outputsToControl(current: hdmi, all: [voice, hdmi, game]), [hdmi])
    }

    func testLeavesOutputsAloneThatMacOSControls() {
        let speakers = device("BuiltInSpeakerDevice", volume: true)
        XCTAssertEqual(outputsToControl(current: speakers, all: [speakers, device("x")]), [])
        XCTAssertEqual(outputsToControl(current: nil, all: [speakers]), [])
    }

    func testLeavesAggregatesAlone() {
        let multi = device("multi", aggregate: true)
        XCTAssertEqual(outputsToControl(current: multi, all: [multi]), [])
    }
}
