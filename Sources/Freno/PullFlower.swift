import SwiftUI

/// Where a flower is while the hand has it.
@MainActor private final class Grip: ObservableObject {
    @Published var offset = CGSize.zero
    /// It came off its stem.
    @Published var free = false
    var held = false
}

/// What pulling does.
struct Pulling {
    /// A flower is being held, or was let go.
    let hold: (Bool) -> Void
    let pick: (Int) -> Void
    /// The one being pulled with the space bar.
    let lifted: Int?
}

/// One painted flower, or its bud. In the pause it can be pulled out: it resists, and then comes with the hand.
struct PullFlower: View {
    let place: Int
    let light: String
    let side: CGFloat
    /// Open, or closed for today.
    let open: Bool
    /// Pulled out: only its stem is left.
    var gone = false
    var pulling: Pulling?
    /// How far it has to go to come off.
    static let reach: CGFloat = 64
    /// Seconds of holding the space bar.
    @StateObject private var grip = Grip()
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let lifted = pulling?.lifted == place && !still
        ZStack {
            if let bud = Garden.piece("flor-capullo-\(light)") { Painting(image: bud).scaleEffect(1.15).opacity(open ? 0 : 1) }
            if let flower = Garden.piece("flor-\(Garden.Bed.kinds[place])-\(light == "noche" ? "tarde" : light)") {
                Painting(image: flower)
                    .scaleEffect(open && (!gone || grip.free) ? grip.free ? 1.08 : 1 : still ? 1 : 0.45)
                    .opacity(open && (!gone || grip.free) ? 1 : 0)
                    .rotationEffect(.degrees(still ? 0 : max(-14, min(14, grip.offset.width / 6))))
                    .offset(grip.offset)
                    .offset(y: lifted ? -side * 0.22 : 0)
                    .animation(lifted ? .easeIn(duration: AppModel.hold) : .easeOut(duration: 0.18), value: lifted)
                    .animation(.easeOut(duration: 0.18), value: open)
                    .animation(.easeOut(duration: 0.18), value: gone)
            }
        }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
        .overlay { if let pulling, open { handle(pulling) } }
        .zIndex(grip.offset == .zero ? 0 : 1)
    }

    private func handle(_ pulling: Pulling) -> some View {
        Circle().fill(.clear).frame(width: side * 0.68, height: side * 0.68).contentShape(Circle())
            .pointerStyle(gone ? .default : .grabIdle)
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global).onChanged { move($0.translation, pulling) }.onEnded { _ in drop(pulling) })
            .spot(100 + place)
            .accessibilityElement()
            .accessibilityHidden(gone)
            .accessibilityLabel(t("Flor \(place + 1)", "Flower \(place + 1)"))
            .accessibilityHint(t("La saca del jardín", "Pulls it out of the garden"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { pulling.pick(place) }
    }

    private func move(_ by: CGSize, _ pulling: Pulling) {
        if !grip.held {
            guard !gone else { return }
            grip.held = true
            pulling.hold(true)
        }
        if !grip.free, hypot(by.width, by.height) >= Self.reach {
            withAnimation(still ? nil : .spring(duration: 0.2, bounce: 0.3)) { (grip.free, grip.offset) = (true, by) }
            pulling.pick(place)
        } else {
            grip.offset = grip.free ? by : CGSize(width: by.width * 0.4, height: by.height * 0.4)
        }
    }

    private func drop(_ pulling: Pulling) {
        guard grip.held else { return }
        grip.held = false
        pulling.hold(false)
        if grip.free {
            withAnimation(.easeOut(duration: 0.15)) { grip.free = false }
            // back on its stem once it can't be seen
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [grip] in if !grip.held { grip.offset = .zero } }
        } else {
            // a plain click lifts it a little: it can be pulled
            if !still, hypot(grip.offset.width, grip.offset.height) < 2 { withAnimation(.easeOut(duration: 0.09)) { grip.offset = CGSize(width: 0, height: -16) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { [grip, still] in
                if !grip.held, !grip.free { withAnimation(still ? nil : .spring(duration: 0.3, bounce: 0.45)) { grip.offset = .zero } }
            }
        }
    }
}

/// The garden as two rows, for a window too small for the painting.
struct SmallBed: View {
    let bed: [Int], picks: [Int]
    let light: String
    let pulling: Pulling
    var body: some View {
        VStack(spacing: 0) {
            ForEach([0, 5], id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(row..<row + 5, id: \.self) { i in PullFlower(place: i, light: light, side: 54, open: bed.contains(i), gone: picks.contains(i), pulling: pulling) }
                }
            }
        }
        .zIndex(1)
    }
}

/// What a visit costs: a place for each flower, filled as they come out.
struct Slots: View {
    let cost: Int, picks: [Int]
    let light: String
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let side = min(44, 320 / CGFloat(max(1, cost)))
        HStack(spacing: 0) {
            ForEach(0..<cost, id: \.self) { i in
                ZStack {
                    Circle().strokeBorder(.white.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])).padding(side * 0.12)
                    if i < picks.count, let image = Garden.piece("flor-\(Garden.Bed.kinds[picks[i]])-\(light == "noche" ? "tarde" : light)") {
                        Painting(image: image).scaleEffect(1.25).transition(still ? .opacity : .scale(scale: 0.4).combined(with: .opacity))
                    }
                }
                .frame(width: side, height: side)
            }
        }
        .animation(still ? .easeOut(duration: 0.15) : .spring(duration: 0.28, bounce: 0.4), value: picks)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t("\(picks.count) de \(cost) flores", "\(picks.count) of \(cost) flowers"))
    }
}

#if DEBUG
/// Marks where something is, so a test can click it.
struct Spot: NSViewRepresentable {
    final class Mark: NSView { var answer = 0 }
    let answer: Int
    func makeNSView(context: Context) -> Mark { Mark() }
    func updateNSView(_ view: Mark, context: Context) { view.answer = answer }
}
#endif

extension View {
    func spot(_ n: Int) -> some View {
        #if DEBUG
        background(Spot(answer: n))
        #else
        self
        #endif
    }
}
