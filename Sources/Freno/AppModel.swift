import AppKit
import FrenoCore
import ServiceManagement

/// The app's state: the rules engine, plus what the two screens show.
@MainActor final class AppModel: ObservableObject {
    enum Page: Equatable { case home, settings, friction, permission, store }

    @Published private(set) var engine: Engine
    @Published private(set) var denied: Set<String> = []
    @Published var now = Date()

    // The pause over a page
    @Published var shieldRule: Rule?
    /// A flower is in the hand.
    @Published private(set) var isPulling = false
    /// The one the space bar is pulling.
    @Published private(set) var lifted: Int?
    /// The bird is on its way from the menu bar.
    @Published var birdAway = false
    /// The pause came back because a visit ended.
    @Published private(set) var timeIsUp = false
    private var inside: (id: String, at: Date)?
    /// The flowers that open the way in, for their trip to the menu bar.
    private(set) var carried: [Int] = []
    @Published var shieldReason = ""
    /// The good choice was made: a moment with the bird, then the tab closes.
    @Published private(set) var isLeaving = false
    /// The way in is being held down.
    @Published private(set) var isHolding = false
    /// Already in: the pause is only fading, and must not change any more.
    @Published private(set) var isEntering = false
    static let hold = 0.8
    private var holdTimer: Timer?
    @Published var shieldNote: String?
    @Published var shieldBrowser: Browser?

    // The bird
    /// A hat on the bird before it is paid for, only in the store.
    @Published private(set) var trying: Hat?
    @Published private var pokes = 0
    @Published private var joy = false

    // The menu
    @Published var page = Page.home { didSet { trying = nil } }
    private var origin = Page.home
    @Published var draft: Change?
    @Published var draftReason = ""
    /// The browser about to be turned on, while the permission is explained.
    @Published private(set) var asking: Browser?
    /// How many times the menu has opened, so its week blooms each time.
    @Published var openings = 0 { didSet { trying = nil } }
    @Published var newSite = ""
    @Published var siteError: String?
    @Published private(set) var opensAtLogin = false
    @Published var loginError: String?

    var onChange: () -> Void = {}
    var onHold: (Bool) -> Void = { _ in }
    var onEnter: () -> Void = {}
    var onCloseTab: () -> Void = {}
    var onHideApp: () -> Void = {}
    var onFinish: (Rule) -> Void = { _ in }

    private let storage: Storage
    private let icons: Icons
    /// Goes up when a site's icon arrives.
    @Published private(set) var faces = 0
    private var savedAt = Date.distantPast

    init(storage: Storage) {
        self.storage = storage
        icons = Icons(folder: storage.file.deletingLastPathComponent().appendingPathComponent("iconos", isDirectory: true))
        engine = Engine(state: storage.load())
        engine.rollOver(Date())
        Language.english = isEnglish
        Logo.icons = icons
        icons.onChange = { [weak self] in self?.faces += 1 }
    }

    /// Asks for the icons that are missing.
    func syncIcons() { icons.sync(engine.state.rules) }

    /// The bird closes its eyes for a moment now and then.
    var blinks: Bool {
        #if DEBUG // the clock stands still in the previews
        if ProcessInfo.processInfo.environment["FRENO_RENDER"] != nil { return false }
        #endif
        return Int(now.timeIntervalSinceReferenceDate * 4) % 22 == 0
    }

    // MARK: Time

    func tick(target: Target?, dt: Double, idle: Double) -> Decision {
        now = Date()
        let decision = engine.tick(target: target, now: now, dt: dt, idle: idle)
        if let rule = target.flatMap({ engine.rule(for: $0) }), engine.pass(rule.id, now) != nil { inside = (rule.id, now) }
        if now.timeIntervalSince(savedAt) > 15 || now < savedAt { save() }
        return decision
    }

    /// While the menu is open.
    func menuTick() {
        now = Date()
        engine.rollOver(now)
    }

    func save() {
        savedAt = Date()
        storage.save(engine.state)
    }

    // MARK: The pause

    func present(_ ruleID: String, browser: Browser?) {
        guard shieldRule?.id != ruleID, let rule = engine.rule(ruleID) else { return }
        if let old = shieldRule { engine.leave(ruleID: old.id) }
        shieldRule = rule
        shieldBrowser = browser
        shieldReason = ""
        isLeaving = false
        shieldNote = nil
        isEntering = false
        (isPulling, lifted) = (false, nil)
        timeIsUp = inside.map { $0.id == ruleID && now.timeIntervalSince($0.at) < 4 } ?? false
        inside = nil
    }

