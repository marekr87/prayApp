import SwiftUI

// MARK: - Rosary parts

enum MysterySet: String, CaseIterable, Identifiable, Hashable {
    // The spelling "joyfull" matches the keys in prayers.json
    case joyfull, luminous, sorrowful, glorious

    var id: String { rawValue }

    /// Title key, e.g. "Joyful Mysteries"
    var titleKey: String { "\(rawValue)_mysteries_title" }

    func mysteryKey(_ number: Int) -> String { "\(rawValue)_mystery_\(number)" }
    func descriptionKey(_ number: Int) -> String { "\(rawValue)_mystery_\(number)_description" }
    func fruitKey(_ number: Int) -> String { "\(rawValue)_mystery_\(number)_fruit" }

    var symbol: String {
        switch self {
        case .joyfull: "sun.max.fill"
        case .luminous: "sparkles"
        case .sorrowful: "drop.fill"
        case .glorious: "crown.fill"
        }
    }

    var tint: Color {
        switch self {
        case .joyfull: Color(red: 0.30, green: 0.62, blue: 0.95)
        case .luminous: Color(red: 0.95, green: 0.74, blue: 0.30)
        case .sorrowful: Color(red: 0.80, green: 0.25, blue: 0.35)
        case .glorious: Color(red: 0.62, green: 0.45, blue: 0.92)
        }
    }

    /// Weekday indexes (0 = Monday … 6 = Sunday) – matching the days_of_the_week list.
    var weekdayIndexes: [Int] {
        switch self {
        case .joyfull: [0, 5]
        case .sorrowful: [1, 4]
        case .glorious: [2, 6]
        case .luminous: [3]
        }
    }

    /// The part for a weekday in Apple's calendar (1 = Sunday … 7 = Saturday).
    static func forWeekday(_ weekday: Int) -> MysterySet {
        switch weekday {
        case 2, 7: .joyfull
        case 3, 6: .sorrowful
        case 4, 1: .glorious
        default: .luminous
        }
    }

    /// The suggested part for a given day.
    static func forToday(_ date: Date = .now) -> MysterySet {
        forWeekday(Calendar.current.component(.weekday, from: date))
    }

    /// Pompeian novena: three parts every day.
    static let pompeianParts: [MysterySet] = [.joyfull, .sorrowful, .glorious]
}

// MARK: - Navigation

enum Route: Hashable {
    /// All the prayers, behind the "Prayers" tile on the home screen
    case prayers
    /// The collection of cards: all the albums, one album and one card (by its `Card.id`)
    case collection
    case cards(CardCategory)
    case card(String)
    case rosaryMysteries
    case rosary(MysterySet)
    /// The rosary with additions: choosing the part and the mode, then praying
    case additionsMysteries
    case additions(MysterySet)
    case chaplet
    case pompeian
    case pompeianPart(MysterySet)
    /// The roses: the only rose, the list of roses, or joining when there is none
    case rose
    case roseJoin
    /// Joining from an invitation link
    case roseInvite(RoseInvite)
    case roseDetail(String)
    case roseDecade(String)
    case roseMembers(String)
    case history
    case achievements
    case intentions
    /// An intention from a link, offered to be added
    case sharedIntention(String)
    case yearSummary
    /// The summary of the month before
    case monthSummary
    case liturgy
    /// The Angelus, or the Regina Caeli in the Easter season
    case angelus
    case wayOfTheCross
    /// A litany (Litany rawValue)
    case litany(String)
    case guide
    /// A screen of a prayer: its own menu has the language, so the globe is not added beside it
    var isPrayer: Bool {
        switch self {
        case .rosary, .additions, .chaplet, .pompeianPart, .roseDecade, .angelus, .wayOfTheCross, .litany: true
        default: false
        }
    }
}

// MARK: - Prayer step

struct PrayerStep: Identifiable, Hashable {
    let id: Int
    /// Title key in Localizer
    let titleKey: String
    /// Body key in Localizer
    let bodyKey: String
    /// Decade number (1…5) if the step belongs to one
    var decade: Int?
    /// Mystery announcement (title + meditation)
    var isAnnouncement = false
    /// Beads: how many in total and how many already prayed
    var beadTotal: Int?
    var beadFilled = 0
    /// Optional prayer (e.g. at the end of the chaplet)
    var isOptional = false
    /// Text written by the user (the intention of the rose) instead of a text from the prayer files
    var literalBody: String? = nil
    /// Rosary with additions: which addition belongs to this Hail Mary (e.g. "joyfull_1.3")
    var additionKey: String? = nil
}

