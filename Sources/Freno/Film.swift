#if DEBUG
import AVFoundation
import AppKit
import FrenoCore
import SwiftUI

/// Films the demo of the web page and the README: the real pause, bird, flowers and menu, over a stand-in page.
/// It records only Freno's own windows, off screen, so it needs no permission and can't catch anything else.
/// `FRENO_RENDER=folder FRENO_FILM=1 .build/debug/Freno`
@MainActor enum Film {
    static let size = CGSize(width: 1280, height: 800)
    /// Off to the side of every screen.
    private static let origin = CGPoint(x: -9000, y: 100)
    private static let bar: CGFloat = 32
    private static let browser = CGRect(x: 90, y: 56, width: 1100, height: 648) // from the top left
    private static let top: CGFloat = 88
    private static let icon = CGRect(x: 1010, y: 5, width: 22, height: 22)

    @MainActor final class Stage: ObservableObject {
        @Published var caption = ""
        @Published var scroll = 0.0
        @Published var open = true
        @Published var symbol = Garden.flowerIcon(9)
        @Published var label = ""
        @Published var end = false
    }

    static func run(_ folder: URL, _ model: AppModel) {
        let stage = Stage(), camera = Camera(folder: folder, size: size)
        let set = NSWindow(contentRect: CGRect(origin: origin, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        set.isReleasedWhenClosed = false
        set.contentView = NSHostingView(rootView: Scenery(stage: stage))
        set.orderFrontRegardless()
        model.setEnglish(true)
        let shield = Shield(model: model), edges = Edges(), courier = Courier()
        let window = CGRect(x: origin.x + browser.minX, y: origin.y + size.height - browser.maxY, width: browser.width, height: browser.height)
        let nest = CGRect(x: origin.x + icon.minX, y: origin.y + size.height - icon.midY - 10, width: 26, height: 21)
        var menu: NSWindow?
        func windows() -> [NSWindow] { [courier.panel, edges.panel, menu, NSApp.windows.first { $0 is ShieldPanel }, set].compactMap { $0 }.filter(\.isVisible) }
        func wait(_ s: Double) {
            let end = Date().addingTimeInterval(s)
            while Date() < end {
                shield.beat(); edges.beat(); courier.beat()
                camera.windows = windows().reversed().map { (CGWindowID($0.windowNumber), $0.frame.offsetBy(dx: -origin.x, dy: -origin.y)) }
                RunLoop.main.run(until: min(end, Date().addingTimeInterval(1.0 / 60)))
            }
        }
        func glide(to p: CGPoint, _ s: Double, _ each: (CGPoint) -> Void = { _ in }) {
            let from = camera.cursor, start = Date()
            while true {
                let k = min(1, Date().timeIntervalSince(start) / s), e = k * k * (3 - 2 * k)
                camera.cursor = CGPoint(x: from.x + (p.x - from.x) * e, y: from.y + (p.y - from.y) * e)
                each(camera.cursor)
                if k >= 1 { return }
                wait(1.0 / 60)
            }
        }
        func mark(_ n: Int, _ w: NSWindow) -> CGPoint? {
            func find(_ v: NSView) -> NSView? { (v as? Spot.Mark)?.answer == n ? v : v.subviews.lazy.compactMap(find).first }
            return w.contentView.flatMap(find).map { v in
                let r = v.convert(v.bounds, to: nil)
                return CGPoint(x: w.frame.minX - origin.x + r.midX, y: size.height - (w.frame.minY - origin.y + r.midY))
            }
        }
        func mouse(_ type: NSEvent.EventType, _ p: CGPoint, _ w: NSWindow) {
            let at = CGPoint(x: p.x - (w.frame.minX - origin.x), y: size.height - p.y - (w.frame.minY - origin.y))
            if let e = NSEvent.mouseEvent(with: type, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1) { w.sendEvent(e) }
        }

        model.onEnter = {
            let page = shield.frame, layout = PauseLayout(page.size), light = Garden.light(model.flowers(model.shieldRule))
            courier.send(model.carried.enumerated().compactMap { i, place in
                guard let image = Garden.piece("flor-\(Garden.Bed.kinds[place])-\(light)"), let spot = layout.at(Garden.Bed.place(place, .pausa), in: page.size) else { return nil }
                let side = Garden.Bed.square(.pausa) * spot.scale
                return .init(image: image, from: CGRect(x: page.minX + spot.point.x - side / 2, y: page.maxY - spot.point.y - side / 2, width: side, height: side),
                             to: CGRect(x: nest.minX + 2, y: nest.minY + 1, width: 18, height: 18), wait: 0.04 * Double(i))
            })
            edges.burst(at: window, strip: true) {}
            shield.dissolve { model.dismissShield() }
        }

        // the page, and the bird
        camera.cursor = CGPoint(x: 700, y: 480)
        stage.caption = "You open X without thinking."
        wait(0.4)
        camera.start()
        for _ in 0..<50 { stage.scroll += 3; wait(0.02) }
        wait(0.3)
        _ = model.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
        model.birdAway = true
        model.present("site:x.com", browser: Browser.all[0])
        shield.show(at: window, strip: true)
        let page = shield.frame
        if let perch = PauseLayout(page.size).perch(in: page.size), let bird = Garden.bird(model.dress, "dia") {
            courier.send([.init(image: bird, from: nest, to: CGRect(x: page.minX + perch.minX, y: page.maxY - perch.maxY, width: perch.width, height: perch.height))]) { model.birdAway = false }
        }
        stage.caption = "A bird comes down and tells you the price: flowers."
        wait(2.6)
        camera.still("pause")
        guard let panel = NSApp.windows.first(where: { $0 is ShieldPanel }) else { return print("film: no pause") }
        stage.caption = "Pull them out yourself, one by one."
        for (place, by) in [(2, CGSize(width: -70, height: -110)), (1, CGSize(width: -40, height: -120))] {
            guard let p = mark(100 + place, panel) else { print("film: no flower \(place)"); continue }
            glide(to: p, 0.6); wait(0.15)
            mouse(.leftMouseDown, p, panel)
            glide(to: CGPoint(x: p.x + by.width, y: p.y + by.height), 0.75) { mouse(.leftMouseDragged, $0, panel) }
            if place == 2 { camera.still("pull"); wait(0.35) }
            mouse(.leftMouseUp, camera.cursor, panel)
            wait(place == 2 ? 0.5 : 0.1)
            if model.isEntering { break }
        }
        wait(0.25); camera.still("burst"); wait(0.35)
        // the visit
        guard model.engine.state.passes["site:x.com"] != nil else { return print("film: not in") }
        stage.symbol = Garden.visitIcon(5); stage.label = "5 min"
        stage.caption = "You're in. Five petals, five minutes."
        for _ in 0..<60 { stage.scroll += 4; wait(0.02) }
        stage.caption = "One petal falls every minute. (Sped up here.)"
        for left in [4, 3] {
            let from = Date()
            while Date().timeIntervalSince(from) < 0.45 { stage.symbol = Garden.visitIcon(left, fall: Date().timeIntervalSince(from) / 0.45); wait(0.02) }
            stage.symbol = Garden.visitIcon(left); stage.label = "\(left) min"
            for _ in 0..<25 { stage.scroll += 4; wait(0.02) }
        }
        // the menu, two minutes later
        var later = model.engine.state
        for id in later.passes.keys {
            later.passes[id]?.from.addTimeInterval(-120)
            later.passes[id]?.until.addTimeInterval(-120)
        }
        let storage = Storage(folder: folder.appendingPathComponent("datos-luego"))
        storage.save(later)
        let after = AppModel(storage: storage)
        _ = after.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
        glide(to: CGPoint(x: icon.midX, y: icon.midY), 0.7)
        let sheet = NSWindow(contentRect: CGRect(x: origin.x + icon.midX - MenuView.size.width / 2, y: origin.y + size.height - bar - 6 - MenuView.size.height, width: MenuView.size.width, height: MenuView.size.height), styleMask: .borderless, backing: .buffered, defer: false)
        sheet.isReleasedWhenClosed = false
        sheet.isOpaque = false
        sheet.backgroundColor = .clear
        sheet.hasShadow = true
        let host = NSHostingView(rootView: MenuView(model: after).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)))
        host.sizingOptions = []
        sheet.contentView = host
        sheet.orderFrontRegardless()
        menu = sheet
        after.openings += 1
        stage.caption = "Finished early? Say so."
        wait(1.4)
        camera.still("menu")
        if let p = mark(61, sheet) { glide(to: p, 0.6) } else { print("film: no button") }
        wait(0.35)
        after.endVisit("site:x.com")
        stage.open = false
        sheet.orderOut(nil); menu = nil
        stage.symbol = Garden.flowerIcon(after.flowers(after.engine.rule("site:x.com"))); stage.label = ""
        stage.caption = "The tab closes, and what you didn't use grows back."
        wait(1.9)
        camera.hidden = true
        withAnimation(.easeOut(duration: 0.4)) { stage.end = true }
        wait(2.6)
        camera.stop()
        print("film: \(camera.report)")
    }

