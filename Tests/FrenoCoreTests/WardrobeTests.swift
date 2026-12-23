import Foundation
import Testing
@testable import FrenoCore

@Suite struct WardrobeTests {
    private let noon = Date(timeIntervalSince1970: 1_800_000_000)
    private func later(_ days: Double) -> Date { noon.addingTimeInterval(days * 86400) }

    @Test func eachDayKeepsWhatWasLeft() {
        var e = Engine()
        e.rollOver(noon)
        #expect(e.saved == 0)
        for _ in 0..<5 { e.rollOver(noon) }
        #expect(e.saved == 0) // nothing for looking, or for opening and closing
        e.rollOver(later(1))
        #expect(e.saved == 10)
        e.rollOver(later(1)); e.rollOver(later(1.01))
        #expect(e.saved == 10)
        e.rollOver(later(4)) // days without Freno earn nothing, only the one that was open
        #expect(e.saved == 20)
    }

    @Test func usedTimeEarnsLess() {
        var state = Snapshot()
        state.usedSeconds = ["site:x.com": 600]
        var e = Engine(state: state)
        e.rollOver(noon) // no day yet: starts clean
        state = e.state
        state.usedSeconds = ["site:x.com": 600]
        e = Engine(state: state)
        e.rollOver(later(1))
        #expect(e.saved == 5)
    }

    @Test func nothingLimitedEarnsNothing() {
        var state = Snapshot()
        state.rules = []
        var e = Engine(state: state)
        e.rollOver(noon); e.rollOver(later(1))
        #expect(e.saved == 0)
    }

    @Test func theWeekBeforeTheStoreCounts() {
        var state = Snapshot()
        state.day = "2027-01-15"
        state.week = [Day(day: "2027-01-13", flowers: 7), Day(day: "2027-01-14", flowers: 4)]
        var e = Engine(state: state)
        #expect(e.saved == 11)
        e.rollOver(later(3))
        #expect(e.saved == 21) // and it isn't counted twice when the week moves on
        for i in 4..<14 { e.rollOver(later(Double(i))) }
        #expect(e.saved == 121)
    }

    @Test func aHatIsPaidOnce() {
        var state = Snapshot()
        state.saved = 25
        var e = Engine(state: state)
        e.wear(.paja)
        #expect(!e.buy(.corona) && e.hat == nil && e.saved == 25)
        #expect(e.buy(.barista) && e.hat == .barista && e.saved == 5 && e.owns(.barista))
        #expect(!e.buy(.barista) && !e.buy(.paja) && e.saved == 5)
        e.wear(nil); #expect(e.hat == nil && e.owns(.barista))
        e.wear(.barista); #expect(e.hat == .barista)
    }

    @Test func colorsGoAroundAndAreSaved() throws {
        var e = Engine()
        #expect(e.plumage == .naranja)
        var seen: Set<Plumage> = []
        for _ in Plumage.allCases { e.changePlumage(); seen.insert(e.plumage) }
        #expect(seen.count == 5 && e.plumage == .naranja)
        e.changePlumage()
        let back = try JSONDecoder().decode(Snapshot.self, from: JSONEncoder().encode(e.state))
        #expect(Engine(state: back).plumage == .azul)
    }

    @Test func aFileFromBeforeTheStoreOpens() throws {
        let old = #"{"browsers":["com.apple.Safari"],"day":"2026-12-23","entries":{},"log":[],"passes":{},"rules":[{"kind":"site","limitMinutes":20,"name":"x.com","value":"x.com"}],"usedSeconds":{}}"#
        let e = Engine(state: try JSONDecoder().decode(Snapshot.self, from: Data(old.utf8)))
        #expect(e.saved == 0 && e.hat == nil && e.plumage == .naranja)
        var odd = Snapshot(); odd.hat = "otro"; odd.plumage = "otro"
        #expect(Engine(state: odd).hat == nil && Engine(state: odd).plumage == .naranja)
    }
}