    /// Flowers to show: a rule's, or a full garden when nothing is limited.
    func flowers(_ rule: Rule?) -> Int { rule.map { engine.flowers($0, now) } ?? 10 }
    func open(_ rule: Rule?) -> [Int] { rule.map { engine.open($0, now) } ?? Array(0..<10) }

    var picks: [Int] { shieldRule.flatMap { engine.picks[$0.id] } ?? [] }
    var canEnter: Bool {
        guard let rule = shieldRule, !isEntering, !isLeaving, engine.picks[rule.id]?.count == engine.cost(rule) else { return false }
        return engine.source(rule) != .none || Engine.isValidReason(shieldReason)
    }

    /// Closing the tab is the one thing worth celebrating.
    func leaveHappily() {
        guard shieldRule != nil, !isLeaving, !isEntering, !isHolding else { return }
        isLeaving = true
        shieldNote = nil
        engine.putBack(ruleID: shieldRule!.id)
        if shieldBrowser == nil { onHideApp() } else { onCloseTab() }
    }

    /// It didn't close: back to the choice.
    func stay(_ note: String) {
        isLeaving = false
        shieldNote = note
    }

    func pull(_ on: Bool) { isPulling = on }

    /// A flower came off. The last one it costs opens the way in.
    func pluck(_ place: Int) {
        guard let rule = shieldRule, !isEntering, !isLeaving, engine.pick(ruleID: rule.id, place, now: Date()) else { return }
        if canEnter { enter() }
    }

    /// The space bar held down pulls the next flower. With none left, the button does the same after the reason.
    /// Letting go early undoes it.
    func press() {
        guard let rule = shieldRule, !isHolding, !isEntering, !isLeaving, !isPulling else { return }
        if engine.source(rule) == .none {
            guard canEnter else { return }
            onHold(true)
        } else {
            guard let next = engine.bed(rule, Date()).last(where: { !picks.contains($0) }) else { return }
            lifted = next
        }
        isHolding = true
        let t = Timer(timeInterval: Self.hold, target: self, selector: #selector(holdEnded), userInfo: nil, repeats: false)
        RunLoop.main.add(t, forMode: .common)
        holdTimer = t
    }

    func release() {
        guard isHolding else { return }
        holdTimer?.invalidate()
        holdTimer = nil
        isHolding = false
        if lifted == nil { onHold(false) }
        lifted = nil
    }

    @objc private func holdEnded() {
        holdTimer = nil
        isHolding = false
        if let place = lifted {
            lifted = nil
            pluck(place)
        } else { enter() }
    }

    func enter() {
        guard canEnter, let rule = shieldRule else { return onHold(false) }
        isEntering = true
        carried = picks
        guard engine.enter(ruleID: rule.id, reason: shieldReason, now: Date()) else { isEntering = false; return onHold(false) }
        save()
        onEnter()
    }

    /// The pause is gone from the screen.
    func dismissShield() {
        release()
        if let rule = shieldRule { engine.leave(ruleID: rule.id) }
        shieldRule = nil
        (isEntering, isLeaving, isPulling, birdAway) = (false, false, false, false)
    }

    // MARK: The visit

    /// The visit that is going on, and its petals.
    var visit: (rule: Rule, petals: Int)? {
        engine.state.rules.lazy.compactMap { [engine, now] rule in engine.petals(rule.id, now).map { (rule, $0) } }.min { ($0.0.id == inside?.id ? 0 : 1, $0.1) < ($1.0.id == inside?.id ? 0 : 1, $1.1) }
    }

    /// "I'm done", from the menu bar: first the tab closes, then the visit ends.
    func finish() { if let visit { onFinish(visit.rule) } }

    func endVisit(_ id: String) {
        engine.finish(ruleID: id)
        inside = nil
        save()
    }

    // MARK: The bird and its hats

    /// What the pause shows: never a hat that isn't bought.
    var dress: Dress { Dress(plumage: engine.plumage, hat: engine.hat, pokes: pokes, joy: joy, away: birdAway && shieldRule != nil) }
    var dressTrying: Dress { Dress(plumage: engine.plumage, hat: trying ?? engine.hat, pokes: pokes, joy: joy) }

    func poke() {
        engine.changePlumage()
        save()
        pokes += 1
        joy = true
        let mine = pokes
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in if self?.pokes == mine { self?.joy = false } }
    }

