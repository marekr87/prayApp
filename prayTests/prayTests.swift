import Foundation
import Testing
@testable import pray

/// A fixed calendar (UTC) so results do not depend on the device time zone.
let testCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

/// A date in the test calendar
func date(day: Int, _ hour: Int = 12, _ minute: Int = 0, month: Int = 3, year: Int = 2026) -> Date {
    testCalendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

/// Entry for a prayer started one hour before it finished (so on the same day if hour ≥ 1)
func entry(_ sessionId: String, _ finished: Date, startedAt: Date? = nil) -> PrayerLogEntry {
    PrayerLogEntry(date: finished, sessionId: sessionId,
                   startedAt: startedAt ?? finished.addingTimeInterval(-3600))
}

// MARK: - Models

struct ModelsTests {

    @Test("Część różańca według dnia tygodnia", arguments: [
        (1, MysterySet.glorious),   // Sunday
        (2, .joyfull),              // Monday
        (3, .sorrowful),
        (4, .glorious),
        (5, .luminous),             // Thursday
        (6, .sorrowful),
        (7, .joyfull),              // Saturday
    ])
    func mysteryForWeekday(weekday: Int, expected: MysterySet) {
        #expect(MysterySet.forWeekday(weekday) == expected)
    }

    @Test func weekdayIndexesCoverWholeWeekOnce() {
        let all = MysterySet.allCases.flatMap(\.weekdayIndexes).sorted()
        #expect(all == Array(0...6))
    }

    @Test func rosaryHasExpectedSteps() {
        let session = Sessions.rosary(.glorious)
        // Introduction 8 steps + 5 decades of 14 steps + 3 closing steps
        #expect(session.steps.count == 81)
        #expect(session.steps.map(\.id) == Array(0..<81))
        #expect(session.steps.filter(\.isAnnouncement).count == 5)
        #expect(session.steps.filter { $0.titleKey == "hail_mary" }.count == 53)
        #expect(session.id == "rosary.glorious")
    }

    /// The introduction ends like every decade: Glory Be, then O My Jesus, before the first mystery
    @Test func introductionEndsWithOMyJesus() {
        for set in MysterySet.allCases {
            let steps = Sessions.rosary(set).steps
            let firstAnnouncement = steps.firstIndex(where: \.isAnnouncement)!
            #expect(steps[firstAnnouncement - 2].titleKey == "glory_be", "\(set)")
            #expect(steps[firstAnnouncement - 1].titleKey == "o_my_jesus", "\(set)")
            #expect(steps[firstAnnouncement - 1].decade == nil, "\(set) – still part of the introduction")
            // O My Jesus is prayed six times: after the introduction and after every decade
            #expect(steps.filter { $0.titleKey == "o_my_jesus" }.count == 6)
        }
        // The same in the parts of the Pompeian novena
        #expect(Sessions.pompeianPart(.joyfull).steps.filter { $0.titleKey == "o_my_jesus" }.count == 6)
    }

    @Test func pompeianPartUsesOwnIdAndDomain() {
        let session = Sessions.pompeianPart(.sorrowful)
        #expect(session.id == "pompeian.sorrowful")
        #expect(session.domain == .pompeian)
        #expect(session.steps.count == Sessions.rosary(.sorrowful).steps.count)
    }

    @Test func chapletHasExpectedSteps() {
        let session = Sessions.chaplet()
        // Introduction 4 + 5 × 11 + 3 × Holy God + 2 optional prayers
        #expect(session.steps.count == 64)
        #expect(session.steps.filter { $0.titleKey == "chaplet_passion" }.count == 50)
        #expect(session.steps.suffix(2).allSatisfy { $0.isOptional })
        #expect(session.steps.dropLast(2).allSatisfy { !$0.isOptional })
    }

    @Test func sessionInfoParsesIds() {
        #expect(SessionInfo.mysterySet(for: "rosary.luminous") == .luminous)
        #expect(SessionInfo.mysterySet(for: "pompeian.joyfull") == .joyfull)
        #expect(SessionInfo.mysterySet(for: "chaplet") == nil)
        #expect(SessionInfo.titleKey(for: "chaplet") == "text_chaplet")
        #expect(SessionInfo.titleKey(for: "pompeian.glorious") == "text_pompeian")
        #expect(SessionInfo.titleKey(for: "rosary.glorious") == "text_rosary")
    }

    @Test func rosarySectionsAreIntroFiveDecadesAndEnding() {
        let session = Sessions.rosary(.joyfull)
        let sections = session.sections
        #expect(sections.map(\.kind) == [.intro, .decade(1), .decade(2), .decade(3), .decade(4), .decade(5), .ending])
        #expect(sections.map { $0.steps.count } == [8, 14, 14, 14, 14, 14, 3])
        // Sections cover every step exactly once and in order
        #expect(sections.flatMap(\.steps).map(\.id) == session.steps.map(\.id))
    }

    @Test func chapletSectionsEndWithHolyGodAndOptionalPrayers() {
        let sections = Sessions.chaplet().sections
        #expect(sections.map(\.kind) == [.intro, .decade(1), .decade(2), .decade(3), .decade(4), .decade(5), .ending])
        #expect(sections.map { $0.steps.count } == [4, 11, 11, 11, 11, 11, 5])
    }

    @Test func beadLabelsOnlyForCountedRepetitions() {
        let session = Sessions.rosary(.glorious)
        let decade = session.sections.first { $0.kind == .decade(1) }!.steps
        let labels = decade.map { session.beadLabel(for: $0) }
        // Announcement, Our Father, 10 × Hail Mary, Glory Be, O My Jesus
        #expect(labels == [nil, nil] + (1...10).map { "\($0)/10" } + [nil, nil])

        let intro = session.sections.first!.steps.compactMap { session.beadLabel(for: $0) }
        #expect(intro == ["1/3", "2/3", "3/3"])

        let chaplet = Sessions.chaplet()
        let ending = chaplet.sections.last!.steps.compactMap { chaplet.beadLabel(for: $0) }
        #expect(ending == ["1/3", "2/3", "3/3"])
    }

    @Test func pompeianProgressPhasesAndFraction() {
        var progress = PompeianProgress()
        #expect(progress.fraction == 0)
        #expect(progress.isPetition)

        progress.done = ["joyfull"]
        #expect(abs(progress.fraction - (1.0 / 3.0) / 54.0) < 1e-9)

        progress.day = 27
        #expect(progress.isPetition)
        progress.day = 28
        #expect(!progress.isPetition)

        progress.day = 55
        progress.done = []
        #expect(progress.isFinished)
        #expect(progress.displayDay == 54)
        #expect(progress.fraction == 1)
    }
}

// MARK: - Prayer day

struct PrayerDayTests {

    @Test func startedAndFinishedSameDayCounts() {
        let e = PrayerLogEntry(date: date(day: 5, 20), sessionId: "chaplet", startedAt: date(day: 5, 19))
        #expect(e.countsAsPrayerDay(calendar: testCalendar))
    }

    @Test func startedPreviousDayDoesNotCount() {
        let e = PrayerLogEntry(date: date(day: 6, 0, 15), sessionId: "chaplet", startedAt: date(day: 5, 23, 50))
        #expect(!e.countsAsPrayerDay(calendar: testCalendar))
    }

    @Test func legacyEntryWithoutStartCounts() {
        let e = PrayerLogEntry(date: date(day: 5), sessionId: "rosary.glorious")
        #expect(e.startedAt == nil)
        #expect(e.countsAsPrayerDay(calendar: testCalendar))
    }

    @Test func legacyJSONWithoutStartedAtDecodes() throws {
        // Storage format from before the start date was added
        let json = #"[{"id":"7E1C6A9B-6C1E-4B39-9B49-0D6C6F3B7A11","date":800000000,"sessionId":"chaplet"}]"#
        let decoded = try JSONDecoder().decode([PrayerLogEntry].self, from: Data(json.utf8))
        #expect(decoded.count == 1)
        #expect(decoded[0].sessionId == "chaplet")
        #expect(decoded[0].startedAt == nil)
        #expect(decoded[0].outsideApp == nil)
    }

    @Test func prayerMarkedOutsideTheAppIsKept() throws {
        let original = PrayerLogEntry(date: date(day: 5, 20), sessionId: "chaplet", startedAt: date(day: 5, 20),
                                      outsideApp: true)
        let decoded = try JSONDecoder().decode(PrayerLogEntry.self, from: JSONEncoder().encode(original))
        #expect(decoded.outsideApp == true)
        #expect(decoded.countsAsPrayerDay(calendar: testCalendar))
    }

    @Test func entryRoundTripsThroughJSON() throws {
        let original = PrayerLogEntry(date: date(day: 5, 20), sessionId: "rosary.joyfull", startedAt: date(day: 5, 19))
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(PrayerLogEntry.self, from: data)
        #expect(decoded == original)
    }
}

// MARK: - Remembered prayer start

@Suite(.serialized)
struct SessionProgressTests {

    /// A separate identifier so the app's real progress is not touched
    private let id = "test.\(UUID().uuidString)"

    @Test func markStartedAtFirstStepAlwaysResetsStart() throws {
        defer { SessionProgress.clear(id) }
        let old = Date(timeIntervalSinceNow: -86_400 * 3)
        UserDefaults.standard.set(old, forKey: "progressStart.\(id)")

        SessionProgress.markStarted(id, at: 0)

        let start = try #require(SessionProgress.startDate(id))
        #expect(start > old)
        #expect(abs(start.timeIntervalSinceNow) < 5)
    }

    @Test func markStartedMidwayKeepsExistingStart() throws {
        defer { SessionProgress.clear(id) }
        let earlier = Date(timeIntervalSinceNow: -600)
        UserDefaults.standard.set(earlier, forKey: "progressStart.\(id)")

        SessionProgress.markStarted(id, at: 12)

        #expect(SessionProgress.startDate(id) == earlier)
    }

    @Test func markStartedMidwayWithoutStartSetsIt() {
        defer { SessionProgress.clear(id) }
        SessionProgress.markStarted(id, at: 12)
        #expect(SessionProgress.startDate(id) != nil)
    }

    @Test func clearRemovesEverything() {
        SessionProgress.save(id, 7)
        SessionProgress.markStarted(id, at: 7)

        SessionProgress.clear(id)

        #expect(SessionProgress.index(id) == 0)
        #expect(SessionProgress.startDate(id) == nil)
        #expect(SessionProgress.lastActivity(id) == nil)
    }
}
