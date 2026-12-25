import Cocoa
import KnobKeysCore

// `KnobKeys --list` shows what the app would do with each output. Handy for bug reports.
if CommandLine.arguments.contains("--list") {
    let current = AudioSystem.currentOutput()
    let all = AudioSystem.outputs()
    let controlled = outputsToControl(current: current, all: all).map(\.uid)
    for device in all {
        let who = device.hasVolumeControl ? "macOS controls it" : device.needsHelp ? "no volume control" : "not supported (aggregate)"
        let marks = (device.uid == current?.uid ? "  [current output]" : "") + (controlled.contains(device.uid) ? "  [KnobKeys takes this one]" : "")
        print("\(device.name): \(who)\(marks)")
    }
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
