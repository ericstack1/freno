import FrenoCore
import SwiftUI

/// What covers a limited page: a garden, and what going in costs, to be pulled out of it by hand.
struct ShieldView: View {
    @ObservedObject var model: AppModel
    var body: some View { ShieldScreen(model: model, shown: ShieldScreen.Shown(model)).equatable() }
}

/// Drawn again only when something you can see changes: the model ticks ten times a second.
private struct ShieldScreen: View, @MainActor Equatable {
    struct Shown: Equatable {
        let rule: Rule?, browser: Browser?, reason: String, note: String?
        let flowers: Int, bed: [Int], picks: [Int], cost: Int, source: Source, blink: Bool, holding: Bool, entering: Bool, english: Bool
        let visit: Int, timeIsUp: Bool, leaving: Bool, pulling: Bool, lifted: Int?, dress: Dress, faces: Int

        @MainActor init(_ model: AppModel) {
            rule = model.shieldRule
            browser = model.shieldBrowser
            reason = model.shieldReason
            holding = model.isHolding
            english = Language.english
            entering = model.isEntering
            note = model.shieldNote
            leaving = model.isLeaving
            dress = model.dress
            visit = rule.map { model.engine.nextVisit($0.id) } ?? 1
            timeIsUp = model.timeIsUp
            pulling = model.isPulling
            lifted = model.lifted
            faces = model.faces
            flowers = model.flowers(rule)
            bed = rule.map { model.engine.bed($0, model.now) } ?? []
            picks = model.picks
            cost = rule.map { model.engine.cost($0) } ?? 0
            source = rule.map { model.engine.source($0) } ?? .today
            blink = model.blinks
        }
    }

    let model: AppModel
    let shown: Shown
    @Environment(\.accessibilityReduceMotion) private var still
    static func == (a: Self, b: Self) -> Bool { b.shown.entering || a.shown == b.shown }

    /// The ones you keep by leaving: what the visit would have cost.
    private var kept: [Int] { shown.source == .today ? Array(shown.bed.suffix(shown.cost)) : [] }

    @ViewBuilder private func flight(_ size: CGSize, to today: CGPoint) -> some View {
        let layout = PauseLayout(size)
        if !still, !kept.isEmpty, let scale = layout.at(.zero, in: size)?.scale {
            Flight(kept: kept, light: Garden.light(shown.flowers), side: Garden.Bed.square(.pausa) * scale, from: { layout.at(Garden.Bed.place($0, .pausa), in: size)!.point }, to: today)
        }
    }

    private var pulling: Pulling? {
        shown.leaving ? nil : Pulling(hold: { [model] in model.pull($0) }, pick: { [model] in model.pluck($0) }, lifted: shown.lifted)
    }

    private var garden: GardenView {
        GardenView(scene: .pausa, flowers: shown.flowers, look: look, blink: shown.blink && !shown.leaving, bed: shown.bed, picks: shown.picks, pulling: pulling,
                   mood: shown.leaving ? .happy : shown.flowers > 0 && !shown.picks.isEmpty ? .doubtful : nil, dress: shown.dress, onPoke: model.poke)
    }

