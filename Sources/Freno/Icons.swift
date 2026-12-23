import AppKit
import FrenoCore

/// The icons of the limited sites, one small file each. Asked for once, when a site is added.
@MainActor final class Icons {
    private let folder: URL
    private var open: [String: NSImage] = [:]
    private var asking: Set<String> = []
    /// Something new to show.
    var onChange: () -> Void = {}

    init(folder: URL) { self.folder = folder }

    private func file(_ domain: String) -> URL { folder.appendingPathComponent("\(domain).png") }

    func image(_ domain: String) -> NSImage? {
        if let image = open[domain] { return image }
        guard let data = try? Data(contentsOf: file(domain)), SiteIcon.isTile(data), let image = NSImage(data: data) else { return nil }
        open[domain] = image
        return image
    }

    /// Asks for the ones missing and forgets the ones no longer limited. A site that couldn't be reached is asked again next time.
    func sync(_ rules: [Rule]) {
        let sites = Set(rules.filter { $0.kind == .site && $0.value != "x.com" }.map(\.value))
        for old in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] where old.pathExtension == "png" {
            let domain = old.deletingPathExtension().lastPathComponent
            if !sites.contains(domain) { try? FileManager.default.removeItem(at: old); open[domain] = nil }
        }
        for site in sites where !asking.contains(site) && !FileManager.default.fileExists(atPath: file(site).path) { ask(site) }
    }

    private func ask(_ domain: String) {
        asking.insert(domain)
        let line = NSXPCConnection(serviceName: SiteIcon.service)
        line.remoteObjectInterface = NSXPCInterface(with: IconFetching.self)
        let done: @Sendable (Data?) -> Void = { [weak self] data in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.keep(domain, data) } }
        }
        line.resume()
        // called from another thread: never tied to the main one
        let helper = line.remoteObjectProxyWithErrorHandler { @Sendable _ in done(nil) } as? IconFetching
        guard let helper else { return keep(domain, nil) }
        lines[domain] = line
        helper.fetch(domain, reply: done)
    }
    private var lines: [String: NSXPCConnection] = [:]

    private func keep(_ domain: String, _ data: Data?) {
        lines.removeValue(forKey: domain)?.invalidate()
        guard asking.remove(domain) != nil, let data, data.isEmpty || SiteIcon.isTile(data) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? data.write(to: file(domain), options: .atomic)
        onChange()
    }
}
