import Foundation

/// A stretch of time with a start, so a clock moved backwards ends it instead of extending it.
public struct Window: Codable, Equatable, Sendable {
    public var from: Date
    public var until: Date
    public func contains(_ now: Date) -> Bool { now >= from && now < until }
}

public struct Entry: Codable, Equatable, Sendable {
    public var date: Date
    public var ruleID: String?
    public var reason: String
}

/// What was left in the garden when a day ended.
public struct Day: Codable, Equatable, Sendable {
    public var day: String
    public var flowers: Int
    public init(day: String, flowers: Int) { (self.day, self.flowers) = (day, flowers) }
}

/// Everything that is saved. Never holds a web address, only the limited domains.
public struct Snapshot: Codable, Equatable, Sendable {
    public var rules: [Rule] = [Rule.site("x.com")!]
    /// Browsers Freno may look at. Empty until the person turns one on.
    public var browsers: Set<String> = []
    public var day = ""
    public var usedSeconds: [String: Double] = [:]
    public var entries: [String: Int] = [:]
    public var passes: [String: Window] = [:]
    public var pause: Window?
    public var log: [Entry] = []
    /// The burst of flowers on the way in. Nil means on; optional so files saved before it still open.
    public var edges: Bool?
    /// Nil means the language of the Mac.
    public var english: Bool?
    /// The days before today, a week at most. Optional so older files still open.
    public var week: [Day]?
    /// Flowers to spend, the hats already bought, the one on, and the bird's color. Nil until they are used.
    public var saved: Int?
    public var hats: [String]?
    public var hat: String?
    public var plumage: String?
    /// The places in the garden that are closed today, in the order they closed.
    public var closed: [String: [Int]]?
    /// Flowers left while a visit lasts: the ones it costs are gone, and the unused ones grow back at its end.
    public var during: [String: Int]?
    /// Seconds already taken from tomorrow, and whose visit is taking them now.
    public var owed: [String: Double]?
    public var lent: [String]?
    public init() {}

    /// The same, with impossible values put back in range: a file changed by hand must never stop the app.
    var mended: Snapshot {
        var s = self, seen = Set<String>()
        s.rules = rules.filter { $0.kind == .app ? !$0.value.isEmpty : Domain.normalize($0.value) == $0.value }.filter { seen.insert($0.id).inserted }
        for i in s.rules.indices { s.rules[i].limitMinutes = Rule.clamp(s.rules[i].limitMinutes) }
        func day(_ seconds: Double) -> Double { seconds.isFinite ? min(86400, max(0, seconds)) : 0 }
        s.usedSeconds = usedSeconds.mapValues(day)
        s.owed = owed?.mapValues(day)
        s.entries = entries.mapValues { min(100_000, max(0, $0)) }
        s.saved = saved.map { min(1_000_000, max(0, $0)) }
        s.week = week?.map { Day(day: $0.day, flowers: min(10, max(0, $0.flowers))) }
        s.during = during?.mapValues { min(10, max(0, $0)) }
        // a visit never lasts longer than one, nor a pause longer than until tomorrow
        s.passes = passes.filter { $0.value.until.timeIntervalSince($0.value.from) <= Double(Engine.visit * 60) + 1 }
        s.pause = pause.flatMap { $0.until.timeIntervalSince($0.from) <= 26 * 3600 ? $0 : nil }
        return s
    }
}

public enum PauseLength: CaseIterable, Sendable { case quarter, hour, untilTomorrow }

public enum Change: Equatable, Sendable {
    case pause(PauseLength)
    case resume
    case add(Rule)
    case remove(ruleID: String)
    case setLimit(ruleID: String, minutes: Int)
    case watch(browser: String)
    case unwatch(browser: String)
}

/// Where the flowers for the next visit come from.
public enum Source: Equatable, Sendable { case today, tomorrow, none }

public enum Decision: Equatable, Sendable {
    case allow
    case block(ruleID: String)
}