struct PrayerSession {
    let id: String
    /// Which language to show the prayer texts in
    let domain: LanguageDomain
    let titleKey: String
    let symbol: String
    let tint: Color
    let mysterySet: MysterySet?
    let steps: [PrayerStep]
    /// Rosary with additions: ready or own additions (nil for other prayers)
    var additionsMode: RosaryAdditions.Mode? = nil
    /// Rosary with additions: full or short form
    var additionsForm: RosaryAdditions.Form? = nil
}

// MARK: - Step sections (the “Go to step” list)

struct StepSection: Identifiable {
    enum Kind: Hashable {
        case intro
        case decade(Int)
        case ending
    }

    let kind: Kind
    var steps: [PrayerStep]

    var id: Kind { kind }
}

extension PrayerSession {
    /// Steps grouped: beginning, each decade, conclusion
    var sections: [StepSection] {
        var result: [StepSection] = []
        var seenDecade = false
        for step in steps {
            let kind: StepSection.Kind
            if let decade = step.decade {
                kind = .decade(decade)
                seenDecade = true
            } else {
                kind = seenDecade ? .ending : .intro
            }
            if result.last?.kind == kind {
                result[result.count - 1].steps.append(step)
            } else {
                result.append(StepSection(kind: kind, steps: [step]))
            }
        }
        return result
    }

    /// Bead counter shown in the list (e.g. “3/10”), only for consecutive repetitions of the same prayer.
    /// Skips steps that merely inherit the full bead state (e.g. “Glory Be” after a decade).
    func beadLabel(for step: PrayerStep) -> String? {
        guard let total = step.beadTotal, step.beadFilled > 0, !step.isAnnouncement else { return nil }
        let previous = step.id > 0 ? steps[step.id - 1] : nil
        let isCounting = step.beadFilled == 1 || previous?.beadFilled == step.beadFilled - 1
        return isCounting ? "\(step.beadFilled)/\(total)" : nil
    }
}

// MARK: - Building sessions

enum Sessions {

    private struct Builder {
        var steps: [PrayerStep] = []

        mutating func prayer(_ key: String, decade: Int? = nil, beads: (total: Int, filled: Int)? = nil,
                             optional: Bool = false) {
            steps.append(PrayerStep(
                id: steps.count,
                titleKey: key,
                bodyKey: key + "_prayer",
                decade: decade,
                beadTotal: beads?.total,
                beadFilled: beads?.filled ?? 0,
                isOptional: optional
            ))
        }

        mutating func announcement(set: MysterySet, decade: Int) {
            steps.append(PrayerStep(
                id: steps.count,
                titleKey: set.mysteryKey(decade),
                bodyKey: set.descriptionKey(decade),
                decade: decade,
                isAnnouncement: true,
                beadTotal: 10,
                beadFilled: 0
            ))
        }
    }

    static func rosary(_ set: MysterySet, id: String? = nil, titleKey: String = "text_rosary",
                       domain: LanguageDomain = .rosary) -> PrayerSession {
        var b = Builder()

        b.prayer("sign_of_the_cross")
        b.prayer("credo")
        b.prayer("holy_father")
        for i in 1...3 { b.prayer("hail_mary", beads: (3, i)) }
        b.prayer("glory_be")
        b.prayer("o_my_jesus")

        for d in 1...5 {
            b.announcement(set: set, decade: d)
            b.prayer("holy_father", decade: d, beads: (10, 0))
            for i in 1...10 { b.prayer("hail_mary", decade: d, beads: (10, i)) }
            b.prayer("glory_be", decade: d, beads: (10, 10))
            b.prayer("o_my_jesus", decade: d, beads: (10, 10))
        }

        b.prayer("holy_queen")
        b.prayer("closing_prayer")
        b.prayer("sign_of_the_cross")

        return PrayerSession(
            id: id ?? "rosary.\(set.rawValue)",
            domain: domain,
            titleKey: titleKey,
            symbol: set.symbol,
            tint: set.tint,
            mysterySet: set,
            steps: b.steps
        )
    }

    static func pompeianPart(_ set: MysterySet) -> PrayerSession {
        rosary(set, id: "pompeian.\(set.rawValue)", titleKey: "text_pompeian", domain: .pompeian)
    }

