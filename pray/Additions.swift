import SwiftUI

// MARK: - Rosary with additions (dopowiedzenia)

/// The rosary with additions: after the name of Jesus in every Hail Mary a short phrase about the mystery
/// is added. Ready additions come from o. Stanisław Przepierski OP (translated to every app language);
/// in the own mode the person writes their own addition for every Hail Mary.
enum RosaryAdditions {
    enum Mode: String, CaseIterable, Identifiable {
        /// The ready additions
        case ready
        /// The person's own additions, typed during the prayer
        case own

        var id: String { rawValue }
        var titleKey: String { "ui_additions_\(rawValue)" }
    }

    /// How much of the Hail Mary is prayed in a decade
    enum Form: String, CaseIterable, Identifiable {
        /// Every Hail Mary whole, with the addition woven in (Light-Life Movement, Domestic Church)
        case full
        /// Beads 1–9 only up to the addition, “Holy Mary” on the 10th bead (for large groups)
        case short

        var id: String { rawValue }
        var titleKey: String { "ui_additions_form_\(rawValue)" }
    }

    static let modeKey = "additions.mode"
    static let formKey = "additions.form"
    static let ownKey = "additions.own"

    /// The chosen mode (ready by default)
    static var mode: Mode {
        AppDefaults.store.string(forKey: modeKey).flatMap(Mode.init(rawValue:)) ?? .ready
    }

    /// The chosen form (full by default)
    static var form: Form {
        AppDefaults.store.string(forKey: formKey).flatMap(Form.init(rawValue:)) ?? .full
    }

    /// Whether “Holy Mary…” is prayed on this bead. The short form keeps it for the 10th bead
    /// (and outside the decades).
    static func includesRest(decade: Int?, bead: Int, form: Form) -> Bool {
        form == .full || decade == nil || bead == 10
    }

    /// Prayer identifier prefix, e.g. "additions.joyfull"
    static let idPrefix = "additions."

    /// Home screen card
    static let symbol = "text.quote"
    static let tint = Color(red: 0.30, green: 0.66, blue: 0.78)

    // MARK: Keys of the additions

    /// The three Hail Marys at the beginning – always the same: for faith, hope and love
    static func introKey(_ bead: Int) -> String { "intro.\(bead)" }
    static func isIntro(_ key: String) -> Bool { key.hasPrefix("intro.") }

    /// A Hail Mary of a decade, e.g. "joyfull_1.3"
    static func key(_ set: MysterySet, decade: Int, bead: Int) -> String { "\(set.rawValue)_\(decade).\(bead)" }

    // MARK: Ready additions

    /// Sets of additions for one mystery: o. Stanisław Przepierski OP, then the long and short additions
    /// from dolinamodlitwy.pl. A short addition is one phrase repeated on every bead.
    private struct DolinaFile: Decodable {
        let short: [String: String]
        let short2: [String: String]
        let long: [String: [String]]
        let long2: [String: [String]]
    }

    /// By language code and mystery ("joyfull_1"): the sets, each with 10 phrases
    private static let table: [String: [String: [[String]]]] = {
        var result: [String: [String: [[String]]]] = [:]
        for language in AppLanguage.allCases {
            guard let main = load([String: [String]].self, "additions_\(language.code)"),
                  let dolina = load(DolinaFile.self, "additions_dolina_\(language.code)") else { continue }
            var sets: [String: [[String]]] = [:]
            for (group, phrases) in main {
                var list = [phrases]
                if let long = dolina.long[group] { list.append(long) }
                if let long = dolina.long2[group] { list.append(long) }
                if let short = dolina.short[group] { list.append(Array(repeating: short, count: 10)) }
                if let short = dolina.short2[group] { list.append(Array(repeating: short, count: 10)) }
                sets[group] = list
            }
            result[language.code] = sets
        }
        return result
    }()

    private static func load<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    /// "joyfull_1.3" → ("joyfull_1", 3)
    private static func parse(_ key: String) -> (group: String, bead: Int)? {
        let parts = key.split(separator: ".")
        guard parts.count == 2, let bead = Int(parts[1]), bead >= 1 else { return nil }
        return (String(parts[0]), bead)
    }

    /// How many sets of additions a mystery has
    static func variantCount(_ key: String) -> Int {
        guard let group = parse(key)?.group else { return 0 }
        return table["en"]?[group]?.count ?? 0
    }

