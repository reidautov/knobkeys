import Foundation

/// macOS's "System Audio Recording" permission. Without it a tap hands over silence, which would
/// look like broken sound, so KnobKeys never starts one until macOS says it is allowed.
///
/// There is no public way to ask, so this looks up the two private TCC functions at run time.
/// If a future macOS drops them, the answer is `.unknown` and KnobKeys leaves the sound alone.
public enum AudioPermission {
    case granted, denied, notAsked, unknown

    private typealias Preflight = @convention(c) (CFString, CFDictionary?) -> Int
    private typealias Request = @convention(c) (CFString, CFDictionary?, @escaping @convention(block) (Bool) -> Void) -> Void

    private static let service = "kTCCServiceAudioCapture" as CFString
    private static let library = dlopen("/System/Library/PrivateFrameworks/TCC.framework/Versions/A/TCC", RTLD_NOW)

    public static var current: AudioPermission {
        guard let library, let symbol = dlsym(library, "TCCAccessPreflight") else { return .unknown }
        switch unsafeBitCast(symbol, to: Preflight.self)(service, nil) {
        case 0: return .granted
        case 1: return .denied
        case 2: return .notAsked
        default: return .unknown
        }
    }

    /// Shows macOS's own prompt. `done` runs on the main thread.
    public static func request(_ done: @escaping () -> Void) {
        guard let library, let symbol = dlsym(library, "TCCAccessRequest") else { return }
        unsafeBitCast(symbol, to: Request.self)(service, nil) { _ in DispatchQueue.main.async(execute: done) }
    }
}
