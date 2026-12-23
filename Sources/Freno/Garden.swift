import AppKit
import CoreImage
import CoreText
import FrenoCore
import SwiftUI

/// The painted garden and its files. Ten flowers are the day's budget.
@MainActor enum Garden {
    enum Scene: String {
        case menu, pausa
        /// The size it was painted at, and where the bird's eyes go (see art/jardin.js).
        var size: CGSize { self == .menu ? CGSize(width: 760, height: 1080) : CGSize(width: 1728, height: 1080) }
        var eyes: CGPoint { self == .menu ? CGPoint(x: 468, y: 350) : CGPoint(x: 1328, y: 350) }
        /// The box the loose bird and its hats are painted in.
        var bird: CGRect { CGRect(x: self == .menu ? 82 : 942, y: 132, width: 520, height: 420) }
    }

    /// The ten flowers are painted apart, so they can be pulled out. Same places as in art/jardin.js.
    enum Bed {
        static let start: CGFloat = 840
        /// The bird and the flowers alone, for a window without room for the whole painting.
        static let alone: CGFloat = 928
        static let kinds = ["sol", "tulipan", "marg", "cinco", "abanico", "marg", "cinco", "sol", "abanico", "tulipan"]
        private static let lift: [CGFloat] = [0, -16, 6, -12, 4, 6, -8, 8, -14, 0]
        /// The side of the square a loose flower is painted in.
        static func square(_ scene: Scene) -> CGFloat { scene == .menu ? 200 : 220 }
        static func place(_ i: Int, _ scene: Scene) -> CGPoint {
            if scene == .menu { return CGPoint(x: 92 + CGFloat(i % 5) * 144, y: 650 + CGFloat(i / 5) * 172 + lift[i]) }
            return CGPoint(x: 1240 + (92 + CGFloat(i % 5) * 144 - 380) * 1.12, y: 680 + CGFloat(i / 5) * 184 + lift[i])
        }
    }

    /// The light for a number of flowers.
    static func light(_ flowers: Int) -> String { flowers == 0 ? "noche" : flowers < 4 ? "tarde" : "dia" }

    private static var pieces: [String: CGImage] = [:]
    /// A loose piece on transparent: a flower, or what grows over the edges.
    static func piece(_ name: String) -> CGImage? {
        if let hit = pieces[name] { return hit }
        let image = read(name)
        pieces[name] = image
        return image
    }

