import AppKit
import FrenoCore

/// Looks at what is in front, tells the engine, and shows or hides the pause, and the burst of flowers on the way in.
/// Any doubt (no window, no answer, no permission) means no pause.
@MainActor final class Watcher {
    private let model: AppModel
    private let shield: Shield
    private let edges: Edges
    private let courier: Courier
    /// "I'm done" was clicked: the menu closes.
    var onFinish: () -> Void = {}
    /// The browser or app of the visit that is going on.
    private var visited: [String: (pid: pid_t, browser: Browser?)] = [:]
    /// The last time the browser answered while the pause was up.
    private var answered = 0.0
    private let reader = BrowserReader()
    private var timer: Timer?
    private var reading = false
    private var asking: Set<String> = []
    private var asked: Set<String> = []
    private var lastTick = ProcessInfo.processInfo.systemUptime
    private var lastPoll = 0.0
    private var lastMove = 0.0
    private var covered: (pid: pid_t, bounds: CGRect?)?
    /// The window with the burst on its edges.
    private var edged: (pid: pid_t, bounds: CGRect?, strip: Bool)?

    init(model: AppModel, shield: Shield, edges: Edges, courier: Courier) {
        self.courier = courier
        self.model = model
        self.edges = edges
        self.shield = shield
    }

    func start() {
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification, NSWorkspace.didWakeNotification] {
            center.addObserver(self, selector: #selector(frontChanged), name: name, object: nil)
        }
        model.onChange = { [weak self] in self?.poll() }
        model.onHold = { [weak self] in self?.hold($0) }
        model.onEnter = { [weak self] in self?.enter() }
        model.onCloseTab = { [weak self] in self?.closeTab() }
        model.onHideApp = { [weak self] in self?.hideApp() }
        model.onFinish = { [weak self] in self?.finish($0) }
        schedule(every: 1)
        poll()
    }

