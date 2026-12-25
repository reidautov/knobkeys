import Cocoa
import KnobKeysCore
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let controller = VolumeController()
    private let keys = MediaKeys()
    private let bar = VolumeBar()
    private var item: NSStatusItem!

    private let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let sliderItem = NSMenuItem()
    private let slider = NSSlider(value: 1, minValue: 0, maxValue: 1, target: nil, action: nil)
    private let muteItem = NSMenuItem(title: "Mute", action: #selector(toggleMute), keyEquivalent: "")
    private let audioItem = NSMenuItem(title: "Allow System Audio Recording…", action: #selector(openAudioSettings), keyEquivalent: "")
    private let keysItem = NSMenuItem(title: "Allow Accessibility for the volume keys…", action: #selector(openKeySettings), keyEquivalent: "")
    private let enabledItem = NSMenuItem(title: "Control outputs that have no volume", action: #selector(toggleEnabled), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Open at login", action: #selector(toggleLogin), keyEquivalent: "")
    private let quitItem = NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

    func applicationDidFinishLaunching(_ note: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.menu = buildMenu()

        controller.onChange = { [weak self] in self?.update() }
        keys.wants = { [weak self] in self?.controller.isActive ?? false }
        keys.pressed = { [weak self] key, fine in self?.press(key, fine) }

        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        waitForKeys()
        controller.start()
        update()
    }

    func applicationWillTerminate(_ note: Notification) { controller.stop() }

    /// Keeps trying until Accessibility is allowed, so no restart is needed.
    private func waitForKeys() {
        if keys.start() { update(); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.waitForKeys() }
    }

    private func press(_ key: MediaKeys.Key, _ fine: Bool) {
        switch key {
        case .up: controller.press(up: true, fine: fine)
        case .down: controller.press(up: false, fine: fine)
        case .mute: controller.toggleMute()
        }
        bar.show(controller.volume.effective)
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusLine.isEnabled = false
        let holder = NSView(frame: NSRect(x: 0, y: 0, width: 260, height: 30))
        slider.frame = NSRect(x: 14, y: 4, width: 232, height: 22)
        slider.target = self
        slider.action = #selector(slide)
        slider.setAccessibilityLabel("Volume")
        holder.addSubview(slider)
        sliderItem.view = holder
        for entry in [muteItem, audioItem, keysItem, enabledItem, loginItem] { entry.target = self }
        for entry in [statusLine, sliderItem, muteItem, audioItem, keysItem, .separator(), enabledItem, loginItem, .separator(), quitItem] {
            menu.addItem(entry)
        }
        return menu
    }

    // Picks up a permission that was just allowed in System Settings.
    func menuWillOpen(_ menu: NSMenu) { controller.refresh(); update() }

    private func update() {
        let active = controller.isActive
        let level = controller.volume.effective
        switch controller.state {
        case .off: statusLine.title = "Off"
        case .notNeeded(let name): statusLine.title = "\(name): macOS already controls this one"
        case .needsPermission(let name): statusLine.title = "\(name): needs permission"
        case .failed(let name): statusLine.title = "\(name): couldn't take over the volume"
        case .active(let name): statusLine.title = "\(name): \(Int((level * 100).rounded()))%"
        }
        sliderItem.isHidden = !active
        muteItem.isHidden = !active
        muteItem.state = controller.volume.muted ? .on : .off
        slider.doubleValue = level
        if case .needsPermission = controller.state { audioItem.isHidden = false } else { audioItem.isHidden = true }
        keysItem.isHidden = keys.port != nil
        enabledItem.state = controller.enabled ? .on : .off
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        quitItem.title = active ? "Quit (sound goes back to full volume)" : "Quit"
        let symbol = active ? VolumeBar.symbol(for: level) : controller.state.isTrouble ? "speaker.badge.exclamationmark" : "speaker"
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "KnobKeys")
        image?.isTemplate = true
        item.button?.image = image
    }

    @objc private func slide() { controller.set(slider.doubleValue) }
    @objc private func toggleMute() { controller.toggleMute() }
    @objc private func toggleEnabled() { controller.enabled.toggle(); update() }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch {
            NSAlert(error: error).runModal()
        }
        update()
    }

    @objc private func openAudioSettings() { open("Privacy_ScreenCapture") }
    @objc private func openKeySettings() { open("Privacy_Accessibility") }

    private func open(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") { NSWorkspace.shared.open(url) }
    }
}

private extension VolumeController.State {
    var isTrouble: Bool {
        switch self {
        case .needsPermission, .failed: return true
        default: return false
        }
    }
}