public struct Engine: Sendable {
    public private(set) var state: Snapshot
    /// The flowers pulled out in the pause that is on screen. Never saved: walking away puts them back.
    public private(set) var picks: [String: [Int]] = [:]
    public var calendar: Calendar

    /// How long a visit lasts, in minutes.
    public static let visit = 5
    public static let minimumReason = 10
    public static let idleAfter: Double = 120

    public init(state: Snapshot = Snapshot(), calendar: Calendar = .current) {
        self.state = state
        self.calendar = calendar
    }

    // MARK: Reading

    public func rule(_ id: String) -> Rule? { state.rules.first { $0.id == id } }

    public func rule(for target: Target) -> Rule? {
        switch target {
        case .site(let host): state.rules.first { $0.kind == .site && Domain.matches(host: host, domain: $0.value) }
        case .app(let id): state.rules.first { $0.kind == .app && $0.value == id }
        }
    }

    public func usedSeconds(_ id: String) -> Double { state.usedSeconds[id] ?? 0 }
    public func isOverLimit(_ rule: Rule) -> Bool { usedSeconds(rule.id) >= Double(rule.limitMinutes * 60) }
    public func minutesLeft(_ rule: Rule) -> Int { max(0, Int(ceil(Double(rule.limitMinutes) - usedSeconds(rule.id) / 60))) }

    /// The day's budget as ten flowers. The last one stays open until the time is really gone.
    public func flowers(_ rule: Rule) -> Int {
        Self.flowers(rule, spent: usedSeconds(rule.id))
    }

    private static func flowers(_ rule: Rule, spent: Double) -> Int {
        let total = Double(rule.limitMinutes * 60)
        return min(10, max(0, Int(ceil((total - spent) * 10 / total))))
    }

    /// What the garden shows now. During a visit, the flowers it cost are gone.
    public func flowers(_ rule: Rule, _ now: Date) -> Int {
        guard pass(rule.id, now) != nil, !isLent(rule.id), let left = state.during?[rule.id] else { return flowers(rule) }
        return min(left, flowers(rule))
    }

    /// The places that are open now.
    public func open(_ rule: Rule, _ now: Date) -> [Int] {
        let shut = Set(closing(rule).prefix(10 - flowers(rule, now)))
        return (0..<10).filter { !shut.contains($0) }
    }

    /// First the ones you pulled out, then from the last one back.
    private func closing(_ rule: Rule) -> [Int] {
        let pulled = state.closed?[rule.id] ?? []
        return pulled + (0..<10).reversed().filter { !pulled.contains($0) }
    }

    /// Tomorrow's garden, less what was already taken from it.
    public func tomorrow(_ rule: Rule) -> Int { Self.flowers(rule, spent: state.owed?[rule.id] ?? 0) }
    private func isLent(_ id: String) -> Bool { state.lent?.contains(id) ?? false }

    /// Today's flowers first, then tomorrow's. With neither, only a written reason is left.
    public func source(_ rule: Rule) -> Source { flowers(rule) > 0 ? .today : tomorrow(rule) > 0 ? .tomorrow : .none }

    /// The places that can be pulled out in the pause.
    public func bed(_ rule: Rule, _ now: Date) -> [Int] {
        switch source(rule) {
        case .today: open(rule, now)
        case .tomorrow: Array(0..<tomorrow(rule))
        case .none: []
        }
    }

    /// Flowers for one visit: the time it lasts, as a share of the day. At least one.
    public func cost(_ rule: Rule) -> Int {
        let visit = Double(Self.visit * 60)
        switch source(rule) {
        case .today: return max(1, flowers(rule) - Self.flowers(rule, spent: usedSeconds(rule.id) + visit))
        case .tomorrow: return max(1, tomorrow(rule) - Self.flowers(rule, spent: (state.owed?[rule.id] ?? 0) + visit))
        case .none: return 0
        }
    }

    /// Minutes left in the visit, one petal each.
    public func petals(_ id: String, _ now: Date) -> Int? { pass(id, now).map { min(Self.visit, Int(ceil($0.until.timeIntervalSince(now) / 60))) } }

