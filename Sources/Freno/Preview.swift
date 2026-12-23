#if DEBUG
import AppKit
import FrenoCore
import SwiftUI

/// Draws the screens to PNG files with sample data, to check the design without opening any browser.
@MainActor enum Preview {
    static func render(to folder: URL) {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        if ProcessInfo.processInfo.environment["FRENO_CPU"] != nil { return cost(sample(130, folder, "cpu")) }
        if ProcessInfo.processInfo.environment["FRENO_HANDS"] != nil { return hands(folder) }
        if ProcessInfo.processInfo.environment["FRENO_FILM"] != nil { Film.run(folder, sample(130, folder, "film")); return extras(folder) }
        for (name, used) in [("dia", 130.0), ("tarde", 850), ("noche", 1300)] {
            let model = sample(used, folder, name)
            draw(MenuView(model: model), MenuView.size, folder, "menu-\(name)")
            _ = model.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
            for _ in 0..<4 { _ = model.tick(target: .site(host: "x.com"), dt: 1, idle: 0) }
            model.present("site:x.com", browser: Browser.all[0])
            draw(ShieldView(model: model), CGSize(width: 1440, height: 812), folder, "pausa-\(name)")
        }
        let shop = sample(130, folder, "tienda")
        shop.page = .store
        draw(MenuView(model: shop), MenuView.size, folder, "tienda")
        shop.pick(.corona); draw(MenuView(model: shop), MenuView.size, folder, "tienda-falta")
        shop.pick(.bruja); draw(MenuView(model: shop), MenuView.size, folder, "tienda-prueba")
        shop.buy(); shop.poke(); draw(MenuView(model: shop), MenuView.size, folder, "tienda-puesto")
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        shop.page = .home
        draw(MenuView(model: shop), MenuView.size, folder, "menu-gorro")
        _ = shop.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
        shop.present("site:x.com", browser: Browser.all[0])
        draw(ShieldView(model: shop), CGSize(width: 1200, height: 712), folder, "pausa-gorro")
        draw(ShieldView(model: shop), CGSize(width: 849, height: 679), folder, "pausa-gorro-media")
        let dusk = sample(1300, folder, "tienda")
        dusk.pick(.bruja); dusk.buy()
        _ = dusk.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
        dusk.present("site:x.com", browser: Browser.all[0])
        draw(ShieldView(model: dusk), CGSize(width: 1200, height: 712), folder, "pausa-gorro-noche")
        // every state of the pause, big and in the smallest window, in both languages
        for (used, owed, name) in [(130.0, 0.0, "hoy"), (1130, 0, "ultima"), (1300, 0, "manana"), (1300, 1300, "nada")] {
            for english in [false, true] {
                let one = sample(used, folder, "\(name)-\(english)", owed: owed)
                one.setEnglish(english)
                _ = one.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
                one.present("site:x.com", browser: Browser.all[0])
                draw(ShieldView(model: one), CGSize(width: 420, height: 380), folder, "\(name)-chica\(english ? "-en" : "")")
                if let place = one.engine.bed(one.shieldRule!, Date()).first, one.engine.cost(one.shieldRule!) > 1 { one.pluck(place) }
                draw(ShieldView(model: one), CGSize(width: 1200, height: 712), folder, "\(name)\(english ? "-en" : "")")
            }
        }
        // a site with its own icon, one that has none
        for name in ["reddit.com", "sin-icono.org"] {
            let other = sample(130, folder, "otro-\(name)")
            let place = folder.appendingPathComponent("datos-otro-\(name)/iconos")
            if let given = ProcessInfo.processInfo.environment["FRENO_ICONS"], name == "reddit.com" { try? FileManager.default.copyItem(at: URL(fileURLWithPath: given), to: place) }
            other.newSite = name
            other.addSite()
            _ = other.tick(target: .site(host: name), dt: 1, idle: 0)
            other.present("site:\(name)", browser: Browser.all[0])
            draw(ShieldView(model: other), CGSize(width: 1200, height: 712), folder, "otro-\(name)")
            other.dismissShield()
            other.page = .settings
            draw(MenuView(model: other), MenuView.size, folder, "ajustes-\(name)")
        }
        // a visit, seen from the menu
        for english in [false, true] {
            let out = sample(130, folder, "visita")
            out.setEnglish(english)
            goIn(out, [1, 4])
            draw(MenuView(model: out), MenuView.size, folder, "menu-visita\(english ? "-en" : "")")
        }
        Language.english = false
        let model = sample(130, folder, "resto")
        model.request(.add(Rule.site("reddit.com")!))
        model.page = .settings
        draw(MenuView(model: model), MenuView.size, folder, "ajustes")
        model.request(.setLimit(ruleID: "site:x.com", minutes: 25))
        draw(MenuView(model: model), MenuView.size, folder, "friccion")
        _ = model.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
        model.present("site:x.com", browser: Browser.all[0])
        model.leaveHappily()
        draw(ShieldView(model: model), CGSize(width: 1200, height: 712), folder, "despedida")
        model.stay("")
        model.shieldNote = nil
        draw(ShieldView(model: model), CGSize(width: 1728, height: 1030), folder, "pausa-grande")
        for (size, name) in [(CGSize(width: 1000, height: 760), "mediana"), (CGSize(width: 849, height: 679), "media"), (CGSize(width: 849, height: 900), "media-alta"), (CGSize(width: 500, height: 860), "angosta"), (CGSize(width: 1300, height: 560), "baja")] {
            draw(ShieldView(model: model), size, folder, "pausa-\(name)")
        }
        model.setEnglish(true)
        draw(MenuView(model: model), MenuView.size, folder, "en-friccion")
        model.closeDraft(); model.page = .settings
        draw(MenuView(model: model), MenuView.size, folder, "en-ajustes")
        model.setWatched(Browser.all[1], true)
        draw(MenuView(model: model), MenuView.size, folder, "en-permiso")
        model.answerPermission(false)
        model.page = .home
        draw(MenuView(model: model), MenuView.size, folder, "en-menu")
        model.setEnglish(false)
        let fresh = AppModel(storage: Storage(folder: folder.appendingPathComponent("datos-nuevo")))
        draw(MenuView(model: fresh), MenuView.size, folder, "menu-inicial")
        let icon = HStack(spacing: 14) { ForEach([10, 7, 3, 0], id: \.self) { Image(nsImage: Garden.flowerIcon($0)) }; ForEach([5, 3, 1], id: \.self) { Image(nsImage: Garden.visitIcon($0)) }; Image(nsImage: Garden.visitIcon(2, fall: 0.5)) }.padding(12).foregroundStyle(.black).background(.white)
        popover(sample(130, folder, "globo"), folder)
        panel(model, folder)
        draw(icon, CGSize(width: 290, height: 42), folder, "icono")
    }