    // MARK: The set

    private struct Scenery: View {
        @ObservedObject var stage: Stage
        var body: some View {
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Color(red: 0.99, green: 0.95, blue: 0.86), Color(red: 0.86, green: 0.93, blue: 0.80), Color(red: 0.70, green: 0.85, blue: 0.76)], startPoint: .top, endPoint: .bottom)
                HStack(spacing: 16) {
                    Text(verbatim: "Safari").fontWeight(.bold)
                    ForEach(["File", "Edit", "View"], id: \.self) { Text(verbatim: $0) }
                    Spacer()
                    Text(verbatim: "9:41")
                }
                .font(.system(size: 13)).foregroundStyle(.black.opacity(0.85)).padding(.horizontal, 22).frame(height: Film.bar).background(.white.opacity(0.35))
                HStack(spacing: 5) { Image(nsImage: stage.symbol); Text(stage.label).font(.system(size: 12, weight: .medium)).monospacedDigit() }
                    .foregroundStyle(.black).frame(height: 22).offset(x: Film.icon.minX, y: Film.icon.minY)
                tab.frame(width: Film.browser.width, height: Film.browser.height)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: .black.opacity(0.22), radius: 26, y: 14)
                    .offset(x: Film.browser.minX, y: Film.browser.minY)
                Text(stage.caption).font(.custom("GeistSerif-Regular", fixedSize: 30)).foregroundStyle(Color(red: 0.12, green: 0.2, blue: 0.15))
                    .frame(width: Film.size.width).offset(y: 734).id(stage.caption)
                if stage.end {
                    ZStack {
                        LinearGradient(colors: [Color(red: 0.99, green: 0.95, blue: 0.86), Color(red: 0.78, green: 0.89, blue: 0.78)], startPoint: .top, endPoint: .bottom)
                        VStack(spacing: 14) {
                            if let bird = Garden.bird(Dress(plumage: .naranja, hat: nil, pokes: 0, joy: false), "dia") { Image(decorative: bird, scale: 1).resizable().scaledToFit().frame(height: 230) }
                            Text(verbatim: "Freno").font(.custom("GeistSerif-Regular", fixedSize: 84))
                            Text(verbatim: "Free and open source, for your Mac.").font(.custom("GeistSerif-Regular", fixedSize: 28)).opacity(0.75)
                        }.foregroundStyle(Color(red: 0.12, green: 0.2, blue: 0.15))
                    }.transition(.opacity)
                }
            }.frame(width: Film.size.width, height: Film.size.height)
        }

        private var tab: some View {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0.opacity(0.8)).frame(width: 12, height: 12) }
                    Spacer()
                }.padding(.horizontal, 16).frame(height: 44).background(Color(white: 0.96))
                HStack {
                    Spacer()
                    Text(stage.open ? "x.com" : "New tab").font(.system(size: 13)).foregroundStyle(.black.opacity(stage.open ? 0.8 : 0.4)).frame(width: 420, height: 28).background(.black.opacity(0.06), in: Capsule())
                    Spacer()
                }.frame(height: 44).background(Color(white: 0.96))
                ZStack(alignment: .top) {
                    Color.white
                    if stage.open {
                        VStack(spacing: 14) { ForEach(0..<14, id: \.self) { post($0) } }.padding(.top, 20).offset(y: -stage.scroll)
                    }
                }.frame(height: Film.browser.height - Film.top, alignment: .top).clipped()
            }
        }

        /// A made-up post: only shapes.
        private func post(_ i: Int) -> some View {
            HStack(alignment: .top, spacing: 12) {
                Circle().fill(Color(white: 0.85)).frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 9) {
                    Capsule().fill(Color(white: 0.78)).frame(width: 130, height: 10)
                    Capsule().fill(Color(white: 0.89)).frame(width: 440, height: 9)
                    Capsule().fill(Color(white: 0.89)).frame(width: CGFloat(220 + i * 67 % 190), height: 9)
                    if i % 2 == 0 { RoundedRectangle(cornerRadius: 12).fill(Color(white: 0.92)).frame(width: 470, height: 170) }
                }
                Spacer(minLength: 0)
            }.padding(14).frame(width: 560, alignment: .leading).overlay(alignment: .bottom) { Rectangle().fill(Color(white: 0.93)).frame(height: 1) }
        }
    }
}