    /// The ready addition in a language (falls back to English); `variant` picks the set
    static func ready(_ key: String, language: AppLanguage, variant: Int = 0) -> String? {
        guard let parsed = parse(key) else { return nil }
        for code in [language.code, "en"] {
            if let sets = table[code]?[parsed.group], sets.indices.contains(variant), parsed.bead <= sets[variant].count {
                return sets[variant][parsed.bead - 1]
            }
        }
        return nil
    }

    /// Whether a language has all ready additions of its own – the same sets as English
    static func hasAll(language: AppLanguage) -> Bool {
        guard let own = table[language.code], let english = table["en"], !english.isEmpty else { return false }
        return english.allSatisfy { group, sets in
            own[group].map { $0.map(\.count) == sets.map(\.count) } ?? false
        }
    }

    /// The set drawn for a mystery. The draw depends on when the prayer was started, so it stays the same
    /// for the whole rosary (also on the Lock Screen and after coming back) and changes with the next one.
    static func variant(for key: String, seed: UInt64) -> Int {
        draw(key, seed: seed, among: Array(0..<variantCount(key)))
    }

    /// The set for the hint in the own mode: only sets with a different addition on every bead,
    /// so the hint is not the same short phrase on each Hail Mary
    static func hintVariant(for key: String, seed: UInt64) -> Int {
        guard let group = parse(key)?.group, let sets = table["en"]?[group] else { return 0 }
        let varied = sets.indices.filter { Set(sets[$0]).count > 1 }
        return draw(key, seed: seed, among: varied.isEmpty ? Array(sets.indices) : varied)
    }

    private static func draw(_ key: String, seed: UInt64, among choices: [Int]) -> Int {
        guard choices.count > 1, let group = parse(key)?.group else { return choices.first ?? 0 }
        // SplitMix64 – Swift's own hashing changes with every launch, so it cannot be used here
        var z = seed &+ UInt64(truncatingIfNeeded: group.unicodeScalars.reduce(0) { $0 &* 31 &+ Int($1.value) })
            &* 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return choices[Int(z % UInt64(choices.count))]
    }

    /// The draw of a prayer: from its start time
    static func seed(for sessionId: String) -> UInt64 {
        let start = SessionProgress.startDate(sessionId)?.timeIntervalSince1970 ?? 0
        return UInt64(bitPattern: Int64(start * 1000))
    }

    // MARK: Own additions

    /// One praying of a rosary: own additions belong to it only. Starting again, finishing it
    /// or coming back on another day gives empty fields (and the hint) again.
    struct Run: Equatable {
        let sessionId: String
        /// From the start time of the prayer – changes when it is started again
        let seed: UInt64

        init(sessionId: String, seed: UInt64) {
            self.sessionId = sessionId
            self.seed = seed
        }

        /// The current praying of a prayer
        init(sessionId: String) {
            self.init(sessionId: sessionId, seed: RosaryAdditions.seed(for: sessionId))
        }

        var storageKey: String { "\(RosaryAdditions.ownKey).\(sessionId)" }
    }

    /// Own additions of this praying, by key – empty for another praying or another day
    static func ownAdditions(for run: Run, now: Date = .now, calendar: Calendar = .current,
                             in defaults: UserDefaults = AppDefaults.store) -> [String: String] {
        guard let stored = defaults.dictionary(forKey: run.storageKey),
              stored["run"] as? String == String(run.seed),
              let day = stored["day"] as? Double,
              calendar.isDate(Date(timeIntervalSince1970: day), inSameDayAs: now) else { return [:] }
        return stored["texts"] as? [String: String] ?? [:]
    }

    static func own(_ key: String, run: Run, now: Date = .now, calendar: Calendar = .current,
                    in defaults: UserDefaults = AppDefaults.store) -> String {
        ownAdditions(for: run, now: now, calendar: calendar, in: defaults)[key] ?? ""
    }

    static func setOwn(_ text: String, for key: String, run: Run, now: Date = .now, calendar: Calendar = .current,
                       in defaults: UserDefaults = AppDefaults.store) {
        var texts = ownAdditions(for: run, now: now, calendar: calendar, in: defaults)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = trimmed.isEmpty ? nil : trimmed
        // Nothing to write – also keeps an earlier praying from being replaced by an empty one
        guard texts[key] != value else { return }
        texts[key] = value
        defaults.set(["run": String(run.seed), "day": calendar.startOfDay(for: now).timeIntervalSince1970,
                      "texts": texts], forKey: run.storageKey)
    }