    /// Once a second normally. More often while something of ours is on a window, so it follows it.
    private func schedule(every: Double) {
        guard timer?.timeInterval != every else { return }
        timer?.invalidate()
        let t = Timer(timeInterval: every, target: self, selector: #selector(beat), userInfo: nil, repeats: true)
        t.tolerance = every / 10
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    @objc private func frontChanged() {
        if let covered, let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != covered.pid, !isSelf(front) { uncover() }
        if let edged, let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != edged.pid, !isSelf(front) { clearEdges() }
        followEdges()
        poll()
    }

    @objc private func beat() {
        if let covered {
            if let frame = Windows.front(of: covered.pid, near: covered.bounds) { follow(shield.move(to: frame, strip: model.shieldBrowser != nil), 0.1) } else { uncover() }
            if uptime - lastPoll < 0.3 { return }
        }
        if edged != nil {
            followEdges()
            if uptime - lastPoll < 0.3 { return }
        }
        poll()
    }

    /// Sixty looks a second while the window is being dragged, few once it is still.
    private func follow(_ moved: Bool, _ calm: Double) {
        if moved { lastMove = uptime }
        schedule(every: uptime - lastMove < 0.5 ? 1.0 / 60 : calm)
    }

    private func relax() { if covered == nil, edged == nil { schedule(every: 1) } }

    private func followEdges() {
        guard let edged else { return }
        if let frame = Windows.front(of: edged.pid, near: nil) { follow(edges.move(to: frame, strip: edged.strip), 0.1) } else { clearEdges() }
    }

    /// While the way in is held, the plants lean in. Letting go sends them back.
    private func hold(_ down: Bool) {
        guard model.showsBurst, let covered else { return }
        if down {
            guard let frame = Windows.front(of: covered.pid, near: covered.bounds) else { return }
            edged = (covered.pid, covered.bounds, model.shieldBrowser != nil)
            edges.lean(at: frame, strip: model.shieldBrowser != nil, seconds: AppModel.hold)
        } else {
            edges.retreat { [weak self] in self?.edged = nil }
        }
    }

    /// In: the pause fades, the flowers burst over the edges and leave.
    private func enter() {
        guard let covered else { return model.dismissShield() }
        carry()
        if model.showsBurst, let frame = Windows.front(of: covered.pid, near: covered.bounds) {
            edged = (covered.pid, covered.bounds, model.shieldBrowser != nil)
            edges.burst(at: frame, strip: model.shieldBrowser != nil) { [weak self] in self?.clearEdges() }
        }
        self.covered = nil
        shield.dissolve { [model] in model.dismissShield() }
        schedule(every: 0.1)
    }

    private func clearEdges() {
        guard edged != nil else { return }
        edged = nil
        edges.hide()
        if covered == nil { schedule(every: 1) }
    }

    private var uptime: Double { ProcessInfo.processInfo.systemUptime }
    private func isSelf(_ app: NSRunningApplication) -> Bool { app.processIdentifier == ProcessInfo.processInfo.processIdentifier }

    private func poll() {
        lastPoll = uptime
        guard let front = NSWorkspace.shared.frontmostApplication else { return decide(nil, pid: 0, bounds: nil, browser: nil) }
        if isSelf(front) { // our own menu is open: hold everything as it is
            lastTick = uptime
            return
        }
        let pid = front.processIdentifier
        guard let browser = Browser.with(front.bundleIdentifier) else {
            relax()
            return decide(front.bundleIdentifier.map { .app(bundleID: $0) }, pid: pid, bounds: nil, browser: nil)
        }
        guard model.engine.state.browsers.contains(browser.bundleID), !model.engine.isPaused(Date()), model.engine.state.rules.contains(where: { $0.kind == .site }) else {
            relax()
            return decide(nil, pid: pid, bounds: nil, browser: browser)
        }
        if covered == nil, edged == nil { schedule(every: 0.5) } // the pause should not arrive after the first scroll
        guard !reading else { return }
        reading = true
        Task {
            let result = await reader.read(browser, pid: pid)
            reading = false
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
            switch result {
            case .page(let url, let bounds):
                model.setDenied(browser.bundleID, false)
                answered = uptime
                decide(Domain.host(ofURL: url).map { .site(host: $0) }, pid: pid, bounds: bounds, browser: browser)
            case .denied:
                model.setDenied(browser.bundleID, true)
                decide(nil, pid: pid, bounds: nil, browser: browser)
            case .undecided:
                decide(nil, pid: pid, bounds: nil, browser: browser)
                ask(browser, pid: pid)
            case .nothing:
                // one slow answer doesn't take the pause away, with the flowers already pulled; a second and a half without any does
                if covered?.pid == pid, uptime - answered < 1.5 { return }
                decide(nil, pid: pid, bounds: nil, browser: browser)
            }
        }
    }

    /// Asks macOS for permission at most once per browser per run.
    private func ask(_ browser: Browser, pid: pid_t) {
        guard asked.insert(browser.bundleID).inserted else { return }
        Task {
            let allowed = await reader.askConsent(pid: pid)
            model.setDenied(browser.bundleID, !allowed)
            poll()
        }
    }

    private func decide(_ target: Target?, pid: pid_t, bounds: CGRect?, browser: Browser?) {
        let dt = uptime - lastTick
        lastTick = uptime
        let anyInput = CGEventType(rawValue: ~0)!
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        switch model.tick(target: target, dt: dt, idle: idle) {
        case .allow:
            if let rule = target.flatMap({ model.engine.rule(for: $0) }), model.engine.pass(rule.id, Date()) != nil { visited[rule.id] = (pid, browser) }
            uncover()
        case .block(let id):
            guard let frame = Windows.front(of: pid, near: bounds) else { return uncover() }
            let arriving = covered == nil
            if arriving { model.birdAway = true }
            model.present(id, browser: browser)
            covered = (pid, bounds)
            shield.show(at: frame, strip: browser != nil)
            if arriving { bringBird() }
            if uptime - lastMove > 0.5 { schedule(every: 0.1) }
        }
    }

    private func uncover() {
        guard covered != nil else { return }
        if model.isLeaving { sendBirdHome() } else { courier.hide() }
        model.dismissShield()
        covered = nil
        shield.hide()
        clearEdges()
        schedule(every: 1)
    }

    // MARK: Between the menu bar and the page

    private var perch: CGRect? {
        let page = shield.frame
        return PauseLayout(page.size).perch(in: page.size).map { CGRect(x: page.minX + $0.minX, y: page.maxY - $0.maxY, width: $0.width, height: $0.height) }
    }
    /// The bird, small enough to come out of the icon.
    private func nest(_ icon: CGRect) -> CGRect { CGRect(x: icon.minX, y: icon.midY - 10, width: 26, height: 21) }
    private func bird(_ dress: Dress) -> CGImage? { Garden.bird(dress, Garden.light(model.flowers(model.shieldRule))) }

    private func bringBird() {
        guard let icon = courier.icon(near: shield.frame), let perch, let image = bird(model.dress) else { return model.birdAway = false }
        courier.send([.init(image: image, from: nest(icon), to: perch)]) { [model] in model.birdAway = false }
    }

    private func sendBirdHome() {
        guard let icon = courier.icon(near: shield.frame), let perch, let image = bird(model.dress) else { return }
        courier.send([.init(image: image, from: perch, to: nest(icon))])
    }

    /// The flowers you pulled go up to the menu bar, where they count your minutes.
    private func carry() {
        let page = shield.frame, layout = PauseLayout(page.size)
        guard let icon = courier.icon(near: page), !model.carried.isEmpty else { return }
        let light = Garden.light(model.flowers(model.shieldRule)), n = Double(model.carried.count)
        courier.send(model.carried.enumerated().compactMap { i, place in
            guard let image = Garden.piece("flor-\(Garden.Bed.kinds[place])-\(light == "noche" ? "tarde" : light)") else { return nil }
            let spot = layout.at(Garden.Bed.place(place, .pausa), in: page.size)
            let from = spot?.point ?? CGPoint(x: page.width / 2, y: page.height / 2), side = Garden.Bed.square(.pausa) * (spot?.scale ?? 0.3)
            return .init(image: image, from: CGRect(x: page.minX + from.x - side / 2, y: page.maxY - from.y - side / 2, width: side, height: side),
                         to: CGRect(x: icon.minX + 2, y: icon.midY - 9, width: 18, height: 18), wait: 0.08 * Double(i) / n)
        })
    }

    /// Done early: closes the tab if it is still in front, and only then ends the visit, so the pause never flashes.
    private func finish(_ rule: Rule) {
        onFinish()
        let visited = visited.removeValue(forKey: rule.id)
        Task {
            if let visited, let browser = visited.browser, rule.kind == .site, NSRunningApplication(processIdentifier: visited.pid)?.bundleIdentifier == browser.bundleID {
                _ = await reader.closeTab(browser, pid: visited.pid) { url in Domain.host(ofURL: url).map { Domain.matches(host: $0, domain: rule.value) } ?? false }
            } else if rule.kind == .app {
                NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == rule.value }?.hide()
                try? await Task.sleep(for: .seconds(0.4))
            }
            model.endVisit(rule.id)
            poll()
        }
    }

    private func closeTab() {
        guard let covered, let browser = model.shieldBrowser, let rule = model.shieldRule else { return }
        let domain = rule.value
        Task {
            try? await Task.sleep(for: .seconds(0.9)) // the bird says goodbye
            guard self.covered?.pid == covered.pid, model.isLeaving, model.shieldRule?.id == rule.id else { return }
            let closed = await reader.closeTab(browser, pid: covered.pid) { url in
                Domain.host(ofURL: url).map { Domain.matches(host: $0, domain: domain) } ?? false
            }
            if !closed, model.shieldRule != nil { model.stay(t("No se pudo cerrar. Ciérrala desde el navegador.", "It couldn't be closed. Close it from the browser.")) }
            poll()
        }
    }

    private func hideApp() {
        guard let covered else { return }
        let app = NSRunningApplication(processIdentifier: covered.pid), rule = model.shieldRule?.id
        Task {
            if model.isLeaving {
                try? await Task.sleep(for: .seconds(0.9)) // the bird says goodbye
                guard self.covered?.pid == covered.pid, model.isLeaving, model.shieldRule?.id == rule else { return }
            }
            app?.hide() // its answer is unreliable inside the sandbox, so look at the result instead
            try? await Task.sleep(for: .seconds(0.6))
            if app?.isHidden == false { model.stay(t("No se pudo ocultar. Usa ⌘H en la app.", "It couldn't be hidden. Use ⌘H in the app.")) }
        }
    }
}
