import AppKit
import Combine
import FrenoCore
import SwiftUI

@main enum Main {
    @MainActor static func main() {
        #if DEBUG
        if let out = ProcessInfo.processInfo.environment["FRENO_RENDER"] { Garden.registerFont(); return Preview.render(to: URL(fileURLWithPath: out)) }
        #endif
        let me = NSRunningApplication.current
        if let id = me.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0.processIdentifier != me.processIdentifier }) { return }
        Garden.registerFont()
        let delegate = AppDelegate()
        NSApplication.shared.delegate = delegate
        NSApplication.shared.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { NSApplication.shared.run() }
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let model = AppModel(storage: .standard)
    private var watcher: Watcher?
    private var shield: Shield?
    private let edges = Edges()
    private let courier = Courier()
    private var petals: Int?
    private var falling: Timer?
    private var item: NSStatusItem?
    private lazy var popover = Self.popover(model)
    private var menuTimer: Timer?
    private var heartbeat: Timer?
    private var keys: Any?
    private var previous: NSRunningApplication?
    private var watching: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "Freno"
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.imagePosition = .imageLeading
        item.button?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        self.item = item

        popover.delegate = self

        let shield = Shield(model: model)
        self.shield = shield
        let beat = Timer(timeInterval: 1, target: self, selector: #selector(pulse), userInfo: nil, repeats: true)
        RunLoop.main.add(beat, forMode: .common)
        heartbeat = beat

        model.refreshLogin()
        model.syncIcons()
        watching = model.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in MainActor.assumeIsolated { self?.updateItem() } }
        updateItem()
        let watcher = Watcher(model: model, shield: shield, edges: edges, courier: courier)
        courier.icon = { [weak self] in
            guard let button = self?.item?.button, let window = button.window else { return nil }
            return window.convertToScreen(button.convert(button.bounds, to: nil))
        }
        watcher.onFinish = { [weak self] in self?.popover.performClose(nil) }
        watcher.start()
        self.watcher = watcher
    }

    static func popover(_ model: AppModel) -> NSPopover {
        let popover = NSPopover()
        let host = NSHostingController(rootView: MenuView(model: model))
        host.sizingOptions = [.preferredContentSize]
        popover.contentViewController = host
        popover.behavior = .transient
        popover.hasFullSizeContent = true // the garden also fills the arrow
        return popover
    }

    func applicationWillTerminate(_ notification: Notification) {
        shield?.hide()
        edges.hide()
        courier.hide()
        model.save()
    }

    @objc private func pulse() {
        shield?.beat()
        edges.beat()
        courier.beat()
        #if DEBUG // lets a test hold the button, and freeze the app on purpose
        if ProcessInfo.processInfo.environment["FRENO_PRESS"] != nil { model.press() }
        if ProcessInfo.processInfo.environment["FRENO_FINISH"] != nil, model.visit != nil { model.finish() }
        if ProcessInfo.processInfo.environment["FRENO_LEAVE"] != nil { model.leaveHappily() }
        if ProcessInfo.processInfo.environment["FRENO_FREEZE"] != nil, model.shieldRule != nil { Thread.sleep(forTimeInterval: 60) }
        #endif
    }

    /// A flower with one petal per flower left in the garden. During a visit, the one you took: five petals, five minutes.
    private func updateItem() {
        guard let button = item?.button else { return }
        let paused = model.engine.isPaused(Date())
        let visit = paused ? nil : model.visit?.petals
        let flowers = model.flowers(model.engine.featured(Date()))
        let symbol = paused ? "pause.circle" : !model.denied.isEmpty ? "exclamationmark.triangle" : visit.map { "visita-\($0)" } ?? "flor-\(flowers)"
        let title = visit.map { " \($0) min" } ?? ""
        if button.title != title { button.title = title }
        let before = petals
        petals = visit
        guard button.image?.accessibilityDescription != symbol else { return }
        falling?.invalidate()
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: symbol) ?? visit.map { Garden.visitIcon($0) } ?? Garden.flowerIcon(flowers)
        button.image?.accessibilityDescription = symbol
        button.image?.isTemplate = true
        button.setAccessibilityLabel(visit.map { t("Freno, quedan \($0) min", "Freno, \($0) min left") } ?? "Freno")
        button.toolTip = paused ? t("Freno está en pausa", "Freno is paused") : "Freno"
        if let visit, before == visit + 1, symbol == "visita-\(visit)" { drop(visit, symbol) }
    }

    /// A petal falls, once a minute.
    private func drop(_ left: Int, _ symbol: String) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let start = Date()
        let t = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] timer in
            let done = MainActor.assumeIsolated { () -> Bool in
                let at = Date().timeIntervalSince(start) / 0.45
                self?.item?.button?.image = Garden.visitIcon(left, fall: at < 1 ? at : nil)
                self?.item?.button?.image?.accessibilityDescription = symbol
                return at >= 1 || self == nil
            }
            if done { timer.invalidate() }
        }
        RunLoop.main.add(t, forMode: .common)
        falling = t
    }

    @objc private func toggle() {
        guard let button = item?.button else { return }
        if popover.isShown { return popover.performClose(nil) }
        model.backHome()
        model.refreshLogin()
        previous = NSWorkspace.shared.frontmostApplication // gets the focus back when the menu closes
        NSApp.activate()
        model.openings += 1
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        let t = Timer(timeInterval: 0.25, target: self, selector: #selector(menuBeat), userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        menuTimer = t
        keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.modifierFlags.contains(.command), let key = event.charactersIgnoringModifiers?.lowercased() else { return event }
            let handled = MainActor.assumeIsolated { () -> Bool in
                guard let self, self.popover.isShown else { return false }
                if key == "q" { self.model.quit(); return true }
                return TextShortcuts.action(key).map { NSApp.sendAction($0, to: nil, from: nil) } ?? false
            }
            return handled ? nil : event
        }
    }

    @objc private func menuBeat() { model.menuTick() }

    func popoverDidClose(_ notification: Notification) {
        menuTimer?.invalidate()
        menuTimer = nil
        if let keys { NSEvent.removeMonitor(keys) }
        keys = nil
        model.backHome()
        if NSApp.isActive { previous?.activate() }
        previous = nil
    }
}