    /// Removes own additions of all prayers
    static func clearOwn(in defaults: UserDefaults = AppDefaults.store) {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(ownKey) {
            defaults.removeObject(forKey: key)
        }
    }

    // MARK: Putting the addition into the Hail Mary

    /// Where the name of Jesus ends in the Hail Mary of each language (and how it is written there).
    /// French says the name earlier in the sentence, so its additions follow “est béni”.
    private static let anchors: [AppLanguage: (find: String, replace: String)] = [
        .polish: ("Jezus", "Jezus"),
        .english: ("Jesus", "Jesus"),
        .latin: ("Iesus", "Iesus"),
        .german: ("Leibes Jesu", "Leibes, Jesus"),
        .french: ("est béni", "est béni"),
        .italian: ("Gesù", "Gesù"),
        .spanish: ("Jesús", "Jesús"),
        .portuguese: ("Jesus", "Jesus"),
        .dutch: ("Jezus", "Jezus"),
        .swedish: ("Jesus", "Jesus"),
        .croatian: ("Isus", "Isus"),
        .turkish: ("İsa", "İsa"),
    ]

    /// The Hail Mary split after the name of Jesus: “…the fruit of thy womb, Jesus” and “Holy Mary…”
    static func split(_ hailMary: String, language: AppLanguage) -> (first: String, rest: String)? {
        guard let anchor = anchors[language], let range = hailMary.range(of: anchor.find) else { return nil }
        let first = hailMary[..<range.lowerBound] + anchor.replace
        let rest = hailMary[range.upperBound...]
            .drop { $0 == "." || $0 == "," || $0 == ":" || $0 == ";" || $0.isWhitespace }
        return (String(first), String(rest))
    }

    /// The Hail Mary with the addition (without an addition – unchanged).
    /// Without the rest (short form) it ends with the addition.
    static func compose(_ hailMary: String, addition: String, language: AppLanguage,
                        includesRest: Bool = true) -> String {
        let addition = addition.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parts = split(hailMary, language: language) else { return hailMary }
        if addition.isEmpty { return includesRest ? hailMary : "\(parts.first)…" }
        return includesRest ? "\(parts.first), \(addition). \(parts.rest)" : "\(parts.first), \(addition)."
    }
}

// MARK: - Building the prayer

extension Sessions {
    /// The rosary with an addition in every Hail Mary (the same steps as the rosary)
    static func rosaryWithAdditions(_ set: MysterySet, mode: RosaryAdditions.Mode = RosaryAdditions.mode,
                                    form: RosaryAdditions.Form = RosaryAdditions.form) -> PrayerSession {
        let plain = rosary(set)
        let steps = plain.steps.map { step -> PrayerStep in
            // Every Hail Mary is a bead – its number picks the addition
            // (the three at the beginning: faith, hope and love)
            guard step.titleKey == "hail_mary", step.beadFilled > 0 else { return step }
            var step = step
            step.additionKey = step.decade.map { RosaryAdditions.key(set, decade: $0, bead: step.beadFilled) }
                ?? RosaryAdditions.introKey(step.beadFilled)
            return step
        }
        return PrayerSession(id: "\(RosaryAdditions.idPrefix)\(set.rawValue)", domain: plain.domain,
                             titleKey: "text_rosary_additions", symbol: plain.symbol, tint: plain.tint,
                             mysterySet: set, steps: steps, additionsMode: mode, additionsForm: form)
    }
}

// MARK: - Texts of the steps

extension Localizer {
    /// The addition shown in a step (empty when there is none or an own one was not written yet)
    func addition(for step: PrayerStep, in session: PrayerSession) -> String? {
        guard let key = step.additionKey, let mode = session.additionsMode else { return nil }
        // The three Hail Marys at the beginning have fixed additions in both modes
        if RosaryAdditions.isIntro(key) { return readyAddition(key, in: session) }
        switch mode {
        case .ready: return readyAddition(key, in: session)
        case .own: return RosaryAdditions.own(key, run: RosaryAdditions.Run(sessionId: session.id))
        }
    }

    /// The ready addition from the set drawn for this mystery in this prayer
    func readyAddition(_ key: String, in session: PrayerSession) -> String? {
        let seed = RosaryAdditions.seed(for: session.id)
        // The short form has no “Holy Mary” on beads 1–9 – one phrase repeated ten times would be all there is,
        // so it draws only from sets with a different addition on every bead
        let variant = session.additionsForm == .short
            ? RosaryAdditions.hintVariant(for: key, seed: seed)
            : RosaryAdditions.variant(for: key, seed: seed)
        return RosaryAdditions.ready(key, language: language(for: session.domain), variant: variant)
    }

