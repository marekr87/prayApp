import Foundation
import SwiftUI
import Testing
@testable import pray

@MainActor
struct LocalizationTests {

    @Test("Nazwy modlitw: wielka litera w każdym słowie poza słowami łączącymi", arguments: [
        ("koronka do miłosierdzia bożego", AppLanguage.polish, "Koronka do Miłosierdzia Bożego"),
        ("nowenna pompejańska", .polish, "Nowenna Pompejańska"),
        ("chaplet of divine mercy", .english, "Chaplet of Divine Mercy"),
        ("chapelet de la divine miséricorde", .french, "Chapelet de la Divine Miséricorde"),
        ("coroncina della divina misericordia", .italian, "Coroncina della Divina Misericordia"),
        ("coronilla de la divina misericordia", .spanish, "Coronilla de la Divina Misericordia"),
        ("terço da divina misericórdia", .portuguese, "Terço da Divina Misericórdia"),
        ("rozenkrans van de goddelijke barmhartigheid", .dutch, "Rozenkrans van de Goddelijke Barmhartigheid"),
        ("krunica božanskog milosrđa", .croatian, "Krunica Božanskog Milosrđa"),
        ("merhamet tespih duası", .turkish, "Merhamet Tespih Duası"),
        ("różaniec", .polish, "Różaniec"),
    ])
    func titleCasing(input: String, language: AppLanguage, expected: String) {
        #expect(Localizer.titleCased(input, language: language) == expected)
    }

    @Test func minorWordAtStartIsCapitalized() {
        #expect(Localizer.titleCased("do miłosierdzia", language: .polish) == "Do Miłosierdzia")
    }

    @Test func prayerNamesExistInEveryLanguage() throws {
        let url = try #require(Bundle.main.url(forResource: "prayers", withExtension: "json"))
        let table = try JSONDecoder().decode([String: [String: String]].self, from: Data(contentsOf: url))
        for language in AppLanguage.allCases {
            let strings = try #require(table[language.rawValue], "brak języka \(language.rawValue)")
            for key in ["text_rosary", "text_chaplet", "text_pompeian"] {
                #expect(strings[key]?.isEmpty == false, "\(language.rawValue): \(key)")
            }
        }
    }

    @Test func everyAchievementHasTextsInEveryLanguage() {
        let keys = Set(Achievements.all.flatMap { [$0.titleKey, $0.descKey] })
            .union(["ui_prayer_days", "ui_prayer_days_hint", "ui_back", "ui_go_to_step", "ui_intro", "ui_ending", "ui_decade"])
        for key in keys {
            for language in AppLanguage.allCases {
                #expect(Extras.value(key, code: language.code)?.isEmpty == false, "\(key) [\(language.code)]")
            }
        }
    }

    @Test func tieredDescriptionsContainPlaceholder() {
        for achievement in Achievements.all where achievement.showsTarget {
            for language in AppLanguage.allCases {
                let text = Extras.value(achievement.descKey, code: language.code) ?? ""
                #expect(text.contains("%d"), "\(achievement.descKey) [\(language.code)]")
            }
        }
    }

    @Test func achievementDescriptionInsertsTarget() throws {
        let loc = Localizer()
        let streak = try #require(Achievements.byId["streak_14"])
        let text = loc.achievementDescription(streak)
        #expect(text.contains("14"))
        #expect(!text.contains("%d"))
    }

    @Test func everyGuideSectionHasTextsInEveryLanguage() {
        for section in GuideView.sections {
            for part in ["t", "b"] {
                let key = "guide_\(section.key)_\(part)"
                for language in AppLanguage.allCases {
                    #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
                }
            }
        }
    }

    @Test func appearanceAndPaletteTextsExistInEveryLanguage() {
        let keys = ["ui_palette"] + AppPalette.allCases.map(\.titleKey) + AppAppearance.allCases.map(\.titleKey)
        for key in keys {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }

    @Test func unknownKeyFallsBackToKey() {
        #expect(Localizer().string("no_such_key_for_tests") == "no_such_key_for_tests")
    }
}

// MARK: - Font

@MainActor
struct FontTests {

    @Test func systemFontIsTheDefaultAndKeepsTheStandardDesign() {
        #expect(AppFont.allCases.first == .system)
        #expect(AppFont.system.design == nil)
        #expect(AppFont.system.width == nil)
    }