/// Takes the pictures away from the main thread, so the animations keep their pace.
private final class Camera: @unchecked Sendable {
    private let lock = NSLock()
    private var _windows: [(CGWindowID, CGRect)] = [], _cursor = CGPoint.zero, _hidden = false, name: String?, running = false, frames = 0, began = Date()
    /// From the back to the front, and where each one is.
    var windows: [(CGWindowID, CGRect)] { get { lock.withLock { _windows } } set { lock.withLock { _windows = newValue } } }
    var cursor: CGPoint { get { lock.withLock { _cursor } } set { lock.withLock { _cursor = newValue } } }
    var hidden: Bool { get { lock.withLock { _hidden } } set { lock.withLock { _hidden = newValue } } }
    var report: String { lock.withLock { "\(frames) frames, \(String(format: "%.1f", Double(frames) / Date().timeIntervalSince(began))) a second" } }
    private let folder: URL, size: CGSize, arrow: CGImage?, arrowSize: CGSize, hot: CGPoint
    private let finished = DispatchSemaphore(value: 0)
    private let width = 1920, height = 1200

    @MainActor init(folder: URL, size: CGSize) {
        self.folder = folder
        self.size = size
        var box = CGRect(origin: .zero, size: CGSize(width: 68, height: 92))
        arrow = NSCursor.arrow.image.cgImage(forProposedRect: &box, context: nil, hints: nil)
        arrowSize = NSCursor.arrow.image.size
        hot = NSCursor.arrow.hotSpot
    }

