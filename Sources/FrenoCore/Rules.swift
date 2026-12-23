import Foundation

/// A limited site or app, with its daily budget.
public struct Rule: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable { case site, app }
    public var kind: Kind
    /// A domain ("x.com") or a bundle identifier.
    public var value: String
    public var name: String
    public var limitMinutes: Int

    public var id: String { "\(kind.rawValue):\(value)" }

    public init(kind: Kind, value: String, name: String, limitMinutes: Int = Rule.defaultLimit) {
        self.kind = kind
        self.value = value
        self.name = name
        self.limitMinutes = Rule.clamp(limitMinutes)
    }

    public static let defaultLimit = 20
    public static func clamp(_ minutes: Int) -> Int { min(480, max(5, minutes)) }

    public static func site(_ input: String, limitMinutes: Int = defaultLimit) -> Rule? {
        guard let domain = Domain.normalize(input) else { return nil }
        return Rule(kind: .site, value: domain, name: domain, limitMinutes: limitMinutes)
    }
}

/// What is in front right now.
public enum Target: Equatable, Sendable {
    case site(host: String)
    case app(bundleID: String)
}

public enum Domain {
    /// Names that are the same place.
    private static let aliases = [
        "twitter.com": "x.com", "youtu.be": "youtube.com", "fb.com": "facebook.com", "redd.it": "reddit.com",
    ]
    private static let sharedSuffixes: Set<String> = ["com", "co", "org", "net", "gob", "gov", "edu", "ac"]

    /// The host of a web address. Nil for anything that isn't http(s).
    public static func host(ofURL string: String) -> String? {
        guard let parts = URLComponents(string: string),
              let scheme = parts.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = parts.host else { return nil }
        return clean(host)
    }

    /// Turns what someone types ("https://www.X.com/home") into a domain to limit.
    public static func normalize(_ input: String) -> String? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, var host = host(ofURL: text.contains("://") ? text : "https://\(text)") else { return nil }
        if host.hasPrefix("www.") { host.removeFirst(4) }
        let labels = host.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard labels.count >= 2, let top = labels.last, top.count >= 2, top.contains(where: \.isLetter),
              labels.allSatisfy(validLabel) else { return nil }
        // "com.mx" would limit half the country.
        if labels.count == 2, top.count == 2, sharedSuffixes.contains(labels[0]) { return nil }
        return aliases[host] ?? host
    }

    /// True for the domain itself, its subdomains, and its other names. Never for look-alikes.
    public static func matches(host: String, domain: String) -> Bool {
        let host = clean(host)
        let names = [domain] + aliases.filter { $0.value == domain }.map(\.key)
        return names.contains { host == $0 || host.hasSuffix(".\($0)") }
    }

    private static func clean(_ host: String) -> String {
        var host = host.lowercased()
        while host.hasSuffix(".") { host.removeLast() }
        return host
    }

    private static func validLabel(_ label: String) -> Bool {
        !label.isEmpty && label.count <= 63 && !label.hasPrefix("-") && !label.hasSuffix("-")
            && label.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
    }
}