    @Test func everyFontChangesSomething() {
        #expect(AppFont.serif.design == .serif)
        #expect(AppFont.rounded.design == .rounded)
        #expect(AppFont.condensed.width == .condensed)
        #expect(AppFont.expanded.width == .expanded)
        #expect(AppFont.monospaced.design == .monospaced)
        #expect(AppFont.allCases.count == 6)
        // An unknown stored value (e.g. a removed font) falls back to the default
        #expect(AppFont(rawValue: "gothic") == nil)
    }

    @Test func fontNamesExistInEveryLanguage() {
        let keys = ["ui_font", "ui_font_hint"] + AppFont.allCases.map(\.titleKey)
        for key in keys {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}

// MARK: - Factory settings

@MainActor
struct FactorySettingsTests {

    /// A separate store, so the app's real settings are not touched
    private func makeStore() -> (UserDefaults, String) {
        let name = "test.factory.\(UUID().uuidString)"
        return (UserDefaults(suiteName: name)!, name)
    }

    @Test func restoresEverySettingButKeepsPrayerData() {
        let (store, name) = makeStore()
        defer { store.removePersistentDomain(forName: name) }

        store.set(AppAppearance.dark.rawValue, forKey: AppAppearance.storageKey)
        store.set(AppPalette.sand.rawValue, forKey: AppPalette.storageKey)
        store.set(AppFont.serif.rawValue, forKey: AppFont.storageKey)
        store.set(false, forKey: "sounds")
        store.set(false, forKey: "haptics")
        store.set(true, forKey: PrayerLiveActivity.enabledKey)
        store.set(true, forKey: ReminderKeys.dailyOn)
        store.set(7 * 3600.0, forKey: ReminderKeys.dailyTime)
        // Prayer data
        store.set(Data([1, 2, 3]), forKey: "prayerLog")
        store.set(12, forKey: "progress.rosary.joyfull")
        store.set(Data([4]), forKey: "pompeian")

        FactorySettings.clearSettings(in: store)

        for key in FactorySettings.keys {
            #expect(store.object(forKey: key) == nil, "\(key)")
        }
        #expect(store.data(forKey: "prayerLog") == Data([1, 2, 3]))
        #expect(store.integer(forKey: "progress.rosary.joyfull") == 12)
        #expect(store.data(forKey: "pompeian") == Data([4]))
    }

    /// After clearing, every setting reads back as its default
    @Test func defaultsAfterRestoring() {
        let (store, name) = makeStore()
        defer { store.removePersistentDomain(forName: name) }
        FactorySettings.clearSettings(in: store)

        #expect(AppAppearance(rawValue: store.string(forKey: AppAppearance.storageKey) ?? "system") == .system)
        #expect(AppPalette(rawValue: store.string(forKey: AppPalette.storageKey) ?? "color") == .color)
        #expect(AppFont(rawValue: store.string(forKey: AppFont.storageKey) ?? "system") == .system)
        #expect(store.bool(forKey: PrayerLiveActivity.enabledKey) == false)
        #expect(store.bool(forKey: ReminderKeys.dailyOn) == false)
        #expect(Localizer.defaultLanguage == AppLanguage.fromSystem())
    }

    /// The default language is the first supported one from the phone settings, otherwise English
    @Test func defaultLanguageFollowsSystem() {
        #expect(AppLanguage.fromSystem(["pl-PL"]) == .polish)
        #expect(AppLanguage.fromSystem(["pt-BR", "en-US"]) == .portuguese)
        #expect(AppLanguage.fromSystem(["ja-JP", "de-DE"]) == .german)
        #expect(AppLanguage.fromSystem(["ja-JP"]) == .english)
        #expect(AppLanguage.fromSystem([]) == .english)
    }

    /// Every icon choice has its name in every language and a preview picture
    @MainActor @Test func iconChoicesAreComplete() {
        for option in AppIconChoice.allCases {
            for language in AppLanguage.allCases {
                #expect(Extras.has(option.titleKey, code: language.code), "\(option.titleKey) [\(language.code)]")
            }
            #expect(UIImage(named: option.previewName) != nil, "\(option.previewName)")
        }
        #expect(AppIconChoice.purple.iconName == nil)
    }

    /// The system language comes first in the lists, every language exactly once
    @Test func systemLanguageIsFirst() {
        #expect(AppLanguage.ordered.first == Localizer.defaultLanguage)
        #expect(Set(AppLanguage.ordered) == Set(AppLanguage.allCases))
        #expect(AppLanguage.ordered.count == AppLanguage.allCases.count)
    }

    @Test func factoryResetTextsExistInEveryLanguage() {
        for key in ["ui_factory_reset", "ui_factory_reset_title", "ui_factory_reset_message", "ui_default_language",
                    "ui_default_language_question", "ui_defaults_hint"] {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
            }
        }
    }
}
