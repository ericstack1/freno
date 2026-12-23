import AppKit
import SwiftUI

/// The glass sheet over a limited page. It is a separate window: the page underneath is never touched.
@MainActor final class Shield {
    private let panel: ShieldPanel
    private let watchdog = Watchdog()
    private var shownAt = Date.distantPast
    private var fading: UUID?

    init(model: AppModel) {
        panel = ShieldPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.title = "Freno"
        let blur = NSVisualEffectView()
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = 14
        blur.layer?.masksToBounds = true
        let host = PauseHost(rootView: ShieldView(model: model))
        host.sizingOptions = []
        host.autoresizingMask = [.width, .height]
        blur.addSubview(host)
        panel.contentView = blur
        panel.onSpace = { [weak model] in $0 ? model?.press() : model?.release() }
        panel.onCommandW = { [weak model] in model?.leaveHappily() }
    }

    func show(at window: CGRect, strip: Bool) {
        move(to: window, strip: strip)
        fading = nil
        panel.ignoresMouseEvents = false
        guard !panel.isVisible else { return panel.alphaValue = 1 }
        shownAt = Date()
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.makeKey() // typing goes to the reason, not blindly into the page
        watchdog.isArmed = true
        fade(to: 1, 0.15)
    }

    var frame: CGRect { panel.frame }

    /// True when the window had moved.
    @discardableResult func move(to window: CGRect, strip: Bool) -> Bool {
        // Leaves the browser's tabs and address bar reachable.
        let top: CGFloat = strip ? min(88, window.height * 0.2) : 0
        var frame = CGRect(x: window.minX, y: window.minY, width: window.width, height: window.height - top)
        // Small windows still get a sheet big enough to read and answer.
        frame = frame.insetBy(dx: min(0, (frame.width - 360) / 2), dy: min(0, (frame.height - 320) / 2))
        guard panel.frame != frame else { return false }
        panel.setFrame(frame, display: true)
        return true
    }

    func hide() {
        fading = nil
        watchdog.isArmed = false
        panel.orderOut(nil)
    }

    /// Fades out over the page, which can already be used. A timer takes it away, whatever happens to the fade.
    func dissolve(then done: @escaping @MainActor () -> Void) {
        let id = UUID()
        fading = id
        panel.ignoresMouseEvents = true
        panel.resignKey()
        fade(to: 0, 0.22)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { [weak self] in
            guard let self, self.fading == id else { return }
            self.hide()
            done()
        }
    }

    /// Once a second. Also finishes a fade that macOS cut short (locked screen), so the panel is never there unseen.
    func beat() {
        watchdog.beat()
        guard fading == nil, panel.isVisible, panel.alphaValue < 1, Date().timeIntervalSince(shownAt) > 0.5 else { return }
        NSAnimationContext.runAnimationGroup { $0.duration = 0; panel.animator().alphaValue = 1 }
        panel.alphaValue = 1
    }

    private func fade(to alpha: CGFloat, _ seconds: Double) {
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return panel.alphaValue = alpha }
        NSAnimationContext.runAnimationGroup {
            $0.duration = seconds
            $0.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
            panel.animator().alphaValue = alpha
        }
    }
}

/// The first click already counts, even right after using the page's address bar.
private final class PauseHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class ShieldPanel: NSPanel {
    var onCommandW: () -> Void = {}
    /// The space bar held down is the same as the button held down.
    var onSpace: (_ down: Bool) -> Void = { _ in }

    /// Only what nothing else on screen wanted, such as a field being written in.
    override func keyDown(with event: NSEvent) {
        if event.charactersIgnoringModifiers == " " { if !event.isARepeat { onSpace(true) } } else { super.keyDown(with: event) }
    }
    override func keyUp(with event: NSEvent) {
        if event.charactersIgnoringModifiers == " " { onSpace(false) } else { super.keyUp(with: event) }
    }

    #if DEBUG // while filming off screen, the keyboard stays with whoever has it
    override var canBecomeKey: Bool { ProcessInfo.processInfo.environment["FRENO_FILM"] == nil }
    #else
    override var canBecomeKey: Bool { true }
    #endif
    override var canBecomeMain: Bool { false }

    /// There is no menu bar behind this panel, so the usual text shortcuts are handled here.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock) == .command,
           let key = event.charactersIgnoringModifiers?.lowercased() {
            if key == "w" { onCommandW(); return true }
            if let action = TextShortcuts.action(key) { return NSApp.sendAction(action, to: nil, from: self) }
        }
        return super.performKeyEquivalent(with: event)
    }
}

enum TextShortcuts {
    static func action(_ key: String) -> Selector? {
        switch key {
        case "a": #selector(NSText.selectAll(_:))
        case "c": #selector(NSText.copy(_:))
        case "v": #selector(NSText.paste(_:))
        case "x": #selector(NSText.cut(_:))
        default: nil
        }
    }
}

/// If the app ever freezes with the pause on screen, it ends itself so nothing stays covered.
final class Watchdog: @unchecked Sendable {
    private let lock = NSLock()
    private var armed = false
    private var last = ProcessInfo.processInfo.systemUptime

    init() {
        let thread = Thread { [weak self] in
            while let self {
                Thread.sleep(forTimeInterval: 1)
                if self.isStuck { _exit(1) }
            }
        }
        thread.name = "freno.watchdog"
        thread.start()
    }
    private var isStuck: Bool { lock.withLock { armed && ProcessInfo.processInfo.systemUptime - last > 8 } }
    var isArmed: Bool {
        get { lock.withLock { armed } }
        set { lock.withLock { armed = newValue; last = ProcessInfo.processInfo.systemUptime } }
    }
    func beat() { lock.withLock { last = ProcessInfo.processInfo.systemUptime } }
}
