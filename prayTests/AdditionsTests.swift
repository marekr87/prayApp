import Foundation
import Testing
@testable import pray

struct AdditionsTests {

    /// Hail Mary texts from the prayer file, by language
    private let hailMary: [AppLanguage: String] = {
        guard let url = Bundle.main.url(forResource: "prayers", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let table = try? JSONDecoder().decode([String: [String: String]].self, from: data) else { return [:] }
        var result: [AppLanguage: String] = [:]
        for language in AppLanguage.allCases { result[language] = table[language.rawValue]?["hail_mary_prayer"] }
        return result
    }()

    /// Every Hail Mary of the rosary with additions has its own key
    private var allKeys: [String] {
        MysterySet.allCases.flatMap { set in
                (1...5).flatMap { decade in (1...10).map { RosaryAdditions.key(set, decade: decade, bead: $0) } }
            }
    }

    // MARK: Ready additions

    @Test(arguments: AppLanguage.allCases)
    func everyLanguageHasAllReadyAdditions(language: AppLanguage) {
        #expect(RosaryAdditions.hasAll(language: language), "\(language.rawValue)")
        for key in allKeys {
            let text = RosaryAdditions.ready(key, language: language) ?? ""
            #expect(!text.isEmpty, "\(language.rawValue) \(key)")
            // The full stop is added when the addition is put into the Hail Mary
            #expect(!text.hasSuffix(".") && !text.hasSuffix(";"), "\(language.rawValue) \(key): \(text)")
            #expect(text == text.trimmingCharacters(in: .whitespacesAndNewlines), "\(language.rawValue) \(key)")
        }
    }

    @Test(arguments: AppLanguage.allCases)
    func tenDifferentAdditionsInEveryDecade(language: AppLanguage) {
        for set in MysterySet.allCases {
            for decade in 1...5 {
                let texts = (1...10).compactMap {
                    RosaryAdditions.ready(RosaryAdditions.key(set, decade: decade, bead: $0), language: language)
                }
                #expect(Set(texts).count == 10, "\(language.rawValue) \(set.rawValue) \(decade)")
            }
        }
    }

    @Test func polishAdditionsFollowTheSource() {
        #expect(RosaryAdditions.ready("joyfull_1.1", language: .polish) == "który posłał archanioła do Dziewicy z Nazaretu")
        #expect(RosaryAdditions.ready("glorious_5.10", language: .polish)
            == "który pragnie przywrócić na naszych obliczach blask chwały Ojca")
    }

    // MARK: Sets drawn in the assisted mode

    @Test func everyMysteryHasSeveralSets() {
        // o. Przepierski, dolinamodlitwy.pl long and short
        #expect(RosaryAdditions.variantCount("joyfull_1.1") == 3)
        #expect(RosaryAdditions.variantCount("sorrowful_4.1") == 3)
        // with the second short version of the luminous mysteries
        #expect(RosaryAdditions.variantCount("luminous_1.1") == 4)
        // with a second long version (Beatitudes, fruits of the Spirit)
        #expect(RosaryAdditions.variantCount("luminous_3.1") == 5)
        #expect(RosaryAdditions.variantCount("glorious_3.1") == 4)
    }

    @Test(arguments: AppLanguage.allCases)
    func everySetExistsInEveryLanguage(language: AppLanguage) {
        for key in allKeys {
            for variant in 0..<RosaryAdditions.variantCount(key) {
                let text = RosaryAdditions.ready(key, language: language, variant: variant) ?? ""
                #expect(!text.isEmpty, "\(language.rawValue) \(key) \(variant)")
                #expect(!text.hasSuffix(".") && !text.hasSuffix(";"), "\(language.rawValue) \(key) \(variant): \(text)")
            }
        }
    }

    @Test func dolinaSetsFollowTheSource() {
        #expect(RosaryAdditions.ready("joyfull_1.1", language: .polish, variant: 1) == "którego Bóg zapowiedział w raju")
        // A short addition is the same on every bead
        let short = (1...10).compactMap {
            RosaryAdditions.ready("sorrowful_2.\($0)", language: .polish, variant: 2)
        }
        #expect(Set(short) == ["który za nas był ubiczowany"])
    }