    /// The bird or a hat, painted by day and tinted here for the other lights, with the numbers in art/jardin.js.
    static func dressed(_ name: String, _ light: String) -> CGImage? {
        guard light != "dia" else { return piece(name) }
        if let hit = pieces[name + light] { return hit }
        guard let day = piece(name) else { return nil }
        let (mul, add): ([CGFloat], [CGFloat]) = light == "tarde" ? ([1.03, 0.74, 0.62], [18, 0, 14]) : ([0.42, 0.5, 0.72], [2, 6, 34])
        let whole = CIImage(cgImage: day, options: [.colorSpace: NSNull()])
        let tinted = whole.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: mul[0], y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0, y: mul[1], z: 0, w: 0), "inputBVector": CIVector(x: 0, y: 0, z: mul[2], w: 0),
            "inputBiasVector": CIVector(x: add[0] / 255, y: add[1] / 255, z: add[2] / 255, w: 0),
        ])
        let image = CIContext(options: [.workingColorSpace: NSNull()]).createCGImage(tinted, from: whole.extent, format: .RGBA8, colorSpace: day.colorSpace)
        pieces[name + light] = image
        return image
    }

    /// A hat without the empty space around it, for the store.
    static func hat(_ hat: Hat) -> CGImage? {
        if let hit = pieces["solo-\(hat)"] { return hit }
        let image = piece("gorro-\(hat.rawValue)")?.cropping(to: CGRect(x: 484, y: 40, width: 532, height: 400))
        pieces["solo-\(hat)"] = image
        return image
    }

    private static func read(_ name: String) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(resources.appendingPathComponent("Jardin/\(name).heic") as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }

    private struct Key: Hashable { let scene: Scene, soft: Bool }
    private static var loaded: [Key: (name: String, image: CGImage)] = [:]

    /// The painting, or a blurred copy to write over. Kept until the light changes.
    static func image(_ scene: Scene, _ flowers: Int, soft: Bool) -> CGImage? {
        let key = Key(scene: scene, soft: soft)
        let name = "\(scene.rawValue)-\(light(flowers))"
        if let hit = loaded[key], hit.name == name { return hit.image }
        guard var image = read(name) else { return nil }
        if soft {
            let sharp = CIImage(cgImage: image)
            let blurred = sharp.clampedToExtent().applyingGaussianBlur(sigma: scene == .menu ? 52 : 26)
            image = CIContext().createCGImage(blurred, from: sharp.extent) ?? image
        }
        loaded[key] = (name, image)
        return image
    }

    static func registerFont() {
        for file in ["GeistSerif-Regular.woff2", "Geist-Regular.ttf"] {
            CTFontManagerRegisterFontsForURL(resources.appendingPathComponent("Fuentes/\(file)") as CFURL, .process, nil)
        }
    }

    private static let resources: URL = {
        let packed = Bundle.main.resourceURL ?? Bundle.main.bundleURL
        #if DEBUG // run straight from the build folder
        if !FileManager.default.fileExists(atPath: packed.appendingPathComponent("Jardin").path) {
            return URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
        }
        #endif
        return packed
    }()

    /// The bird on its own, for its trip to the page.
    static func bird(_ dress: Dress, _ light: String) -> CGImage? {
        let k: CGFloat = 1.5, size = CGSize(width: 520 * k, height: 420 * k)
        guard let c = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let body = dressed("pajaro-\(dress.plumage.rawValue)", light) else { return nil }
        c.interpolationQuality = .high
        c.draw(body, in: CGRect(origin: .zero, size: size))
        for x: CGFloat in [354, 418] { // the same eyes, looking ahead
            func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: CGColor) {
                c.setFillColor(color)
                c.fillEllipse(in: CGRect(x: (x - r) * k, y: size.height - (y + r) * k, width: 2 * r * k, height: 2 * r * k))
            }
            circle(x, 218, 30, .white)
            circle(x + 5, 212, 18.6, .black)
        }
        if let hat = dress.hat, let image = dressed("gorro-\(hat.rawValue)", light) { c.draw(image, in: CGRect(origin: .zero, size: size)) }
        return c.makeImage()
    }

    /// The menu bar flower during a visit: five petals, five minutes. `fall` takes the last one down, from 0 to 1.
    static func visitIcon(_ petals: Int, fall: Double? = nil) -> NSImage {
        let image = NSImage(size: CGSize(width: 18, height: 18), flipped: false) { rect in
            func petal(_ i: Int, _ alpha: Double, down: CGFloat = 0, turn: CGFloat = 0) {
                let place = NSAffineTransform()
                place.translateX(by: rect.midX + down * 0.35, yBy: rect.midY - down)
                place.rotate(byDegrees: -CGFloat(i) * 72 - turn)
                NSColor.black.withAlphaComponent(alpha).setFill()
                let shape = NSBezierPath(ovalIn: CGRect(x: -2.5, y: 1.9, width: 5, height: 6.7))
                shape.transform(using: place as AffineTransform)
                shape.fill()
            }
            for i in 0..<5 { petal(i, i < petals ? 1 : 0.22) }
            if let fall { petal(petals, 1 - fall, down: fall * 9, turn: fall * 60) }
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            NSBezierPath(ovalIn: CGRect(x: rect.midX - 2.6, y: rect.midY - 2.6, width: 5.2, height: 5.2)).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            NSColor.black.setFill()
            NSBezierPath(ovalIn: CGRect(x: rect.midX - 1.7, y: rect.midY - 1.7, width: 3.4, height: 3.4)).fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    /// The menu bar flower: solid petals are what is left.
    static func flowerIcon(_ petals: Int) -> NSImage {
        let image = NSImage(size: CGSize(width: 18, height: 18), flipped: false) { rect in
            for i in 0..<10 {
                let turn = NSAffineTransform()
                turn.translateX(by: rect.midX, yBy: rect.midY)
                turn.rotate(byDegrees: -CGFloat(i) * 36)
                NSColor.black.withAlphaComponent(i < petals ? 1 : 0.28).setFill()
                let petal = NSBezierPath(ovalIn: CGRect(x: -1.35, y: 3.1, width: 2.7, height: 5.5))
                petal.transform(using: turn as AffineTransform)
                petal.fill()
            }
            NSColor.black.setFill()
            NSBezierPath(ovalIn: CGRect(x: rect.midX - 1.9, y: rect.midY - 1.9, width: 3.8, height: 3.8)).fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}

enum Ink {
    static let white = Color.white
    static let soft = Color.white.opacity(0.84)
    static let dark = Color(red: 0.08, green: 0.08, blue: 0.06)
    static let shade = Color(red: 0.02, green: 0.13, blue: 0.09)
    static let honey = Color(red: 1, green: 0.88, blue: 0.55)
    static let petal = Color(red: 1, green: 0.80, blue: 0.72)
}

extension View {
    func serif(_ size: CGFloat) -> some View { font(.custom("GeistSerif-Regular", fixedSize: size)) }

    /// For what supports the main text: states, hints, what is typed.
    func sans(_ size: CGFloat) -> some View { font(.custom("Geist-Regular", fixedSize: size)) }

    /// A pane of glass laid over the garden.
    func pane(_ radius: CGFloat = 20) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background {
            shape.fill(.white.opacity(0.11))
                .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.42), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
        }
    }
}

/// A still picture held by the graphics card, so nothing is rescaled when the text or the eyes above it change.
struct Painting: NSViewRepresentable {
    let image: CGImage

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        view.layer?.contentsGravity = .resize
        view.layer?.minificationFilter = .trilinear
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        guard context.coordinator.shown !== image else { return }
        context.coordinator.shown = image
        view.layer?.contents = image
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator { var shown: CGImage? }
}

/// How the bird looks and how it was last touched.
struct Dress: Equatable {
    var plumage = Plumage.naranja
    var hat: Hat?
    /// Each click makes it hop.
    var pokes = 0
    /// For a moment after a click.
    var joy = false
    /// Still flying from the menu bar.
    var away = false
}

/// The bird, loose from the garden: it hops, changes color, and wears a hat.
private struct BirdView: View {
    let scene: Garden.Scene
    let k: CGFloat
    let light: String
    let dress: Dress
    let mood: Eyes.Mood
    let look: CGSize
    let blink: Bool
    let tilt: Double
    let onPoke: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var still

    private struct Hop { var up = 0.0, squash = 1.0 }

    var body: some View {
        let box = scene.bird, size = CGSize(width: box.width * k, height: box.height * k)
        ZStack(alignment: .topLeading) {
            Group {
                if let bird = Garden.dressed("pajaro-\(dress.plumage.rawValue)", light) { Painting(image: bird).id(dress.plumage).transition(.opacity) }
                Eyes(mood: mood, look: look, blink: blink, radius: 30 * k, tilt: tilt).position(x: (scene.eyes.x - box.minX) * k, y: (scene.eyes.y - box.minY) * k)
                if let hat = dress.hat, let image = Garden.dressed("gorro-\(hat.rawValue)", light) {
                    Painting(image: image).id(hat).transition(still ? .opacity : .offset(y: -40 * k).combined(with: .opacity))
                }
            }
            .opacity(dress.away ? 0 : 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            if let onPoke {
                Color.clear.frame(width: 300 * k, height: 250 * k).contentShape(Ellipse())
                    .onTapGesture(perform: onPoke)
                    .accessibilityElement()
                    .accessibilityLabel(t("Pájaro", "Bird"))
                    .accessibilityHint(t("Cambia de color", "Changes color"))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onPoke() }
                    .spot(30)
                    .offset(x: 165 * k, y: 150 * k)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .animation(.easeOut(duration: 0.18), value: dress.plumage)
        .animation(still ? .easeOut(duration: 0.18) : .spring(duration: 0.3, bounce: 0.35), value: dress.hat)
        .keyframeAnimator(initialValue: Hop(), trigger: still ? 0 : dress.pokes) { view, hop in
            view.scaleEffect(x: 2 - hop.squash, y: hop.squash, anchor: UnitPoint(x: 0.6, y: 0.95)).offset(y: -hop.up * k)
        } keyframes: { _ in
            KeyframeTrack(\.up) { CubicKeyframe(0, duration: 0.05); CubicKeyframe(34, duration: 0.13); CubicKeyframe(0, duration: 0.14) }
            KeyframeTrack(\.squash) { CubicKeyframe(0.94, duration: 0.05); CubicKeyframe(1.04, duration: 0.13); CubicKeyframe(0.95, duration: 0.14); SpringKeyframe(1, duration: 0.16, spring: .snappy) }
        }
        .offset(x: box.minX * k, y: box.minY * k)
    }
}

/// The garden, filling its space, with the bird on its branch.
struct GardenView: View {
    let scene: Garden.Scene
    let flowers: Int
    var look = CGSize(width: 0.5, height: -0.6)
    var blink = false
    /// Blurred, for writing over it.
    var soft = false
    /// Which side stays in view when the space is narrower than the picture.
    var side = Alignment.trailing
    /// The places that are open. Nil opens the first ones.
    var bed: [Int]?
    /// The ones already pulled out.
    var picks: [Int] = []
    var pulling: Pulling?
    /// Overrides the face that goes with the flowers.
    var mood: Eyes.Mood?
    var tilt = 0.0
    var dress = Dress()
    var onPoke: (() -> Void)?

    var body: some View {
        GeometryReader { g in
            let art = scene.size
            let k = max(g.size.width / art.width, g.size.height / art.height)
            ZStack(alignment: .topLeading) {
                Group {
                    Ink.shade
                    if let image = Garden.image(scene, flowers, soft: soft) {
                        Painting(image: image).frame(width: art.width * k, height: art.height * k)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                if !soft {
                    BirdView(scene: scene, k: k, light: Garden.light(flowers), dress: dress, mood: dress.joy ? .happy : mood ?? Eyes.Mood(flowers), look: look,
                             blink: blink && !dress.joy, tilt: tilt, onPoke: onPoke)
                    ForEach(0..<10, id: \.self) { i in
                        let place = Garden.Bed.place(i, scene)
                        PullFlower(place: i, light: Garden.light(flowers), side: Garden.Bed.square(scene) * k, open: bed?.contains(i) ?? (i < flowers), gone: picks.contains(i), pulling: pulling)
                            .position(x: place.x * k, y: place.y * k)
                    }
                    .accessibilityHidden(pulling == nil)
                }
            }
            .frame(width: art.width * k, height: art.height * k, alignment: .topLeading)
            .frame(width: g.size.width, height: g.size.height, alignment: side)
            .clipped()
        }
    }
}

/// Big and simple: awake, doubtful when little time is left, asleep when it is gone, happy when you leave.
struct Eyes: View {
    enum Mood {
        case awake, doubtful, asleep, happy
        init(_ flowers: Int) { self = flowers == 0 ? .asleep : flowers < 4 ? .doubtful : .awake }
    }
    let mood: Mood
    let look: CGSize
    let blink: Bool
    let radius: CGFloat
    var tilt = 0.0
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let gap = radius * 32 / 30
        HStack(spacing: (gap - radius) * 2) {
            eye(lid: false)
            eye(lid: mood == .doubtful)
        }
        .scaleEffect(y: blink && !still && mood != .asleep && mood != .happy ? 0.08 : 1)
        .animation(still ? nil : .easeInOut(duration: 0.09), value: blink)
        .animation(still ? nil : .spring(duration: 0.25, bounce: 0.15), value: look)
        .rotationEffect(.degrees(tilt))
        .animation(still ? nil : .spring(duration: 0.3, bounce: 0.35), value: tilt)
        .frame(width: radius * 5, height: radius * 3)
    }

    @ViewBuilder private func eye(lid: Bool) -> some View {
        if mood == .asleep || mood == .happy {
            let turn = mood == .happy ? Double.pi : 0 // the same line, smiling upwards
            Path { p in
                p.addArc(center: CGPoint(x: radius, y: radius * (mood == .happy ? 1.3 : 0.85)), radius: radius * 0.72, startAngle: .radians(turn + 0.3), endAngle: .radians(turn + .pi - 0.3), clockwise: false)
            }
            .stroke(.white, style: StrokeStyle(lineWidth: radius * 0.24, lineCap: .round))
            .frame(width: radius * 2, height: radius * 2)
        } else {
            let shape = lid ? AnyShape(Doubt()) : AnyShape(Circle())
            Circle().fill(.black)
                .frame(width: radius * 1.24, height: radius * 1.24)
                .offset(x: look.width * radius * 0.34, y: look.height * radius * 0.34 - (lid ? radius * 0.12 : 0))
                .frame(width: radius * 2, height: radius * 2)
                .background(LinearGradient(stops: [.init(color: .white, location: 0), .init(color: Color(red: 0.95, green: 0.97, blue: 1), location: 0.75),
                                                   .init(color: Color(red: 0.81, green: 0.89, blue: 0.95), location: 1)], startPoint: .top, endPoint: .bottom))
                .clipShape(shape)
        }
    }

    /// The narrowed eye.
    struct Doubt: Shape {
        func path(in r: CGRect) -> Path {
            func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.midX + x * r.width / 2, y: r.midY + y * r.height / 2) }
            var p = Path()
            p.move(to: at(-1, -0.42)); p.addLine(to: at(0.72, -0.92)); p.addQuadCurve(to: at(1, -0.6), control: at(1, -0.95))
            p.addLine(to: at(1, 0.22)); p.addLine(to: at(-0.9, 0.5)); p.closeSubpath()
            return p
        }
    }
}

/// The ten painted flowers in a line, for the settings.
struct FlowerRow: View {
    let open: Int
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<10, id: \.self) { i in
                Color.clear.aspectRatio(1, contentMode: .fit).overlay {
                    if let image = Garden.piece(i < open ? "flor-\(Garden.Bed.kinds[i])-dia" : "flor-capullo-dia") {
                        Painting(image: image).scaleEffect(i < open ? 1.2 : 1.6).opacity(i < open ? 1 : 0.7)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t("\(open) de 10 flores", "\(open) of 10 flowers"))
    }
}

/// Seven days, one flower each: the more open, the more was left. A bud means none, a dot that Freno wasn't running.
struct WeekRow: View {
    let days: [(date: Date, flowers: Int?)]
    /// The kept flowers are on their way: only today's waits for them.
    var landing = false
    @StateObject private var arrival = Arrival()
    @Environment(\.accessibilityReduceMotion) private var still

    /// From left to right when the menu opens.
    private func arrive(_ i: Int) -> Animation? {
        if still { return nil }
        return landing ? .spring(duration: 0.28, bounce: 0.45).delay(Flight.time) : .spring(duration: 0.26, bounce: 0.35).delay(0.03 * Double(i))
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days.indices, id: \.self) { i in
                let day = days[i], today = i == days.count - 1
                VStack(spacing: 2) {
                    let waits = !arrival.done && !still && (!landing || today)
                    ZStack {
                        if let left = day.flowers, let image = Garden.piece(left > 0 ? "flor-\(Garden.Bed.kinds[i])-dia" : "flor-capullo-dia") {
                            Painting(image: image).scaleEffect(left > 0 ? 0.7 + 0.075 * Double(left) : 1.7)
                                .scaleEffect(waits ? landing ? 0.55 : 0.1 : 1).animation(arrive(i), value: waits)
                        } else {
                            Circle().fill(.white.opacity(0.35)).frame(width: 5, height: 5)
                        }
                    }
                    .frame(width: 32, height: 32)
                    .anchorPreference(key: TodayKey.self, value: .center) { today ? $0 : nil }
                    Text(day.date.formatted(.dateTime.weekday(.narrow).locale(Language.locale))).sans(11).foregroundStyle(today ? Ink.dark : Ink.soft)
                        .frame(width: 18, height: 18)
                        .background { if today { Circle().fill(.white.opacity(0.92)) } }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide).locale(Language.locale)) + ", " + (day.flowers.map { t("\($0) de 10 flores", "\($0) of 10 flowers") } ?? t("sin datos", "no data")))
            }
        }
        .onAppear { arrival.done = true }
    }
}

