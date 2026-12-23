import FrenoCore
import SwiftUI

/// Turns on once its view is on screen, so something can arrive.
@MainActor final class Arrival: ObservableObject { @Published var done = false }

/// A title that comes into focus from its first letter to its last. Give it an id, so each new text arrives.
struct FocusText: View {
    let text: String
    @StateObject private var arrival = Arrival()
    @Environment(\.accessibilityReduceMotion) private var still

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .textRenderer(Focus(progress: arrival.done || still ? 1 : 0))
            .opacity(arrival.done || !still ? 1 : 0)
            .animation(still ? .easeOut(duration: 0.2) : .linear(duration: 0.4), value: arrival.done)
            .onAppear { arrival.done = true }
    }

    private struct Focus: TextRenderer {
        var progress: Double
        var animatableData: Double {
            get { progress }
            set { progress = newValue }
        }
        var displayPadding: EdgeInsets { EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8) }

        func draw(layout: Text.Layout, in context: inout GraphicsContext) {
            let glyphs = layout.flatMap { $0 }.flatMap { $0 }
            for (i, glyph) in glyphs.enumerated() {
                let sharp = min(1, max(0, (progress - 0.6 * Double(i) / Double(glyphs.count)) / 0.4))
                var context = context
                if sharp < 1 {
                    context.opacity = sharp
                    context.addFilter(.blur(radius: (1 - sharp) * 7))
                }
                context.draw(glyph)
            }
        }
    }
}

/// Where today's flower is, so the ones you kept can fly to it.
struct TodayKey: PreferenceKey {
    static let defaultValue: Anchor<CGPoint>? = nil
    static func reduce(value: inout Anchor<CGPoint>?, nextValue: () -> Anchor<CGPoint>?) { value = nextValue() ?? value }
}

/// The flowers a visit would have cost, going from the garden to today's place in the week.
struct Flight: View {
    /// Their places in the bed.
    let kept: [Int]
    let light: String
    let side: CGFloat
    let from: (Int) -> CGPoint
    let to: CGPoint
    @StateObject private var arrival = Arrival()
    static let time = 0.42, spread = 0.16

    var body: some View {
        ZStack {
            ForEach(Array(kept.enumerated()), id: \.element) { n, i in
                let start = from(i), wait = Self.spread * Double(n) / Double(kept.count), gone = arrival.done
                if let image = Garden.piece("flor-\(Garden.Bed.kinds[i])-\(light)") {
                    Painting(image: image).frame(width: side, height: side)
                        .scaleEffect(gone ? 36 / side : 1).animation(.easeInOut(duration: Self.time).delay(wait), value: gone)
                        .opacity(gone ? 0 : 1).animation(.easeIn(duration: 0.08).delay(wait + Self.time - 0.06), value: gone)
                        // up first, then across
                        .offset(x: gone ? to.x - start.x : 0).animation(.easeIn(duration: Self.time).delay(wait), value: gone)
                        .offset(y: gone ? to.y - start.y : 0).animation(.easeOut(duration: Self.time).delay(wait), value: gone)
                        .position(start)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { arrival.done = true }
    }
}
