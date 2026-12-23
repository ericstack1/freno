import AppKit
import FrenoCore

/// Takes the bird and the flowers between the menu bar and the page, for less than half a second.
/// A window of its own that lets every click through and always goes away by itself.
@MainActor final class Courier {
    struct Parcel {
        let image: CGImage
        /// On screen, from the bottom left.
        let from: CGRect, to: CGRect
        var wait = 0.0
    }
    static let time = 0.42

    let panel: NSPanel
    private let watchdog = Watchdog()
    private var turn = 0
    /// Where the icon is in the menu bar.
    var icon: () -> CGRect? = { nil }

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .popUpMenu // over the menu bar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.ignoresMouseEvents = true
        panel.title = "Freno, vuelo"
        panel.setAccessibilityElement(false)
        let view = NSView()
        view.layer = CALayer()
        view.wantsLayer = true
        panel.contentView = view
    }

    /// The icon, only when it is on the same screen as the page.
    func icon(near page: CGRect) -> CGRect? {
        guard let icon = icon(), icon.width > 0, let screen = NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: icon.midX, y: icon.midY)) }), screen.frame.intersects(page) else { return nil }
        return icon
    }

    /// `done` always runs, also when nothing can fly.
    func send(_ parcels: [Parcel], then done: @escaping @MainActor () -> Void = {}) {
        turn += 1
        let mine = turn
        guard let layer = panel.contentView?.layer, !parcels.isEmpty, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { panel.orderOut(nil); return done() }
        let area = parcels.reduce(CGRect.null) { $0.union($1.from).union($1.to) }.insetBy(dx: -60, dy: -60).integral
        panel.setFrame(area, display: false)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.sublayers = nil
        let now = CACurrentMediaTime()
        for p in parcels {
            let one = CALayer(), a = CGPoint(x: p.from.midX - area.minX, y: p.from.midY - area.minY), b = CGPoint(x: p.to.midX - area.minX, y: p.to.midY - area.minY)
            one.contents = p.image
            one.bounds = CGRect(origin: .zero, size: p.to.size)
            one.position = b
            let path = CGMutablePath()
            path.move(to: a)
            path.addQuadCurve(to: b, control: CGPoint(x: a.x + (b.x - a.x) * 0.12, y: a.y + (b.y - a.y) * 0.75))
            let move = CAKeyframeAnimation(keyPath: "position")
            move.path = path
            let size = CABasicAnimation(keyPath: "bounds.size")
            (size.fromValue, size.toValue) = (NSValue(size: p.from.size), NSValue(size: p.to.size))
            for step in [move, size] {
                step.duration = Self.time
                step.beginTime = now + p.wait
                step.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 0, 0.2, 1)
                step.fillMode = .backwards
            }
            one.add(move, forKey: "move")
            one.add(size, forKey: "size")
            layer.addSublayer(one)
        }
        CATransaction.commit()
        watchdog.isArmed = true
        panel.orderFrontRegardless()
        let end = Self.time + (parcels.map(\.wait).max() ?? 0)
        DispatchQueue.main.asyncAfter(deadline: .now() + end) { [weak self] in
            guard let self, self.turn == mine else { return done() }
            done()
            // one frame later, so what it brought is already there
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { if self.turn == mine { self.hide() } }
        }
    }

    func hide() {
        turn += 1
        watchdog.isArmed = false
        panel.orderOut(nil)
        panel.contentView?.layer?.sublayers = nil
    }

    func beat() { watchdog.beat() }
    var isShown: Bool { panel.isVisible }
}
