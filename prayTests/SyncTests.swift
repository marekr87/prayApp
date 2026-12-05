import Foundation
import Testing
@testable import pray

struct SyncTests {
    private func payload(log: [PrayerLogEntry] = [], removedLog: Set<UUID> = [],
                         intentions: [PrayerIntention] = [], removedIntentions: Set<UUID> = [],
                         pompeian: PompeianProgress = PompeianProgress(), pompeianUpdated: Date? = nil,
                         rosaries: Int = 0, chaplets: Int = 0) -> SyncPayload {
        SyncPayload(log: log, removedLog: removedLog, intentions: intentions, removedIntentions: removedIntentions,
                    pompeian: pompeian, pompeianUpdated: pompeianUpdated, roses: [], rosesUpdated: nil,
                    completedRosaries: rosaries, completedChaplets: chaplets)
    }

    private func entry(_ seconds: TimeInterval, _ id: String = "chaplet") -> PrayerLogEntry {
        PrayerLogEntry(date: Date(timeIntervalSince1970: seconds), sessionId: id)
    }

    /// Prayers from both devices, each once, in date order
    @Test func historiesAreJoined() {
        let shared = entry(100)
        let phone = entry(300, "rosary.joyfull"), pad = entry(200)
        let merged = SyncPayload.merge(local: payload(log: [shared, phone]), remote: payload(log: [shared, pad]))
        #expect(merged.log.map(\.id) == [shared.id, pad.id, phone.id])
    }

    /// An entry deleted on one device does not come back from the other
    @Test func deletedEntriesStayDeleted() {
        let kept = entry(100), deleted = entry(200)
        let merged = SyncPayload.merge(local: payload(log: [kept], removedLog: [deleted.id]),
                                       remote: payload(log: [kept, deleted]))
        #expect(merged.log.map(\.id) == [kept.id])
        #expect(merged.removedLog.contains(deleted.id))
    }

    /// The newer version of an intention wins; a deleted one stays deleted
    @Test func intentionsMergeByLatestChange() {
        var old = PrayerIntention(text: "For Mom", created: Date(timeIntervalSince1970: 0))
        var newer = old
        newer.text = "For Mom's health"
        newer.modified = Date(timeIntervalSince1970: 50)
        old.modified = Date(timeIntervalSince1970: 10)
        let gone = PrayerIntention(text: "Gone")
        let merged = SyncPayload.merge(local: payload(intentions: [old], removedIntentions: [gone.id]),
                                       remote: payload(intentions: [newer, gone]))
        #expect(merged.intentions.map(\.text) == ["For Mom's health"])
    }

    /// The novena comes from the device that changed it last; counters never go down
    @Test func novenaFromLatestChangeAndHigherCounters() {
        var ahead = PompeianProgress()
        ahead.day = 12
        let merged = SyncPayload.merge(
            local: payload(pompeian: PompeianProgress(), pompeianUpdated: Date(timeIntervalSince1970: 10), rosaries: 5, chaplets: 9),
            remote: payload(pompeian: ahead, pompeianUpdated: Date(timeIntervalSince1970: 20), rosaries: 7, chaplets: 3))
        #expect(merged.pompeian.day == 12)
        #expect(merged.completedRosaries == 7 && merged.completedChaplets == 9)

        // A reset done later on this device is kept
        let reset = SyncPayload.merge(
            local: payload(pompeian: PompeianProgress(), pompeianUpdated: Date(timeIntervalSince1970: 30)),
            remote: payload(pompeian: ahead, pompeianUpdated: Date(timeIntervalSince1970: 20)))
        #expect(reset.pompeian.day == 1)
    }

    /// Merging with itself changes nothing, and the payload survives JSON (as stored in iCloud)
    @Test func mergeIsStableAndRoundTrips() throws {
        let p = payload(log: [entry(1), entry(2)], intentions: [PrayerIntention(text: "Peace")], rosaries: 3)
        #expect(SyncPayload.merge(local: p, remote: p) == p)
        let data = try JSONEncoder().encode(p)
        #expect(try JSONDecoder().decode(SyncPayload.self, from: data) == p)
    }

    @Test func syncTextsExistInEveryLanguage() {
        for key in ["ui_icloud_sync", "ui_icloud_hint", "ui_icloud_unavailable", "guide_icloud_t", "guide_icloud_b"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
