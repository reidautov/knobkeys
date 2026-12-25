import XCTest
@testable import KnobKeysCore

final class VolumeTests: XCTestCase {
    func testSixteenStepsFromTopToSilence() {
        var v = Volume()
        for _ in 0..<16 { XCTAssertGreaterThan(v.level, 0); v.press(up: false) }
        XCTAssertEqual(v.level, 0)
        XCTAssertEqual(v.gain, 0)
        v.press(up: false)
        XCTAssertEqual(v.level, 0)
        for _ in 0..<20 { v.press(up: true) }
        XCTAssertEqual(v.level, 1)
        XCTAssertEqual(v.gain, 1)
    }

    func testFineStepIsAQuarter() {
        var v = Volume(level: 0.5)
        for _ in 0..<4 { v.press(up: true, fine: true) }
        XCTAssertEqual(v.level, 0.5 + Volume.step, accuracy: 1e-9)
    }

    func testKeysSnapBackToWholeStepsAfterTheSlider() {
        var v = Volume(level: 0.51)
        v.press(up: true)
        XCTAssertEqual(v.level, 0.5625, accuracy: 1e-9)
        v = Volume(level: 0.51)
        v.press(up: false)
        XCTAssertEqual(v.level, 0.5, accuracy: 1e-9)
    }

    func testMuteKeepsTheLevelAndAnyChangeUnmutes() {
        var v = Volume(level: 0.5)
        v.muted = true
        XCTAssertEqual(v.gain, 0)
        XCTAssertEqual(v.level, 0.5)
        v.press(up: true)
        XCTAssertFalse(v.muted)
        v.muted = true
        v.set(0.25)
        XCTAssertEqual(v.effective, 0.25)
    }

    func testNeverAboveFullOrBroken() {
        XCTAssertEqual(Volume(level: 9).gain, 1)
        XCTAssertEqual(Volume(level: -1).gain, 0)
        XCTAssertEqual(Volume(level: .nan).level, 1)
    }
}
