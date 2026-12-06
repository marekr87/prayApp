import Foundation
import Testing
@testable import pray

@MainActor
struct IntentsTests {
    /// "Mysteries of the day" follows the weekday; the other choices are fixed
    @Test func mysteriesChoiceMapsToParts() {
        let calendar = Calendar.current
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7))!
        #expect(RosaryMysteriesOption.today.mysterySet(on: monday) == .joyfull)
        #expect(RosaryMysteriesOption.today.mysterySet(on: monday.addingTimeInterval(3 * 86_400)) == .luminous)
        #expect(RosaryMysteriesOption.joyful.mysterySet() == .joyfull)
        #expect(RosaryMysteriesOption.luminous.mysterySet() == .luminous)
        #expect(RosaryMysteriesOption.sorrowful.mysterySet() == .sorrowful)
        #expect(RosaryMysteriesOption.glorious.mysterySet() == .glorious)
    }

    /// The raw values are stored in people's shortcuts and must never change
    @Test func mysteriesRawValuesAreStable() {
        #expect(RosaryMysteriesOption.allCases.map(\.rawValue) == ["today", "joyful", "luminous", "sorrowful", "glorious"])
    }

    /// Opening intents ask RootView for their screens
    @Test func intentsRequestScreens() async throws {
        let navigation = IntentNavigation.shared
        let rosary = StartRosaryIntent()
        rosary.mysteries = .glorious
        _ = try await rosary.perform()
        #expect(navigation.pending == [.rosaryMysteries, .rosary(.glorious)])
        _ = try await StartChapletIntent().perform()
        #expect(navigation.pending == [.chaplet])
        _ = try await OpenPompeianNovenaIntent().perform()
        #expect(navigation.pending == [.pompeian])
        navigation.pending = nil
    }
}