    var body: some View {
        GeometryReader { g in
            if let rule = model.shieldRule {
                let tight = g.size.height < 620
                Group {
                    switch PauseLayout(g.size) {
                    case .wide(let width, let inset):
                        column(rule, tight: tight).frame(width: width).padding(.leading, inset)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                            .background { garden }
                    case .beside(let garden):
                        let room = g.size.width - garden
                        column(rule, tight: tight).frame(width: min(560, room - 48)).frame(width: room)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                            .background { backdrop(garden, fade: [.leading, .top]) }
                    case .above(let garden):
                        column(rule, tight: false).frame(width: min(400, garden - 40))
                            .frame(maxWidth: .infinity).padding(.bottom, garden * 0.58)
                            .background { backdrop(garden, fade: [.top]) }
                    case .bare:
                        column(rule, tight: tight, bare: true).frame(width: min(400, g.size.width - 40)).frame(maxWidth: .infinity)
                            .background { backdrop(nil, fade: []) }
                    }
                }
                .frame(width: g.size.width, height: g.size.height)
                .overlayPreferenceValue(TodayKey.self) { today in
                    GeometryReader { over in if shown.leaving, let today { flight(g.size, to: over[today]) } }
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 14, bottomTrailingRadius: 14, style: .continuous))
    }

    /// The bird and its flowers standing at the bottom right, melting into a blurred one.
    private func backdrop(_ width: CGFloat?, fade: Edge.Set) -> some View {
        ZStack(alignment: .bottomTrailing) {
            GardenView(scene: .pausa, flowers: shown.flowers, soft: true, side: .leading).overlay(Ink.shade.opacity(0.25))
            if let width {
                garden
                    .frame(width: width, height: width / PauseLayout.ratio)
                    .mask {
                        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: fade.contains(.leading) ? 0.14 : 0)], startPoint: .leading, endPoint: .trailing)
                    }
                    .mask {
                        // Alone at the bottom, only the flowers show; beside, the whole garden does.
                        let top = fade.contains(.leading) ? (0.0, 0.1) : (0.5, 0.56)
                        LinearGradient(stops: [.init(color: .clear, location: top.0), .init(color: .black, location: top.1)], startPoint: .top, endPoint: .bottom)
                    }
            }
        }
    }

    /// The bird looks at you, and down at the flower you are taking.
    private var look: CGSize { shown.pulling || shown.lifted != nil ? CGSize(width: -0.2, height: 1) : CGSize(width: -0.85, height: 0.15) }

    private func column(_ rule: Rule, tight: Bool, bare: Bool = false) -> some View {
        VStack(spacing: 0) {
            ScrollView { choices(rule, tight, bare).padding(.vertical, tight ? 8 : 20) }
                .scrollBounceBehavior(.basedOnSize)
                .defaultScrollAnchor(.center, for: .alignment) // centered when it fits, from the top when it scrolls
            // The way out stays on screen whatever the size of the window.
            Button(t("Salir de Freno", "Quit Freno")) { model.quit() }.buttonStyle(PillButton(height: 34)).padding(.vertical, tight ? 10 : 14)
        }
    }

    private func choices(_ rule: Rule, _ tight: Bool, _ bare: Bool) -> some View {
        VStack(alignment: .leading, spacing: tight ? 10 : 20) {
            if shown.leaving { goodbye(tight) } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text(first).sans(tight ? 14 : 15).foregroundStyle(shown.timeIsUp || shown.visit > 3 || shown.source != .today ? Ink.honey : .white)
                    Logo.text(price, rule, tight ? 25 : 38).serif(tight ? 25 : 38).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
                    Text(hint).sans(tight ? 14 : 15).foregroundStyle(Ink.soft)
                }
                if shown.source == .none {
                    GardenField(placeholder: t("Escribe para qué entras", "Write what you're going in for"), text: Binding(get: { model.shieldReason }, set: { model.shieldReason = $0 }))
                } else if bare, let pulling {
                    SmallBed(bed: shown.bed, picks: shown.picks, light: Garden.light(shown.flowers), pulling: pulling)
                } else if !tight {
                    Slots(cost: shown.cost, picks: shown.picks, light: Garden.light(shown.flowers))
                }
                VStack(spacing: 8) {
                    Button(leave(rule), action: model.leaveHappily).buttonStyle(PillButton(kind: .dark, wide: true))
                    if shown.source == .none { HoldButton(label: way, enabled: model.canEnter, holding: shown.holding, press: model.press, release: model.release, enter: model.enter) }
                }
                .frame(maxWidth: 340)
            }
            if let note = shown.note { Text(note).sans(13).foregroundStyle(Ink.petal) }
        }
        .frame(maxWidth: 460, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func goodbye(_ tight: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            FocusText(t("Buena decisión", "Good choice")).serif(tight ? 36 : 56).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
            Text(shown.flowers == 0 ? t("El jardín vuelve a abrir mañana", "The garden opens again tomorrow")
                 : shown.flowers == 1 ? t("Guardaste tu última flor", "You kept your last flower")
                 : kept.count == 1 ? t("Guardaste 1 flor. Hoy te quedan \(shown.flowers)", "You kept 1 flower. \(shown.flowers) left today")
                 : t("Guardaste \(kept.count) flores. Hoy te quedan \(shown.flowers)", "You kept \(kept.count) flowers. \(shown.flowers) left today")).sans(16).foregroundStyle(Ink.soft)
            WeekRow(days: model.engine.week(model.now), landing: true).frame(maxWidth: 330).padding(.leading, -8).padding(.top, tight ? 8 : 18)
        }
    }

    private func leave(_ rule: Rule) -> String { shown.browser == nil ? t("Ocultar \(rule.name)", "Hide \(rule.name)") : shown.source == .today ? shown.cost == 1 ? t("Cerrar y guardarla", "Close tab, keep it") : t("Cerrar y guardarlas", "Close tab, keep them") : t("Cerrar pestaña", "Close tab") }

    /// Which visit it would be, or that the last one is over.
    private var first: String {
        if shown.source != .today { return t("El jardín ya cerró por hoy", "The garden is closed for today") }
        if shown.timeIsUp { return shown.flowers == 1 ? t("Se acabó el tiempo. Te queda 1 flor", "Time's up. 1 flower left") : t("Se acabó el tiempo. Te quedan \(shown.flowers) flores", "Time's up. \(shown.flowers) flowers left") }
        return shown.visit == 1 ? t("Sería tu primera entrada hoy", "This would be your first visit today") : t("Sería tu entrada número \(shown.visit) hoy", "This would be visit number \(shown.visit) today")
    }

    private var price: String {
        let n = shown.cost, slot = Logo.slot, min = Engine.visit
        switch shown.source {
        case .today: return n == 1 ? t("\(min) min en\u{A0}\(slot) cuestan 1\u{A0}flor", "\(min) min on\u{A0}\(slot) costs 1\u{A0}flower") : t("\(min) min en\u{A0}\(slot) cuestan \(n)\u{A0}flores", "\(min) min on\u{A0}\(slot) costs \(n)\u{A0}flowers")
        case .tomorrow: return n == 1 ? t("Entrar a\u{A0}\(slot) toma 1\u{A0}flor de\u{A0}mañana", "\(min) min on\u{A0}\(slot) takes 1\u{A0}flower from\u{A0}tomorrow") : t("Entrar a\u{A0}\(slot) toma \(n)\u{A0}flores de\u{A0}mañana", "\(min) min on\u{A0}\(slot) takes \(n)\u{A0}flowers from\u{A0}tomorrow")
        case .none: return t("Tampoco quedan flores para\u{A0}mañana", "Tomorrow has no flowers left\u{A0}either")
        }
    }

    private var hint: String {
        let left = shown.cost - shown.picks.count
        if shown.source == .none { return t("Para entrar a pesar de todo, escribe el motivo", "To go in anyway, write the reason") }
        if !shown.picks.isEmpty { return left == 1 ? t("Falta 1", "1 to go") : t("Faltan \(left)", "\(left) to go") }
        return shown.source == .today ? t("Para entrar, jálalas de tu jardín", "To go in, pull them out of your garden")
            : t("Para entrar, jálalas. Mañana abrirá con \(max(0, shown.bed.count - left))", "To go in, pull them out. Tomorrow will open with \(max(0, shown.bed.count - left))")
    }

    private var way: String {
        if !Engine.isValidReason(shown.reason) { return t("Escribe al menos \(Engine.minimumReason) caracteres", "Write at least \(Engine.minimumReason) characters") }
        return t("Mantén para entrar \(Engine.visit) min", "Hold to go in for \(Engine.visit) min")
    }
}

