import Foundation

/// What Freno may ask of its icon helper, the only part that goes online.
@objc public protocol IconFetching {
    /// A PNG of 128 px. Empty when the site has no icon, nil when it couldn't be reached.
    func fetch(_ domain: String, reply: @escaping @Sendable (Data?) -> Void)
}

public enum SiteIcon {
    public static let service = "local.freno.iconos"
    /// The side of the PNG.
    public static let side = 128

    /// Exactly what the helper makes, so nothing else is ever opened or kept.
    public static func isTile(_ data: Data) -> Bool {
        let size: [UInt8] = [0, 0, 0, UInt8(side)]
        return data.count < 1 << 20 && Array(data.prefix(24)) == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52] + size + size
    }

    /// Only this site, and only over https.
    public static func allows(_ url: URL, _ domain: String) -> Bool {
        guard url.scheme?.lowercased() == "https", url.user == nil, url.port == nil || url.port == 443, let host = url.host() else { return false }
        return Domain.matches(host: host, domain: domain)
    }

    /// The icons a page names, best first, and then the two usual places.
    public static func candidates(html: String, page: URL, domain: String) -> [URL] {
        var found: [(url: URL, score: Int)] = []
        // cut by hand and only so far: a page made to be slow to search must not be
        let tags = html.utf8.split(separator: UInt8(ascii: "<")).lazy.compactMap { piece -> String? in
            guard piece.count > 5, String(piece.prefix(4))?.lowercased() == "link", let end = piece.prefix(2000).firstIndex(of: UInt8(ascii: ">")) else { return nil }
            return String(piece[..<end])
        }
        for tag in tags.prefix(100) {
            guard let rel = attribute("rel", tag)?.lowercased().split(whereSeparator: \.isWhitespace), let href = attribute("href", tag),
                  rel.contains("icon") || rel.contains("apple-touch-icon") || rel.contains("apple-touch-icon-precomposed"),
                  let url = URL(string: href.replacingOccurrences(of: "&amp;", with: "&"), relativeTo: page)?.absoluteURL,
                  allows(url, domain), url.pathExtension.lowercased() != "svg", attribute("type", tag)?.contains("svg") != true else { continue }
            let size = attribute("sizes", tag).flatMap { $0.lowercased().split(separator: "x").first.flatMap { Int($0) } }
            found.append((url, min(size ?? (rel.contains("icon") ? 32 : 180), 512)))
        }
        // the first of two alike stays first
        let named = found.enumerated().sorted { ($1.element.score, $0.offset) < ($0.element.score, $1.offset) }.prefix(4).map(\.element.url)
        let usual = ["/apple-touch-icon.png", "/favicon.ico", "https://www.\(domain)/favicon.ico"].compactMap { URL(string: $0, relativeTo: page)?.absoluteURL }.filter { allows($0, domain) }
        var seen = Set<URL>()
        return (named + usual).filter { seen.insert($0).inserted }
    }

    private static func attribute(_ name: String, _ tag: String) -> String? {
        guard let match = tag.firstMatch(of: try! Regex("(?i)\\s\(name)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s>\"']+))")) else { return nil }
        return (1...3).lazy.compactMap { match.output[$0].substring }.first.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    }
}