/// Capsules: near-black for the good choice, glass for the rest. Presses in slightly while held.
struct PillButton: ButtonStyle {
    enum Kind { case dark, glass, plain }
    var kind = Kind.glass
    var height: CGFloat = 44
    var wide = false

    func makeBody(configuration: Configuration) -> some View { Face(style: self, configuration: configuration) }

    struct Face: View {
        let style: PillButton
        let configuration: Configuration
        @Environment(\.isEnabled) private var enabled
        @Environment(\.accessibilityReduceMotion) private var still

        var body: some View {
            configuration.label
                .serif(style.height >= 40 ? 16 : 14)
                .lineLimit(1)
                .padding(.horizontal, style.kind == .plain ? 8 : style.height * 0.42)
                .frame(maxWidth: style.wide ? .infinity : nil)
                .frame(height: style.height)
                .foregroundStyle(style.kind == .glass ? Ink.dark : .white)
                .background { fill }
                .contentShape(Capsule())
                .opacity(enabled ? 1 : 0.55)
                .scaleEffect(configuration.isPressed && !still ? 0.97 : 1)
                .animation(still ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
        }
        @ViewBuilder private var fill: some View {
            switch style.kind {
            case .dark:
                Capsule().fill(LinearGradient(colors: [Color(white: 0.17), Color(white: 0.06)], startPoint: .top, endPoint: .bottom))
                    .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.3), .clear], startPoint: .top, endPoint: .center), lineWidth: 1))
                    .shadow(color: .black.opacity(0.22), radius: 8, y: 4)
            case .glass:
                Capsule().fill(.white.opacity(0.5))
                    .glassEffect(.regular, in: .capsule)
                    .environment(\.colorScheme, .light)
                    .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0.35)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
            case .plain:
                Capsule().fill(.white.opacity(configuration.isPressed ? 0.14 : 0))
            }
        }
    }
}

