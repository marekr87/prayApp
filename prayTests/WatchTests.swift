import Foundation
import Testing
@testable import pray

@MainActor
struct WatchTests {
    /// The watch gets the mysteries of the coming days, all four parts with five mysteries each
    @Test func snapshotForTheWatch() throws {
        let now = Date.now
        let snapshot = WatchBridge.snapshot(loc: Localizer(), now: now)
        #expect(snapshot.days.count == 8)
        #expect(snapshot.days.first?.mysterySet == MysterySet.forToday(now).rawValue)
        #expect(snapshot.parts.map(\.id) == MysterySet.allCases.map(\.rawValue))
        for part in snapshot.parts {
            #expect(part.mysteries.count == 5)
            #expect(!part.title.isEmpty && !part.title.hasSuffix("_title"))
            #expect(part.mysteries.allSatisfy { !$0.isEmpty && !$0.contains("_mystery_") })
        }
        let data = try JSONEncoder().encode(snapshot)
        #expect(try JSONDecoder().decode(WatchSnapshot.self, from: data) == snapshot)
    }
}
