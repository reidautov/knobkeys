import Foundation

/// A volume level between 0 and 1, stepped the way macOS steps its own.
public struct Volume: Equatable {
    public static let step = 1.0 / 16
    public static let fineStep = 1.0 / 64

    public private(set) var level: Double
    public var muted: Bool

    public init(level: Double = 1, muted: Bool = false) {
        self.level = Volume.clamp(level)
        self.muted = muted
    }

    /// What the user sees and hears right now: 0 while muted.
    public var effective: Double { muted ? 0 : level }

    /// The number samples are multiplied by. Squared, so each step sounds about the same size.
    public var gain: Float { Float(effective * effective) }

    public mutating func set(_ value: Double) {
        level = Volume.clamp(value)
        muted = false
    }

    /// One press of volume up or down. Lands on whole steps even after the slider left it between two.
    public mutating func press(up: Bool, fine: Bool = false) {
        let size = fine ? Volume.fineStep : Volume.step
        let position = level / size
        let slack = 1e-6
        let next = up ? (position + slack).rounded(.down) + 1 : (position - slack).rounded(.up) - 1
        set(next * size)
    }

    private static func clamp(_ v: Double) -> Double { v.isFinite ? min(1, max(0, v)) : 1 }
}
