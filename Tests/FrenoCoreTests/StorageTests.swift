import Foundation
import Testing
@testable import FrenoCore

@Suite struct StorageTests {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("freno-\(UUID().uuidString)")

    @Test func firstRunHasOnlyX() { #expect(Storage(folder: folder).load().rules.map(\.value) == ["x.com"]) }

    @Test func roundTrip() {
        defer { try? FileManager.default.removeItem(at: folder) }
        var s = Snapshot()
        s.rules.append(Rule(kind: .app, value: "com.app", name: "App", limitMinutes: 30))
        s.usedSeconds["site:x.com"] = 12.5
        #expect(Storage(folder: folder).save(s))
        #expect(Storage(folder: folder).load() == s)
    }

    @Test func impossibleValuesNeverStopTheApp() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = Storage(folder: folder), now = Date(), far = now.addingTimeInterval(9e9)
        var s = Snapshot()
        s.rules = [Rule.site("x.com")!, Rule.site("x.com")!, Rule(kind: .site, value: "../../etc", name: "malo")]
        s.rules[0].limitMinutes = 0
        s.day = "2020-01-01"
        s.usedSeconds["site:x.com"] = 1e300
        s.owed = ["site:x.com": -1e300]
        s.saved = .max
        s.during = ["site:x.com": -99]
        s.closed = ["site:x.com": [99, -5, 3, 3, 3]]
        s.week = [Day(day: "x", flowers: 9999)]
        s.passes["site:x.com"] = Window(from: now, until: far)
        s.pause = Window(from: now, until: far)
        #expect(store.save(s))
        var e = Engine(state: store.load())
        #expect(e.state.rules.count == 1 && e.state.rules[0].limitMinutes == 5)
        #expect(e.pass("site:x.com", now) == nil && !e.isPaused(now)) // no endless visit, no endless pause
        #expect(e.tick(target: .site(host: "x.com"), now: now, dt: 1, idle: 0) == .block(ruleID: "site:x.com"))
        let rule = e.state.rules[0]
        #expect((0...10).contains(e.flowers(rule, now)) && e.open(rule, now).count == e.flowers(rule, now))
        #expect(e.week(now).count == 7 && e.saved <= 1_000_010)
    }

    @Test func filesFromBeforeTheEdgesStillOpen() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = Storage(folder: folder)
        var s = Snapshot()
        s.usedSeconds["site:x.com"] = 60
        s.edges = false
        #expect(s.week == nil && s.english == nil) // nor these: older files lack all three
        #expect(store.save(s))
        let text = try String(contentsOf: store.file, encoding: .utf8)
        try text.replacing("  \"edges\" : false,\n", with: "").write(to: store.file, atomically: true, encoding: .utf8)
        s.edges = nil
        #expect(store.load() == s)
    }

    @Test func damagedFileIsSetAside() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = Storage(folder: folder)
        try Data("{ roto".utf8).write(to: store.file)
        #expect(store.load() == Snapshot())
        let left = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(left.count == 1 && left[0].hasPrefix("estado-danado-"))
    }

    @Test func unwritableFolderDoesNotCrash() {
        #expect(!Storage(folder: URL(fileURLWithPath: "/dev/null/freno")).save(Snapshot()))
    }
}