/// Where the garden goes. The flowers are always big; only a window too small for them does without.
enum PauseLayout {
    case wide(column: CGFloat, inset: CGFloat)
    case beside(garden: CGFloat)
    case above(garden: CGFloat)
    case bare

    init(_ size: CGSize) {
        let art = Garden.Scene.pausa.size, k = max(size.width / art.width, size.height / art.height)
        let bed = size.width - (art.width - Garden.Bed.start) * k
        if bed > 440 { self = .wide(column: min(660, bed - 72), inset: min(56, (bed - 400) / 2)) }
        else if size.width >= 620 { self = .beside(garden: min(size.height * Self.ratio, size.width * 0.45)) }
        else if size.height - size.width * 0.66 > 440 { self = .above(garden: size.width) }
        else { self = .bare }
    }
    static var ratio: CGFloat { Garden.Bed.alone / Garden.Scene.pausa.size.height }

    /// Where the sharp garden is, if there is one.
    func garden(in size: CGSize) -> CGRect? {
        switch self {
        case .wide: CGRect(origin: .zero, size: size)
        case .beside(let w), .above(let w): CGRect(x: size.width - w, y: size.height - w / Self.ratio, width: w, height: w / Self.ratio)
        case .bare: nil
        }
    }

    /// A place of the painting inside a window of this size, from the top left.
    func at(_ p: CGPoint, in size: CGSize) -> (point: CGPoint, scale: CGFloat)? {
        guard let garden = garden(in: size) else { return nil }
        let art = Garden.Scene.pausa.size, k = max(garden.width / art.width, garden.height / art.height)
        return (CGPoint(x: garden.maxX - (art.width - p.x) * k, y: garden.midY + (p.y - art.height / 2) * k), k)
    }

    /// Where the bird sits, if it can be seen.
    func perch(in size: CGSize) -> CGRect? {
        if case .above = self { return nil } // only the flowers fit
        let box = Garden.Scene.pausa.bird
        return at(box.origin, in: size).map { CGRect(origin: $0.point, size: CGSize(width: box.width * $0.scale, height: box.height * $0.scale)) }
    }
}

/// Fills up while it is held down. Letting go empties it.
struct HoldButton: View {
    let label: String
    let enabled: Bool
    let holding: Bool
    let press: () -> Void
    let release: () -> Void
    let enter: () -> Void

    var body: some View {
        Text(label).serif(16).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(Ink.dark)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity).frame(height: 44)
            .background {
                Capsule().fill(.white.opacity(enabled ? 0.72 : 0.5))
                    .overlay(alignment: .leading) {
                        Rectangle().fill(Color(red: 1, green: 0.80, blue: 0.24))
                            .scaleEffect(x: holding ? 1 : 0, anchor: .leading)
                            .animation(holding ? .linear(duration: AppModel.hold) : .easeOut(duration: 0.2), value: holding)
                    }
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.85), lineWidth: 1))
            }
            .opacity(enabled ? 1 : 0.55)
            .scaleEffect(holding ? 0.98 : 1)
            .animation(.easeOut(duration: 0.14), value: holding)
            .contentShape(Capsule())
            .spot(200)
            .gesture(DragGesture(minimumDistance: 0).onChanged { _ in press() }.onEnded { _ in release() })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { enter() }
    }
}
