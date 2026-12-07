import Foundation
import Testing
@testable import pray

struct PompeianCompletionTests {

    @Test func firstTwoPartsAreReportedAsParts() {
        var progress = PompeianProgress()
        #expect(progress.complete(.joyfull) == .pompeianPart(.joyfull, day: 1, partsDone: 1))
        #expect(progress.complete(.sorrowful) == .pompeianPart(.sorrowful, day: 1, partsDone: 2))
        #expect(progress.day == 1)
    }

    @Test func thirdPartCompletesTheDay() {
        var progress = PompeianProgress()
        _ = progress.complete(.joyfull)
        _ = progress.complete(.sorrowful)
        #expect(progress.complete(.glorious) == .pompeianDay(1))
        #expect(progress.day == 2)
        #expect(progress.done.isEmpty)
    }

    @Test func repeatingAPartDoesNotCountTwice() {
        var progress = PompeianProgress()
        _ = progress.complete(.joyfull)
        #expect(progress.complete(.joyfull) == .pompeianPart(.joyfull, day: 1, partsDone: 1))
    }

    @Test func lastDayFinishesNovena() {
        var progress = PompeianProgress(day: 54, done: ["joyfull", "sorrowful"])
        #expect(progress.complete(.glorious) == .pompeianDay(54))
        #expect(progress.isFinished)
        // Further parts after finishing do not change the progress
        #expect(progress.complete(.joyfull) == .pompeianPart(.joyfull, day: 54, partsDone: 3))
        #expect(progress.day == 55)
    }
}

@MainActor
struct CompletionTextTests {

    private let loc = Localizer()

    private func completion(_ kind: PrayerCompletion.Kind) -> PrayerCompletion {
        PrayerCompletion(kind: kind, date: .now)
    }

    @Test func sessionIdsMatchLog() {
        #expect(completion(.rosary(.luminous)).sessionId == "rosary.luminous")
        #expect(completion(.chaplet).sessionId == "chaplet")
        #expect(completion(.angelus("regina")).sessionId == "regina")
        #expect(completion(.pompeianPart(.sorrowful, day: 3, partsDone: 2)).sessionId == "pompeian.sorrowful")
    }

    @Test func dayTitleContainsDayNumber() {
        let title = loc.completionTitle(completion(.pompeianDay(12)))
        #expect(title.contains("12"))
        #expect(!title.contains("%d"))
        #expect(title == loc.string("ui_novena_day_finished").replacingOccurrences(of: "%d", with: "12"))
    }

    @Test func lastDayShowsNovenaFinished() {
        #expect(loc.completionTitle(completion(.pompeianDay(54))) == loc.string("ui_novena_finished"))
    }

    @Test func partSubtitleShowsDayAndParts() {
        let subtitle = loc.completionSubtitle(completion(.pompeianPart(.sorrowful, day: 7, partsDone: 2)))
        #expect(subtitle.contains("7 / 54"))
        #expect(subtitle.contains("2 / 3"))
        #expect(!subtitle.contains("%d"))
    }

    @Test func daySubtitleShowsPhase() {
        let petition = loc.completionSubtitle(completion(.pompeianDay(27)))
        let thanksgiving = loc.completionSubtitle(completion(.pompeianDay(28)))
        #expect(petition.contains(loc.string("ui_petition")))
        #expect(thanksgiving.contains(loc.string("ui_thanksgiving")))
    }

    @Test func completionTextsExistInEveryLanguage() {
        let keys = ["ui_prayer_finished", "ui_novena_part_finished", "ui_novena_day_finished",
                    "ui_novena_finished", "ui_parts_today", "ui_done"]
        for key in keys {
            for language in AppLanguage.allCases {
                #expect(Extras.value(key, code: language.code)?.isEmpty == false, "\(key) [\(language.code)]")
            }
        }
    }
}
