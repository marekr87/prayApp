import Foundation
import Testing
@testable import pray

struct ChapletLanguagesTests {

    /// Required chaplet prayers – must exist in every language
    private let requiredKeys = ["chaplet_eternal_father", "chaplet_passion", "chaplet_holy_god"]
    /// Optional prayers at the end – skipped when the source for a language does not include them
    private let optionalKeys = ["chaplet_blood_water", "chaplet_trust"]

    @Test func chapletIsAvailableInEveryAppLanguage() {
        #expect(LanguageDomain.chaplet.availableLanguages == AppLanguage.allCases)
    }

    @Test func turkishTextsMatchDirilen() {
        #expect(Extras.value("chaplet_eternal_father_prayer", code: "tr")
            == "Ebedi Peder, bizim ve tüm dünyanın günahlarının kefareti olarak, çok sevgili Oğlun, Rab’bimiz İsa Mesih’in bedenini, kanını, ruhunu ve Tanrılığını sana adıyorum.")
        #expect(Extras.value("chaplet_passion_prayer", code: "tr")
            == "O’nun acı dolu Çilesi uğruna, bize ve tüm dünyaya merhamet et.")
        #expect(Extras.value("chaplet_holy_god_prayer", code: "tr")
            == "Kutsal Tanrım, Kutsal Güçlü Tanrım, Kutsal Ölümsüz Tanrım, bize ve tüm dünyaya merhamet et.")
    }

    @Test func turkishChapletSkipsPrayersMissingFromSource() {
        let turkish = Sessions.chaplet(for: .turkish)
        #expect(turkish.steps.count == 62)
        #expect(!turkish.steps.contains { $0.isOptional })
        // Step numbering without gaps – the step list and saved progress rely on id
        #expect(turkish.steps.map(\.id) == Array(0..<62))
        for key in optionalKeys {
            #expect(!Extras.has(key + "_prayer", code: "tr"), "\(key) nie powinno mieć wersji tureckiej")
        }
    }

    @Test(arguments: AppLanguage.allCases.filter { $0 != .turkish })
    func otherLanguagesKeepAllSteps(language: AppLanguage) {
        #expect(Sessions.chaplet(for: language).steps.count == 64, "\(language.rawValue)")
    }

    @Test func swedishTextsJoinLeaderAndResponse() {
        // On the source page the prayers are split between leader and response – in the app it is one text
        #expect(Extras.value("chaplet_eternal_father_prayer", code: "sv")?
            .hasSuffix("till försoning för vår och hela världens synd.") == true)
        #expect(Extras.value("chaplet_passion_prayer", code: "sv")
            == "För hans smärtsamma lidandes skull, förbarma dig över oss och hela världen.")
    }

    /// Every chaplet language has its own text – it does not silently fall back to English
    @Test(arguments: AppLanguage.allCases.filter { $0 != .english })
    func chapletOwnTextsAreTranslated(language: AppLanguage) {
        // Optional prayers are checked only where the chaplet shows them
        let shown = Set(Sessions.chaplet(for: language).steps.map(\.titleKey))
        for base in requiredKeys + optionalKeys where shown.contains(base) {
            for key in [base, base + "_prayer"] {
                #expect(Extras.has(key, code: language.code), "\(key) [\(language.code)]")
                #expect(Extras.value(key, code: language.code) != Extras.value(key, code: "en"),
                        "\(key) [\(language.code)] = angielski")
            }
        }
        for base in requiredKeys {
            #expect(shown.contains(base), "\(base) [\(language.code)]")
        }
    }

    /// Sign of the Cross, Our Father, Hail Mary and the Creed exist in the prayers file for every chaplet language
    @Test func sharedPrayersExistForEveryChapletLanguage() throws {
        let url = try #require(Bundle.main.url(forResource: "prayers", withExtension: "json"))
        let table = try JSONDecoder().decode([String: [String: String]].self, from: Data(contentsOf: url))
        let shared = Set(Sessions.chaplet().steps.map(\.titleKey)).subtracting(requiredKeys + optionalKeys)
        #expect(shared == ["sign_of_the_cross", "holy_father", "hail_mary", "credo"])
        for language in LanguageDomain.chaplet.availableLanguages {
            for key in shared {
                #expect(table[language.rawValue]?[key + "_prayer"]?.isEmpty == false, "\(key) [\(language.rawValue)]")
            }
        }
    }

    @Test func italianTextsHaveAccents() {
        #expect(Extras.value("chaplet_trust_prayer", code: "it") == "Gesù, confido in Te!")
        #expect(Extras.value("chaplet_holy_god_prayer", code: "it")?.contains("pietà") == true)
    }
}
