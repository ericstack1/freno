/// What the bird can wear, paid with the flowers left at the end of each day.
public enum Hat: String, CaseIterable, Sendable {
    case paja, barista, bruja, navidad, loro, corona
    public var price: Int {
        switch self {
        case .paja: 10
        case .barista: 20
        case .bruja, .navidad: 30
        case .loro: 40
        case .corona: 60
        }
    }
}

/// The bird's colors. Free: a click brings the next one.
public enum Plumage: String, CaseIterable, Sendable {
    case naranja, azul, rosa, verde, morado
    public var next: Plumage { Self.allCases[(Self.allCases.firstIndex(of: self)! + 1) % Self.allCases.count] }
}

extension Engine {
    /// Flowers to spend. Before the first purchase or midnight, the ones from the days already kept.
    public var saved: Int { state.saved ?? (state.week ?? []).reduce(0) { $0 + $1.flowers } }
    public var hat: Hat? { state.hat.flatMap(Hat.init) }
    public var plumage: Plumage { state.plumage.flatMap(Plumage.init) ?? .naranja }
    public func owns(_ hat: Hat) -> Bool { state.hats?.contains(hat.rawValue) ?? false }
}