    @Test func drawIsStableAndChangesWithTheNextRosary() {
        let key = "luminous_3.4"
        let seeds: [UInt64] = (0..<200).map { UInt64($0) * 1_234_567 + 99 }
        // The same start – always the same set
        for seed in seeds.prefix(10) {
            #expect(RosaryAdditions.variant(for: key, seed: seed) == RosaryAdditions.variant(for: "luminous_3.9", seed: seed))
        }
        // Over many rosaries every set comes up
        let drawn = Set(seeds.map { RosaryAdditions.variant(for: key, seed: $0) })
        #expect(drawn == Set(0..<RosaryAdditions.variantCount(key)))
        // Decades of one rosary are drawn on their own
        #expect(seeds.contains { seed in
            RosaryAdditions.variant(for: "joyfull_1.1", seed: seed) != RosaryAdditions.variant(for: "joyfull_2.1", seed: seed)
        })
    }

    @Test func hintsDifferOnEveryBead() {
        // Whatever set is drawn, the hint in the own mode is never one short phrase repeated on each bead
        for seed in (0..<100).map({ UInt64($0) * 7_654_321 }) {
            for set in MysterySet.allCases {
                for decade in 1...5 {
                    let hints = (1...10).compactMap { bead -> String? in
                        let key = RosaryAdditions.key(set, decade: decade, bead: bead)
                        return RosaryAdditions.ready(key, language: .polish,
                                                     variant: RosaryAdditions.hintVariant(for: key, seed: seed))
                    }
                    #expect(Set(hints).count > 1, "\(set.rawValue) \(decade) seed \(seed)")
                }
            }
        }
    }

    @MainActor @Test func shortFormHasADifferentAdditionOnEveryBead() {
        let loc = Localizer()
        for set in MysterySet.allCases {
            let session = Sessions.rosaryWithAdditions(set, mode: .ready, form: .short)
            for decade in 1...5 {
                let texts = session.steps.filter { $0.decade == decade && $0.additionKey != nil }
                    .compactMap { loc.addition(for: $0, in: session) }
                #expect(texts.count == 10)
                #expect(Set(texts).count > 1, "\(set.rawValue) \(decade)")
            }
        }
    }

    @Test func rosaryWithAdditionsCountsLikeARosaryEverywhere() {
        let day = date(day: 6, 12, month: 10)
        // The same achievements whichever rosary was prayed
        func result(_ prefix: String) -> [String: AchievementStatus] {
            let log = MysterySet.allCases.enumerated().map { i, set in
                entry("\(prefix).\(set.rawValue)", day.addingTimeInterval(Double(i) * 600))
            }
            return Achievements.evaluate(log, calendar: testCalendar)
        }
        let plain = result("rosary"), additions = result(RosaryAdditions.idPrefix.dropLast().description)
        for id in ["rosary_10", "all_mysteries", "full_day", "october", "first", "days_3"] {
            #expect(plain[id]?.value == additions[id]?.value, "\(id)")
            #expect(plain[id]?.isUnlocked == additions[id]?.isUnlocked, "\(id)")
        }
        #expect(additions["all_mysteries"]?.isUnlocked == true)
        #expect(additions["full_day"]?.isUnlocked == true)
    }

    @Test func firstThreeHailMarysAreForFaithHopeAndLove() {
        #expect((1...3).compactMap { RosaryAdditions.ready(RosaryAdditions.introKey($0), language: .polish) }
            == ["który umacnia naszą wiarę", "który utwierdza naszą nadzieję", "który rozpala naszą miłość"])
        #expect(RosaryAdditions.variantCount("intro.1") == 1)
        for language in AppLanguage.allCases {
            for bead in 1...3 {
                #expect(RosaryAdditions.ready(RosaryAdditions.introKey(bead), language: language)?.isEmpty == false)
                #expect(Extras.has("ui_additions_intro_\(bead)", code: language.code), "\(language.code)")
            }
        }
    }

    @MainActor @Test func firstThreeStayFixedInTheOwnMode() {
        let loc = Localizer()
        let session = Sessions.rosaryWithAdditions(.glorious, mode: .own)
        let intro = session.steps.filter { $0.additionKey.map(RosaryAdditions.isIntro) == true }
        #expect(intro.count == 3)
        for step in intro {
            #expect(loc.addition(for: step, in: session)
                == RosaryAdditions.ready(step.additionKey ?? "", language: loc.language(for: .rosary)))
            // The short form keeps them whole
            #expect(loc.includesRest(step, in: Sessions.rosaryWithAdditions(.glorious, mode: .ready, form: .short)))
        }
    }

    @Test func unknownKeysHaveNoAddition() {
        #expect(RosaryAdditions.ready("joyfull_1.11", language: .polish) == nil)
        #expect(RosaryAdditions.ready("joyfull_1.0", language: .polish) == nil)
        #expect(RosaryAdditions.ready("nothing", language: .polish) == nil)
    }

    // MARK: The addition inside the Hail Mary

    @Test(arguments: AppLanguage.allCases)
    func hailMarySplitsAfterTheNameOfJesus(language: AppLanguage) throws {
        let text = try #require(hailMary[language])
        let parts = try #require(RosaryAdditions.split(text, language: language), "\(language.rawValue)")
        // The second part is the request – “Holy Mary…”
        #expect(parts.rest.first?.isUppercase == true, "\(language.rawValue): \(parts.rest)")
        #expect(parts.first.count > 20 && parts.rest.count > 20, "\(language.rawValue)")
        let composed = RosaryAdditions.compose(text, addition: "X", language: language)
        #expect(composed == "\(parts.first), X. \(parts.rest)")
    }

    @Test func polishHailMaryWithAddition() throws {
        let text = try #require(hailMary[.polish])
        let composed = RosaryAdditions.compose(text, addition: "który posłał archanioła do Dziewicy z Nazaretu",
                                               language: .polish)
        #expect(composed == "Zdrowaś Maryjo, łaski pełna, Pan z Tobą, błogosławionaś Ty między niewiastami, "
            + "i błogosławiony owoc żywota Twojego, Jezus, który posłał archanioła do Dziewicy z Nazaretu. "
            + "Święta Maryjo, Matko Boża, módl się za nami grzesznymi teraz i w godzinę śmierci naszej. Amen.")
    }

    @Test func germanUsesTheNameJesus() throws {
        let text = try #require(hailMary[.german])
        let composed = RosaryAdditions.compose(text, addition: "der von den Toten auferstanden ist", language: .german)
        #expect(composed.contains("Frucht Deines Leibes, Jesus, der von den Toten auferstanden ist. Heilige Maria"))
    }

    @Test func shortFormEndsWithTheAddition() throws {
        let text = try #require(hailMary[.polish])
        let composed = RosaryAdditions.compose(text, addition: "który wybrał Maryję na swoją Matkę", language: .polish,
                                               includesRest: false)
        #expect(composed.hasSuffix("owoc żywota Twojego, Jezus, który wybrał Maryję na swoją Matkę."))
        #expect(!composed.contains("Święta Maryjo"))
        // An own addition not written yet – the first part only
        #expect(RosaryAdditions.compose(text, addition: "", language: .polish, includesRest: false)
            .hasSuffix("Jezus…"))
    }

    @Test func shortFormSaysHolyMaryOnlyOnTheTenthBead() {
        for bead in 1...9 {
            #expect(!RosaryAdditions.includesRest(decade: 2, bead: bead, form: .short))
            #expect(RosaryAdditions.includesRest(decade: 2, bead: bead, form: .full))
        }
        #expect(RosaryAdditions.includesRest(decade: 2, bead: 10, form: .short))
        // Outside the decades the Hail Mary stays whole
        #expect(RosaryAdditions.includesRest(decade: nil, bead: 1, form: .short))
    }

    @MainActor @Test func shortSessionTextsOnTheLockScreen() throws {
        let loc = Localizer()
        let session = Sessions.rosaryWithAdditions(.joyfull, mode: .ready, form: .short)
        #expect(session.additionsForm == .short)
        let beads = session.steps.filter { $0.decade == 1 && $0.additionKey != nil }
        #expect(beads.count == 10)
        let holyMary = try #require(RosaryAdditions.split(loc.string("hail_mary_prayer", for: .rosary),
                                                          language: loc.language(for: .rosary))?.rest)
        for step in beads {
            let body = loc.stepBody(step, in: session)
            #expect(body.contains(holyMary) == (step.beadFilled == 10), "bead \(step.beadFilled)")
            #expect(body.contains(loc.addition(for: step, in: session) ?? "-"))
        }
    }

    @Test func withoutAnAdditionTheHailMaryStaysTheSame() throws {
        let text = try #require(hailMary[.english])
        #expect(RosaryAdditions.compose(text, addition: "", language: .english) == text)
        #expect(RosaryAdditions.compose(text, addition: "  \n ", language: .english) == text)
    }

    // MARK: The prayer

    @Test(arguments: MysterySet.allCases)
    func sessionHasTheStepsOfTheRosary(set: MysterySet) {
        let plain = Sessions.rosary(set)
        let session = Sessions.rosaryWithAdditions(set, mode: .ready)
        #expect(session.id == "additions.\(set.rawValue)")
        #expect(session.titleKey == "text_rosary_additions")
        #expect(session.mysterySet == set)
        #expect(session.additionsMode == .ready)
        #expect(session.steps.map(\.titleKey) == plain.steps.map(\.titleKey))
        #expect(session.steps.map(\.id) == Array(0..<session.steps.count))

        // 3 Hail Marys at the beginning (faith, hope, love) + 5 × 10 – every one with its own addition
        let keys = session.steps.compactMap(\.additionKey)
        #expect(keys.count == 53)
        #expect(Set(keys).count == 53)
        #expect(session.steps.filter { $0.titleKey == "hail_mary" }.allSatisfy { $0.additionKey != nil })
        #expect(session.steps.filter { $0.titleKey != "hail_mary" }.allSatisfy { $0.additionKey == nil })
        #expect(Array(keys.prefix(4)) == ["intro.1", "intro.2", "intro.3", "\(set.rawValue)_1.1"])
        #expect(keys.last == "\(set.rawValue)_5.10")
    }

    @Test func liveActivityRebuildsTheSession() {
        let session = Sessions.session(forId: "additions.sorrowful", chapletLanguage: nil)
        #expect(session?.id == "additions.sorrowful")
        #expect(session?.steps.compactMap(\.additionKey).count == 53)
    }

    // MARK: Own additions

    @Test func ownAdditionsAreRememberedPerHailMary() throws {
        let store = try #require(UserDefaults(suiteName: "AdditionsTests.\(UUID().uuidString)"))
        let run = RosaryAdditions.Run(sessionId: "additions.joyfull", seed: 42)
        let now = date(day: 10, 18)
        RosaryAdditions.setOwn("  który mnie kocha  ", for: "joyfull_1.1", run: run, now: now, calendar: testCalendar, in: store)
        RosaryAdditions.setOwn("który przebacza", for: "joyfull_1.2", run: run, now: now, calendar: testCalendar, in: store)
        #expect(RosaryAdditions.own("joyfull_1.1", run: run, now: now, calendar: testCalendar, in: store) == "który mnie kocha")
        #expect(RosaryAdditions.own("joyfull_1.2", run: run, now: now, calendar: testCalendar, in: store) == "który przebacza")
        #expect(RosaryAdditions.own("joyfull_1.3", run: run, now: now, calendar: testCalendar, in: store) == "")

        // An emptied field removes the addition
        RosaryAdditions.setOwn("   ", for: "joyfull_1.1", run: run, now: now, calendar: testCalendar, in: store)
        #expect(RosaryAdditions.ownAdditions(for: run, now: now, calendar: testCalendar, in: store)
            == ["joyfull_1.2": "który przebacza"])

        RosaryAdditions.clearOwn(in: store)
        #expect(RosaryAdditions.ownAdditions(for: run, now: now, calendar: testCalendar, in: store).isEmpty)
    }

    @Test func ownAdditionsLastOnlyForOnePraying() throws {
        let store = try #require(UserDefaults(suiteName: "AdditionsTests.\(UUID().uuidString)"))
        let run = RosaryAdditions.Run(sessionId: "additions.sorrowful", seed: 7)
        let evening = date(day: 10, 20)
        RosaryAdditions.setOwn("który za mnie cierpiał", for: "sorrowful_1.1", run: run, now: evening,
                               calendar: testCalendar, in: store)

        // Continuing the same rosary the same day – still there
        #expect(RosaryAdditions.own("sorrowful_1.1", run: run, now: date(day: 10, 23), calendar: testCalendar, in: store)
            == "który za mnie cierpiał")
        // Started again (a new start time) – empty, so the hint is offered again
        let again = RosaryAdditions.Run(sessionId: "additions.sorrowful", seed: 8)
        #expect(RosaryAdditions.own("sorrowful_1.1", run: again, now: evening, calendar: testCalendar, in: store) == "")
        // The next day – empty
        #expect(RosaryAdditions.own("sorrowful_1.1", run: run, now: date(day: 11, 8), calendar: testCalendar, in: store) == "")
        // Another part of the rosary keeps its own fields
        let joyful = RosaryAdditions.Run(sessionId: "additions.joyfull", seed: 7)
        #expect(RosaryAdditions.own("sorrowful_1.1", run: joyful, now: evening, calendar: testCalendar, in: store) == "")

        // Writing in the new praying does not bring back the old texts
        RosaryAdditions.setOwn("który mnie zbawił", for: "sorrowful_1.2", run: again, now: evening,
                               calendar: testCalendar, in: store)
        #expect(RosaryAdditions.ownAdditions(for: again, now: evening, calendar: testCalendar, in: store)
            == ["sorrowful_1.2": "który mnie zbawił"])
    }

    @MainActor @Test func factoryResetKeepsOwnAdditionsButResetsTheMode() {
        #expect(FactorySettings.keys.contains(RosaryAdditions.modeKey))
        #expect(FactorySettings.keys.contains(RosaryAdditions.formKey))
        #expect(!FactorySettings.keys.contains(RosaryAdditions.ownKey))
    }

    // MARK: History and achievements

    @MainActor @Test func countsAsARosary() {
        #expect(SessionInfo.isRosary("additions.glorious"))
        #expect(SessionInfo.isRosary("rosary.glorious"))
        #expect(!SessionInfo.isRosary("pompeian.glorious"))
        #expect(SessionInfo.mysterySet(for: "additions.luminous") == .luminous)
        #expect(SessionInfo.titleKey(for: "additions.luminous") == "text_rosary_additions")
        #expect(SessionInfo.allIds.contains("additions.joyfull"))
        #expect(AppState.addableSessionIds.contains("additions.joyfull"))

        let log = (0..<10).map { entry("additions.joyfull", date(day: 1, 12).addingTimeInterval(Double($0) * 86_400)) }
        let result = Achievements.evaluate(log, calendar: testCalendar)
        #expect(result["rosary_10"]?.isUnlocked == true)
    }

    @Test func completionUsesTheIdOfTheRosaryWithAdditions() {
        #expect(PrayerCompletion(kind: .additions(.joyfull), date: .now).sessionId == "additions.joyfull")
    }

    // MARK: Texts

    @Test func interfaceTextsExistInEveryLanguage() {
        let keys = ["text_rosary_additions", "ui_additions_mode", "ui_additions_placeholder",
                    "ui_additions_hint", "guide_additions_t", "guide_additions_b"]
            + RosaryAdditions.Mode.allCases.flatMap { [$0.titleKey, "\($0.titleKey)_hint"] }
            + ["ui_additions_form"] + RosaryAdditions.Form.allCases.flatMap { [$0.titleKey, "\($0.titleKey)_hint"] }
        for key in keys {
            for language in AppLanguage.allCases {
                #expect(Extras.has(key, code: language.code), "\(key) \(language.code)")
            }
        }
    }
}