    /// The next picture is also saved on its own, without the pointer.
    func still(_ name: String) { lock.withLock { self.name = name } }

    func start() {
        lock.withLock { (running, began) = (true, Date()) }
        Thread.detachNewThread { [self] in film() }
    }

    func stop() {
        lock.withLock { running = false }
        finished.wait()
    }

    /// One window as the window server has it, without its shadow.
    private func picture(_ id: CGWindowID) -> CGImage? {
        typealias Create = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return nil }
        return unsafeBitCast(symbol, to: Create.self)(.null, 8, id, 1 | 8)?.takeRetainedValue()
    }

    private func draw(_ windows: [(CGImage, CGRect)], _ c: CGContext) {
        let k = CGFloat(c.width) / size.width
        c.interpolationQuality = .high
        for (image, r) in windows { c.draw(image, in: CGRect(x: r.minX * k, y: r.minY * k, width: r.width * k, height: r.height * k)) }
    }

    private func film() {
        defer { finished.signal() }
        let file = folder.appendingPathComponent("demo.mp4")
        try? FileManager.default.removeItem(at: file)
        guard let writer = try? AVAssetWriter(outputURL: file, fileType: .mp4) else { return }
        writer.shouldOptimizeForNetworkUse = true
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height, AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 3_200_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
        input.expectsMediaDataInRealTime = true
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        let start = Date()
        var last = -1
        while lock.withLock({ running }) {
            let tick = Int(Date().timeIntervalSince(start) * 30)
            guard tick > last, input.isReadyForMoreMediaData else { Thread.sleep(forTimeInterval: 0.002); continue }
            last = tick
            autoreleasepool {
                let (ids, pointer, hidden, name) = lock.withLock { let n = self.name; self.name = nil; return (_windows, _cursor, _hidden, n) }
                guard let pool = adaptor.pixelBufferPool else { return }
                let pictures = ids.compactMap { id, frame in picture(id).map { ($0, frame) } }
                if let name, let c = CGContext(data: nil, width: Int(size.width) * 2, height: Int(size.height) * 2, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue), case () = draw(pictures, c), let image = c.makeImage() { try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("\(name).png")) }
                var buffer: CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
                guard let buffer else { return }
                CVPixelBufferLockBaseAddress(buffer, [])
                if let c = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) {
                    draw(pictures, c)
                    let k = CGFloat(width) / size.width, grow: CGFloat = 1.3
                    if !hidden, let arrow {
                        c.draw(arrow, in: CGRect(x: (pointer.x - hot.x * grow) * k, y: CGFloat(height) - (pointer.y - hot.y * grow + arrowSize.height * grow) * k, width: arrowSize.width * grow * k, height: arrowSize.height * grow * k))
                    }
                }
                CVPixelBufferUnlockBaseAddress(buffer, [])
                adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(tick), timescale: 30))
                lock.withLock { frames += 1 }
            }
        }
        input.markAsFinished()
        let written = DispatchSemaphore(value: 0)
        writer.finishWriting { written.signal() }
        written.wait()
    }
}
#endif