    /// The hint in the own mode – a ready addition from a set with different phrases on every bead
    func additionHint(_ key: String, in session: PrayerSession) -> String? {
        let variant = RosaryAdditions.hintVariant(for: key, seed: RosaryAdditions.seed(for: session.id))
        return RosaryAdditions.ready(key, language: language(for: session.domain), variant: variant)
    }

    /// The Hail Mary of the step split around the addition
    func hailMaryParts(for step: PrayerStep, in session: PrayerSession) -> (first: String, rest: String)? {
        guard step.additionKey != nil else { return nil }
        return RosaryAdditions.split(string(step.bodyKey, for: session.domain), language: language(for: session.domain))
    }

    /// Whether the step ends with “Holy Mary…” (always, except beads 1–9 of a decade in the short form)
    func includesRest(_ step: PrayerStep, in session: PrayerSession) -> Bool {
        RosaryAdditions.includesRest(decade: step.decade, bead: step.beadFilled, form: session.additionsForm ?? .full)
    }

    /// The full text of a step – the prayer, the rose intention or the Hail Mary with its addition
    func stepBody(_ step: PrayerStep, in session: PrayerSession) -> String {
        if let literal = step.literalBody { return literal }
        let text = string(step.bodyKey, for: session.domain)
        guard let addition = addition(for: step, in: session) else { return text }
        return RosaryAdditions.compose(text, addition: addition, language: language(for: session.domain),
                                       includesRest: includesRest(step, in: session))
    }
}

// MARK: - The Hail Mary with its addition

/// A Hail Mary with the addition on a card of its own between the two parts of the prayer –
/// easier to read than the addition inside the text. In the short form the second part is left out.
struct HailMaryWithAddition: View {
    @Environment(Localizer.self) private var loc

    let step: PrayerStep
    let session: PrayerSession
    let first: String
    let rest: String?

    var body: some View {
        VStack(spacing: 14) {
            // At the beginning: for faith, hope and love
            if let key = step.additionKey, RosaryAdditions.isIntro(key) {
                Text(loc.string("ui_additions_intro_\(step.beadFilled)"))
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .glassEffect(.regular.tint(session.tint.opacity(0.3)), in: .capsule)
            }

            part("\(first),")

            if session.additionsMode == .own, let key = step.additionKey, !RosaryAdditions.isIntro(key) {
                OwnAdditionButton(edit: AdditionEdit(key: key, run: RosaryAdditions.Run(sessionId: session.id),
                                                     first: first, suggestion: loc.additionHint(key, in: session)),
                                  tint: session.tint)
            } else if let addition = loc.addition(for: step, in: session) {
                Text("\(addition)\(rest == nil ? "." : "")")
                    .font(.title3.weight(.semibold))
                    .lineSpacing(5)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .glassEffect(.regular.tint(session.tint.opacity(0.3)), in: .rect(cornerRadius: 20))
                    .accessibilityIdentifier("additions.ready")
            }

            if let rest { part(rest) }
        }
    }

    private func part(_ text: String) -> some View {
        Text(text)
            .font(.title3)
            .lineSpacing(6)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Writing an own addition

/// What is being written: one Hail Mary of one praying
struct AdditionEdit: Identifiable, Equatable {
    let key: String
    let run: RosaryAdditions.Run
    /// The first part of the Hail Mary – shown above the field
    let first: String
    /// The ready addition – offered as a hint
    let suggestion: String?

    var id: String { key }
}

/// Opens the small window for writing an own addition (set by the prayer screen).
/// Compared by the prayer it belongs to, so the cards are not redrawn when the screen redraws.
struct EditAdditionAction: Equatable {
    let sessionId: String
    let open: (AdditionEdit) -> Void

    func callAsFunction(_ edit: AdditionEdit) { open(edit) }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.sessionId == rhs.sessionId }
}

extension EnvironmentValues {
    @Entry var editAddition: EditAdditionAction? = nil
}

/// The own addition on the card: the text written so far (or an invitation to write).
/// Tapping it opens the small window in the middle of the screen.
struct OwnAdditionButton: View {
    @Environment(Localizer.self) private var loc
    @Environment(\.editAddition) private var editAddition

    let edit: AdditionEdit
    let tint: Color

