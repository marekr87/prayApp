import Foundation
import Testing
@testable import pray

@MainActor
struct WatchTests {
    /// The watch gets the same prayers as the phone, step by step, and every step has its text
    @Test func watchGetsThePrayersOfThePhone() throws {
        let loc = Localizer()
        let app = AppState()
        let now = Date.now
        let snapshot = WatchSnapshot.make(loc: loc, app: app, now: now)
        #expect(snapshot.days.count == 8)
        #expect(snapshot.days.first?.mysterySet == MysterySet.forToday(now).rawValue)

        // The whole rosary: the same steps as on the phone, from the Sign of the Cross
        let rosary = try #require(snapshot.prayers.first { $0.id == "rosary.glorious" })
        let phone = Sessions.rosary(.glorious)
        #expect(rosary.steps.count == phone.steps.count)
        #expect(rosary.steps.first?.title == loc.string("sign_of_the_cross", for: .rosary))
        #expect(rosary.steps.filter(\.isAnnouncement).count == 5)
        #expect(rosary.steps.first { $0.isAnnouncement }?.fruit != nil)

        // Every section opens prayers that exist, every step points to a text
        for section in snapshot.sections {
            #expect(!section.prayers.isEmpty, "\(section.id)")
            for id in section.prayers { #expect(snapshot.prayers.contains { $0.id == id }, "\(id)") }
        }
        for prayer in snapshot.prayers {
            #expect(!prayer.steps.isEmpty, "\(prayer.id)")
            for step in prayer.steps {
                #expect(snapshot.texts.indices.contains(step.text), "\(prayer.id)")
                #expect(!step.title.isEmpty && !step.title.contains("_"), "\(prayer.id): \(step.title)")
            }
        }
        #expect(snapshot.sections.map(\.id).starts(with: ["rosary", "additions", "chaplet"]))
        #expect(snapshot.sections.contains { $0.id == "angelus" })
    }

    /// The data goes to the watch compressed and comes back the same
    /// The complication on the watch face: the mysteries of the day and the streak
    @Test func complicationData() {
        let snapshot = WatchSnapshot.make(loc: Localizer(), app: AppState())
        #expect(snapshot.mysteryNames?.count == MysterySet.allCases.count)
        #expect(snapshot.mysterySymbols?.count == MysterySet.allCases.count)
        #expect(snapshot.words["streak"]?.isEmpty == false)
    }

    @Test func snapshotRoundTrips() throws {
        let snapshot = WatchSnapshot.make(loc: Localizer(), app: AppState())
        let data = try #require(WatchBridge.encode(snapshot))
        let json = try (data as NSData).decompressed(using: .lzfse) as Data
        #expect(try JSONDecoder().decode(WatchSnapshot.self, from: json) == snapshot)
        // Small enough for the connection to the watch
        #expect(data.count < 60_000)
    }
}
