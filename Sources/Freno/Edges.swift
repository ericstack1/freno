import AppKit

/// A burst of garden over the edges of the page, to say "you are in". It fills, and leaves on its own.
/// A window of its own that lets every click through. The page is never touched.
@MainActor final class Edges {
    /// One painted piece, and the direction it comes from.
    private struct Piece {
        let name: String, size: CGSize, from: CGVector
        /// How far in it leans while the button is held.
        let lean: Double
        /// Its turn in the burst, in seconds.
        let turn: Double
        /// For the two halves of the bottom: where it starts, as a share of the width.
        var place: Double?
    }
    private static let pieces = [
        Piece(name: "borde-arriba1", size: CGSize(width: 420, height: 190), from: CGVector(dx: -0.2, dy: 1), lean: 0.1, turn: 0.12),
        Piece(name: "borde-arriba2", size: CGSize(width: 420, height: 190), from: CGVector(dx: 0.2, dy: 1), lean: 0.1, turn: 0.15),
        Piece(name: "borde-izq", size: CGSize(width: 300, height: 760), from: CGVector(dx: -1, dy: 0), lean: 0.3, turn: 0.05),
        Piece(name: "borde-der", size: CGSize(width: 300, height: 760), from: CGVector(dx: 1, dy: 0), lean: 0.3, turn: 0.08),
        Piece(name: "borde-abajo", size: CGSize(width: 900, height: 200), from: CGVector(dx: 0, dy: -1), lean: 0.3, turn: 0.02, place: 0),
        Piece(name: "borde-abajo", size: CGSize(width: 900, height: 200), from: CGVector(dx: 0, dy: -1), lean: 0.3, turn: 0.04, place: 0.5),
        Piece(name: "borde-esquina1", size: CGSize(width: 480, height: 380), from: CGVector(dx: -0.7, dy: -0.7), lean: 0.55, turn: 0),
        Piece(name: "borde-esquina2", size: CGSize(width: 480, height: 380), from: CGVector(dx: 0.7, dy: -0.7), lean: 0.5, turn: 0.03),
    ]
    /// Fill, stay, leave.
    static let fill = 0.26, stay = 0.08, leave = 0.26
    /// Entering is only acknowledged. The moment worth watching is leaving.
    private static let spread = 0.5
    private static let out = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1), away = CAMediaTimingFunction(controlPoints: 0.6, 0, 0.9, 0.4)

    let panel: NSPanel
    private let watchdog = Watchdog()
    private let canvas = CALayer()
    private var layers: [CALayer] = []
    /// Each new movement cancels the end of the one before.
    private var turn = 0

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.ignoresMouseEvents = true
        panel.title = "Freno, flores"
        panel.setAccessibilityElement(false)
        let view = NSView()
        view.layer = canvas
        view.wantsLayer = true
        canvas.masksToBounds = true
        canvas.cornerRadius = 12
        canvas.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        panel.contentView = view
    }

    var isShown: Bool { panel.isVisible }
    private var calm: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    func lean(at window: CGRect, strip: Bool, seconds: Double) {
        appear(at: window, strip: strip)
        turn += 1
        if !calm { slide(seconds, CAMediaTimingFunction(name: .easeOut)) { $0.lean } }
    }

    func retreat(then done: @escaping @MainActor () -> Void) {
        slide(0.22, Self.out) { _ in 0 }
        finish(after: 0.24, done)
    }

    func burst(at window: CGRect, strip: Bool, then done: @escaping @MainActor () -> Void) {
        appear(at: window, strip: strip)
        turn += 1
        let mine = turn
        let whole = Self.fill + 0.15 * Self.spread + Self.stay
        if calm { // no movement: it only appears and fades
            slide(0, Self.out) { _ in 1 }
            panel.alphaValue = 0
            fade(1, 0.2)
        } else {
            slide(Self.fill, Self.out, staggered: true) { _ in 1 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + whole) { [weak self] in
            guard let self, self.turn == mine else { return }
            if !self.calm { self.slide(Self.leave - 0.08, Self.away, staggered: true) { _ in 0 } }
            self.fade(0, Self.leave + 0.05)
            self.finish(after: Self.leave + 0.1, done)
        }
    }

    /// True when the window had moved.
    @discardableResult func move(to window: CGRect, strip: Bool) -> Bool {
        let top: CGFloat = strip ? min(88, window.height * 0.2) : 0
        let frame = CGRect(x: window.minX, y: window.minY, width: window.width, height: window.height - top)
        guard panel.frame != frame else { return false }
        panel.setFrame(frame, display: true)
        return true
    }

    func hide() {
        turn += 1
        watchdog.isArmed = false
        panel.orderOut(nil)
    }

    func beat() { watchdog.beat() }

    private func appear(at window: CGRect, strip: Bool) {
        let resized = move(to: window, strip: strip)
        if layers.isEmpty {
            layers = Self.pieces.map { piece in
                let layer = CALayer()
                layer.contents = Garden.piece(piece.name)
                layer.anchorPoint = .zero
                layer.minificationFilter = .trilinear
                canvas.addSublayer(layer)
                return layer
            }
        }
        guard !panel.isVisible else { if resized { slide(0, Self.out) { $0.lean } }; return }
        slide(0, Self.out) { _ in 0 }
        panel.alphaValue = 1
        watchdog.isArmed = true
        panel.orderFrontRegardless()
        CATransaction.flush() // so the plants start from outside
    }

    /// A timer ends it, not the animation: macOS can stop animations, and nothing may stay on screen.
    private func finish(after seconds: Double, _ done: @escaping @MainActor () -> Void) {
        turn += 1
        let mine = turn
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self, self.turn == mine else { return }
            self.hide()
            done()
        }
    }

    private func fade(_ alpha: CGFloat, _ seconds: Double) {
        NSAnimationContext.runAnimationGroup {
            $0.duration = seconds
            $0.timingFunction = CAMediaTimingFunction(name: alpha == 0 ? .easeIn : .easeOut)
            panel.animator().alphaValue = alpha
        }
    }

    /// Moves every piece from wherever it is on screen right now, so a change of mind never jumps.
    private func slide(_ seconds: Double, _ curve: CAMediaTimingFunction, staggered: Bool = false, to amount: (Piece) -> Double) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (piece, layer) in zip(Self.pieces, layers) {
            let now = layer.presentation()?.position ?? layer.position
            let frame = Self.frame(piece, in: panel.frame.size, amount: amount(piece))
            layer.removeAnimation(forKey: "slide")
            layer.bounds = CGRect(origin: .zero, size: frame.size)
            layer.position = frame.origin
            guard seconds > 0 else { continue }
            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = now
            move.toValue = frame.origin
            move.duration = seconds
            move.timingFunction = curve
            move.fillMode = .backwards
            if staggered { move.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + piece.turn * Self.spread }
            layer.add(move, forKey: "slide")
        }
        CATransaction.commit()
    }

    /// 0 is outside, 1 is all the way in.
    private static func frame(_ piece: Piece, in size: CGSize, amount: Double) -> CGRect {
        let k = min(1.1, max(0.4, min(size.width / 1440, size.height / 820)))
        var w = piece.size.width * k, h = piece.size.height * k
        if piece.place != nil { w = size.width / 2; h = w * piece.size.height / piece.size.width }
        if piece.from.dy == 0 {
            h = max(h, size.height); w = h * piece.size.width / piece.size.height
            if w > size.width * 0.24 { w = size.width * 0.24; h = w * piece.size.height / piece.size.width }
        }
        let rest = CGPoint(x: piece.place.map { size.width * $0 } ?? (piece.from.dx < 0 ? 0 : size.width - w), y: piece.from.dy > 0 ? size.height - h : 0)
        return CGRect(x: rest.x + piece.from.dx * w * 1.05 * (1 - amount), y: rest.y + piece.from.dy * h * 1.05 * (1 - amount), width: w, height: h)
    }
}