struct GardenField: View {
    let placeholder: String
    @Binding var text: String
    var height: CGFloat = 44
    var onSubmit: () -> Void = {}
    @FocusState private var focused: Bool

    var body: some View {
        TextField("", text: $text)
            .background(alignment: .leading) {
                if text.isEmpty { Text(placeholder).foregroundStyle(Ink.soft).lineLimit(1).accessibilityHidden(true) }
            }
            .accessibilityLabel(placeholder)
            .textFieldStyle(.plain)
            .focused($focused)
            .sans(height >= 40 ? 15 : 13)
            .foregroundStyle(.white)
            .tint(.white)
            .onSubmit(onSubmit)
            .padding(.horizontal, height * 0.4)
            .frame(height: height)
            .background(Capsule().fill(Ink.shade.opacity(0.38)))
            .overlay(Capsule().strokeBorder(.white.opacity(focused ? 0.9 : 0.35), lineWidth: 1))
            .animation(.easeOut(duration: 0.15), value: focused)
    }
}

struct GardenSwitch: View {
    let label: String
    let on: Bool
    let change: @MainActor (Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        Button { change(!on) } label: {
            HStack {
                Text(label).serif(15).foregroundStyle(.white)
                Spacer()
                Capsule().fill(on ? .white.opacity(0.95) : .white.opacity(0.24)).frame(width: 40, height: 24)
                    .overlay(alignment: on ? .trailing : .leading) { Circle().fill(on ? Color(red: 0.12, green: 0.45, blue: 0.27) : .white).padding(3) }
                    .animation(still ? nil : .easeOut(duration: 0.16), value: on)
            }
            .frame(height: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(label, isOn: Binding(get: { on }, set: { change($0) })) }
    }
}
