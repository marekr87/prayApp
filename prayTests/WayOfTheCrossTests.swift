import Foundation
import Testing
@testable import pray

@MainActor
struct WayOfTheCrossTests {
    private let official: Set<String> = ["en", "pl"]

    @Test func publicDomainTextsAndEnglishOtherwise() {
        #expect(Set(WayOfTheCross.all.keys) == official)
        for language in AppLanguage.allCases {
            #expect(WayOfTheCross.texts(for: language)?.language == (official.contains(language.code) ? language : .english), "\(language)")
        }
    }

    @Test func fourteenStationsWithTheirReadingsAndPrayer() {
        for (code, entry) in WayOfTheCross.all {
            #expect(entry.stations.count == 14, "\(code)")
            #expect(!entry.source.isEmpty, "\(code)")
            for station in entry.stations {
                #expect(!station.title.isEmpty, "\(code) \(station.station)")
                // The versicle, the meditation, the prayer and the Our Father
                #expect(station.text.components(separatedBy: "\n\n").count >= 4, "\(code) \(station.station)")
                #expect(station.text.count > 400, "\(code) \(station.station)")
            }
            #expect(entry.opening != nil && entry.closing != nil, "\(code)")
        }
    }

    @Test func sessionHasACardForEachStation() {
        let loc = Localizer()
        let session = Sessions.wayOfTheCross(loc: loc)
        let note = WayOfTheCross.texts(for: loc.language(for: .rosary))?.language == loc.language(for: .rosary) ? 0 : 1
        #expect(session.steps.count == 16 + note)
        #expect(session.steps.map(\.id) == Array(0..<session.steps.count))
        #expect(SessionInfo.titleKey(for: session.id) == WayOfTheCross.titleKey)
    }

    @Test func goodFridayAchievement() {
        // Easter 2026 is 5 April, so Good Friday is 3 April
        let onGoodFriday = Achievements.evaluate([entry("viacrucis", date(day: 3, 15, month: 4))], calendar: testCalendar)
        #expect(onGoodFriday["viacrucis_first"]?.isUnlocked == true)
        #expect(onGoodFriday["good_friday"]?.isUnlocked == true)
        let otherFriday = Achievements.evaluate([entry("viacrucis", date(day: 27, 15, month: 3))], calendar: testCalendar)
        #expect(otherFriday["good_friday"]?.isUnlocked == false)
    }

    @Test func textsExistInEveryLanguage() {
        for key in ["text_way_of_cross", "ui_way_of_cross_hint", "ach_viacrucis_first", "ach_good_friday_desc"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
