import Cocoa

/// Catches the volume keys before macOS does, but only while `wants` says so.
final class MediaKeys {
    enum Key: Int { case up = 0, down = 1, mute = 7 }

    var wants: () -> Bool = { false }
    var pressed: (Key, _ fine: Bool) -> Void = { _, _ in }
    private(set) var port: CFMachPort?

    /// False until the user allows Accessibility.
    func start() -> Bool {
        if port != nil { return true }
        let callback: CGEventTapCallBack = { _, type, event, info in
            let me = Unmanaged<MediaKeys>.fromOpaque(info!).takeUnretainedValue()
            return me.handle(type, event) ? nil : Unmanaged.passUnretained(event)
        }
        port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                 eventsOfInterest: CGEventMask(1 << NSEvent.EventType.systemDefined.rawValue),
                                 callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let port else { return false }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }

    /// True means the event is ours and macOS never sees it.
    func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return false
        }
        guard let ns = NSEvent(cgEvent: event), ns.type == .systemDefined, ns.subtype.rawValue == 8,
              let key = Key(rawValue: (ns.data1 & 0xFFFF_0000) >> 16), wants() else { return false }
        let option = ns.modifierFlags.contains(.option), shift = ns.modifierFlags.contains(.shift)
        if option && !shift { return false }                        // Option + volume opens Sound settings
        if (ns.data1 & 0xFF00) >> 8 == 0xA { pressed(key, option && shift) }   // 0xA is down, 0xB is up
        return true
    }
}
