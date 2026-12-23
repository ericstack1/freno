import Foundation
import Testing
@testable import FrenoCore

private let x = "site:x.com"
private let why = "responder a un cliente"
private let onX = Target.site(host: "x.com")

private var mexico: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "America/Mexico_City")!
    return c
}
private func at(_ h: Int, _ m: Int = 0, day: Int = 10, calendar: Calendar = mexico) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: h, minute: m))!
}

/// #expect can't call mutating methods, so they run before it.
private func check(_ passed: Bool, at place: SourceLocation = #_sourceLocation) { #expect(passed, sourceLocation: place) }

@Suite struct EngineTests {
    var e = Engine(calendar: mexico)
    let noon = at(12)

    /// Stays in front of x.com for `seconds`, and returns the last decision.
    @discardableResult
    mutating func stay(_ seconds: Int, from: Date, idle: Double = 0, on target: Target? = onX) -> Decision {
        var last = Decision.allow
        for i in 0..<max(1, seconds) { last = e.tick(target: target, now: from.addingTimeInterval(Double(i)), dt: 1, idle: idle) }
        return last
    }
    mutating func goIn(at now: Date) -> Bool {
        stay(1, from: now)
        pull(now)
        return e.enter(ruleID: x, now: now.addingTimeInterval(62))
    }

    /// Pulls out what a visit costs.
    mutating func pull(_ now: Date) {
        for place in e.bed(e.rule(x)!, now).reversed() { e.pick(ruleID: x, place, now: now) }
    }

    @Test mutating func onlyLimitedPlacesAreBlocked() {
        check(stay(1, from: noon) == .block(ruleID: x))
        check(stay(1, from: noon, on: .site(host: "netflix.com")) == .allow)
        check(stay(1, from: noon, on: .app(bundleID: "com.x")) == .allow)
        check(stay(1, from: noon, on: nil) == .allow)
    }

    @Test mutating func timeAloneNeverOpensTheDoor() {
        check(stay(600, from: noon) == .block(ruleID: x))
        check(!e.enter(ruleID: x, now: noon))
        pull(noon)
        check(e.enter(ruleID: x, now: noon))
        check(e.tick(target: onX, now: noon, dt: 1, idle: 0) == .allow)
    }

    @Test mutating func walkingAwayPutsTheFlowersBack() {
        stay(1, from: noon)
        pull(noon)
        e.leave(ruleID: x)
        stay(1, from: noon)
        check(!e.enter(ruleID: x, now: noon))
    }

    @Test mutating func onlyRealFlowersCountAndOnlyTheOnesNeeded() {
        let rule = e.rule(x)!
        check(!e.pick(ruleID: x, 3, now: noon)) // no pause on screen
        stay(1, from: noon)
        check(e.cost(rule) == 2)
        check(!e.pick(ruleID: x, 10, now: noon))
        check(e.pick(ruleID: x, 3, now: noon))
        check(!e.pick(ruleID: x, 3, now: noon))
        check(!e.enter(ruleID: x, reason: why, now: noon)) // a reason doesn't replace a flower
        check(e.pick(ruleID: x, 6, now: noon))
        check(!e.pick(ruleID: x, 7, now: noon))
        check(e.enter(ruleID: x, now: noon))
        check(e.flowers(rule, noon) == 8)
        check(e.open(rule, noon) == [0, 1, 2, 4, 5, 7, 8, 9])
    }

    @Test mutating func whatAVisitDoesNotUseGrowsBack() {
        let rule = e.rule(x)!
        stay(1, from: noon)
        e.pick(ruleID: x, 3, now: noon); e.pick(ruleID: x, 6, now: noon)
        check(e.enter(ruleID: x, now: noon))
        stay(60, from: noon)
        let now = noon.addingTimeInterval(60)
        check(e.flowers(rule, now) == 8)
        check(e.petals(x, now) == 4)
        e.finish(ruleID: x)
        check(e.flowers(rule, now) == 10 && e.open(rule, now).count == 10) // 1 of 20 min
        check(e.petals(x, now) == nil)
        check(e.tick(target: onX, now: now, dt: 1, idle: 0) == .block(ruleID: x))
    }

    @Test mutating func theOnesYouPulledAreTheOnesThatStayClosed() {
        let rule = e.rule(x)!
        stay(1, from: noon)
        e.pick(ruleID: x, 0, now: noon); e.pick(ruleID: x, 4, now: noon)
        check(e.enter(ruleID: x, now: noon))
        stay(300, from: noon)
        let later = noon.addingTimeInterval(400)
        check(e.open(rule, later) == [1, 2, 3, 5, 6, 7, 8, 9])
        stay(1, from: later)
        check(e.cost(rule) == 3) // 7.5 flowers of time are left, then 5
        for place in [1, 2, 9] { check(e.pick(ruleID: x, place, now: later)) }
        check(e.enter(ruleID: x, now: later))
        check(e.open(rule, later) == [3, 5, 6, 7, 8])
    }

    @Test mutating func aBigLimitStillCostsOneFlower() {
        e = Engine(state: { var s = Snapshot(); s.rules = [Rule.site("x.com", limitMinutes: 120)!]; return s }(), calendar: mexico)
        check(goIn(at: noon))
        check(e.flowers(e.rule(x)!, noon.addingTimeInterval(62)) == 9)
    }

    /// Spends the whole day, visit after visit.
    mutating func spendTheDay(from start: Date) -> Date {
        var now = start
        while e.flowers(e.rule(x)!) > 0 { check(goIn(at: now)); stay(300, from: now.addingTimeInterval(62)); now = now.addingTimeInterval(400) }
        return now
    }

    @Test mutating func withoutFlowersItBorrowsFromTomorrow() {
        let rule = e.rule(x)!
        let now = spendTheDay(from: noon)
        check(e.source(rule) == .tomorrow && e.tomorrow(rule) == 10 && e.cost(rule) == 2)
        check(goIn(at: now))
        stay(300, from: now.addingTimeInterval(62))
        check(e.tomorrow(rule) == 8 && e.flowers(rule) == 0)
        _ = e.tick(target: nil, now: at(9, day: 11), dt: 1, idle: 0)
        check(e.flowers(rule) == 8 && e.tomorrow(rule) == 10 && e.source(rule) == .today)
        _ = e.tick(target: nil, now: at(9, day: 12), dt: 1, idle: 0)
        check(e.flowers(rule) == 10) // paid once
        check(e.state.saved == 0 + 8)
    }

    @Test mutating func aBorrowedVisitCutShortTakesOnlyItsTime() {
        let rule = e.rule(x)!
        let now = spendTheDay(from: noon)
        check(goIn(at: now))
        stay(60, from: now.addingTimeInterval(62))
        e.finish(ruleID: x)
        check(e.tomorrow(rule) == 10 && e.state.owed?[x] == 60)
        stay(60, from: now.addingTimeInterval(200)) // outside, nothing is taken
        check(e.state.owed?[x] == 60)
    }

    @Test mutating func aDebtIsForgottenWhenItsDayWasSkipped() {
        let now = spendTheDay(from: noon)
        check(goIn(at: now)); stay(300, from: now.addingTimeInterval(62))
        _ = e.tick(target: nil, now: at(9, day: 13), dt: 1, idle: 0)
        check(e.flowers(e.rule(x)!) == 10)
    }

    @Test mutating func changingTheLimitWhilePullingNeverLeavesYouStuck() {
        stay(1, from: noon)
        e.pick(ruleID: x, 0, now: noon)
        e.apply(.setLimit(ruleID: x, minutes: 60), reason: why, now: noon)
        check(e.picks[x] == [] && e.cost(e.rule(x)!) == 1)
        check(e.pick(ruleID: x, 0, now: noon) && e.enter(ruleID: x, now: noon))
    }

    @Test mutating func midnightPutsBackWhatWasBeingPulled() {
        stay(1, from: at(23, 59))
        e.pick(ruleID: x, 9, now: at(23, 59))
        check(e.tick(target: onX, now: at(0, 1, day: 11), dt: 1, idle: 0) == .block(ruleID: x))
        check(e.picks[x] == [])
    }

    @Test mutating func visitsAreCounted() {
        check(e.nextVisit(x) == 1)
        check(goIn(at: noon))
        check(e.nextVisit(x) == 2)
        check(e.state.passes[x].map { $0.until.timeIntervalSince($0.from) } == 300)
    }

    @Test mutating func theWeekRemembersWhatWasLeft() {
        stay(1, from: noon)
        check(goIn(at: noon))
        stay(300, from: noon.addingTimeInterval(62)) // 5 of 20 min: 8 flowers left (7.5, rounded up)
        _ = e.tick(target: nil, now: at(9, day: 11), dt: 1, idle: 0)
        _ = e.tick(target: nil, now: at(9, day: 13), dt: 1, idle: 0) // Freno was off on the 12th
        let week = e.week(at(9, day: 13))
        check(week.map(\.flowers) == [nil, nil, nil, 8, 10, nil, 10])
        for day in 14...25 { _ = e.tick(target: nil, now: at(9, day: day), dt: 1, idle: 0) }
        check(e.state.week?.count == 6)
    }

    @Test mutating func passExpires() {
        check(goIn(at: noon))
        let entered = noon.addingTimeInterval(62)
        check(e.tick(target: onX, now: entered.addingTimeInterval(299), dt: 1, idle: 0) == .allow)
        check(e.tick(target: onX, now: entered.addingTimeInterval(300), dt: 1, idle: 0) == .block(ruleID: x))
    }

    @Test mutating func onlyActiveTimeCounts() {
        check(goIn(at: noon))
        let start = noon.addingTimeInterval(62)
        stay(60, from: start)
        stay(60, from: start, idle: 200)
        stay(60, from: start, on: nil)
        check(e.usedSeconds(x) == 60)
        _ = e.tick(target: onX, now: start, dt: 5000, idle: 0)
        check(e.usedSeconds(x) == 62)
    }

    @Test mutating func withNothingLeftTodayOrTomorrowItTakesAReason() {
        e.apply(.setLimit(ruleID: x, minutes: 5), now: noon)
        let rule = e.rule(x)!
        check(goIn(at: noon)); stay(300, from: noon.addingTimeInterval(62))
        check(e.isOverLimit(rule))
        check(goIn(at: at(13))); stay(300, from: at(13).addingTimeInterval(62))
        check(e.source(rule) == .none && e.cost(rule) == 0)
        let later = at(14)
        check(!goIn(at: later))
        check(!e.enter(ruleID: x, reason: "   nada        ", now: later))
        check(e.enter(ruleID: x, reason: why, now: later))
    }

    @Test mutating func midnightResetsTheDayButKeepsRules() {
        check(goIn(at: noon))
        stay(30, from: noon.addingTimeInterval(62))
        _ = e.tick(target: nil, now: at(0, 0, day: 11), dt: 1, idle: 0)
        check(e.usedSeconds(x) == 0)
        check(e.state.entries.isEmpty && e.state.log.isEmpty)
        check(e.state.rules.count == 1)
    }

    @Test mutating func passCrossesMidnight() {
        check(goIn(at: at(23, 56)))
        check(e.tick(target: onX, now: at(0, 1, day: 11), dt: 1, idle: 0) == .allow)
    }

    @Test mutating func clockMovedBackEndsPassAndPause() {
        check(goIn(at: noon))
        e.apply(.pause(.hour), reason: why, now: noon.addingTimeInterval(62))
        check(e.tick(target: onX, now: at(9), dt: 1, idle: 0) == .block(ruleID: x))
    }

    @Test mutating func pauseLetsEverythingThroughThenEnds() {
        check(!e.apply(.pause(.quarter), reason: "", now: noon))
        check(e.apply(.pause(.quarter), reason: why, now: noon))
        check(e.tick(target: onX, now: at(12, 14), dt: 1, idle: 0) == .allow)
        check(e.tick(target: onX, now: at(12, 15), dt: 1, idle: 0) == .block(ruleID: x))
    }

    @Test mutating func untilTomorrowEndsAtLocalMidnightEvenOnDSTDays() {
        var ny = Calendar(identifier: .gregorian)
        ny.timeZone = TimeZone(identifier: "America/New_York")!
        e = Engine(calendar: ny)
        let start = at(1, 30, day: 8, calendar: ny) // clocks jump at 2:00
        e.apply(.pause(.untilTomorrow), reason: why, now: start)
        check(e.state.pause?.until == at(0, 0, day: 9, calendar: ny))
    }

    @Test mutating func browsersAreOffUntilTurnedOn() {
        check(e.state.browsers.isEmpty)
        check(e.apply(.watch(browser: "b"), now: noon))
        check(!e.apply(.unwatch(browser: "b"), now: noon))
        check(e.state.browsers == ["b"])
        check(e.apply(.unwatch(browser: "b"), reason: why, now: noon))
        check(e.state.browsers.isEmpty)
    }

    @Test mutating func looseningIsSlowAndTighteningIsFree() {
        check(!e.apply(.remove(ruleID: x), now: noon))
        check(!e.apply(.setLimit(ruleID: x, minutes: 25), now: noon))
        check(e.apply(.setLimit(ruleID: x, minutes: 10), now: noon))
        check(e.apply(.setLimit(ruleID: x, minutes: 25), reason: why, now: noon))
        check(e.apply(.add(Rule.site("reddit.com")!), now: noon))
        check(!e.apply(.add(Rule.site("www.reddit.com")!), now: noon))
        check(e.apply(.remove(ruleID: x), reason: why, now: noon))
        check(stay(1, from: noon) == .allow)
        check(e.apply(.resume, now: noon))
    }
}

@Suite struct GardenTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func engine(_ used: [String: Double], limits: [String: Int] = [:]) -> Engine {
        var state = Snapshot()
        state.rules = used.keys.sorted().map { Rule.site($0, limitMinutes: limits[$0] ?? 20)! }
        state.usedSeconds = Dictionary(uniqueKeysWithValues: used.map { ("site:\($0.key)", $0.value) })
        return Engine(state: state)
    }

    @Test(arguments: [(0.0, 10, 20), (1, 10, 20), (120, 9, 18), (121, 9, 18), (840, 3, 6), (1199, 1, 1), (1200, 0, 0), (9000, 0, 0)])
    func flowersFollowTheTimeLeft(used: Double, flowers: Int, minutes: Int) {
        let e = engine(["x.com": used])
        #expect(e.flowers(e.state.rules[0]) == flowers)
        #expect(e.minutesLeft(e.state.rules[0]) == minutes)
    }

    @Test(arguments: [(0.0, 20, 2), (300, 20, 3), (1100, 20, 1), (0, 5, 10), (0, 10, 5), (0, 60, 1)])
    func aVisitCostsItsShareOfTheDay(used: Double, limit: Int, cost: Int) {
        let e = engine(["x.com": used], limits: ["x.com": limit])
        #expect(e.cost(e.state.rules[0]) == cost)
    }

    @Test func showsTheOneWithTheLeastLeftUnlessAnotherIsOpen() {
        var e = engine(["a.com": 0, "b.com": 1000])
        #expect(e.featured(now)?.name == "b.com")
        var state = e.state
        state.passes["site:a.com"] = Window(from: now, until: now.addingTimeInterval(300))
        e = Engine(state: state)
        #expect(e.featured(now)?.name == "a.com")
        #expect(Engine(state: { var s = Snapshot(); s.rules = []; return s }()).featured(now) == nil)
    }
}