    /// The rule the garden shows: the one that is open now, or else the one with the least left.
    public func featured(_ now: Date) -> Rule? {
        state.rules.first { pass($0.id, now) != nil } ?? state.rules.min { flowers($0, now) < flowers($1, now) }
    }

    public func isPaused(_ now: Date) -> Bool { state.pause?.contains(now) ?? false }
    public func pass(_ id: String, _ now: Date) -> Window? { state.passes[id].flatMap { $0.contains(now) ? $0 : nil } }

    /// Which visit of the day the next one would be.
    public func nextVisit(_ id: String) -> Int { (state.entries[id] ?? 0) + 1 }

    /// The last seven days, today included. Nil for a day Freno wasn't running.
    public func week(_ now: Date) -> [(date: Date, flowers: Int?)] {
        (0..<7).reversed().compactMap { back in
            guard let date = calendar.date(byAdding: .day, value: -back, to: now) else { return nil }
            return (date, back == 0 ? state.rules.map { flowers($0, now) }.min() : state.week?.first { $0.day == key(date) }?.flowers)
        }
    }

    private var leastLeft: Int? { state.rules.map(flowers).min() }

    private func key(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    public static func isValidReason(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).count >= minimumReason
    }

    // MARK: Time

    /// Called about once a second, and more often while the pause is up.
    /// `dt` is time since the last call; `idle` is time since the last key or mouse event.
    public mutating func tick(target: Target?, now: Date, dt: Double, idle: Double) -> Decision {
        rollOver(now)
        guard let target, let rule = rule(for: target), !isPaused(now) else { return .allow }
        if pass(rule.id, now) != nil {
            if idle < Self.idleAfter {
                let spent = min(2, max(0, dt))
                state.usedSeconds[rule.id, default: 0] += spent
                if isLent(rule.id) { state.owed = (state.owed ?? [:]).merging([rule.id: spent]) { min($0 + $1, Double(rule.limitMinutes * 60)) } }
            }
            return .allow
        }
        if picks[rule.id] == nil { picks[rule.id] = [] }
        return .block(ruleID: rule.id)
    }

    public mutating func rollOver(_ now: Date) {
        let today = key(now)
        if state.day != today {
            if !state.day.isEmpty, let left = leastLeft {
                state.saved = saved + left // before the week changes: it is the first balance
                let kept = (state.week ?? []).filter { $0.day != state.day } + [Day(day: state.day, flowers: left)]
                state.week = Array(kept.suffix(6))
            }
            // what was borrowed opens the next day already spent; a day later it is forgotten
            let next = calendar.date(byAdding: .day, value: -1, to: now).map(key) == state.day
            state.day = today
            state.usedSeconds = next ? state.owed ?? [:] : [:]
            (state.owed, state.lent, state.closed, state.during) = (nil, nil, nil, nil)
            state.entries = [:]
            state.log = []
            picks = picks.mapValues { _ in [] }
        }
        state.passes = state.passes.filter { $0.value.contains(now) }
        if let pause = state.pause, !pause.contains(now) { state.pause = nil }
    }

    // MARK: Acting

    /// Pulls a flower out of the garden. False when it isn't there or no more are needed.
    @discardableResult
    public mutating func pick(ruleID: String, _ place: Int, now: Date) -> Bool {
        guard let rule = rule(ruleID), let had = picks[ruleID], had.count < cost(rule), !had.contains(place), bed(rule, now).contains(place) else { return false }
        picks[ruleID] = had + [place]
        return true
    }

    public mutating func putBack(ruleID: String) { if picks[ruleID] != nil { picks[ruleID] = [] } }

    /// Walked away: the flowers go back, so they never open the door later.
    public mutating func leave(ruleID: String) { picks[ruleID] = nil }