    /// Yours goes on or comes off; another one is tried on.
    func pick(_ hat: Hat) {
        if engine.owns(hat) {
            engine.wear(trying == nil && engine.hat == hat ? nil : hat)
            trying = nil
            save()
        } else { trying = trying == hat ? nil : hat }
    }

    func buy() {
        guard let hat = trying, engine.buy(hat) else { return }
        trying = nil
        save()
    }

    // MARK: Changes

    func request(_ change: Change) {
        if engine.needsFriction(change) {
            if page != .friction { origin = page }
            draft = change
            draftReason = ""
            page = .friction
        } else {
            commit(change)
        }
    }

    var canConfirm: Bool { Engine.isValidReason(draftReason) }

    func confirmDraft() {
        guard let draft, engine.apply(draft, reason: draftReason, now: Date()) else { return }
        closeDraft()
        save()
        syncIcons()
        onChange()
    }

    private func commit(_ change: Change) {
        guard engine.apply(change, now: Date()) else { return }
        save()
        syncIcons()
        onChange()
    }

    func backHome() {
        origin = .home
        closeDraft()
    }

    /// Back to where the change was asked for.
    func closeDraft() {
        page = origin
        draft = nil
        draftReason = ""
    }

    func addSite() {
        guard let rule = Rule.site(newSite) else {
            siteError = t("Escribe un dominio, por ejemplo reddit.com", "Type a domain, for example reddit.com")
            return
        }
        guard engine.rule(rule.id) == nil else {
            siteError = t("\(rule.name) ya está en la lista", "\(rule.name) is already on the list")
            return
        }
        siteError = nil
        newSite = ""
        commit(.add(rule))
    }

    /// Open apps that can be limited. Browsers are left out: their sites are what gets limited.
    var candidates: [(id: String, name: String)] {
        let skipped = Set(Browser.all.map(\.bundleID) + ["com.apple.finder", "com.apple.systempreferences", Bundle.main.bundleIdentifier ?? ""])
        return NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy == .regular, let id = app.bundleIdentifier, let name = app.localizedName,
                  !skipped.contains(id), engine.rule("app:\(id)") == nil else { return nil }
            return (id, name)
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func addApp(_ id: String, _ name: String) { commit(.add(Rule(kind: .app, value: id, name: name))) }

    // MARK: System

    /// Supported browsers on this Mac.
    let installed = Browser.all.filter { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0.bundleID) != nil }

    func setWatched(_ browser: Browser, _ on: Bool) {
        if !on { setDenied(browser.bundleID, false) }
        guard on else { return request(.unwatch(browser: browser.bundleID)) }
        asking = browser
        page = .permission
    }

    /// The permission has been explained: macOS asks for it the next time that browser is in front.
    func answerPermission(_ yes: Bool) {
        if yes, let asking { commit(.watch(browser: asking.bundleID)) }
        asking = nil
        page = .settings
    }

    func setDenied(_ id: String, _ on: Bool) {
        if on != denied.contains(id) { if on { denied.insert(id) } else { denied.remove(id) } }
    }

    var showsBurst: Bool { engine.state.edges ?? true }
    func setBurst(_ on: Bool) {
        engine.setBurst(on)
        save()
        onChange()
    }

    /// Until someone chooses, the language of the Mac.
    var isEnglish: Bool { engine.state.english ?? !(Locale.preferredLanguages.first ?? "es").hasPrefix("es") }
    func setEnglish(_ on: Bool) {
        Language.english = on
        engine.setEnglish(on)
        (siteError, loginError) = (nil, nil) // written in the other language
        save()
        onChange()
    }

    func refreshLogin() { opensAtLogin = SMAppService.mainApp.status == .enabled }

    func setOpensAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch { loginError = t("macOS no permitió el cambio. Revisa Ajustes › General › Ítems de inicio.", "macOS didn't allow the change. Check Settings › General › Login Items.") }
        refreshLogin()
    }

    func openAutomationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") { NSWorkspace.shared.open(url) }
    }

    /// The way out. No question.
    func quit() { NSApp.terminate(nil) }
}