    /// The other pictures of the web page, in English.
    private static func extras(_ folder: URL) {
        let shop = sample(130, folder, "tienda")
        shop.setEnglish(true)
        shop.page = .store
        shop.pick(.bruja)
        draw(MenuView(model: shop), MenuView.size, folder, "store")
        // the pause as wide as the cards of the page
        for (name, used, picks) in [("pause", 130.0, 0), ("pull", 130, 1), ("dusk", 850, 0)] {
            let one = sample(used, folder, "web-\(name)")
            one.setEnglish(true)
            _ = one.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
            one.present("site:x.com", browser: Browser.all[0])
            for place in one.engine.bed(one.shieldRule!, Date()).prefix(picks) { one.pluck(place) }
            draw(ShieldView(model: one), CGSize(width: 1100, height: 525), folder, "web-\(name)")
        }
        let day = sample(130, folder, "web-day")
        day.setEnglish(true)
        draw(MenuView(model: day), MenuView.size, folder, "web-week")
        goIn(day, day.engine.bed(day.engine.rule("site:x.com")!, Date()).suffix(2))
        draw(MenuView(model: day), MenuView.size, folder, "web-visit")
        day.page = .settings
        draw(MenuView(model: day), MenuView.size, folder, "web-settings")
        if let bird = Garden.bird(Dress(plumage: .naranja, hat: nil, pokes: 0, joy: false), "dia") {
            try? NSBitmapImageRep(cgImage: bird).representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("bird.png"))
        }
    }

    /// Pulls these flowers out, and is in.
    private static func goIn(_ model: AppModel, _ places: some Sequence<Int>) {
        _ = model.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
        model.present("site:x.com", browser: Browser.all[0])
        for place in places { model.pluck(place) }
        model.dismissShield()
        _ = model.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
    }

    private static func sample(_ used: Double, _ folder: URL, _ name: String, owed: Double = 0) -> AppModel {
        var state = Snapshot()
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        state.day = String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
        state.browsers = ["com.apple.Safari"]
        state.english = false
        state.usedSeconds = ["site:x.com": used]
        state.entries = ["site:x.com": 1]
        state.saved = name == "tienda" ? 34 : nil
        if owed > 0 { state.owed = ["site:x.com": owed] }
        state.week = [9, 4, 0, 7, 10].enumerated().map { i, left in
            let d = Calendar.current.dateComponents([.year, .month, .day], from: Calendar.current.date(byAdding: .day, value: i - 5, to: Date())!)
            return Day(day: String(format: "%04d-%02d-%02d", d.year!, d.month!, d.day!), flowers: left)
        }
        let storage = Storage(folder: folder.appendingPathComponent("datos-\(name)"))
        storage.save(state)
        return AppModel(storage: storage)
    }

    private static func draw(_ view: some View, _ size: CGSize, _ folder: URL, _ name: String) {
        let host = NSHostingView(rootView: view)
        host.sizingOptions = []
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -4000, y: 0), size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        guard let bitmap = shot(window) ?? cached(host) else { return }
        try? bitmap.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("\(name).png"))
        window.orderOut(nil)
    }

    /// The menu as it really opens, arrow included. Shows for a moment on screen.
    private static func popover(_ model: AppModel, _ folder: URL) {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        let anchor = NSWindow(contentRect: CGRect(x: screen.midX, y: screen.maxY - 24, width: 24, height: 24), styleMask: .borderless, backing: .buffered, defer: false)
        anchor.isReleasedWhenClosed = false
        anchor.orderFrontRegardless()
        let menu = AppDelegate.popover(model)
        menu.show(relativeTo: anchor.contentView!.bounds, of: anchor.contentView!, preferredEdge: .minY)
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        if let window = menu.contentViewController?.view.window, let bitmap = shot(window) {
            try? bitmap.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("globo.png"))
        }
        menu.close()
        anchor.orderOut(nil)
    }

    /// Real mouse and key events on the pause, over a stand-in page: letting go early, holding to the end, and the burst in frames.
    private static func hands(_ folder: URL) {
        let size = CGSize(width: 1300, height: 820), at = CGPoint(x: 60, y: 60)
        let page = NSWindow(contentRect: CGRect(origin: at, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        page.isReleasedWhenClosed = false
        page.contentView = NSHostingView(rootView: VStack(spacing: 26) {
            ForEach(0..<5, id: \.self) { _ in RoundedRectangle(cornerRadius: 12).fill(Color(white: 0.16)).frame(width: 560, height: 120) }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(.black))
        page.orderFrontRegardless()
        let model = sample(130, folder, "manos"), shield = Shield(model: model), edges = Edges()
        let frame = CGRect(origin: at, size: size)
        model.onHold = { $0 ? edges.lean(at: frame, strip: false, seconds: AppModel.hold) : edges.retreat {} }
        model.onEnter = { edges.burst(at: frame, strip: false) {}; shield.dissolve { model.dismissShield() } }
        for _ in 0..<12 { _ = model.tick(target: .site(host: "x.com"), dt: 1, idle: 0) }
        model.present("site:x.com", browser: Browser.all[0])
        shield.show(at: frame, strip: false)
        guard let panel = NSApp.windows.first(where: { $0 is ShieldPanel && $0.isVisible }) else { return print("hands: no panel") }
        func wait(_ s: Double) { shield.beat(); edges.beat(); RunLoop.main.run(until: Date().addingTimeInterval(s)) }
        func mouse(_ type: NSEvent.EventType, _ p: CGPoint) {
            if let e = NSEvent.mouseEvent(with: type, location: CGPoint(x: p.x, y: size.height - p.y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1) { panel.sendEvent(e) }
        }
        func space(_ type: NSEvent.EventType) {
            if let e = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber, context: nil, characters: " ", charactersIgnoringModifiers: " ", isARepeat: false, keyCode: 49) { panel.sendEvent(e) }
        }
        func say(_ ok: Bool, _ what: String) { print("hands: \(ok ? "ok" : "WRONG") \(what)") }
        func film(_ name: String) { save(page, panel, edges.panel, folder, name) }
        func place(_ n: Int) -> CGPoint? {
            func find(_ v: NSView) -> NSView? { (v as? Spot.Mark)?.answer == n ? v : v.subviews.lazy.compactMap(find).first }
            guard let mark = find(panel.contentView!) else { return nil }
            let r = mark.convert(mark.bounds, to: nil)
            return CGPoint(x: r.midX, y: size.height - r.midY)
        }
        func click(_ n: Int) {
            guard let p = place(n) else { return say(false, "no place for \(n)") }
            mouse(.leftMouseDown, p); wait(0.02); mouse(.leftMouseUp, p); wait(0.03)
        }
        /// From one place to another without letting go.
        func drag(_ points: [CGPoint]) {
            mouse(.leftMouseDown, points[0])
            for p in points.dropFirst() { mouse(.leftMouseDragged, p); wait(0.004) }
            mouse(.leftMouseUp, points.last!); wait(0.03)
        }
        /// Pulls a flower by its place, this far.
        func pull(_ n: Int, _ by: CGSize, steps: Int = 10, letGo: Bool = true) {
            guard let p = place(100 + n) else { return say(false, "no flower \(n)") }
            mouse(.leftMouseDown, p)
            for i in 1...steps { mouse(.leftMouseDragged, CGPoint(x: p.x + by.width * Double(i) / Double(steps), y: p.y + by.height * Double(i) / Double(steps))); wait(0.008) }
            if letGo { mouse(.leftMouseUp, CGPoint(x: p.x + by.width, y: p.y + by.height)); wait(0.05) }
        }
        wait(0.6)
        let before = model.engine.plumage
        click(30); film("pajaro-1"); wait(0.1); film("pajaro-2")
        say(model.engine.plumage == before.next && model.dress.joy && model.picks.isEmpty && !model.canEnter, "bird: a click changes its color and nothing else")
        wait(0.8); say(!model.dress.joy, "bird: calm again")
        click(102); say(model.picks.isEmpty && !model.isPulling, "a click alone pulls nothing out")
        pull(2, CGSize(width: 10, height: -40)); say(model.picks.isEmpty, "a short pull: it goes back")
        wait(0.4)
        pull(2, CGSize(width: -60, height: -80), letGo: false); film("jalar-mano")
        say(model.picks == [2] && model.isPulling && !model.canEnter && model.shieldRule != nil, "a long pull: it comes off, still outside")
        guard let from = place(102) else { return }
        mouse(.leftMouseUp, CGPoint(x: from.x - 60, y: from.y - 80)); wait(0.4); film("jalar-uno")
        say(!model.isPulling, "let go: the hand is empty")
        pull(2, CGSize(width: 0, height: -90)); say(model.picks == [2], "the same one can't be pulled twice")
        model.dismissShield() // walking away
        _ = model.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
        model.present("site:x.com", browser: Browser.all[0]); wait(0.5)
        say(model.picks.isEmpty && place(102) != nil, "coming back: it is on its stem again")
        space(.keyDown); wait(0.3); say(model.isHolding && model.lifted != nil, "space holds a flower"); film("jalar-espacio"); space(.keyUp); wait(0.4)
        say(!model.isHolding && model.picks.isEmpty, "space let go: it stays")
        space(.keyDown); wait(1); space(.keyUp); wait(0.2)
        say(model.picks.count == 1 && model.shieldRule != nil, "space held: one is out")
        pull(1, CGSize(width: 40, height: -90), letGo: false)
        let inside = Date()
        say(model.isEntering && model.engine.state.passes.count == 1 && model.carried.count == 2, "the last flower opens the way in")
        for (i, t) in [0.06, 0.2, 0.42, 0.66, 0.92, 1.1].enumerated() {
            wait(max(0, t - Date().timeIntervalSince(inside)))
            film("rafaga-\(i + 1)")
        }
        while edges.isShown, Date().timeIntervalSince(inside) < 4 { wait(0.01) }
        say(!edges.isShown && !panel.isVisible && model.shieldRule == nil, String(format: "all gone at %.2f s", Date().timeIntervalSince(inside)))
        if let e = NSEvent.mouseEvent(with: .leftMouseUp, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 0) { panel.sendEvent(e) }
        // time's up: the pause comes back and says so
        _ = model.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
        model.endVisit("site:x.com")
        say(model.flowers(model.engine.rule("site:x.com")) == 9 && model.visit == nil, "the unused flower grew back")
        // the small window: the same flowers in two rows
        _ = model.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
        model.present("site:x.com", browser: Browser.all[0])
        let small = NSWindow(contentRect: CGRect(x: 60, y: 60, width: 420, height: 380), styleMask: .borderless, backing: .buffered, defer: false)
        small.isReleasedWhenClosed = false
        small.contentView = NSHostingView(rootView: ShieldView(model: model)); small.orderFrontRegardless(); wait(0.5)
        func grab(_ n: Int, _ w: NSWindow) {
            func find(_ v: NSView) -> NSView? { (v as? Spot.Mark)?.answer == n ? v : v.subviews.lazy.compactMap(find).first }
            guard let mark = find(w.contentView!) else { return say(false, "small: no flower \(n)") }
            let r = mark.convert(mark.bounds, to: nil)
            for i in 0...11 {
                let type: NSEvent.EventType = i == 0 ? .leftMouseDown : i == 11 ? .leftMouseUp : .leftMouseDragged
                if let e = NSEvent.mouseEvent(with: type, location: CGPoint(x: r.midX + Double(i) * 8, y: r.midY + Double(i) * 3), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1) { w.sendEvent(e) }
                wait(0.01)
            }
        }
        grab(100, small); say(model.picks == [0], "small window: a flower comes off")
        small.orderOut(nil); model.dismissShield()
        // nothing today or tomorrow: a reason, and the button held down
        let broke = sample(1300, folder, "manos-nada", owed: 1300), third = Shield(model: broke)
        broke.onHold = model.onHold; broke.onEnter = { third.dissolve { broke.dismissShield() } }
        _ = broke.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
        broke.present("site:x.com", browser: Browser.all[0])
        third.show(at: frame, strip: false); wait(0.5); third.beat()
        guard let door = NSApp.windows.last(where: { $0 is ShieldPanel && $0.isVisible }) else { return say(false, "no third pause") }
        broke.press(); say(!broke.isHolding, "no flowers and no reason: closed")
        broke.shieldReason = "responder a un cliente"; wait(0.2)
        func hold(_ type: NSEvent.EventType) {
            func find(_ v: NSView) -> NSView? { (v as? Spot.Mark)?.answer == 200 ? v : v.subviews.lazy.compactMap(find).first }
            guard let mark = find(door.contentView!) else { return say(false, "button not found") }
            let r = mark.convert(mark.bounds, to: nil)
            if let e = NSEvent.mouseEvent(with: type, location: CGPoint(x: r.midX, y: r.midY), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: door.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1) { door.sendEvent(e) }
        }
        hold(.leftMouseDown); wait(0.4); say(broke.isHolding && edges.isShown, "with a reason the button holds")
        hold(.leftMouseUp); wait(0.4); say(!broke.isHolding && !edges.isShown && broke.shieldRule != nil, "let go early: still outside")
        hold(.leftMouseDown); wait(1); hold(.leftMouseUp); wait(0.3)
        say(broke.shieldRule == nil && broke.engine.state.passes.count == 1, "held to the end: in")
        edges.hide()
        // the burst alone, without the pictures slowing it down
        wait(0.3)
        let burst = Date()
        edges.burst(at: frame, strip: false) {}
        while edges.isShown, Date().timeIntervalSince(burst) < 4 { wait(0.01) }
        say(Date().timeIntervalSince(burst) < 0.95, String(format: "the burst lasts %.2f s", Date().timeIntervalSince(burst)))
        // the week, each time the menu opens
        let menu = NSWindow(contentRect: CGRect(origin: at, size: MenuView.size), styleMask: .borderless, backing: .buffered, defer: false)
        menu.isReleasedWhenClosed = false
        menu.contentView = NSHostingView(rootView: MenuView(model: model))
        menu.orderFrontRegardless(); wait(1)
        model.openings += 1
        let opened = Date()
        for (i, t) in [0.08, 0.2, 0.6].enumerated() {
            wait(max(0, t - Date().timeIntervalSince(opened)))
            try? shot(menu)?.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("semana-\(i + 1).png"))
        }
        // the bird and the store, with real clicks
        let shop = sample(130, folder, "tienda")
        menu.contentView = NSHostingView(rootView: MenuView(model: shop)); wait(0.6)
        func tap(_ n: Int) {
            func find(_ v: NSView) -> NSView? { (v as? Spot.Mark)?.answer == n ? v : v.subviews.lazy.compactMap(find).first }
            guard let mark = find(menu.contentView!) else { return say(false, "store: no place for \(n)") }
            let r = mark.convert(mark.bounds, to: nil)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                if let e = NSEvent.mouseEvent(with: type, location: CGPoint(x: r.midX, y: r.midY), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: menu.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1) { menu.sendEvent(e) }
                wait(0.03)
            }
            wait(0.2)
        }
        tap(30); say(shop.engine.plumage == .azul, "menu: the bird changes color")
        var finished = ""
        shop.onFinish = { finished = $0.id }
        goIn(shop, [0, 6]); wait(0.3)
        say(shop.visit?.petals == 5 && shop.flowers(shop.engine.rule("site:x.com")) == 7 && !shop.open(shop.engine.rule("site:x.com")).contains(0), "menu: the flowers you pulled are missing here too")
        tap(61); say(finished == "site:x.com", "menu: I'm done closes the visit")
        shop.endVisit("site:x.com"); wait(0.2)
        say(shop.flowers(shop.engine.rule("site:x.com")) == 9, "menu: the unused ones grow back")
        // from the icon to the page and back
        let courier = Courier(); var arrived = false
        if let image = Garden.bird(shop.dress, "dia") {
            let start = Date()
            courier.send([.init(image: image, from: CGRect(x: 900, y: 860, width: 26, height: 21), to: CGRect(x: 500, y: 400, width: 330, height: 266))]) { arrived = true }
            say(courier.isShown && courier.panel.ignoresMouseEvents, "the bird flies and lets clicks through")
            wait(0.25); try? shot(courier.panel)?.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("vuelo.png"))
            while courier.isShown, Date().timeIntervalSince(start) < 3 { wait(0.01) }
            say(arrived && !courier.isShown && Date().timeIntervalSince(start) < 0.6, String(format: "it landed and its window is gone at %.2f s", Date().timeIntervalSince(start)))
        } else { say(false, "no bird image") }
        tap(60); say(shop.page == .store, "menu: the purse opens the store")
        tap(45); say(shop.trying == .corona && shop.dress.hat == nil, "store: a hat is tried on, not bought")
        tap(50); say(shop.engine.saved == 34 && !shop.engine.owns(.corona), "store: too few flowers buy nothing")
        tap(42); tap(50); say(shop.engine.hat == .bruja && shop.engine.saved == 4 && shop.trying == nil, "store: bought and on")
        tap(42); say(shop.engine.hat == nil && shop.engine.owns(.bruja), "store: off")
        tap(42); say(shop.engine.hat == .bruja && shop.engine.saved == 4, "store: on again, free")
        menu.orderOut(nil)
        // leaving
        let other = sample(500, folder, "salida"), second = Shield(model: other)
        _ = other.tick(target: .site(host: "x.com"), dt: 1, idle: 0)
        other.present("site:x.com", browser: Browser.all[0])
        second.show(at: frame, strip: false)
        wait(0.5); second.beat()
        other.pluck(0); wait(0.2)
        guard let last = NSApp.windows.last(where: { $0 is ShieldPanel && $0.isVisible }) else { return say(false, "no second pause") }
        other.leaveHappily()
        let left = Date()
        for (i, t) in [0.12, 0.25, 0.38, 0.55, 0.85].enumerated() {
            wait(max(0, t - Date().timeIntervalSince(left))); second.beat()
            print(String(format: "hands: goodbye %d at %.2f s", i + 1, Date().timeIntervalSince(left)))
            save(page, last, edges.panel, folder, "adios-\(i + 1)")
        }
        say(other.isLeaving && other.engine.state.passes.isEmpty && other.picks.isEmpty, "leaving opens nothing, and the pulled flower goes back")
    }

    /// Our own windows, one over the other.
    private static func save(_ page: NSWindow, _ pause: NSWindow, _ flowers: NSWindow, _ folder: URL, _ name: String) {
        let size = page.frame.size
        let image = NSImage(size: size, flipped: false) { rect in
            for w in [page, pause, flowers] where w.isVisible { if let b = shot(w) { NSImage(cgImage: b.cgImage!, size: size).draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1) } }
            return true
        }
        guard let data = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: data) else { return }
        try? bitmap.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("\(name).png"))
    }

    /// The real pause panel: shown, moved to a small window, hidden. With FRENO_FREEZE it hangs, and the watchdog must end the app.
    private static func panel(_ model: AppModel, _ folder: URL) {
        let shield = Shield(model: model)
        shield.show(at: CGRect(x: 100, y: 100, width: 1200, height: 800), strip: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        shield.beat()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        guard let window = NSApp.windows.first(where: { $0 is ShieldPanel }) else { return print("panel: missing") }
        if let bitmap = shot(window) {
            try? bitmap.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("panel.png"))
        }
        if let content = window.contentView?.subviews.first {
            print("panel: content \(content.frame)")
            try? cached(content)?.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("panel-contenido.png"))
        }
        print("panel: visible \(window.isVisible), frame \(window.frame), alpha \(window.alphaValue)")
        if ProcessInfo.processInfo.environment["FRENO_FREEZE"] != nil { Thread.sleep(forTimeInterval: 60) }
        shield.move(to: CGRect(x: 100, y: 100, width: 220, height: 160), strip: true)
        print("panel: small frame \(window.frame)")
        shield.hide()
        print("panel: visible after hide \(window.isVisible)")
    }

    /// CPU spent by the pause while it waits: the same panel, ticking as Watcher does.
    private static func cost(_ model: AppModel) {
        let shield = Shield(model: model)
        _ = model.tick(target: .site(host: "x.com"), dt: 0, idle: 0)
        model.present("site:x.com", browser: Browser.all[0])
        shield.show(at: CGRect(x: 100, y: 100, width: 900, height: 700), strip: false)
        func seconds() -> Double {
            var u = rusage(); getrusage(RUSAGE_SELF, &u)
            return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
        }
        func run(_ time: Double) {
            let end = Date().addingTimeInterval(time)
            while Date() < end {
                _ = model.tick(target: .site(host: "x.com"), dt: 0.25, idle: 0)
                RunLoop.main.run(until: Date().addingTimeInterval(0.25))
            }
        }
        run(2); shield.beat()
        let from = seconds()
        run(6)
        print(String(format: "cpu: %.1f%%", (seconds() - from) / 6 * 100))
    }

    private static func cached(_ host: NSView) -> NSBitmapImageRep? {
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return bitmap
    }

    /// What the window server really shows for our own window, glass included. Needs no permission.
    private static func shot(_ window: NSWindow) -> NSBitmapImageRep? {
        typealias Create = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return nil }
        let image = unsafeBitCast(symbol, to: Create.self)(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue()
        return image.map { NSBitmapImageRep(cgImage: $0) }
    }
}
#endif
