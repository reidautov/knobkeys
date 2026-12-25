import Cocoa

/// The small bar that shows the level, since macOS shows none for these outputs.
final class VolumeBar {
    private var panel: NSPanel?
    private let icon = NSImageView()
    private let bar = NSProgressIndicator()
    private var hideAt = Date.distantPast

    static func symbol(for level: Double) -> String {
        level <= 0 ? "speaker.slash.fill" : level < 0.34 ? "speaker.wave.1.fill" : level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
    }

    func show(_ level: Double) {
        let panel = self.panel ?? build()
        icon.image = NSImage(systemSymbolName: VolumeBar.symbol(for: level), accessibilityDescription: "Volume")
        bar.doubleValue = level
        if let frame = (NSScreen.main ?? NSScreen.screens.first)?.frame {
            panel.setFrameOrigin(NSPoint(x: frame.midX - panel.frame.width / 2, y: frame.minY + 120))
        }
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        hideAt = Date().addingTimeInterval(1.3)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.35) { [weak self] in
            guard let self, Date() >= self.hideAt else { return }
            NSAnimationContext.runAnimationGroup({
                $0.duration = 0.3
                panel.animator().alphaValue = 0
            }, completionHandler: { if Date() >= self.hideAt { panel.orderOut(nil) } })
        }
    }

    private func build() -> NSPanel {
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 240, height: 56),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let glass = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 240, height: 56))
        glass.material = .hudWindow
        glass.state = .active
        glass.wantsLayer = true
        glass.layer?.cornerRadius = 16
        glass.layer?.masksToBounds = true
        icon.frame = NSRect(x: 16, y: 14, width: 28, height: 28)
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        icon.contentTintColor = .labelColor
        bar.frame = NSRect(x: 56, y: 22, width: 166, height: 12)
        bar.style = .bar
        bar.isIndeterminate = false
        bar.minValue = 0
        bar.maxValue = 1
        glass.addSubview(icon)
        glass.addSubview(bar)
        p.contentView = glass
        panel = p
        return p
    }
}