    /// Opens the way in once the flowers are out. With no flowers today or tomorrow, it takes a written reason.
    @discardableResult
    public mutating func enter(ruleID: String, reason: String = "", now: Date) -> Bool {
        guard let rule = rule(ruleID), let pulled = picks[ruleID], pulled.count == cost(rule) else { return false }
        let from = source(rule)
        guard from != .none || Self.isValidReason(reason) else { return false }
        state.lent = (state.lent ?? []).filter { $0 != ruleID } + (from == .tomorrow ? [ruleID] : [])
        if from == .today {
            let open = open(rule, now)
            state.closed = (state.closed ?? [:]).merging([ruleID: closing(rule).filter { !open.contains($0) } + pulled]) { $1 }
            state.during = (state.during ?? [:]).merging([ruleID: open.count - pulled.count]) { $1 }
        }
        state.passes[ruleID] = Window(from: now, until: now.addingTimeInterval(Double(Self.visit * 60)))
        state.entries[ruleID, default: 0] += 1
        picks[ruleID] = nil
        note(reason, ruleID, now)
        return true
    }

    /// Done early: the visit ends, and the flowers for the time it didn't use grow back.
    public mutating func finish(ruleID: String) { state.passes[ruleID] = nil }

    /// Loosening a limit takes a reason. Tightening one never does.
    public func needsFriction(_ change: Change) -> Bool {
        switch change {
        case .pause, .remove, .unwatch: true
        case .resume, .add, .watch: false
        case .setLimit(let id, let minutes): Rule.clamp(minutes) > (rule(id)?.limitMinutes ?? .max)
        }
    }

    @discardableResult
    public mutating func apply(_ change: Change, reason: String = "", now: Date) -> Bool {
        if needsFriction(change) {
            guard Self.isValidReason(reason) else { return false }
        }
        switch change {
        case .pause(let length):
            state.pause = Window(from: now, until: end(of: length, now))
            note(reason, nil, now)
        case .resume:
            state.pause = nil
        case .add(let rule):
            guard self.rule(rule.id) == nil else { return false }
            state.rules.append(rule)
        case .remove(let id):
            guard rule(id) != nil else { return false }
            state.rules.removeAll { $0.id == id }
            state.passes[id] = nil
            picks[id] = nil
            state.closed?[id] = nil
            state.owed?[id] = nil
            note(reason, id, now)
        case .setLimit(let id, let minutes):
            guard let i = state.rules.firstIndex(where: { $0.id == id }) else { return false }
            let raised = needsFriction(change)
            state.rules[i].limitMinutes = Rule.clamp(minutes)
            putBack(ruleID: id) // a visit may cost something else now
            if raised { note(reason, id, now) }
        case .watch(let id):
            state.browsers.insert(id)
        case .unwatch(let id):
            state.browsers.remove(id)
            note(reason, nil, now)
        }
        return true
    }

    /// Only a look: turning it off loosens nothing.
    public mutating func setBurst(_ on: Bool) { state.edges = on }
    public mutating func setEnglish(_ on: Bool) { state.english = on }

    /// Buys it and puts it on.
    @discardableResult
    public mutating func buy(_ hat: Hat) -> Bool {
        guard !owns(hat), saved >= hat.price else { return false }
        state.saved = saved - hat.price
        state.hats = (state.hats ?? []) + [hat.rawValue]
        state.hat = hat.rawValue
        return true
    }

    /// Nil takes it off.
    public mutating func wear(_ hat: Hat?) { if hat.map(owns) ?? true { state.hat = hat?.rawValue } }
    public mutating func changePlumage() { state.plumage = plumage.next.rawValue }

    private func end(of length: PauseLength, _ now: Date) -> Date {
        switch length {
        case .quarter: now.addingTimeInterval(15 * 60)
        case .hour: now.addingTimeInterval(60 * 60)
        case .untilTomorrow:
            calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86400)
        }
    }

    private mutating func note(_ reason: String, _ id: String?, _ now: Date) {
        state.log.append(Entry(date: now, ruleID: id, reason: String(reason.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300))))
    }
}