    /// The chaplet; for a given language, skips optional prayers that the source for that language does not include
    /// (e.g. in Turkish). Without a language – all steps.
    static func chaplet(for language: AppLanguage? = nil) -> PrayerSession {
        let session = chaplet()
        guard let language else { return session }
        let steps = session.steps
            .filter { !$0.isOptional || Extras.has($0.bodyKey, code: language.code) }
            .enumerated()
            // Renumber the steps so that id matches the position
            .map { index, step in
                PrayerStep(id: index, titleKey: step.titleKey, bodyKey: step.bodyKey, decade: step.decade,
                           isAnnouncement: step.isAnnouncement, beadTotal: step.beadTotal,
                           beadFilled: step.beadFilled, isOptional: step.isOptional)
            }
        return PrayerSession(id: session.id, domain: session.domain, titleKey: session.titleKey,
                             symbol: session.symbol, tint: session.tint, mysterySet: nil, steps: steps)
    }

    static func chaplet() -> PrayerSession {
        var b = Builder()

        // Beginning: Sign of the Cross, Our Father, Hail Mary, the Creed
        b.prayer("sign_of_the_cross")
        b.prayer("holy_father")
        b.prayer("hail_mary")
        b.prayer("credo")

        // 5 decades: Eternal Father + 10 × For the sake of His sorrowful Passion
        for d in 1...5 {
            b.prayer("chaplet_eternal_father", decade: d, beads: (10, 0))
            for i in 1...10 { b.prayer("chaplet_passion", decade: d, beads: (10, i)) }
        }

        // At the end 3 × Holy God
        for i in 1...3 { b.prayer("chaplet_holy_god", beads: (3, i)) }

        // Optional prayers
        b.prayer("chaplet_blood_water", optional: true)
        b.prayer("chaplet_trust", optional: true)

        return PrayerSession(
            id: "chaplet",
            domain: .chaplet,
            titleKey: "text_chaplet",
            symbol: "drop.fill",
            tint: SessionInfo.chapletTint,
            mysterySet: nil,
            steps: b.steps
        )
    }
}

// MARK: - Prayer information by identifier

enum SessionInfo {
    static let chapletTint = Color(red: 0.86, green: 0.27, blue: 0.30)

    /// All prayers that can be started and paused
    static let allIds: [String] =
        MysterySet.allCases.map { "rosary.\($0.rawValue)" }
        + MysterySet.allCases.map { "\(RosaryAdditions.idPrefix)\($0.rawValue)" }
        + ["chaplet"]
        + MysterySet.pompeianParts.map { "pompeian.\($0.rawValue)" }

    /// The decade of a rose: "rose.<id>" (and "rose" in entries from before several roses)
    /// A whole rosary – also the rosary with additions (both count as rosaries)
    static func isRosary(_ id: String) -> Bool {
        id.hasPrefix("rosary.") || id.hasPrefix(RosaryAdditions.idPrefix)
    }

    static func isRose(_ id: String) -> Bool { id == "rose" || id.hasPrefix("rose.") }

    static func roseId(for id: String) -> String? {
        id.hasPrefix("rose.") ? String(id.dropFirst("rose.".count)) : nil
    }

    static func mysterySet(for id: String) -> MysterySet? {
        guard !isRose(id), let suffix = id.split(separator: ".").dropFirst().first else { return nil }
        return MysterySet(rawValue: String(suffix))
    }

    static func titleKey(for id: String) -> String {
        if id == "angelus" { return "ui_angelus_reminder" }
        if id == "regina" { return "text_regina_caeli" }
        if id == WayOfTheCross.sessionId { return WayOfTheCross.titleKey }
        if let litany = Litany.from(sessionId: id) { return litany.titleKey }
        if id.hasPrefix("chaplet") { return "text_chaplet" }
        if id.hasPrefix("pompeian") { return "text_pompeian" }
        if isRose(id) { return "text_rose" }
        if id.hasPrefix(RosaryAdditions.idPrefix) { return "text_rosary_additions" }
        return "text_rosary"
    }

    static func symbol(for id: String) -> String {
        if id == "angelus" || id == "regina" { return "bell.fill" }
        if id == WayOfTheCross.sessionId { return WayOfTheCross.symbol }
        if let litany = Litany.from(sessionId: id) { return litany.symbol }
        if isRose(id) { return Sessions.roseSymbol }
        return mysterySet(for: id)?.symbol ?? "drop.fill"
    }

    static func tint(for id: String) -> Color {
        if id == "angelus" || id == "regina" { return Sessions.angelusTint }
        if id == WayOfTheCross.sessionId { return WayOfTheCross.tint }
        if id.hasPrefix(Litany.idPrefix) { return Litany.tint }
        if isRose(id) { return Sessions.roseTint }
        return mysterySet(for: id)?.tint ?? chapletTint
    }
}