    var body: some View {
        let text = RosaryAdditions.own(edit.key, run: edit.run)
        Button {
            editAddition?(edit)
        } label: {
            HStack(spacing: 10) {
                Text(text.isEmpty ? loc.string("ui_additions_placeholder") : text)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(text.isEmpty ? Color.primary.opacity(0.55) : Color.primary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                Image(systemName: text.isEmpty ? "square.and.pencil" : "pencil")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.6))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(.rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(tint.opacity(text.isEmpty ? 0.18 : 0.3)).interactive(), in: .rect(cornerRadius: 20))
        .accessibilityIdentifier("additions.own")
    }
}

/// The small window for writing an own addition: the end of the first part of the Hail Mary,
/// the field (with the keyboard at once), a hint, and ✕ / ✓. Only exists while writing.
struct AdditionEditor: View {
    @Environment(Localizer.self) private var loc

    let edit: AdditionEdit
    let tint: Color
    let onClose: () -> Void

    @State private var text: String
    @FocusState private var focused: Bool

    init(edit: AdditionEdit, tint: Color, onClose: @escaping () -> Void) {
        self.edit = edit
        self.tint = tint
        self.onClose = onClose
        _text = State(initialValue: RosaryAdditions.own(edit.key, run: edit.run))
    }

    /// “…the fruit of thy womb, Jesus,” – the last words before the addition
    private var lead: String {
        let words = edit.first.split(separator: " ")
        return (words.count > 5 ? "…" : "") + words.suffix(5).joined(separator: " ") + ","
    }

    var body: some View {
        ZStack {
            // A plain dimmed background – no blur, so it costs nothing while the keyboard moves
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture(perform: cancel)
                .accessibilityHidden(true)

            VStack(spacing: 14) {
                Text(lead)
                    .font(.subheadline)
                    .foregroundStyle(Color.primary.opacity(0.7))
                    .multilineTextAlignment(.center)

                TextField(loc.string("ui_additions_placeholder"), text: $text, axis: .vertical)
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2...5)
                    .submitLabel(.done)
                    .focused($focused)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Color.primary.opacity(0.07), in: .rect(cornerRadius: 16))
                    .accessibilityIdentifier("additions.editor.field")

                if text.isEmpty, let suggestion = edit.suggestion {
                    Button {
                        text = suggestion
                    } label: {
                        Label(loc.string("ui_additions_hint"), systemImage: "lightbulb")
                            .font(.footnote.weight(.semibold))
                    }
                    .buttonStyle(.glass)
                    .controlSize(.small)
                }

                HStack(spacing: 14) {
                    Button(action: cancel) {
                        Image(systemName: "xmark")
                            .font(.title3.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 26)
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel(loc.string("ui_cancel"))

                    Button(action: accept) {
                        Image(systemName: "checkmark")
                            .font(.title3.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 26)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(tint)
                    .accessibilityLabel(loc.string("ui_done"))
                    .accessibilityIdentifier("additions.editor.accept")
                }
                .buttonBorderShape(.capsule)
                .controlSize(.large)
            }
            .padding(20)
            .frame(maxWidth: 400)
            .glassEffect(.regular, in: .rect(cornerRadius: 30))
            .padding(.horizontal, 24)
        }
        .onAppear { focused = true }
        .onChange(of: text) { _, newValue in
            // Return accepts instead of starting a new line
            if newValue.contains("\n") {
                text = newValue.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
                accept()
            }
        }
    }

    private func cancel() {
        focused = false
        onClose()
    }

    private func accept() {
        // After starting again the window belongs to the earlier praying – nothing is written
        if RosaryAdditions.Run(sessionId: edit.run.sessionId) == edit.run {
            RosaryAdditions.setOwn(text, for: edit.key, run: edit.run)
        }
        focused = false
        onClose()
    }
}

#Preview("Own addition window") {
    let edit = AdditionEdit(key: "joyfull_1.2", run: RosaryAdditions.Run(sessionId: "additions.preview", seed: 1),
                            first: "Zdrowaś Maryjo, łaski pełna, Pan z Tobą, błogosławionaś Ty między niewiastami, "
                                + "i błogosławiony owoc żywota Twojego, Jezus",
                            suggestion: "który wybrał Maryję na swoją Matkę")
    ZStack {
        AuroraBackground(tint: MysterySet.joyfull.tint)
        OwnAdditionButton(edit: edit, tint: MysterySet.joyfull.tint)
            .padding(40)
    }
    .overlay { AdditionEditor(edit: edit, tint: MysterySet.joyfull.tint) {} }
    .environment(Localizer())
}
