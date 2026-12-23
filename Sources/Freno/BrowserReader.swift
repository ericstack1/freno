import AppKit

struct Browser: Sendable, Equatable {
    enum Family: Sendable { case safari, chromium }
    let bundleID: String
    let name: String
    let family: Family

    static let all = [
        Browser(bundleID: "com.apple.Safari", name: "Safari", family: .safari),
        Browser(bundleID: "com.google.Chrome", name: "Chrome", family: .chromium),
        Browser(bundleID: "at.studio.AsideBrowser", name: "Aside", family: .chromium),
    ]
    static func with(_ bundleID: String?) -> Browser? { all.first { $0.bundleID == bundleID } }
}

enum Reading: Sendable {
    case page(url: String, bounds: CGRect?)
    /// No window, no tab, too slow, or any other failure: nothing is limited.
    case nothing
    case denied
    case undecided
}

/// Asks a browser for the address of its front tab. Every call has a one-second limit and runs off the main thread.
struct BrowserReader: Sendable {
    private let queue = DispatchQueue(label: "freno.browser", qos: .userInitiated)
    private let consentQueue = DispatchQueue(label: "freno.consent")

    func read(_ browser: Browser, pid: pid_t) async -> Reading {
        await run(on: queue) { AppleEvents.read(browser, pid: pid) }
    }

    /// Shows the macOS permission dialog. Returns when the person answers it.
    func askConsent(pid: pid_t) async -> Bool {
        await run(on: consentQueue) { AppleEvents.permission(pid: pid, ask: true) == noErr }
    }

    /// Closes the front tab, but only if `stillLimited` accepts the address it shows at that moment.
    func closeTab(_ browser: Browser, pid: pid_t, stillLimited: @escaping @Sendable (String) -> Bool) async -> Bool {
        await run(on: queue) {
            guard case .page(let url, _) = AppleEvents.read(browser, pid: pid), stillLimited(url) else { return false }
            return AppleEvents.closeTab(browser, pid: pid)
        }
    }

    private func run<T: Sendable>(on queue: DispatchQueue, _ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { done in queue.async { done.resume(returning: work()) } }
    }
}

private enum AppleEvents {
    static func permission(pid: pid_t, ask: Bool) -> OSStatus {
        let target = NSAppleEventDescriptor(processIdentifier: pid)
        guard let desc = target.aeDesc else { return OSStatus(procNotFound) }
        return AEDeterminePermissionToAutomateTarget(desc, code("****"), code("****"), ask)
    }

    static func read(_ browser: Browser, pid: pid_t) -> Reading {
        switch permission(pid: pid, ask: false) {
        case noErr: break
        case OSStatus(errAEEventNotPermitted): return .denied
        case -1744: return .undecided // errAEEventWouldRequireUserConsent
        default: return .nothing
        }
        do {
            guard let url = try get(property(browser.family == .safari ? "pURL" : "URL ", of: tab(browser)), pid)?.stringValue,
                  !url.isEmpty else { return .nothing }
            let bounds = try? get(property("pbnd", of: frontWindow), pid)
            return .page(url: url, bounds: bounds.flatMap(rect))
        } catch let error as NSError {
            return error.code == Int(errAEEventNotPermitted) ? .denied : .nothing
        }
    }

    static func closeTab(_ browser: Browser, pid: pid_t) -> Bool {
        let event = NSAppleEventDescriptor(eventClass: code("core"), eventID: code("clos"), targetDescriptor: .init(processIdentifier: pid),
                                           returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        event.setParam(tab(browser), forKeyword: code("----"))
        return (try? event.sendEvent(options: [.waitForReply, .neverInteract], timeout: 1)) != nil
    }

    private static var frontWindow: NSAppleEventDescriptor {
        specifier(want: "cwin", form: "indx", data: NSAppleEventDescriptor(int32: 1), from: .null())
    }
    private static func tab(_ browser: Browser) -> NSAppleEventDescriptor {
        property(browser.family == .safari ? "cTab" : "acTa", of: frontWindow)
    }
    private static func property(_ name: String, of parent: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
        specifier(want: "prop", form: "prop", data: NSAppleEventDescriptor(typeCode: code(name)), from: parent)
    }
    private static func specifier(want: String, form: String, data: NSAppleEventDescriptor, from: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
        let record = NSAppleEventDescriptor.record()
        record.setDescriptor(.init(typeCode: code(want)), forKeyword: code("want"))
        record.setDescriptor(.init(enumCode: code(form)), forKeyword: code("form"))
        record.setDescriptor(data, forKeyword: code("seld"))
        record.setDescriptor(from, forKeyword: code("from"))
        return record.coerce(toDescriptorType: code("obj ")) ?? record
    }
    private static func get(_ object: NSAppleEventDescriptor, _ pid: pid_t) throws -> NSAppleEventDescriptor? {
        let event = NSAppleEventDescriptor(eventClass: code("core"), eventID: code("getd"), targetDescriptor: .init(processIdentifier: pid),
                                           returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        event.setParam(object, forKeyword: code("----"))
        return try event.sendEvent(options: [.waitForReply, .neverInteract], timeout: 1).paramDescriptor(forKeyword: code("----"))
    }

    /// Window bounds arrive as a list (left, top, right, bottom) or as a QuickDraw rectangle (top, left, bottom, right).
    private static func rect(_ d: NSAppleEventDescriptor) -> CGRect? {
        var edges: [CGFloat] = []
        if d.descriptorType == code("qdrt"), d.data.count == 8 {
            let v = d.data.withUnsafeBytes { raw in (0..<4).map { CGFloat(raw.loadUnaligned(fromByteOffset: $0 * 2, as: Int16.self)) } }
            edges = [v[1], v[0], v[3], v[2]]
        } else if d.numberOfItems == 4 {
            edges = (1...4).compactMap { d.atIndex($0).map { CGFloat($0.int32Value) } }
        }
        guard edges.count == 4, edges[2] > edges[0], edges[3] > edges[1] else { return nil }
        return CGRect(x: edges[0], y: edges[1], width: edges[2] - edges[0], height: edges[3] - edges[1])
    }

    private static func code(_ s: String) -> FourCharCode { s.utf8.reduce(0) { $0 << 8 | FourCharCode($1) } }
}
