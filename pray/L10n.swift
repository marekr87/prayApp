import SwiftUI
import Observation

// MARK: - Languages

enum AppLanguage: String, CaseIterable, Identifiable {
    case polish, english, latin, german, french, italian, spanish, portuguese, dutch, swedish, croatian, turkish

    var id: String { rawValue }

    var code: String {
        switch self {
        case .polish: "pl"
        case .english: "en"
        case .latin: "la"
        case .german: "de"
        case .french: "fr"
        case .italian: "it"
        case .spanish: "es"
        case .portuguese: "pt"
        case .dutch: "nl"
        case .swedish: "sv"
        case .croatian: "hr"
        case .turkish: "tr"
        }
    }

    var nativeName: String {
        switch self {
        case .polish: "Polski"
        case .english: "English"
        case .latin: "Latina"
        case .german: "Deutsch"
        case .french: "Français"
        case .italian: "Italiano"
        case .spanish: "Español"
        case .portuguese: "Português"
        case .dutch: "Nederlands"
        case .swedish: "Svenska"
        case .croatian: "Hrvatski"
        case .turkish: "Türkçe"
        }
    }

    /// The first supported language from the phone settings (English when none is supported).
    static func fromSystem(_ preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        for identifier in preferred {
            let code = Locale(identifier: identifier).language.languageCode?.identifier ?? ""
            if let match = allCases.first(where: { $0.code == code }) { return match }
        }
        return .english
    }

    /// Order of the language lists: the system language first (under "System"), then the rest.
    static var ordered: [AppLanguage] {
        let system = Localizer.defaultLanguage
        return [system] + allCases.filter { $0 != system }
    }
}

// MARK: - Areas with their own language

enum LanguageDomain: String, CaseIterable, Identifiable {
    case app, rosary, pompeian, chaplet
    var id: String { rawValue }

    /// Name key in Localizer
    var titleKey: String {
        switch self {
        case .app: "ui_app"
        case .rosary: "text_rosary"
        case .pompeian: "text_pompeian"
        case .chaplet: "text_chaplet"
        }
    }

    var symbol: String {
        switch self {
        case .app: "iphone"
        case .rosary: "circle.hexagongrid.fill"
        case .pompeian: "calendar"
        case .chaplet: "drop.fill"
        }
    }

    /// All prayers are available in every app language.
    var availableLanguages: [AppLanguage] { AppLanguage.allCases }

    var storageKey: String { "language.\(rawValue)" }
}

// MARK: - Translations

@MainActor
@Observable
final class Localizer {
    /// The phone's language (English if the app does not have it), like the system theme.
    /// Read once – iOS restarts the app when the system language changes.
    nonisolated static let defaultLanguage = AppLanguage.fromSystem()

    /// Last selected languages – persisted, reset only manually. A domain without a stored
    /// choice follows the system language.
    private(set) var languages: [LanguageDomain: AppLanguage]
    private let table: [String: [String: String]]

    /// App language (interface, notifications, history)
    var language: AppLanguage { languages[.app] ?? Self.defaultLanguage }

    init() {
        if let url = Bundle.main.url(forResource: "prayers", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([String: [String: String]].self, from: data) {
            table = decoded
        } else {
            table = [:]
        }

        var loaded: [LanguageDomain: AppLanguage] = [:]
        for domain in LanguageDomain.allCases {
            if let raw = AppDefaults.store.string(forKey: domain.storageKey),
               let saved = AppLanguage(rawValue: raw),
               domain.availableLanguages.contains(saved) {
                loaded[domain] = saved
            } else {
                loaded[domain] = Self.defaultLanguage
            }
        }
        languages = loaded
    }

    func language(for domain: LanguageDomain) -> AppLanguage {
        languages[domain] ?? Self.defaultLanguage
    }

    func select(_ newLanguage: AppLanguage, for domain: LanguageDomain = .app) {
        guard domain.availableLanguages.contains(newLanguage) else { return }
        store(newLanguage, for: domain)
        if domain == .app {
            // Scheduled notification texts in the new language
            Reminders.rescheduleAll(self)
        }
    }

    /// One choice for the whole app and all prayers (the globe on the home screen).
    /// Separate languages for individual prayers can then be set in settings.
    func selectAll(_ newLanguage: AppLanguage) {
        for domain in LanguageDomain.allCases where domain.availableLanguages.contains(newLanguage) {
            store(newLanguage, for: domain)
        }
        // Scheduled notification texts in the new language
        Reminders.rescheduleAll(self)
    }

    /// Whether all areas use the same language
    var usesSingleLanguage: Bool {
        Set(LanguageDomain.allCases.map { language(for: $0) }).count == 1
    }

    /// Defaults: everything follows the system language.
    func resetLanguages() {
        for domain in LanguageDomain.allCases {
            store(Self.defaultLanguage, for: domain)
        }
        Reminders.rescheduleAll(self)
    }

    /// Choosing the system language removes the stored choice, so the domain follows the system again.
    private func store(_ newLanguage: AppLanguage, for domain: LanguageDomain) {
        languages[domain] = newLanguage
        if newLanguage == Self.defaultLanguage {
            AppDefaults.store.removeObject(forKey: domain.storageKey)
        } else {
            AppDefaults.store.set(newLanguage.rawValue, forKey: domain.storageKey)
        }
    }

    /// Prayer name from the log, e.g. "Rosary · Joyful Mysteries" (in the app language)
    func sessionTitle(_ id: String) -> String {
        let base = title(SessionInfo.titleKey(for: id))
        guard let set = SessionInfo.mysterySet(for: id) else { return base }
        return "\(base) · \(string(set.titleKey))"
    }

    /// Date format in the app language (Latin – numeric format).
    func format(_ date: Date, _ style: Date.FormatStyle) -> String {
        if language == .latin {
            return date.formatted(.dateTime.day().month(.twoDigits).year())
        }
        return date.formatted(style.locale(Locale(identifier: language.code)))
    }

    /// Order: language file → extra texts in that language → extra texts in English → English file.
    /// A text in a given language (e.g. English when a prayer has no official text in the chosen one)
    func string(_ key: String, in lang: AppLanguage) -> String {
        if let value = table[lang.rawValue]?[key], !value.isEmpty { return value }
        if let value = Extras.value(key, code: lang.code) { return value }
        if let value = table["english"]?[key], !value.isEmpty { return value }
        return key
    }

    func string(_ key: String, for domain: LanguageDomain = .app) -> String {
        let lang = language(for: domain)
        if let value = table[lang.rawValue]?[key], !value.isEmpty { return value }
        if let value = Extras.value(key, code: lang.code) { return value }
        if let value = table["english"]?[key], !value.isEmpty { return value }
        return key
    }

    /// Text with a capitalized first letter (the files are lowercase, e.g. "różaniec").
    /// Prayer names have every word capitalized, e.g. "Koronka do Miłosierdzia Bożego".
    func title(_ key: String, for domain: LanguageDomain = .app) -> String {
        let text = string(key, for: domain)
        guard Self.prayerNameKeys.contains(key) else { return text.capitalizedFirst }
        return Self.titleCased(text, language: language(for: domain))
    }

    private static let prayerNameKeys: Set<String> = ["text_rosary", "text_chaplet", "text_pompeian", "text_rose"]

    /// Short connecting words that stay lowercase inside a name
    private static let minorWords: [AppLanguage: Set<String>] = [
        .polish: ["do"],
        .english: ["of", "the"],
        .french: ["de", "la", "du", "des"],
        .italian: ["della", "di", "del"],
        .spanish: ["de", "la", "del"],
        .portuguese: ["da", "de", "do"],
        .dutch: ["van", "de", "het"],
    ]

    /// Internal (not private) so it can be tested without changing the app language
    static func titleCased(_ text: String, language: AppLanguage) -> String {
        // Uppercase according to the language rules (e.g. Turkish i → İ)
        let locale = Locale(identifier: language.code)
        let minor = minorWords[language] ?? []
        return text.split(separator: " ", omittingEmptySubsequences: false).enumerated().map { index, word in
            if index > 0, minor.contains(word.lowercased()) { return word.lowercased() }
            guard let first = word.first else { return String(word) }
            return String(first).uppercased(with: locale) + word.dropFirst()
        }
        .joined(separator: " ")
    }

    /// Comma-separated values, e.g. days of the week.
    func list(_ key: String, for domain: LanguageDomain = .app) -> [String] {
        string(key, for: domain)
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }
}

extension String {
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}

// MARK: - Extra texts (not present in the files)

enum Extras {
    static func value(_ key: String, code: String) -> String? {
        guard let entry = table[key] else { return nil }
        return entry[code] ?? entry["en"]
    }

    /// Whether the text exists in the given language (without falling back to English)
    static func has(_ key: String, code: String) -> Bool {
        table[key]?[code]?.isEmpty == false
    }

    private static let table: [String: [String: String]] = {
        var t: [String: [String: String]] = [:]

        // Interface – 12 languages
        t["ui_next"] = ["pl": "Dalej", "en": "Next", "la": "Procede", "de": "Weiter", "fr": "Suivant", "it": "Avanti",
                        "es": "Siguiente", "pt": "Seguinte", "nl": "Volgende", "sv": "Nästa", "hr": "Dalje", "tr": "İleri"]
        t["ui_go_to_step"] = ["pl": "Przejdź do kroku", "en": "Go to step", "la": "Ad gradum i", "de": "Zu Schritt springen",
                              "fr": "Aller à l’étape", "it": "Vai al passo", "es": "Ir al paso", "pt": "Ir para o passo",
                              "nl": "Ga naar stap", "sv": "Gå till steg", "hr": "Idi na korak", "tr": "Adıma git"]
        t["ui_intro"] = ["pl": "Początek", "en": "Beginning", "la": "Initium", "de": "Anfang", "fr": "Début", "it": "Inizio",
                         "es": "Inicio", "pt": "Início", "nl": "Begin", "sv": "Början", "hr": "Početak", "tr": "Başlangıç"]
        t["ui_ending"] = ["pl": "Zakończenie", "en": "Conclusion", "la": "Conclusio", "de": "Abschluss", "fr": "Conclusion",
                          "it": "Conclusione", "es": "Conclusión", "pt": "Conclusão", "nl": "Afsluiting", "sv": "Avslutning",
                          "hr": "Završetak", "tr": "Kapanış"]
        t["ui_decade"] = ["pl": "Dziesiątka %d", "en": "Decade %d", "la": "Decas %d", "de": "Gesätz %d", "fr": "Dizaine %d",
                          "it": "Decina %d", "es": "Decena %d", "pt": "Dezena %d", "nl": "Tientje %d", "sv": "Dekad %d",
                          "hr": "Desetica %d", "tr": "%d. onlu"]
        t["ui_prayed_today"] = ["pl": "Dziś już się modliłeś.", "en": "You have already prayed today.", "la": "Hodie iam orasti.",
                                "de": "Heute hast du schon gebetet.", "fr": "Tu as déjà prié aujourd’hui.", "it": "Oggi hai già pregato.",
                                "es": "Hoy ya has rezado.", "pt": "Hoje você já rezou.", "nl": "Vandaag heb je al gebeden.",
                                "sv": "I dag har du redan bett.", "hr": "Danas si se već molio.", "tr": "Bugün zaten dua ettin."]
        t["ui_widget_name"] = ["pl": "Modlitwa na dziś", "en": "Today's prayer", "la": "Oratio hodierna", "de": "Gebet für heute",
                               "fr": "Prière du jour", "it": "Preghiera di oggi", "es": "Oración de hoy", "pt": "Oração de hoje",
                               "nl": "Gebed voor vandaag", "sv": "Dagens bön", "hr": "Molitva za danas", "tr": "Bugünün duası"]
        t["ui_widget_description"] = [
            "pl": "Tajemnice dnia, seria dni modlitwy i nowenna pompejańska. Stuknij, aby zacząć modlitwę.",
            "en": "The mysteries of the day, your prayer streak and the Pompeian Novena. Tap to start praying.",
            "la": "Mysteria diei, series dierum orationis et novena Pompeiana. Tange ut orare incipias.",
            "de": "Die Geheimnisse des Tages, deine Gebetsserie und die pompejanische Novene. Tippe, um zu beten.",
            "fr": "Les mystères du jour, ta série de jours de prière et la neuvaine de Pompéi. Touche pour prier.",
            "it": "I misteri del giorno, la tua serie di giorni di preghiera e la novena di Pompei. Tocca per pregare.",
            "es": "Los misterios del día, tu racha de oración y la novena de Pompeya. Toca para empezar a rezar.",
            "pt": "Os mistérios do dia, sua sequência de oração e a novena de Pompeia. Toque para começar a rezar.",
            "nl": "De geheimen van de dag, je gebedsreeks en de pompejaanse noveen. Tik om te bidden.",
            "sv": "Dagens mysterier, din bönesvit och den pompejanska novenan. Tryck för att börja be.",
            "hr": "Otajstva dana, tvoj niz dana molitve i Pompejska devetnica. Dodirni za početak molitve.",
            "tr": "Günün gizemleri, dua serin ve Pompey novenası. Duaya başlamak için dokun."
        ]
        t["ui_icon"] = ["pl": "Ikona", "en": "App icon", "la": "Icon", "de": "App-Symbol", "fr": "Icône", "it": "Icona",
                        "es": "Icono", "pt": "Ícone", "nl": "App-symbool", "sv": "Appsymbol", "hr": "Ikona", "tr": "Uygulama simgesi"]
        t["ui_icon_purple"] = ["pl": "Fioletowa", "en": "Purple", "la": "Purpurea", "de": "Violett", "fr": "Violette",
                               "it": "Viola", "es": "Morado", "pt": "Roxo", "nl": "Paars", "sv": "Lila", "hr": "Ljubičasta", "tr": "Mor"]
        t["ui_icon_light"] = ["pl": "Jasna", "en": "Light", "la": "Clara", "de": "Hell", "fr": "Claire", "it": "Chiara",
                              "es": "Claro", "pt": "Claro", "nl": "Licht", "sv": "Ljus", "hr": "Svijetla", "tr": "Açık"]
        t["ui_icon_sand"] = ["pl": "Piaskowa", "en": "Sand", "la": "Arenacea", "de": "Sand", "fr": "Sable", "it": "Sabbia",
                             "es": "Arena", "pt": "Areia", "nl": "Zand", "sv": "Sand", "hr": "Pješčana", "tr": "Kum"]
        t["ui_icon_gray"] = ["pl": "Szara", "en": "Gray", "la": "Cinerea", "de": "Grau", "fr": "Grise", "it": "Grigia",
                             "es": "Gris", "pt": "Cinza", "nl": "Grijs", "sv": "Grå", "hr": "Siva", "tr": "Gri"]
        t["ui_palette"] = ["pl": "Kolory", "en": "Colors", "la": "Colores", "de": "Farben", "fr": "Couleurs", "it": "Colori",
                           "es": "Colores", "pt": "Cores", "nl": "Kleuren", "sv": "Färger", "hr": "Boje", "tr": "Renkler"]
        t["ui_palette_color"] = ["pl": "Kolorowe", "en": "Color", "la": "Colorata", "de": "Farbig", "fr": "Couleur",
                                 "it": "A colori", "es": "En color", "pt": "Coloridas", "nl": "Kleur", "sv": "Färg",
                                 "hr": "U boji", "tr": "Renkli"]
        t["ui_palette_grayscale"] = ["pl": "Odcienie szarości", "en": "Grayscale", "la": "Gradus cinerei",
                                     "de": "Graustufen", "fr": "Niveaux de gris", "it": "Scala di grigi",
                                     "es": "Escala de grises", "pt": "Tons de cinza", "nl": "Grijstinten",
                                     "sv": "Gråskala", "hr": "Nijanse sive", "tr": "Gri tonlamalı"]
        t["ui_palette_sand"] = ["pl": "Odcienie piasku", "en": "Sand", "la": "Colores arenae",
                                "de": "Sandtöne", "fr": "Tons sable", "it": "Toni sabbia",
                                "es": "Tonos arena", "pt": "Tons de areia", "nl": "Zandtinten",
                                "sv": "Sandtoner", "hr": "Nijanse pijeska", "tr": "Kum tonları"]
        t["ui_appearance_system"] = ["pl": "Systemowy", "en": "System", "la": "Systematis", "de": "System", "fr": "Système",
                                     "it": "Sistema", "es": "Sistema", "pt": "Sistema", "nl": "Systeem", "sv": "System",
                                     "hr": "Sustav", "tr": "Sistem"]
        t["ui_appearance_light"] = ["pl": "Jasny", "en": "Light", "la": "Clarus", "de": "Hell", "fr": "Clair", "it": "Chiaro",
                                    "es": "Claro", "pt": "Claro", "nl": "Licht", "sv": "Ljust", "hr": "Svijetlo", "tr": "Açık"]
        t["ui_appearance_dark"] = ["pl": "Ciemny", "en": "Dark", "la": "Obscurus", "de": "Dunkel", "fr": "Sombre", "it": "Scuro",
                                   "es": "Oscuro", "pt": "Escuro", "nl": "Donker", "sv": "Mörkt", "hr": "Tamno", "tr": "Koyu"]
        t["ui_lock_screen"] = ["pl": "Modlitwa na ekranie blokady", "en": "Prayer on the Lock Screen",
                               "la": "Oratio in pagina clausa", "de": "Gebet auf dem Sperrbildschirm",
                               "fr": "Prière sur l’écran verrouillé", "it": "Preghiera nella schermata di blocco",
                               "es": "Oración en la pantalla bloqueada", "pt": "Oração na tela bloqueada",
                               "nl": "Gebed op het toegangsscherm", "sv": "Bön på låsskärmen",
                               "hr": "Molitva na zaključanom zaslonu", "tr": "Kilit ekranında dua"]
        t["ui_lock_screen_hint"] = [
            "pl": "Gdy zablokujesz telefon w trakcie modlitwy, na ekranie blokady pojawi się nazwa bieżącej modlitwy i przyciski wstecz i dalej. Tekst modlitwy jest domyślnie ukryty – możesz go pokazać przyciskiem na ekranie blokady.",
            "en": "When you lock the phone during a prayer, the Lock Screen shows the name of the current prayer with back and next buttons. The prayer text is hidden by default – you can show it with a button on the Lock Screen.",
            "la": "Cum telephonum inter orandum claudis, in pagina clausa nomen orationis praesentis cum globulis retro et procede apparet. Textus orationis initio celatur – globulo in pagina clausa eum ostendere potes.",
            "de": "Wenn du das Telefon während eines Gebets sperrst, zeigt der Sperrbildschirm den Namen des aktuellen Gebets mit Zurück- und Weiter-Tasten. Der Gebetstext ist standardmäßig ausgeblendet – du kannst ihn mit einer Taste auf dem Sperrbildschirm anzeigen.",
            "fr": "Quand tu verrouilles le téléphone pendant une prière, l’écran verrouillé affiche le nom de la prière en cours avec des boutons précédent et suivant. Le texte de la prière est masqué par défaut – tu peux l’afficher avec un bouton sur l’écran verrouillé.",
            "it": "Quando blocchi il telefono durante una preghiera, la schermata di blocco mostra il nome della preghiera corrente con i pulsanti indietro e avanti. Il testo della preghiera è nascosto per impostazione predefinita – puoi mostrarlo con un pulsante nella schermata di blocco.",
            "es": "Cuando bloqueas el teléfono durante una oración, la pantalla bloqueada muestra el nombre de la oración actual con botones de anterior y siguiente. El texto de la oración está oculto por defecto – puedes mostrarlo con un botón en la pantalla bloqueada.",
            "pt": "Quando você bloqueia o telefone durante uma oração, a tela bloqueada mostra o nome da oração atual com botões de voltar e avançar. O texto da oração fica oculto por padrão – você pode mostrá-lo com um botão na tela bloqueada.",
            "nl": "Als je de telefoon tijdens een gebed vergrendelt, toont het toegangsscherm de naam van het huidige gebed met knoppen voor vorige en volgende. De gebedstekst is standaard verborgen – je kunt hem tonen met een knop op het toegangsscherm.",
            "sv": "När du låser telefonen under en bön visar låsskärmen namnet på den aktuella bönen med knappar för föregående och nästa. Bönetexten är dold som standard – du kan visa den med en knapp på låsskärmen.",
            "hr": "Kad zaključaš telefon tijekom molitve, zaključani zaslon prikazuje naziv trenutne molitve s gumbima natrag i dalje. Tekst molitve zadano je skriven – možeš ga prikazati gumbom na zaključanom zaslonu.",
            "tr": "Dua sırasında telefonu kilitlediğinde kilit ekranında mevcut duanın adı geri ve ileri düğmeleriyle görünür. Dua metni varsayılan olarak gizlidir – kilit ekranındaki bir düğmeyle gösterebilirsin."
        ]
        t["ui_show_text"] = [
            "pl": "Pokaż tekst modlitwy",
            "en": "Show prayer text",
            "la": "Ostende textum orationis",
            "de": "Gebetstext anzeigen",
            "fr": "Afficher le texte de la prière",
            "it": "Mostra il testo della preghiera",
            "es": "Mostrar el texto de la oración",
            "pt": "Mostrar o texto da oração",
            "nl": "Gebedstekst tonen",
            "sv": "Visa bönetexten",
            "hr": "Prikaži tekst molitve",
            "tr": "Dua metnini göster"
        ]
        t["ui_hide_text"] = [
            "pl": "Ukryj tekst modlitwy",
            "en": "Hide prayer text",
            "la": "Cela textum orationis",
            "de": "Gebetstext ausblenden",
            "fr": "Masquer le texte de la prière",
            "it": "Nascondi il testo della preghiera",
            "es": "Ocultar el texto de la oración",
            "pt": "Ocultar o texto da oração",
            "nl": "Gebedstekst verbergen",
            "sv": "Dölj bönetexten",
            "hr": "Sakrij tekst molitve",
            "tr": "Dua metnini gizle"
        ]
        t["ui_mark_prayed"] = [
            "pl": "Odmówione poza aplikacją",
            "en": "Prayed outside the app",
            "la": "Extra applicationem oratum",
            "de": "Außerhalb der App gebetet",
            "fr": "Priée en dehors de l’app",
            "it": "Pregata fuori dall’app",
            "es": "Rezada fuera de la app",
            "pt": "Rezada fora do app",
            "nl": "Buiten de app gebeden",
            "sv": "Bett utanför appen",
            "hr": "Izmoljeno izvan aplikacije",
            "tr": "Uygulama dışında okundu"
        ]
        t["ui_mark_prayed_title"] = [
            "pl": "Czy ta modlitwa została już odmówiona?",
            "en": "Have you already prayed this prayer?",
            "la": "Hanc orationem iam orasti?",
            "de": "Hast du dieses Gebet schon gebetet?",
            "fr": "As-tu déjà prié cette prière ?",
            "it": "Hai già pregato questa preghiera?",
            "es": "¿Ya has rezado esta oración?",
            "pt": "Você já rezou esta oração?",
            "nl": "Heb je dit gebed al gebeden?",
            "sv": "Har du redan bett den här bönen?",
            "hr": "Je li ova molitva već izmoljena?",
            "tr": "Bu duayı zaten okudun mu?"
        ]
        t["ui_mark_prayed_message"] = [
            "pl": "Np. w kościele albo we wspólnocie. Modlitwa zostanie zapisana w historii i wliczona do dni modlitwy i osiągnięć, tak jakby była odmówiona w aplikacji. Zaznacz ją zgodnie z sumieniem.",
            "en": "For example in church or with a group. It is saved in your history and counts towards days of prayer and achievements, just as if you had prayed it in the app. Mark it in good conscience.",
            "la": "Exempli gratia in ecclesia vel cum communitate. In historia servatur et ad dies orationis et praemia numeratur, quasi in applicatione orata esset. Secundum conscientiam nota.",
            "de": "Zum Beispiel in der Kirche oder in einer Gruppe. Es wird im Verlauf gespeichert und zählt für Gebetstage und Erfolge, als hättest du es in der App gebetet. Markiere es nach bestem Gewissen.",
            "fr": "Par exemple à l’église ou en groupe. Elle est enregistrée dans l’historique et compte pour les jours de prière et les succès, comme si tu l’avais priée dans l’app. Marque-la en conscience.",
            "it": "Ad esempio in chiesa o in gruppo. Viene salvata nella cronologia e conta per i giorni di preghiera e i traguardi, come se l’avessi pregata nell’app. Segnala secondo coscienza.",
            "es": "Por ejemplo en la iglesia o en grupo. Se guarda en el historial y cuenta para los días de oración y los logros, como si la hubieras rezado en la app. Márcala según tu conciencia.",
            "pt": "Por exemplo na igreja ou em grupo. Ela é salva no histórico e conta para os dias de oração e as conquistas, como se você a tivesse rezado no app. Marque-a de acordo com a sua consciência.",
            "nl": "Bijvoorbeeld in de kerk of met een groep. Het wordt bewaard in je geschiedenis en telt mee voor gebedsdagen en prestaties, alsof je het in de app had gebeden. Markeer het naar eer en geweten.",
            "sv": "Till exempel i kyrkan eller i en grupp. Den sparas i historiken och räknas till bönedagar och utmärkelser, precis som om du hade bett den i appen. Markera den med gott samvete.",
            "hr": "Na primjer u crkvi ili u zajednici. Sprema se u povijest i računa se u dane molitve i postignuća, kao da je izmoljena u aplikaciji. Označi je savjesno.",
            "tr": "Örneğin kilisede ya da bir toplulukla. Geçmişe kaydedilir ve uygulamada okunmuş gibi dua günlerine ve başarılara sayılır. Vicdanına göre işaretle."
        ]
        t["ui_mark_prayed_confirm"] = [
            "pl": "Zaznacz jako odmówioną",
            "en": "Mark as prayed",
            "la": "Nota ut oratam",
            "de": "Als gebetet markieren",
            "fr": "Marquer comme priée",
            "it": "Segna come pregata",
            "es": "Marcar como rezada",
            "pt": "Marcar como rezada",
            "nl": "Markeren als gebeden",
            "sv": "Markera som bedd",
            "hr": "Označi kao izmoljenu",
            "tr": "Okundu olarak işaretle"
        ]
        t["ui_outside_app"] = [
            "pl": "poza aplikacją",
            "en": "outside the app",
            "la": "extra applicationem",
            "de": "außerhalb der App",
            "fr": "hors de l’app",
            "it": "fuori dall’app",
            "es": "fuera de la app",
            "pt": "fora do app",
            "nl": "buiten de app",
            "sv": "utanför appen",
            "hr": "izvan aplikacije",
            "tr": "uygulama dışında"
        ]
        t["ui_add_prayer"] = [
            "pl": "Dodaj odmówioną modlitwę",
            "en": "Add a prayer you prayed",
            "la": "Adde orationem oratam",
            "de": "Gebetetes Gebet hinzufügen",
            "fr": "Ajouter une prière priée",
            "it": "Aggiungi una preghiera recitata",
            "es": "Añadir una oración rezada",
            "pt": "Adicionar uma oração rezada",
            "nl": "Gebeden gebed toevoegen",
            "sv": "Lägg till en bedd bön",
            "hr": "Dodaj izmoljenu molitvu",
            "tr": "Okunan bir dua ekle"
        ]
        t["ui_delete_entry"] = [
            "pl": "Usuń wpis",
            "en": "Delete entry",
            "la": "Dele inscriptionem",
            "de": "Eintrag löschen",
            "fr": "Supprimer l’entrée",
            "it": "Elimina voce",
            "es": "Eliminar entrada",
            "pt": "Excluir registro",
            "nl": "Vermelding verwijderen",
            "sv": "Ta bort posten",
            "hr": "Izbriši unos",
            "tr": "Kaydı sil"
        ]
        t["ui_delete_entry_title"] = [
            "pl": "Usunąć ten wpis z historii?",
            "en": "Delete this entry from your history?",
            "la": "Delerene hanc inscriptionem ex historia?",
            "de": "Diesen Eintrag aus dem Verlauf löschen?",
            "fr": "Supprimer cette entrée de l’historique ?",
            "it": "Eliminare questa voce dalla cronologia?",
            "es": "¿Eliminar esta entrada del historial?",
            "pt": "Excluir este registro do histórico?",
            "nl": "Deze vermelding uit je geschiedenis verwijderen?",
            "sv": "Ta bort posten från historiken?",
            "hr": "Izbrisati ovaj unos iz povijesti?",
            "tr": "Bu kayıt geçmişten silinsin mi?"
        ]
        t["ui_delete_entry_message"] = [
            "pl": "Dni modlitwy, seria i osiągnięcia zostaną przeliczone na nowo.",
            "en": "Days of prayer, the streak and achievements will be recalculated.",
            "la": "Dies orationis, dies continui et praemia denuo computabuntur.",
            "de": "Gebetstage, Serie und Erfolge werden neu berechnet.",
            "fr": "Les jours de prière, la série et les succès seront recalculés.",
            "it": "I giorni di preghiera, la serie e i traguardi verranno ricalcolati.",
            "es": "Los días de oración, la racha y los logros se volverán a calcular.",
            "pt": "Os dias de oração, a sequência e as conquistas serão recalculados.",
            "nl": "Gebedsdagen, reeks en prestaties worden opnieuw berekend.",
            "sv": "Bönedagar, serie och utmärkelser räknas om.",
            "hr": "Dani molitve, niz i postignuća ponovno će se izračunati.",
            "tr": "Dua günleri, seri ve başarılar yeniden hesaplanır."
        ]
        t["ui_font"] = [
            "pl": "Czcionka",
            "en": "Font",
            "la": "Typus litterarum",
            "de": "Schrift",
            "fr": "Police",
            "it": "Carattere",
            "es": "Fuente",
            "pt": "Fonte",
            "nl": "Lettertype",
            "sv": "Typsnitt",
            "hr": "Font",
            "tr": "Yazı tipi"
        ]
        t["ui_font_system"] = [
            "pl": "Systemowa",
            "en": "System",
            "la": "Systematis",
            "de": "System",
            "fr": "Système",
            "it": "Sistema",
            "es": "Sistema",
            "pt": "Sistema",
            "nl": "Systeem",
            "sv": "System",
            "hr": "Sustavski",
            "tr": "Sistem"
        ]
        t["ui_font_serif"] = [
            "pl": "Szeryfowa",
            "en": "Serif",
            "la": "Cum apicibus",
            "de": "Mit Serifen",
            "fr": "Avec empattements",
            "it": "Graziato",
            "es": "Con serifa",
            "pt": "Serifada",
            "nl": "Schreef",
            "sv": "Seriff",
            "hr": "Serifni",
            "tr": "Tırnaklı"
        ]
        t["ui_font_rounded"] = [
            "pl": "Zaokrąglona",
            "en": "Rounded",
            "la": "Rotunda",
            "de": "Abgerundet",
            "fr": "Arrondie",
            "it": "Arrotondato",
            "es": "Redondeada",
            "pt": "Arredondada",
            "nl": "Afgerond",
            "sv": "Rundad",
            "hr": "Zaobljeni",
            "tr": "Yuvarlak"
        ]
        t["ui_font_condensed"] = [
            "pl": "Wąska",
            "en": "Condensed",
            "la": "Angusta",
            "de": "Schmal",
            "fr": "Étroite",
            "it": "Stretto",
            "es": "Estrecha",
            "pt": "Estreita",
            "nl": "Smal",
            "sv": "Smal",
            "hr": "Uski",
            "tr": "Dar"
        ]
        t["ui_font_hint"] = [
            "pl": "Czcionka całej aplikacji, także tekstów modlitw. Rozwiń listę, aby zobaczyć, jak wygląda każda z nich.",
            "en": "The font of the whole app, including the prayer texts. Open the list to see how each one looks.",
            "la": "Typus litterarum totius applicationis, etiam textuum orationum. Indicem aperi ut videas quomodo quisque appareat.",
            "de": "Die Schrift der ganzen App, auch der Gebetstexte. Öffne die Liste, um zu sehen, wie jede aussieht.",
            "fr": "La police de toute l’app, y compris les textes des prières. Ouvre la liste pour voir à quoi ressemble chacune.",
            "it": "Il carattere di tutta l’app, anche dei testi delle preghiere. Apri l’elenco per vedere come appare ciascuno.",
            "es": "La fuente de toda la app, también de los textos de las oraciones. Abre la lista para ver cómo se ve cada una.",
            "pt": "A fonte de todo o app, inclusive dos textos das orações. Abra a lista para ver como cada uma fica.",
            "nl": "Het lettertype van de hele app, ook van de gebedsteksten. Open de lijst om te zien hoe elk eruitziet.",
            "sv": "Typsnittet i hela appen, även i bönetexterna. Öppna listan för att se hur vart och ett ser ut.",
            "hr": "Font cijele aplikacije, i tekstova molitava. Otvori popis da vidiš kako svaki izgleda.",
            "tr": "Uygulamanın tamamının, dua metinleri dahil, yazı tipi. Her birinin nasıl göründüğünü görmek için listeyi aç."
        ]
        t["ui_factory_reset"] = [
            "pl": "Przywróć ustawienia fabryczne",
            "en": "Restore factory settings",
            "la": "Optiones primigenias restitue",
            "de": "Werkseinstellungen wiederherstellen",
            "fr": "Restaurer les réglages d’usine",
            "it": "Ripristina le impostazioni di fabbrica",
            "es": "Restaurar los ajustes de fábrica",
            "pt": "Restaurar os ajustes de fábrica",
            "nl": "Fabrieksinstellingen herstellen",
            "sv": "Återställ fabriksinställningar",
            "hr": "Vrati tvorničke postavke",
            "tr": "Fabrika ayarlarına dön"
        ]
        t["ui_factory_reset_title"] = [
            "pl": "Przywrócić ustawienia fabryczne?",
            "en": "Restore factory settings?",
            "la": "Optionesne primigenias restituere?",
            "de": "Werkseinstellungen wiederherstellen?",
            "fr": "Restaurer les réglages d’usine ?",
            "it": "Ripristinare le impostazioni di fabbrica?",
            "es": "¿Restaurar los ajustes de fábrica?",
            "pt": "Restaurar os ajustes de fábrica?",
            "nl": "Fabrieksinstellingen herstellen?",
            "sv": "Återställa fabriksinställningarna?",
            "hr": "Vratiti tvorničke postavke?",
            "tr": "Fabrika ayarlarına dönülsün mü?"
        ]
        t["ui_factory_reset_message"] = [
            "pl": "Wszystkie języki: język systemu, motyw systemowy, fioletowa ikona, kolory, czcionka systemowa, dźwięki i wibracje włączone, przypomnienia i ekran blokady wyłączone. Historia modlitw, postęp i osiągnięcia zostaną zachowane.",
            "en": "All languages: system language, system theme, purple icon, color, system font, sounds and haptics on, reminders and Lock Screen off. Your prayer history, progress and achievements are kept.",
            "la": "Omnes linguae: lingua systematis, thema systematis, icon purpurea, colorata, typus litterarum systematis, soni et vibrationes accensi, admonitiones et pagina clausa exstinctae. Historia orationum, progressus et praemia servantur.",
            "de": "Alle Sprachen: Systemsprache, System-Thema, violettes Symbol, farbig, Systemschrift, Töne und Vibration an, Erinnerungen und Sperrbildschirm aus. Dein Gebetsverlauf, Fortschritt und deine Erfolge bleiben erhalten.",
            "fr": "Toutes les langues : langue du système, thème du système, icône violette, couleur, police du système, sons et vibrations activés, rappels et écran verrouillé désactivés. Ton historique de prière, ta progression et tes succès sont conservés.",
            "it": "Tutte le lingue: lingua di sistema, tema di sistema, icona viola, a colori, carattere di sistema, suoni e vibrazioni attivi, promemoria e schermata di blocco disattivati. La cronologia delle preghiere, i progressi e i traguardi vengono mantenuti.",
            "es": "Todos los idiomas: idioma del sistema, tema del sistema, icono morado, en color, fuente del sistema, sonidos y vibración activados, recordatorios y pantalla bloqueada desactivados. Tu historial de oración, tu progreso y tus logros se conservan.",
            "pt": "Todos os idiomas: idioma do sistema, tema do sistema, ícone roxo, coloridas, fonte do sistema, sons e vibração ligados, lembretes e tela bloqueada desligados. Seu histórico de oração, progresso e conquistas são mantidos.",
            "nl": "Alle talen: systeemtaal, systeemthema, paars symbool, kleur, systeemlettertype, geluiden en trillingen aan, herinneringen en toegangsscherm uit. Je gebedsgeschiedenis, voortgang en prestaties blijven bewaard.",
            "sv": "Alla språk: systemspråket, systemtema, lila symbol, färg, systemtypsnitt, ljud och vibrationer på, påminnelser och låsskärm av. Din bönehistorik, dina framsteg och utmärkelser behålls.",
            "hr": "Svi jezici: jezik sustava, sustavska tema, ljubičasta ikona, u boji, sustavski font, zvukovi i vibracija uključeni, podsjetnici i zaključani zaslon isključeni. Povijest molitava, napredak i postignuća ostaju sačuvani.",
            "tr": "Tüm diller: sistem dili, sistem teması, mor simge, renkli, sistem yazı tipi, sesler ve titreşim açık, hatırlatıcılar ve kilit ekranı kapalı. Dua geçmişin, ilerlemen ve başarıların korunur."
        ]
        t["ui_default_language"] = [
            "pl": "Przywróć język domyślny",
            "en": "Restore default language",
            "la": "Linguam praedefinitam restitue",
            "de": "Standardsprache wiederherstellen",
            "fr": "Rétablir la langue par défaut",
            "it": "Ripristina la lingua predefinita",
            "es": "Restaurar el idioma predeterminado",
            "pt": "Restaurar o idioma padrão",
            "nl": "Standaardtaal herstellen",
            "sv": "Återställ standardspråk",
            "hr": "Vrati zadani jezik",
            "tr": "Varsayılan dili geri yükle"
        ]
        t["ui_default_language_question"] = [
            "pl": "Zmienić wszystkie języki na język systemu?",
            "en": "Change all languages to the system language?",
            "la": "Omnesne linguas in linguam systematis mutare?",
            "de": "Alle Sprachen auf die Systemsprache umstellen?",
            "fr": "Passer toutes les langues à la langue du système ?",
            "it": "Impostare tutte le lingue sulla lingua di sistema?",
            "es": "¿Cambiar todos los idiomas al idioma del sistema?",
            "pt": "Mudar todos os idiomas para o idioma do sistema?",
            "nl": "Alle talen naar de systeemtaal wijzigen?",
            "sv": "Byta alla språk till systemspråket?",
            "hr": "Promijeniti sve jezike na jezik sustava?",
            "tr": "Tüm diller sistem diline çevrilsin mi?"
        ]
        t["ui_font_expanded"] = [
            "pl": "Szeroka",
            "en": "Expanded",
            "la": "Lata",
            "de": "Breit",
            "fr": "Large",
            "it": "Largo",
            "es": "Ancha",
            "pt": "Larga",
            "nl": "Breed",
            "sv": "Bred",
            "hr": "Široki",
            "tr": "Geniş"
        ]
        t["ui_font_monospaced"] = [
            "pl": "Maszynowa",
            "en": "Monospaced",
            "la": "Machinalis",
            "de": "Schreibmaschine",
            "fr": "Machine à écrire",
            "it": "Macchina da scrivere",
            "es": "Máquina de escribir",
            "pt": "Máquina de escrever",
            "nl": "Typemachine",
            "sv": "Skrivmaskin",
            "hr": "Pisaći stroj",
            "tr": "Daktilo"
        ]
        t["text_rose"] = [
            "pl": "róża różańcowa",
            "en": "living rosary",
            "la": "rosarium vivum",
            "de": "lebendiger rosenkranz",
            "fr": "rosaire vivant",
            "it": "rosario vivente",
            "es": "rosario viviente",
            "pt": "rosário vivo",
            "nl": "levende rozenkrans",
            "sv": "levande rosenkrans",
            "hr": "živa krunica",
            "tr": "yaşayan tespih"
        ]
        t["ui_rose_join_hint"] = [
            "pl": "Dołącz do swojej róży",
            "en": "Join your rosary group",
            "la": "Coniunge te cum rosa tua",
            "de": "Tritt deiner Rosenkranzgruppe bei",
            "fr": "Rejoins ton groupe du Rosaire",
            "it": "Unisciti al tuo gruppo del Rosario",
            "es": "Únete a tu grupo del Rosario",
            "pt": "Entre no seu grupo do Rosário",
            "nl": "Sluit je aan bij je rozenkransgroep",
            "sv": "Gå med i din rosenkransgrupp",
            "hr": "Pridruži se svojoj ruži",
            "tr": "Tespih grubuna katıl"
        ]
        t["ui_rose_about"] = [
            "pl": "W Róży Różańcowej 20 osób wspólnie odmawia cały różaniec: każdy codziennie jedną dziesiątkę ze swoją tajemnicą, w intencji wspólnej na dany miesiąc. W dniu zmiany wszyscy przechodzą do kolejnej tajemnicy. Ustaw swoją obecną tajemnicę i dzień zmiany – dalej aplikacja co miesiąc sama pokaże nową tajemnicę.",
            "en": "In the Living Rosary, 20 people pray the whole rosary together: each one prays one decade a day with their own mystery, in a common intention for the month. On the change day everyone moves on to the next mystery. Set your current mystery and the change day – from then on the app shows the new mystery every month by itself.",
            "la": "In Rosario Vivo viginti personae totum rosarium simul orant: quisque cotidie unam decadem cum suo mysterio, in communi intentione mensis. Die mutationis omnes ad proximum mysterium transeunt. Mysterium tuum praesens et diem mutationis constitue – deinde applicatio ipsa quoque mense novum mysterium ostendit.",
            "de": "Im Lebendigen Rosenkranz beten 20 Personen gemeinsam den ganzen Rosenkranz: jede täglich ein Gesätz mit ihrem eigenen Geheimnis, in einem gemeinsamen Anliegen für den Monat. Am Wechseltag gehen alle zum nächsten Geheimnis über. Stelle dein jetziges Geheimnis und den Wechseltag ein – danach zeigt die App jeden Monat von selbst das neue Geheimnis.",
            "fr": "Dans le Rosaire vivant, 20 personnes prient ensemble tout le rosaire : chacune une dizaine par jour avec son propre mystère, dans une intention commune pour le mois. Le jour du changement, tous passent au mystère suivant. Indique ton mystère actuel et le jour du changement – ensuite l’app affiche d’elle-même le nouveau mystère chaque mois.",
            "it": "Nel Rosario vivente 20 persone pregano insieme tutto il rosario: ognuna ogni giorno una decina con il proprio mistero, in un’intenzione comune per il mese. Nel giorno del cambio tutti passano al mistero successivo. Imposta il tuo mistero attuale e il giorno del cambio – poi l’app mostra da sola il nuovo mistero ogni mese.",
            "es": "En el Rosario viviente, 20 personas rezan juntas el rosario entero: cada una, un misterio al día con su propio misterio, en una intención común para el mes. El día del cambio todos pasan al misterio siguiente. Indica tu misterio actual y el día del cambio: después la app mostrará sola el nuevo misterio cada mes.",
            "pt": "No Rosário vivo, 20 pessoas rezam juntas o rosário inteiro: cada uma, uma dezena por dia com o seu próprio mistério, numa intenção comum para o mês. No dia da troca todos passam ao mistério seguinte. Defina o seu mistério atual e o dia da troca – depois o app mostra sozinho o novo mistério todo mês.",
            "nl": "In de Levende Rozenkrans bidden 20 mensen samen de hele rozenkrans: ieder dagelijks één tientje met een eigen geheim, in een gemeenschappelijke intentie voor de maand. Op de wisseldag gaat iedereen naar het volgende geheim. Stel je huidige geheim en de wisseldag in – daarna toont de app elke maand vanzelf het nieuwe geheim.",
            "sv": "I Levande rosenkransen ber 20 personer tillsammans hela rosenkransen: var och en en dekad om dagen med sitt eget mysterium, i en gemensam avsikt för månaden. På bytesdagen går alla vidare till nästa mysterium. Ange ditt nuvarande mysterium och bytesdagen – sedan visar appen själv det nya mysteriet varje månad.",
            "hr": "U Živoj krunici 20 osoba zajedno moli cijelu krunicu: svatko svaki dan jednu deseticu sa svojim otajstvom, na zajedničku nakanu za taj mjesec. Na dan promjene svi prelaze na sljedeće otajstvo. Postavi svoje sadašnje otajstvo i dan promjene – dalje aplikacija svaki mjesec sama pokazuje novo otajstvo.",
            "tr": "Yaşayan Tespih’te 20 kişi tüm tespihi birlikte okur: her biri her gün kendi sırrıyla bir onluk okur, ayın ortak niyetiyle. Değişim gününde herkes bir sonraki sırra geçer. Şu anki sırrını ve değişim gününü ayarla – sonra uygulama her ay yeni sırrı kendisi gösterir."
        ]
        t["ui_rose_my_mystery"] = [
            "pl": "Moja tajemnica w tym miesiącu",
            "en": "My mystery this month",
            "la": "Mysterium meum hoc mense",
            "de": "Mein Geheimnis in diesem Monat",
            "fr": "Mon mystère ce mois-ci",
            "it": "Il mio mistero questo mese",
            "es": "Mi misterio este mes",
            "pt": "Meu mistério este mês",
            "nl": "Mijn geheim deze maand",
            "sv": "Mitt mysterium denna månad",
            "hr": "Moje otajstvo ovaj mjesec",
            "tr": "Bu ayki sırrım"
        ]
        t["ui_rose_change_day"] = [
            "pl": "Dzień zmiany tajemnic",
            "en": "Change day",
            "la": "Dies mutationis",
            "de": "Wechseltag",
            "fr": "Jour du changement",
            "it": "Giorno del cambio",
            "es": "Día del cambio",
            "pt": "Dia da troca",
            "nl": "Wisseldag",
            "sv": "Bytesdag",
            "hr": "Dan promjene",
            "tr": "Değişim günü"
        ]
        t["ui_rose_change_firstSunday"] = [
            "pl": "Pierwsza niedziela miesiąca",
            "en": "First Sunday of the month",
            "la": "Prima dominica mensis",
            "de": "Erster Sonntag im Monat",
            "fr": "Premier dimanche du mois",
            "it": "Prima domenica del mese",
            "es": "Primer domingo del mes",
            "pt": "Primeiro domingo do mês",
            "nl": "Eerste zondag van de maand",
            "sv": "Första söndagen i månaden",
            "hr": "Prva nedjelja u mjesecu",
            "tr": "Ayın ilk pazarı"
        ]
        t["ui_rose_change_firstSaturday"] = [
            "pl": "Pierwsza sobota miesiąca",
            "en": "First Saturday of the month",
            "la": "Primum sabbatum mensis",
            "de": "Erster Samstag im Monat",
            "fr": "Premier samedi du mois",
            "it": "Primo sabato del mese",
            "es": "Primer sábado del mes",
            "pt": "Primeiro sábado do mês",
            "nl": "Eerste zaterdag van de maand",
            "sv": "Första lördagen i månaden",
            "hr": "Prva subota u mjesecu",
            "tr": "Ayın ilk cumartesisi"
        ]
        t["ui_rose_change_firstDay"] = [
            "pl": "Pierwszy dzień miesiąca",
            "en": "First day of the month",
            "la": "Primus dies mensis",
            "de": "Erster Tag des Monats",
            "fr": "Premier jour du mois",
            "it": "Primo giorno del mese",
            "es": "Primer día del mes",
            "pt": "Primeiro dia do mês",
            "nl": "Eerste dag van de maand",
            "sv": "Första dagen i månaden",
            "hr": "Prvi dan u mjesecu",
            "tr": "Ayın ilk günü"
        ]
        t["ui_rose_name"] = [
            "pl": "Nazwa róży (opcjonalnie)",
            "en": "Name of the group (optional)",
            "la": "Nomen rosae (ad libitum)",
            "de": "Name der Gruppe (optional)",
            "fr": "Nom du groupe (facultatif)",
            "it": "Nome del gruppo (facoltativo)",
            "es": "Nombre del grupo (opcional)",
            "pt": "Nome do grupo (opcional)",
            "nl": "Naam van de groep (optioneel)",
            "sv": "Gruppens namn (valfritt)",
            "hr": "Naziv ruže (neobavezno)",
            "tr": "Grubun adı (isteğe bağlı)"
        ]
        t["ui_rose_intention"] = [
            "pl": "Intencja",
            "en": "Intention",
            "la": "Intentio",
            "de": "Anliegen",
            "fr": "Intention",
            "it": "Intenzione",
            "es": "Intención",
            "pt": "Intenção",
            "nl": "Intentie",
            "sv": "Avsikt",
            "hr": "Nakana",
            "tr": "Niyet"
        ]
        t["ui_rose_intention_placeholder"] = [
            "pl": "Intencja na ten miesiąc (opcjonalnie)",
            "en": "Intention for this month (optional)",
            "la": "Intentio huius mensis (ad libitum)",
            "de": "Anliegen für diesen Monat (optional)",
            "fr": "Intention de ce mois (facultatif)",
            "it": "Intenzione di questo mese (facoltativo)",
            "es": "Intención de este mes (opcional)",
            "pt": "Intenção deste mês (opcional)",
            "nl": "Intentie voor deze maand (optioneel)",
            "sv": "Avsikt för denna månad (valfritt)",
            "hr": "Nakana za ovaj mjesec (neobavezno)",
            "tr": "Bu ayın niyeti (isteğe bağlı)"
        ]
        t["ui_rose_join"] = [
            "pl": "Dołącz do róży",
            "en": "Join the group",
            "la": "Coniunge te cum rosa",
            "de": "Der Gruppe beitreten",
            "fr": "Rejoindre le groupe",
            "it": "Unisciti al gruppo",
            "es": "Unirse al grupo",
            "pt": "Entrar no grupo",
            "nl": "Aansluiten bij de groep",
            "sv": "Gå med i gruppen",
            "hr": "Pridruži se ruži",
            "tr": "Gruba katıl"
        ]
        t["ui_rose_pray"] = [
            "pl": "Odmów dziesiątkę",
            "en": "Pray the decade",
            "la": "Ora decadem",
            "de": "Gesätz beten",
            "fr": "Prier la dizaine",
            "it": "Prega la decina",
            "es": "Rezar el misterio",
            "pt": "Rezar a dezena",
            "nl": "Het tientje bidden",
            "sv": "Be dekaden",
            "hr": "Izmoli deseticu",
            "tr": "Onluğu oku"
        ]
        t["ui_rose_prayed_today"] = [
            "pl": "Dziś odmówiona",
            "en": "Prayed today",
            "la": "Hodie orata",
            "de": "Heute gebetet",
            "fr": "Priée aujourd’hui",
            "it": "Pregata oggi",
            "es": "Rezado hoy",
            "pt": "Rezada hoje",
            "nl": "Vandaag gebeden",
            "sv": "Bedd i dag",
            "hr": "Danas izmoljena",
            "tr": "Bugün okundu"
        ]
        t["ui_rose_progress"] = [
            "pl": "Postęp",
            "en": "Progress",
            "la": "Progressus",
            "de": "Fortschritt",
            "fr": "Progression",
            "it": "Progressi",
            "es": "Progreso",
            "pt": "Progresso",
            "nl": "Voortgang",
            "sv": "Framsteg",
            "hr": "Napredak",
            "tr": "İlerleme"
        ]
        t["ui_rose_this_month"] = [
            "pl": "Dni w tym miesiącu",
            "en": "Days this month",
            "la": "Dies hoc mense",
            "de": "Tage in diesem Monat",
            "fr": "Jours ce mois-ci",
            "it": "Giorni questo mese",
            "es": "Días este mes",
            "pt": "Dias este mês",
            "nl": "Dagen deze maand",
            "sv": "Dagar denna månad",
            "hr": "Dani ovaj mjesec",
            "tr": "Bu ay gün"
        ]
        t["ui_rose_total"] = [
            "pl": "Odmówione dziesiątki",
            "en": "Decades prayed",
            "la": "Decades oratae",
            "de": "Gebetete Gesätze",
            "fr": "Dizaines priées",
            "it": "Decine pregate",
            "es": "Misterios rezados",
            "pt": "Dezenas rezadas",
            "nl": "Gebeden tientjes",
            "sv": "Bedda dekader",
            "hr": "Izmoljene desetice",
            "tr": "Okunan onluklar"
        ]
        t["ui_rose_cycle"] = [
            "pl": "Miesiąc w cyklu",
            "en": "Month in the cycle",
            "la": "Mensis in cyclo",
            "de": "Monat im Zyklus",
            "fr": "Mois du cycle",
            "it": "Mese del ciclo",
            "es": "Mes del ciclo",
            "pt": "Mês do ciclo",
            "nl": "Maand in de cyclus",
            "sv": "Månad i cykeln",
            "hr": "Mjesec u ciklusu",
            "tr": "Döngüdeki ay"
        ]
        t["ui_rose_next_change"] = [
            "pl": "Następna zmiana",
            "en": "Next change",
            "la": "Proxima mutatio",
            "de": "Nächster Wechsel",
            "fr": "Prochain changement",
            "it": "Prossimo cambio",
            "es": "Próximo cambio",
            "pt": "Próxima troca",
            "nl": "Volgende wissel",
            "sv": "Nästa byte",
            "hr": "Sljedeća promjena",
            "tr": "Sonraki değişim"
        ]
        t["ui_rose_next_mystery"] = [
            "pl": "Następna tajemnica",
            "en": "Next mystery",
            "la": "Proximum mysterium",
            "de": "Nächstes Geheimnis",
            "fr": "Mystère suivant",
            "it": "Mistero successivo",
            "es": "Misterio siguiente",
            "pt": "Próximo mistério",
            "nl": "Volgend geheim",
            "sv": "Nästa mysterium",
            "hr": "Sljedeće otajstvo",
            "tr": "Sonraki sır"
        ]
        t["ui_rose_settings"] = [
            "pl": "Ustawienia róży",
            "en": "Group settings",
            "la": "Optiones rosae",
            "de": "Gruppeneinstellungen",
            "fr": "Réglages du groupe",
            "it": "Impostazioni del gruppo",
            "es": "Ajustes del grupo",
            "pt": "Ajustes do grupo",
            "nl": "Groepsinstellingen",
            "sv": "Gruppinställningar",
            "hr": "Postavke ruže",
            "tr": "Grup ayarları"
        ]
        t["ui_rose_introduction"] = [
            "pl": "Modlitwy wstępne",
            "en": "Opening prayers",
            "la": "Orationes initiales",
            "de": "Eröffnungsgebete",
            "fr": "Prières d’ouverture",
            "it": "Preghiere iniziali",
            "es": "Oraciones iniciales",
            "pt": "Orações iniciais",
            "nl": "Openingsgebeden",
            "sv": "Inledande böner",
            "hr": "Uvodne molitve",
            "tr": "Giriş duaları"
        ]
        t["ui_rose_introduction_hint"] = [
            "pl": "Ojcze nasz, 3 × Zdrowaś Maryjo i Chwała Ojcu przed dziesiątką – jeśli tak modli się twoja wspólnota. Zmiana tajemnicy ręcznie jest potrzebna tylko wtedy, gdy róża zmieni kolejność.",
            "en": "Our Father, 3 × Hail Mary and Glory Be before the decade – if your group prays them. You only need to change the mystery by hand if the group changes the order.",
            "la": "Pater noster, ter Ave Maria et Gloria Patri ante decadem – si communitas tua ita orat. Mysterium manu mutare tantum oportet, si rosa ordinem mutat.",
            "de": "Vaterunser, 3 × Gegrüßet seist du, Maria und Ehre sei dem Vater vor dem Gesätz – wenn deine Gruppe sie betet. Das Geheimnis musst du nur von Hand ändern, wenn die Gruppe die Reihenfolge ändert.",
            "fr": "Notre Père, 3 × Je vous salue Marie et Gloire au Père avant la dizaine – si ton groupe les prie. Tu ne dois changer le mystère à la main que si le groupe change l’ordre.",
            "it": "Padre nostro, 3 × Ave Maria e Gloria prima della decina – se il tuo gruppo le prega. Il mistero va cambiato a mano solo se il gruppo cambia l’ordine.",
            "es": "Padrenuestro, 3 × Avemaría y Gloria antes del misterio, si tu grupo los reza. Solo hace falta cambiar el misterio a mano si el grupo cambia el orden.",
            "pt": "Pai-Nosso, 3 × Ave-Maria e Glória antes da dezena – se o seu grupo as reza. Só é preciso trocar o mistério manualmente se o grupo mudar a ordem.",
            "nl": "Onze Vader, 3 × Wees gegroet en Eer aan de Vader vóór het tientje – als je groep ze bidt. Het geheim hoef je alleen met de hand te wijzigen als de groep de volgorde verandert.",
            "sv": "Fader vår, 3 × Var hälsad Maria och Ära vare Fadern före dekaden – om din grupp ber dem. Mysteriet behöver du bara byta för hand om gruppen ändrar ordningen.",
            "hr": "Oče naš, 3 × Zdravo Marijo i Slava Ocu prije desetice – ako ih tvoja zajednica moli. Otajstvo ručno mijenjaš samo ako ruža promijeni redoslijed.",
            "tr": "Onluktan önce Göklerdeki Babamız, 3 × Selam Meryem ve Yücelik Baba’ya – grubun bunları okuyorsa. Sırrı elle değiştirmen yalnızca grup sırayı değiştirirse gerekir."
        ]
        t["ui_rose_reminder"] = [
            "pl": "Codzienne przypomnienie",
            "en": "Daily reminder",
            "la": "Admonitio cotidiana",
            "de": "Tägliche Erinnerung",
            "fr": "Rappel quotidien",
            "it": "Promemoria giornaliero",
            "es": "Recordatorio diario",
            "pt": "Lembrete diário",
            "nl": "Dagelijkse herinnering",
            "sv": "Daglig påminnelse",
            "hr": "Dnevni podsjetnik",
            "tr": "Günlük hatırlatıcı"
        ]
        t["ui_rose_reminder_hint"] = [
            "pl": "Jedno przypomnienie dziennie o wybranej godzinie dla wszystkich twoich róż, a w dzień zmiany – dla każdej róży jej nowa tajemnica i prośba o wpisanie nowej intencji.",
            "en": "One reminder a day at the chosen time for all your groups, and on the change day – for each group its new mystery and a reminder to enter the new intention.",
            "la": "Una admonitio cotidie hora electa pro omnibus rosis tuis, et die mutationis – pro quaque rosa novum mysterium et monitus ut novam intentionem scribas.",
            "de": "Eine Erinnerung täglich zur gewählten Uhrzeit für alle deine Gruppen, am Wechseltag für jede Gruppe ihr neues Geheimnis und die Bitte, das neue Anliegen einzutragen.",
            "fr": "Un rappel par jour à l’heure choisie pour tous tes groupes et, le jour du changement, pour chaque groupe son nouveau mystère et un rappel pour écrire la nouvelle intention.",
            "it": "Un promemoria al giorno all’ora scelta per tutti i tuoi gruppi e, nel giorno del cambio, per ogni gruppo il nuovo mistero e l’invito a scrivere la nuova intenzione.",
            "es": "Un recordatorio al día a la hora elegida para todos tus grupos y, el día del cambio, para cada grupo su nuevo misterio y un aviso para escribir la nueva intención.",
            "pt": "Um lembrete por dia no horário escolhido para todos os seus grupos e, no dia da troca, para cada grupo o novo mistério e um lembrete para escrever a nova intenção.",
            "nl": "Eén herinnering per dag op het gekozen tijdstip voor al je groepen, en op de wisseldag voor elke groep het nieuwe geheim en een herinnering om de nieuwe intentie in te vullen.",
            "sv": "En påminnelse om dagen på vald tid för alla dina grupper, och på bytesdagen för varje grupp dess nya mysterium och en påminnelse om att skriva in den nya avsikten.",
            "hr": "Jedan podsjetnik dnevno u odabrano vrijeme za sve tvoje ruže, a na dan promjene za svaku ružu njezino novo otajstvo i podsjetnik da upišeš novu nakanu.",
            "tr": "Tüm grupların için seçilen saatte günde bir hatırlatma; değişim gününde ise her grup için yeni sırrı ve yeni niyeti yazman için bir hatırlatma."
        ]
        t["ui_rose_zelator"] = [
            "pl": "Lista członków (zelator)",
            "en": "Member list (leader)",
            "la": "Index sodalium (zelator)",
            "de": "Mitgliederliste (Leitung)",
            "fr": "Liste des membres (responsable)",
            "it": "Elenco dei membri (zelatore)",
            "es": "Lista de miembros (celador)",
            "pt": "Lista de membros (zelador)",
            "nl": "Ledenlijst (leider)",
            "sv": "Medlemslista (ledare)",
            "hr": "Popis članova (revnitelj)",
            "tr": "Üye listesi (sorumlu)"
        ]
        t["ui_rose_zelator_hint"] = [
            "pl": "Dla osoby prowadzącej różę: wpisz członków, a aplikacja co miesiąc rozdzieli tajemnice – każdy kolejny ma następną – i przygotuje listę do wysłania grupie.",
            "en": "For the person who leads the group: enter the members and the app hands out the mysteries every month – each one gets the next – and prepares a list to send to the group.",
            "la": "Pro eo qui rosam ducit: sodales scribe, et applicatio quoque mense mysteria distribuit – quisque proximum accipit – et indicem ad coetum mittendum parat.",
            "de": "Für die Person, die die Gruppe leitet: Trage die Mitglieder ein, und die App verteilt jeden Monat die Geheimnisse – jedes Mitglied bekommt das nächste – und bereitet eine Liste zum Versenden vor.",
            "fr": "Pour la personne qui anime le groupe : saisis les membres, et l’app répartit chaque mois les mystères – chacun reçoit le suivant – et prépare une liste à envoyer au groupe.",
            "it": "Per chi guida il gruppo: inserisci i membri e l’app distribuisce ogni mese i misteri – ognuno riceve il successivo – e prepara un elenco da inviare al gruppo.",
            "es": "Para quien dirige el grupo: escribe los miembros y la app reparte cada mes los misterios –cada uno recibe el siguiente– y prepara una lista para enviar al grupo.",
            "pt": "Para quem coordena o grupo: insira os membros e o app distribui os mistérios todo mês – cada um recebe o seguinte – e prepara uma lista para enviar ao grupo.",
            "nl": "Voor wie de groep leidt: vul de leden in en de app verdeelt elke maand de geheimen – ieder krijgt het volgende – en maakt een lijst om naar de groep te sturen.",
            "sv": "För den som leder gruppen: skriv in medlemmarna så fördelar appen mysterierna varje månad – var och en får nästa – och gör en lista att skicka till gruppen.",
            "hr": "Za osobu koja vodi ružu: upiši članove, a aplikacija svaki mjesec raspodijeli otajstva – svatko dobiva sljedeće – i pripremi popis za slanje grupi.",
            "tr": "Grubu yöneten kişi için: üyeleri yaz; uygulama her ay sırları dağıtır – herkes bir sonrakini alır – ve gruba gönderilecek bir liste hazırlar."
        ]
        t["ui_rose_members"] = [
            "pl": "Członkowie róży",
            "en": "Members",
            "la": "Sodales",
            "de": "Mitglieder",
            "fr": "Membres",
            "it": "Membri",
            "es": "Miembros",
            "pt": "Membros",
            "nl": "Leden",
            "sv": "Medlemmar",
            "hr": "Članovi ruže",
            "tr": "Üyeler"
        ]
        t["ui_rose_add_member"] = [
            "pl": "Dodaj osobę",
            "en": "Add a person",
            "la": "Adde personam",
            "de": "Person hinzufügen",
            "fr": "Ajouter une personne",
            "it": "Aggiungi una persona",
            "es": "Añadir una persona",
            "pt": "Adicionar uma pessoa",
            "nl": "Persoon toevoegen",
            "sv": "Lägg till en person",
            "hr": "Dodaj osobu",
            "tr": "Kişi ekle"
        ]
        t["ui_rose_member_placeholder"] = [
            "pl": "Imię",
            "en": "Name",
            "la": "Nomen",
            "de": "Name",
            "fr": "Prénom",
            "it": "Nome",
            "es": "Nombre",
            "pt": "Nome",
            "nl": "Naam",
            "sv": "Namn",
            "hr": "Ime",
            "tr": "Ad"
        ]
        t["ui_rose_first_member_mystery"] = [
            "pl": "Tajemnica 1. osoby w tym miesiącu",
            "en": "Mystery of person 1 this month",
            "la": "Mysterium personae primae hoc mense",
            "de": "Geheimnis von Person 1 in diesem Monat",
            "fr": "Mystère de la personne 1 ce mois-ci",
            "it": "Mistero della persona 1 questo mese",
            "es": "Misterio de la persona 1 este mes",
            "pt": "Mistério da pessoa 1 este mês",
            "nl": "Geheim van persoon 1 deze maand",
            "sv": "Person 1:s mysterium denna månad",
            "hr": "Otajstvo 1. osobe ovaj mjesec",
            "tr": "1. kişinin bu ayki sırrı"
        ]
        t["ui_rose_share_list"] = [
            "pl": "Wyślij listę tajemnic",
            "en": "Send the list of mysteries",
            "la": "Mitte indicem mysteriorum",
            "de": "Liste der Geheimnisse senden",
            "fr": "Envoyer la liste des mystères",
            "it": "Invia l’elenco dei misteri",
            "es": "Enviar la lista de misterios",
            "pt": "Enviar a lista de mistérios",
            "nl": "Lijst met geheimen versturen",
            "sv": "Skicka listan över mysterier",
            "hr": "Pošalji popis otajstava",
            "tr": "Sır listesini gönder"
        ]
        t["ui_rose_list_title"] = [
            "pl": "Tajemnice od %@",
            "en": "Mysteries from %@",
            "la": "Mysteria ab %@",
            "de": "Geheimnisse ab %@",
            "fr": "Mystères à partir du %@",
            "it": "Misteri dal %@",
            "es": "Misterios desde el %@",
            "pt": "Mistérios a partir de %@",
            "nl": "Geheimen vanaf %@",
            "sv": "Mysterier från %@",
            "hr": "Otajstva od %@",
            "tr": "%@ tarihinden itibaren sırlar"
        ]
        t["ui_rose_leave"] = [
            "pl": "Opuść różę",
            "en": "Leave the group",
            "la": "Rosam relinque",
            "de": "Gruppe verlassen",
            "fr": "Quitter le groupe",
            "it": "Lascia il gruppo",
            "es": "Salir del grupo",
            "pt": "Sair do grupo",
            "nl": "Groep verlaten",
            "sv": "Lämna gruppen",
            "hr": "Napusti ružu",
            "tr": "Gruptan ayrıl"
        ]
        t["ui_rose_leave_title"] = [
            "pl": "Opuścić różę?",
            "en": "Leave the group?",
            "la": "Rosamne relinquere?",
            "de": "Gruppe verlassen?",
            "fr": "Quitter le groupe ?",
            "it": "Lasciare il gruppo?",
            "es": "¿Salir del grupo?",
            "pt": "Sair do grupo?",
            "nl": "Groep verlaten?",
            "sv": "Lämna gruppen?",
            "hr": "Napustiti ružu?",
            "tr": "Gruptan ayrılınsın mı?"
        ]
        t["ui_rose_leave_message"] = [
            "pl": "Ustawienia róży i lista członków zostaną usunięte. Odmówione dziesiątki zostają w historii.",
            "en": "The group settings and the member list are removed. The decades you prayed stay in your history.",
            "la": "Optiones rosae et index sodalium delebuntur. Decades oratae in historia manent.",
            "de": "Die Gruppeneinstellungen und die Mitgliederliste werden gelöscht. Deine gebeteten Gesätze bleiben im Verlauf.",
            "fr": "Les réglages du groupe et la liste des membres sont supprimés. Les dizaines priées restent dans l’historique.",
            "it": "Le impostazioni del gruppo e l’elenco dei membri vengono eliminati. Le decine pregate restano nella cronologia.",
            "es": "Se eliminan los ajustes del grupo y la lista de miembros. Los misterios rezados se quedan en el historial.",
            "pt": "Os ajustes do grupo e a lista de membros são apagados. As dezenas rezadas ficam no histórico.",
            "nl": "De groepsinstellingen en de ledenlijst worden verwijderd. De gebeden tientjes blijven in je geschiedenis.",
            "sv": "Gruppinställningarna och medlemslistan tas bort. De bedda dekaderna finns kvar i historiken.",
            "hr": "Postavke ruže i popis članova bit će izbrisani. Izmoljene desetice ostaju u povijesti.",
            "tr": "Grup ayarları ve üye listesi silinir. Okuduğun onluklar geçmişte kalır."
        ]
        t["ui_rose_finished"] = [
            "pl": "Dziesiątka odmówiona",
            "en": "Decade prayed",
            "la": "Decas orata",
            "de": "Gesätz gebetet",
            "fr": "Dizaine priée",
            "it": "Decina pregata",
            "es": "Misterio rezado",
            "pt": "Dezena rezada",
            "nl": "Tientje gebeden",
            "sv": "Dekad bedd",
            "hr": "Desetica izmoljena",
            "tr": "Onluk okundu"
        ]
        t["notif_rose_daily"] = [
            "pl": "Czas na twoją dziesiątkę w Róży Różańcowej",
            "en": "Time for your decade of the Living Rosary",
            "la": "Tempus decadis tuae in Rosario Vivo",
            "de": "Zeit für dein Gesätz im Lebendigen Rosenkranz",
            "fr": "C’est l’heure de ta dizaine du Rosaire vivant",
            "it": "È ora della tua decina del Rosario vivente",
            "es": "Es hora de tu misterio del Rosario viviente",
            "pt": "Hora da sua dezena do Rosário vivo",
            "nl": "Tijd voor je tientje van de Levende Rozenkrans",
            "sv": "Dags för din dekad i Levande rosenkransen",
            "hr": "Vrijeme je za tvoju deseticu Žive krunice",
            "tr": "Yaşayan Tespih’teki onluğunun zamanı"
        ]
        t["notif_rose_change"] = [
            "pl": "Nowy miesiąc w róży – twoja tajemnica: %@. Pamiętaj o nowej intencji.",
            "en": "A new month in your group – your mystery: %@. Remember the new intention.",
            "la": "Novus mensis in rosa – mysterium tuum: %@. Memento novae intentionis.",
            "de": "Ein neuer Monat in der Gruppe – dein Geheimnis: %@. Denk an das neue Anliegen.",
            "fr": "Un nouveau mois dans le groupe – ton mystère : %@. Pense à la nouvelle intention.",
            "it": "Un nuovo mese nel gruppo – il tuo mistero: %@. Ricorda la nuova intenzione.",
            "es": "Un nuevo mes en el grupo: tu misterio es %@. Recuerda la nueva intención.",
            "pt": "Um novo mês no grupo – o seu mistério: %@. Lembre-se da nova intenção.",
            "nl": "Een nieuwe maand in de groep – je geheim: %@. Denk aan de nieuwe intentie.",
            "sv": "En ny månad i gruppen – ditt mysterium: %@. Kom ihåg den nya avsikten.",
            "hr": "Novi mjesec u ruži – tvoje otajstvo: %@. Sjeti se nove nakane.",
            "tr": "Grupta yeni bir ay – sırrın: %@. Yeni niyeti unutma."
        ]
        t["ach_rose_month"] = [
            "pl": "Miesiąc w róży",
            "en": "A month in the rose",
            "la": "Mensis in rosa",
            "de": "Ein Monat im Rosenkranz",
            "fr": "Un mois dans le Rosaire",
            "it": "Un mese nel Rosario",
            "es": "Un mes en el Rosario",
            "pt": "Um mês no Rosário",
            "nl": "Een maand in de rozenkrans",
            "sv": "En månad i rosenkransen",
            "hr": "Mjesec u ruži",
            "tr": "Tespihte bir ay"
        ]
        t["ach_rose_month_desc"] = [
            "pl": "Odmów swoją dziesiątkę w róży %d dni z rzędu",
            "en": "Pray your decade of the Living Rosary %d days in a row",
            "la": "Decadem tuam in Rosario Vivo %d dies continuos ora",
            "de": "Bete dein Gesätz im Lebendigen Rosenkranz %d Tage in Folge",
            "fr": "Prie ta dizaine du Rosaire vivant %d jours de suite",
            "it": "Prega la tua decina del Rosario vivente per %d giorni di fila",
            "es": "Reza tu misterio del Rosario viviente %d días seguidos",
            "pt": "Reze a sua dezena do Rosário vivo %d dias seguidos",
            "nl": "Bid je tientje van de Levende Rozenkrans %d dagen op rij",
            "sv": "Be din dekad i Levande rosenkransen %d dagar i rad",
            "hr": "Moli svoju deseticu Žive krunice %d dana zaredom",
            "tr": "Yaşayan Tespih onluğunu %d gün üst üste oku"
        ]
        t["ach_rose_cycle"] = [
            "pl": "Cały różaniec w róży",
            "en": "The whole rosary in the rose",
            "la": "Totum rosarium in rosa",
            "de": "Der ganze Rosenkranz",
            "fr": "Tout le Rosaire",
            "it": "Tutto il Rosario",
            "es": "Todo el Rosario",
            "pt": "Todo o Rosário",
            "nl": "De hele rozenkrans",
            "sv": "Hela rosenkransen",
            "hr": "Cijela krunica u ruži",
            "tr": "Tüm tespih"
        ]
        t["ach_rose_cycle_desc"] = [
            "pl": "Rozważ w róży wszystkie %d tajemnic",
            "en": "Meditate on all %d mysteries in the Living Rosary",
            "la": "Omnia %d mysteria in Rosario Vivo meditare",
            "de": "Betrachte im Lebendigen Rosenkranz alle %d Geheimnisse",
            "fr": "Médite les %d mystères dans le Rosaire vivant",
            "it": "Medita tutti i %d misteri nel Rosario vivente",
            "es": "Medita los %d misterios en el Rosario viviente",
            "pt": "Medite todos os %d mistérios no Rosário vivo",
            "nl": "Overweeg alle %d geheimen in de Levende Rozenkrans",
            "sv": "Begrunda alla %d mysterier i Levande rosenkransen",
            "hr": "Razmatraj svih %d otajstava u Živoj krunici",
            "tr": "Yaşayan Tespih’te %d sırrın hepsini düşün"
        ]
        t["guide_rose_t"] = [
            "pl": "Róża Różańcowa",
            "en": "Living Rosary",
            "la": "Rosarium Vivum",
            "de": "Lebendiger Rosenkranz",
            "fr": "Rosaire vivant",
            "it": "Rosario vivente",
            "es": "Rosario viviente",
            "pt": "Rosário vivo",
            "nl": "Levende Rozenkrans",
            "sv": "Levande rosenkrans",
            "hr": "Živa krunica",
            "tr": "Yaşayan Tespih"
        ]
        t["guide_rose_b"] = [
            "pl": "Dla członków Róży Różańcowej (Żywego Różańca). Przy dołączaniu wybierasz swoją obecną tajemnicę i dzień zmiany (np. pierwszą niedzielę miesiąca), opcjonalnie nazwę róży i intencję. W dniu zmiany aplikacja sama przechodzi do kolejnej z 20 tajemnic; w razie potrzeby możesz ją ustawić ręcznie. Codzienna dziesiątka: znak krzyża, intencja, tajemnica z rozważaniem, opcjonalnie modlitwy wstępne, dziesiątka z „O mój Jezu” i znak krzyża. Licznik – dni w tym miesiącu, dni z rzędu, odmówione dziesiątki i miesiąc cyklu – widać po wejściu do róży. Po dziesiątce możesz udostępnić swój postęp grupie. Osoba prowadząca różę może wpisać członków: aplikacja co miesiąc rozdzieli tajemnice i przygotuje listę do wysłania. Możesz należeć do kilku róż: przy jednej róży od razu wchodzisz do niej, a przy kilku wybierasz różę z listy albo dodajesz nową. Każda róża ma własną tajemnicę, intencję, licznik i osiągnięcia, które możesz udostępnić z nazwą róży; w kalendarzu przy dziesiątce widać nazwę róży. „Zaproś do róży” wysyła link z ustawieniami róży i link do App Store; z listy członków zaprosisz osobę od razu z jej tajemnicą.",
            "en": "For members of a Living Rosary group. When joining, you choose your current mystery and the change day (e.g. the first Sunday of the month), and optionally the group name and intention. On the change day the app moves on to the next of the 20 mysteries by itself; you can set it by hand if needed. The daily decade: the sign of the cross, the intention, the mystery with its meditation, optional opening prayers, the decade with O My Jesus and the sign of the cross. The counter – days this month, days in a row, decades prayed and the month of the cycle – is shown inside the group screen. After the decade you can share your progress with the group. The person leading the group can enter the members: the app hands out the mysteries every month and prepares a list to send. You can belong to several groups: with one group you go straight into it, with several you choose one from the list or add a new one. Each group has its own mystery, intention, counter and achievements, which you can share with the group's name; in the calendar each decade shows the name of its group. “Invite to the rose” sends a link with the rose’s settings and the App Store link; from the list of members you can invite someone with their mystery.",
            "la": "Pro sodalibus Rosarii Vivi. Cum te coniungis, mysterium tuum praesens et diem mutationis eligis (e.g. primam dominicam mensis), ad libitum nomen rosae et intentionem. Die mutationis applicatio ipsa ad proximum ex viginti mysteriis transit; si opus est, manu constituere potes. Decas cotidiana: signum crucis, intentio, mysterium cum meditatione, ad libitum orationes initiales, decas cum «O mi Iesu» et signum crucis. Numerus – dies hoc mense, dies continui, decades oratae et mensis cycli – intra rosam ostenditur. Post decadem progressum tuum cum coetu communicare potes. Qui rosam ducit sodales scribere potest: applicatio quoque mense mysteria distribuit et indicem mittendum parat. Ad plures rosas pertinere potes: cum una, statim in eam intras; cum pluribus, rosam ex indice eligis vel novam addis. Quaeque rosa suum mysterium, intentionem, numerum et praemia habet, quae cum nomine rosae communicare potes; in calendario ad decadem nomen rosae apparet. „Ad rosam invita” nexum cum optionibus rosae et nexum ad App Store mittit; ex indice sodalium aliquem cum suo mysterio invitare potes.",
            "de": "Für Mitglieder einer Gruppe des Lebendigen Rosenkranzes. Beim Beitreten wählst du dein jetziges Geheimnis und den Wechseltag (z. B. den ersten Sonntag im Monat), optional den Gruppennamen und das Anliegen. Am Wechseltag geht die App von selbst zum nächsten der 20 Geheimnisse über; bei Bedarf kannst du es von Hand einstellen. Das tägliche Gesätz: Kreuzzeichen, Anliegen, Geheimnis mit Betrachtung, optional Eröffnungsgebete, das Gesätz mit „O mein Jesus“ und Kreuzzeichen. Der Zähler – Tage in diesem Monat, Tage in Folge, gebetete Gesätze und Monat im Zyklus – erscheint in der Gruppenansicht. Nach dem Gesätz kannst du deinen Fortschritt mit der Gruppe teilen. Wer die Gruppe leitet, kann die Mitglieder eintragen: Die App verteilt jeden Monat die Geheimnisse und bereitet eine Liste zum Versenden vor. Du kannst mehreren Gruppen angehören: Bei einer Gruppe kommst du direkt hinein, bei mehreren wählst du eine aus der Liste oder fügst eine neue hinzu. Jede Gruppe hat ihr eigenes Geheimnis, Anliegen, ihren Zähler und ihre Erfolge, die du mit dem Gruppennamen teilen kannst; im Kalender steht bei jedem Gesätz der Name der Gruppe. „Zur Rose einladen“ schickt einen Link mit den Einstellungen der Rose und den App-Store-Link; aus der Mitgliederliste lädst du jemanden gleich mit seinem Geheimnis ein.",
            "fr": "Pour les membres d’un groupe du Rosaire vivant. En rejoignant, tu choisis ton mystère actuel et le jour du changement (par ex. le premier dimanche du mois), et si tu veux le nom du groupe et l’intention. Le jour du changement, l’app passe d’elle-même au mystère suivant parmi les 20 ; tu peux le régler à la main si besoin. La dizaine quotidienne : signe de croix, intention, mystère avec sa méditation, prières d’ouverture facultatives, la dizaine avec « Ô mon Jésus » et signe de croix. Le compteur – jours ce mois-ci, jours de suite, dizaines priées et mois du cycle – s’affiche dans l’écran du groupe. Après la dizaine, tu peux partager ta progression avec le groupe. La personne qui anime le groupe peut saisir les membres : l’app répartit les mystères chaque mois et prépare une liste à envoyer. Tu peux faire partie de plusieurs groupes : avec un seul, tu y entres directement ; avec plusieurs, tu en choisis un dans la liste ou tu en ajoutes un nouveau. Chaque groupe a son mystère, son intention, son compteur et ses succès, que tu peux partager avec le nom du groupe ; dans le calendrier, chaque dizaine affiche le nom de son groupe. « Inviter dans la rose » envoie un lien avec les réglages de la rose et le lien de l’App Store ; depuis la liste des membres, tu invites quelqu’un avec son mystère.",
            "it": "Per i membri di un gruppo del Rosario vivente. Quando ti unisci scegli il tuo mistero attuale e il giorno del cambio (ad es. la prima domenica del mese) e, se vuoi, il nome del gruppo e l’intenzione. Nel giorno del cambio l’app passa da sola al mistero successivo dei 20; se serve puoi impostarlo a mano. La decina quotidiana: segno della croce, intenzione, mistero con la meditazione, preghiere iniziali facoltative, la decina con «O Gesù mio» e segno della croce. Il contatore – giorni questo mese, giorni di fila, decine pregate e mese del ciclo – si vede nella schermata del gruppo. Dopo la decina puoi condividere i tuoi progressi con il gruppo. Chi guida il gruppo può inserire i membri: l’app distribuisce i misteri ogni mese e prepara un elenco da inviare. Puoi appartenere a più gruppi: con un solo gruppo entri subito, con più gruppi ne scegli uno dall’elenco o ne aggiungi uno nuovo. Ogni gruppo ha il proprio mistero, intenzione, contatore e traguardi, che puoi condividere con il nome del gruppo; nel calendario ogni decina mostra il nome del suo gruppo. «Invita nella rosa» invia un link con le impostazioni della rosa e il link dell’App Store; dalla lista dei membri inviti qualcuno con il suo mistero.",
            "es": "Para los miembros de un grupo del Rosario viviente. Al unirte eliges tu misterio actual y el día del cambio (p. ej. el primer domingo del mes) y, si quieres, el nombre del grupo y la intención. El día del cambio la app pasa sola al siguiente de los 20 misterios; si hace falta puedes fijarlo a mano. El misterio diario: señal de la cruz, intención, misterio con su meditación, oraciones iniciales opcionales, la decena con «Oh Jesús mío» y señal de la cruz. El contador –días este mes, días seguidos, misterios rezados y mes del ciclo– se ve dentro del grupo. Después puedes compartir tu progreso con el grupo. Quien dirige el grupo puede escribir los miembros: la app reparte los misterios cada mes y prepara una lista para enviar. Puedes pertenecer a varios grupos: con uno entras directamente; con varios eliges uno de la lista o añades uno nuevo. Cada grupo tiene su propio misterio, intención, contador y logros, que puedes compartir con el nombre del grupo; en el calendario cada misterio muestra el nombre de su grupo. «Invitar a la rosa» envía un enlace con los ajustes de la rosa y el enlace de la App Store; desde la lista de miembros invitas a alguien con su misterio.",
            "pt": "Para os membros de um grupo do Rosário vivo. Ao entrar, você escolhe o seu mistério atual e o dia da troca (por ex. o primeiro domingo do mês) e, se quiser, o nome do grupo e a intenção. No dia da troca o app passa sozinho ao próximo dos 20 mistérios; se precisar, você pode defini-lo manualmente. A dezena diária: sinal da cruz, intenção, mistério com a meditação, orações iniciais opcionais, a dezena com «Ó meu Jesus» e sinal da cruz. O contador – dias este mês, dias seguidos, dezenas rezadas e mês do ciclo – aparece dentro do grupo. Depois da dezena você pode compartilhar seu progresso com o grupo. Quem coordena o grupo pode inserir os membros: o app distribui os mistérios todo mês e prepara uma lista para enviar. Você pode pertencer a vários grupos: com um só, entra direto nele; com vários, escolhe um na lista ou adiciona um novo. Cada grupo tem o seu próprio mistério, intenção, contador e conquistas, que você pode compartilhar com o nome do grupo; no calendário cada dezena mostra o nome do seu grupo. «Convidar para a rosa» envia uma ligação com as definições da rosa e a ligação da App Store; da lista de membros convida alguém já com o seu mistério.",
            "nl": "Voor leden van een groep van de Levende Rozenkrans. Bij het aansluiten kies je je huidige geheim en de wisseldag (bijv. de eerste zondag van de maand), en eventueel de groepsnaam en intentie. Op de wisseldag gaat de app vanzelf naar het volgende van de 20 geheimen; zo nodig stel je het met de hand in. Het dagelijkse tientje: kruisteken, intentie, geheim met overweging, optionele openingsgebeden, het tientje met ‘O mijn Jezus’ en kruisteken. De teller – dagen deze maand, dagen op rij, gebeden tientjes en maand in de cyclus – zie je in het groepsscherm. Na het tientje kun je je voortgang met de groep delen. Wie de groep leidt, kan de leden invullen: de app verdeelt elke maand de geheimen en maakt een lijst om te versturen. Je kunt bij meerdere groepen horen: met één groep ga je er meteen in, met meerdere kies je er een uit de lijst of voeg je een nieuwe toe. Elke groep heeft een eigen geheim, intentie, teller en prestaties, die je met de groepsnaam kunt delen; in de kalender staat bij elk tientje de naam van de groep. „Uitnodigen voor de roos” stuurt een link met de instellingen van de roos en de App Store-link; vanuit de ledenlijst nodig je iemand uit met zijn mysterie.",
            "sv": "För medlemmar i en grupp av Levande rosenkransen. När du går med väljer du ditt nuvarande mysterium och bytesdagen (t.ex. första söndagen i månaden), och om du vill gruppens namn och avsikt. På bytesdagen går appen själv vidare till nästa av de 20 mysterierna; vid behov kan du ställa in det för hand. Den dagliga dekaden: korstecknet, avsikten, mysteriet med betraktelse, valfria inledande böner, dekaden med ”O min Jesus” och korstecknet. Räknaren – dagar denna månad, dagar i rad, bedda dekader och månad i cykeln – visas i gruppvyn. Efter dekaden kan du dela dina framsteg med gruppen. Den som leder gruppen kan skriva in medlemmarna: appen fördelar mysterierna varje månad och gör en lista att skicka. Du kan tillhöra flera grupper: med en grupp kommer du direkt in i den, med flera väljer du en i listan eller lägger till en ny. Varje grupp har eget mysterium, avsikt, räknare och utmärkelser, som du kan dela med gruppens namn; i kalendern visas gruppens namn vid varje dekad. ”Bjud in till rosen” skickar en länk med rosens inställningar och App Store-länken; från medlemslistan bjuder du in någon med sitt mysterium.",
            "hr": "Za članove Žive krunice. Pri pridruživanju biraš svoje sadašnje otajstvo i dan promjene (npr. prvu nedjelju u mjesecu), po želji naziv ruže i nakanu. Na dan promjene aplikacija sama prelazi na sljedeće od 20 otajstava; po potrebi ga možeš postaviti ručno. Dnevna desetica: znak križa, nakana, otajstvo s razmatranjem, po želji uvodne molitve, desetica s „O moj Isuse” i znak križa. Brojač – dani ovaj mjesec, dani zaredom, izmoljene desetice i mjesec ciklusa – vidi se unutar ruže. Nakon desetice možeš podijeliti svoj napredak s grupom. Osoba koja vodi ružu može upisati članove: aplikacija svaki mjesec raspodijeli otajstva i pripremi popis za slanje. Možeš pripadati u više ruža: s jednom odmah ulaziš u nju, a s više njih biraš ružu s popisa ili dodaješ novu. Svaka ruža ima svoje otajstvo, nakanu, brojač i postignuća, koja možeš podijeliti s nazivom ruže; u kalendaru se uz deseticu vidi naziv ruže. „Pozovi u ružu” šalje poveznicu s postavkama ruže i poveznicu na App Store; s popisa članova pozivaš nekoga odmah s njegovim otajstvom.",
            "tr": "Yaşayan Tespih grubunun üyeleri için. Katılırken şu anki sırrını ve değişim gününü (ör. ayın ilk pazarı), istersen grubun adını ve niyeti seçersin. Değişim gününde uygulama 20 sırrın bir sonrakine kendisi geçer; gerekirse elle ayarlayabilirsin. Günlük onluk: haç işareti, niyet, tefekkürüyle sır, isteğe bağlı giriş duaları, “Ey İsa’m” ile onluk ve haç işareti. Sayaç – bu ay gün, üst üste gün, okunan onluklar ve döngüdeki ay – grup ekranında görünür. Onluktan sonra ilerlemeni grupla paylaşabilirsin. Grubu yöneten kişi üyeleri yazabilir: uygulama her ay sırları dağıtır ve gönderilecek bir liste hazırlar. Birden fazla gruba ait olabilirsin: tek grupla doğrudan içine girersin, birden fazla grupta listeden birini seçer ya da yenisini eklersin. Her grubun kendi sırrı, niyeti, sayacı ve başarıları vardır; başarıları grubun adıyla paylaşabilirsin. Takvimde her onluğun yanında grubun adı görünür. „Güle davet et” gülün ayarlarını içeren bir bağlantı ve App Store bağlantısı gönderir; üye listesinden birini kendi gizemiyle davet edebilirsin."
        ]
        t["ui_rose_add"] = [
            "pl": "Dodaj różę",
            "en": "Add a group",
            "la": "Adde rosam",
            "de": "Gruppe hinzufügen",
            "fr": "Ajouter un groupe",
            "it": "Aggiungi un gruppo",
            "es": "Añadir un grupo",
            "pt": "Adicionar um grupo",
            "nl": "Groep toevoegen",
            "sv": "Lägg till en grupp",
            "hr": "Dodaj ružu",
            "tr": "Grup ekle"
        ]
        t["ui_rose_roses"] = [
            "pl": "Róże",
            "en": "Groups",
            "la": "Rosae",
            "de": "Gruppen",
            "fr": "Groupes",
            "it": "Gruppi",
            "es": "Grupos",
            "pt": "Grupos",
            "nl": "Groepen",
            "sv": "Grupper",
            "hr": "Ruže",
            "tr": "Gruplar"
        ]
        t["ui_rose_today"] = [
            "pl": "dziś",
            "en": "today",
            "la": "hodie",
            "de": "heute",
            "fr": "aujourd’hui",
            "it": "oggi",
            "es": "hoy",
            "pt": "hoje",
            "nl": "vandaag",
            "sv": "i dag",
            "hr": "danas",
            "tr": "bugün"
        ]
        t["ui_rose_achievements"] = [
            "pl": "Osiągnięcia tej róży",
            "en": "Achievements of this group",
            "la": "Praemia huius rosae",
            "de": "Erfolge dieser Gruppe",
            "fr": "Succès de ce groupe",
            "it": "Traguardi di questo gruppo",
            "es": "Logros de este grupo",
            "pt": "Conquistas deste grupo",
            "nl": "Prestaties van deze groep",
            "sv": "Utmärkelser för denna grupp",
            "hr": "Postignuća ove ruže",
            "tr": "Bu grubun başarıları"
        ]
        t["ui_live_activities_denied"] = [
            "pl": "Aktywności na żywo są wyłączone dla tej aplikacji w Ustawieniach iOS.",
            "en": "Live Activities are turned off for this app in iOS Settings.",
            "la": "Activitates vivae huic applicationi in optionibus iOS exstinctae sunt.",
            "de": "Live-Aktivitäten sind für diese App in den iOS-Einstellungen deaktiviert.",
            "fr": "Les activités en direct sont désactivées pour cette app dans les Réglages iOS.",
            "it": "Le attività in tempo reale sono disattivate per questa app nelle Impostazioni di iOS.",
            "es": "Las actividades en directo están desactivadas para esta app en Ajustes de iOS.",
            "pt": "As atividades ao vivo estão desativadas para este app nos Ajustes do iOS.",
            "nl": "Live-activiteiten zijn uitgeschakeld voor deze app in de iOS-instellingen.",
            "sv": "Liveaktiviteter är avstängda för den här appen i iOS-inställningarna.",
            "hr": "Aktivnosti uživo isključene su za ovu aplikaciju u postavkama iOS-a.",
            "tr": "Canlı Etkinlikler bu uygulama için iOS Ayarları’nda kapalı."
        ]
        t["ui_finish_in_app"] = ["pl": "Zakończ w aplikacji", "en": "Finish in the app", "la": "Perfice in applicatione",
                                 "de": "In der App beenden", "fr": "Terminer dans l’app", "it": "Termina nell’app",
                                 "es": "Termina en la app", "pt": "Conclua no app", "nl": "Rond af in de app",
                                 "sv": "Avsluta i appen", "hr": "Završi u aplikaciji", "tr": "Uygulamada bitir"]
        t["ui_sounds"] = ["pl": "Dźwięki", "en": "Sounds", "la": "Soni", "de": "Töne", "fr": "Sons", "it": "Suoni",
                          "es": "Sonidos", "pt": "Sons", "nl": "Geluiden", "sv": "Ljud", "hr": "Zvukovi", "tr": "Sesler"]
        t["ui_ambient_hint"] = ["pl": "Tło dźwiękowe – deszcz, wiatr lub organy – gra cicho podczas modlitwy, także razem z czytaniem na głos.", "en": "The background sound – rain, wind or organ – plays quietly while you pray, also together with reading aloud.", "la": "Sonus subiectus – pluvia, ventus vel organum – leniter sonat dum oras, etiam cum lectione alta voce.", "de": "Der Hintergrundklang – Regen, Wind oder Orgel – spielt leise beim Beten, auch zusammen mit dem Vorlesen.", "fr": "Le fond sonore – pluie, vent ou orgue – joue doucement pendant la prière, même avec la lecture à voix haute.", "it": "Il sottofondo – pioggia, vento o organo – suona piano durante la preghiera, anche insieme alla lettura ad alta voce.", "es": "El sonido de fondo – lluvia, viento u órgano – suena suave mientras rezas, también junto con la lectura en voz alta.", "pt": "O som de fundo – chuva, vento ou órgão – toca baixinho durante a oração, também com a leitura em voz alta.", "nl": "Het achtergrondgeluid – regen, wind of orgel – speelt zacht tijdens het bidden, ook samen met het voorlezen.", "sv": "Bakgrundsljudet – regn, vind eller orgel – spelas tyst medan du ber, även tillsammans med uppläsningen.", "hr": "Zvučna pozadina – kiša, vjetar ili orgulje – tiho svira tijekom molitve, i zajedno s čitanjem naglas.", "tr": "Arka plan sesi – yağmur, rüzgâr veya org – dua ederken, sesli okumayla birlikte de, hafifçe çalar."]
        t["ui_sounds_hint"] = [
            "pl": "Kliknięcie przy przejściu do kolejnej modlitwy, dźwięk dzwonka na początek dziesiątki i cichy dzwon kościelny na jej zakończenie. Wyciszone, gdy telefon jest w trybie cichym.",
            "en": "A click when moving to the next prayer, a bell at the start of each decade and a quiet church bell at its end. Muted when the phone is in silent mode.",
            "la": "Sonitus ad proximam orationem transeundo, campana initio decadis et campana ecclesiae lenis in fine. Silent cum telephonum in modo tacito est.",
            "de": "Ein Klick beim Wechsel zum nächsten Gebet, eine Glocke am Anfang jedes Gesätzes und eine leise Kirchenglocke am Ende. Stumm, wenn das Telefon im Lautlos-Modus ist.",
            "fr": "Un clic en passant à la prière suivante, une cloche au début de chaque dizaine et une douce cloche d’église à la fin. Muets quand le téléphone est en mode silencieux.",
            "it": "Un clic passando alla preghiera successiva, una campana all’inizio di ogni decina e una lieve campana di chiesa alla fine. Silenziati quando il telefono è in modalità silenziosa.",
            "es": "Un clic al pasar a la siguiente oración, una campana al inicio de cada decena y una suave campana de iglesia al final. Silenciados cuando el teléfono está en modo silencio.",
            "pt": "Um clique ao passar para a próxima oração, um sino no início de cada dezena e um suave sino de igreja no final. Silenciados quando o telefone está no modo silencioso.",
            "nl": "Een klik bij het volgende gebed, een klok aan het begin van elk tientje en een zachte kerkklok aan het eind. Gedempt als de telefoon op stil staat.",
            "sv": "Ett klick när du går till nästa bön, en klocka i början av varje dekad och en stilla kyrkklocka i slutet. Tysta när telefonen är i ljudlöst läge.",
            "hr": "Klik pri prijelazu na sljedeću molitvu, zvono na početku svake desetice i tiho crkveno zvono na kraju. Utišani kad je telefon u bešumnom načinu.",
            "tr": "Bir sonraki duaya geçerken bir tık, her onlunun başında bir çan ve sonunda sessiz bir kilise çanı. Telefon sessiz moddayken susar."
        ]
        // Summary after a finished prayer – 12 languages
        t["ui_prayer_finished"] = ["pl": "Modlitwa zakończona", "en": "Prayer completed", "la": "Oratio perfecta",
                                   "de": "Gebet beendet", "fr": "Prière terminée", "it": "Preghiera completata",
                                   "es": "Oración terminada", "pt": "Oração concluída", "nl": "Gebed voltooid",
                                   "sv": "Bönen avslutad", "hr": "Molitva završena", "tr": "Dua tamamlandı"]
        t["ui_novena_part_finished"] = ["pl": "Część nowenny zakończona", "en": "Novena part completed",
                                        "la": "Pars novenae perfecta", "de": "Teil der Novene beendet",
                                        "fr": "Partie de la neuvaine terminée", "it": "Parte della novena completata",
                                        "es": "Parte de la novena terminada", "pt": "Parte da novena concluída",
                                        "nl": "Deel van de noveen voltooid", "sv": "Del av novenan avslutad",
                                        "hr": "Dio devetnice završen", "tr": "Novena bölümü tamamlandı"]
        t["ui_novena_day_finished"] = ["pl": "Dzień %d nowenny ukończony", "en": "Novena day %d completed",
                                       "la": "Dies %d novenae perfectus", "de": "Tag %d der Novene abgeschlossen",
                                       "fr": "Jour %d de la neuvaine accompli", "it": "Giorno %d della novena completato",
                                       "es": "Día %d de la novena completado", "pt": "Dia %d da novena concluído",
                                       "nl": "Dag %d van de noveen voltooid", "sv": "Dag %d av novenan fullbordad",
                                       "hr": "Dan %d devetnice završen", "tr": "Novenanın %d. günü tamamlandı"]
        t["ui_novena_finished"] = ["pl": "Nowenna ukończona", "en": "Novena completed", "la": "Novena perfecta",
                                   "de": "Novene vollendet", "fr": "Neuvaine accomplie", "it": "Novena completata",
                                   "es": "Novena completada", "pt": "Novena concluída", "nl": "Noveen voltooid",
                                   "sv": "Novenan fullbordad", "hr": "Devetnica završena", "tr": "Novena tamamlandı"]
        t["ui_parts_today"] = ["pl": "Części dziś: %d / 3", "en": "Parts today: %d / 3", "la": "Partes hodie: %d / 3",
                               "de": "Teile heute: %d / 3", "fr": "Parties aujourd’hui : %d / 3",
                               "it": "Parti oggi: %d / 3", "es": "Partes hoy: %d / 3", "pt": "Partes hoje: %d / 3",
                               "nl": "Delen vandaag: %d / 3", "sv": "Delar idag: %d / 3",
                               "hr": "Dijelova danas: %d / 3", "tr": "Bugünkü bölümler: %d / 3"]
        t["ui_done"] = ["pl": "Gotowe", "en": "Done", "la": "Factum", "de": "Fertig", "fr": "OK", "it": "Fine",
                        "es": "Listo", "pt": "OK", "nl": "Gereed", "sv": "Klar", "hr": "Gotovo", "tr": "Tamam"]
        t["ui_back"] = ["pl": "Wstecz", "en": "Back", "la": "Retro", "de": "Zurück", "fr": "Précédent", "it": "Indietro",
                        "es": "Anterior", "pt": "Anterior", "nl": "Vorige", "sv": "Föregående", "hr": "Natrag", "tr": "Geri"]
        t["ui_finish"] = ["pl": "Zakończ", "en": "Finish", "la": "Finis", "de": "Beenden", "fr": "Terminer", "it": "Termina",
                          "es": "Terminar", "pt": "Concluir", "nl": "Afronden", "sv": "Avsluta", "hr": "Završi", "tr": "Bitir"]
        t["ui_reset"] = ["pl": "Zacznij od nowa", "en": "Start over", "la": "Denuo incipere", "de": "Neu beginnen",
                         "fr": "Recommencer", "it": "Ricomincia", "es": "Empezar de nuevo", "pt": "Recomeçar",
                         "nl": "Opnieuw beginnen", "sv": "Börja om", "hr": "Počni ispočetka", "tr": "Baştan başla"]
        t["ui_suggested_today"] = ["pl": "Sugerowane na dziś", "en": "Suggested for today", "la": "Hodie suggestum",
                                   "de": "Für heute empfohlen", "fr": "Suggéré pour aujourd’hui", "it": "Consigliato per oggi",
                                   "es": "Sugerido para hoy", "pt": "Sugerido para hoje", "nl": "Aanbevolen voor vandaag",
                                   "sv": "Föreslaget för idag", "hr": "Preporučeno za danas", "tr": "Bugün için önerilen"]
        t["ui_resume"] = ["pl": "Wznów", "en": "Resume", "la": "Perge", "de": "Fortsetzen", "fr": "Reprendre", "it": "Riprendi",
                          "es": "Continuar", "pt": "Retomar", "nl": "Hervatten", "sv": "Fortsätt", "hr": "Nastavi", "tr": "Devam et"]
        t["ui_completed"] = ["pl": "Odmówione", "en": "Completed", "la": "Peracta", "de": "Abgeschlossen", "fr": "Terminés",
                             "it": "Completati", "es": "Completados", "pt": "Concluídos", "nl": "Voltooid",
                             "sv": "Slutförda", "hr": "Završeno", "tr": "Tamamlanan"]
        t["ui_day"] = ["pl": "Dzień", "en": "Day", "la": "Dies", "de": "Tag", "fr": "Jour", "it": "Giorno", "es": "Día",
                       "pt": "Dia", "nl": "Dag", "sv": "Dag", "hr": "Dan", "tr": "Gün"]
        t["ui_petition"] = ["pl": "Część błagalna", "en": "Petition", "la": "Petitio", "de": "Bitte", "fr": "Demande",
                            "it": "Richiesta", "es": "Petición", "pt": "Pedido", "nl": "Smeekbede", "sv": "Bön",
                            "hr": "Molba", "tr": "Dilek"]
        t["ui_thanksgiving"] = ["pl": "Część dziękczynna", "en": "Thanksgiving", "la": "Gratiarum actio", "de": "Danksagung",
                                "fr": "Action de grâce", "it": "Ringraziamento", "es": "Acción de gracias",
                                "pt": "Ação de graças", "nl": "Dankzegging", "sv": "Tacksägelse", "hr": "Zahvala", "tr": "Şükran"]

        t["ui_app"] = ["pl": "Aplikacja", "en": "App", "la": "Applicatio", "de": "App", "fr": "Application",
                       "it": "App", "es": "Aplicación", "pt": "Aplicativo", "nl": "App", "sv": "App",
                       "hr": "Aplikacija", "tr": "Uygulama"]
        t["ui_defaults_hint"] = [
            "pl": "Język domyślny: język systemu (angielski, jeśli aplikacja go nie obsługuje) – dla aplikacji i wszystkich modlitw. Jest na górze listy, pod nagłówkiem „Systemowy”.",
            "en": "Default language: the system language (English if the app doesn’t support it) – for the app and all prayers. It is at the top of the list, under “System”.",
            "la": "Lingua praedefinita: lingua systematis (Anglica, si applicatio eam non habet) – applicationi et omnibus orationibus. In summo indice est, sub titulo «Systematis».",
            "de": "Standardsprache: die Systemsprache (Englisch, falls die App sie nicht unterstützt) – für die App und alle Gebete. Sie steht ganz oben in der Liste, unter „System“.",
            "fr": "Langue par défaut : la langue du système (l’anglais si l’app ne la prend pas en charge) – pour l’app et toutes les prières. Elle est en haut de la liste, sous « Système ».",
            "it": "Lingua predefinita: la lingua di sistema (inglese se l’app non la supporta) – per l’app e tutte le preghiere. È in cima alla lista, sotto «Sistema».",
            "es": "Idioma predeterminado: el idioma del sistema (inglés si la app no lo admite) – para la app y todas las oraciones. Aparece arriba en la lista, bajo «Sistema».",
            "pt": "Idioma padrão: o idioma do sistema (inglês se o app não o suportar) – para o app e todas as orações. Aparece no topo da lista, em «Sistema».",
            "nl": "Standaardtaal: de systeemtaal (Engels als de app die niet ondersteunt) – voor de app en alle gebeden. Ze staat bovenaan de lijst, onder ‘Systeem’.",
            "sv": "Standardspråk: systemspråket (engelska om appen inte stöder det) – för appen och alla böner. Det står överst i listan, under ”System”.",
            "hr": "Zadani jezik: jezik sustava (engleski ako ga aplikacija ne podržava) – za aplikaciju i sve molitve. Nalazi se na vrhu popisa, pod „Sustav”.",
            "tr": "Varsayılan dil: sistem dili (uygulama desteklemiyorsa İngilizce) – uygulama ve tüm dualar için. Listenin en üstünde, “Sistem” başlığı altında yer alır."
        ]

        // History and notifications – 12 languages
        t["ui_history"] = ["pl": "Historia", "en": "History", "la": "Historia", "de": "Verlauf", "fr": "Historique",
                           "it": "Cronologia", "es": "Historial", "pt": "Histórico", "nl": "Geschiedenis",
                           "sv": "Historik", "hr": "Povijest", "tr": "Geçmiş"]
        t["ui_no_prayers"] = ["pl": "Brak modlitw tego dnia", "en": "No prayers on this day",
                              "la": "Nullae orationes hoc die", "de": "Keine Gebete an diesem Tag",
                              "fr": "Aucune prière ce jour-là", "it": "Nessuna preghiera in questo giorno",
                              "es": "Ninguna oración este día", "pt": "Nenhuma oração neste dia",
                              "nl": "Geen gebeden op deze dag", "sv": "Inga böner denna dag",
                              "hr": "Nema molitava tog dana", "tr": "Bu gün dua yok"]
        t["ui_streak"] = ["pl": "Dni z rzędu", "en": "Day streak", "la": "Dies continui", "de": "Tage in Folge",
                          "fr": "Jours d’affilée", "it": "Giorni di fila", "es": "Días seguidos", "pt": "Dias seguidos",
                          "nl": "Dagen op rij", "sv": "Dagar i rad", "hr": "Dana zaredom", "tr": "Ardışık gün"]
        t["ui_notifications"] = ["pl": "Powiadomienia", "en": "Notifications", "la": "Monitiones", "de": "Mitteilungen",
                                 "fr": "Notifications", "it": "Notifiche", "es": "Notificaciones", "pt": "Notificações",
                                 "nl": "Meldingen", "sv": "Notiser", "hr": "Obavijesti", "tr": "Bildirimler"]
        t["ui_daily_reminder"] = ["pl": "Codzienne przypomnienie", "en": "Daily reminder", "la": "Monitio cotidiana",
                                  "de": "Tägliche Erinnerung", "fr": "Rappel quotidien", "it": "Promemoria giornaliero",
                                  "es": "Recordatorio diario", "pt": "Lembrete diário", "nl": "Dagelijkse herinnering",
                                  "sv": "Daglig påminnelse", "hr": "Dnevni podsjetnik", "tr": "Günlük hatırlatma"]
        t["ui_unfinished_reminder"] = ["pl": "Niedokończona modlitwa", "en": "Unfinished prayer",
                                       "la": "Oratio imperfecta", "de": "Unvollendetes Gebet", "fr": "Prière inachevée",
                                       "it": "Preghiera incompiuta", "es": "Oración sin terminar",
                                       "pt": "Oração inacabada", "nl": "Onvoltooid gebed", "sv": "Oavslutad bön",
                                       "hr": "Nedovršena molitva", "tr": "Tamamlanmamış dua"]
        t["ui_unfinished_hint"] = [
            "pl": "Wieczorem, jeśli rozpoczęta dziś modlitwa nie została dokończona.",
            "en": "In the evening, if a prayer started today hasn’t been finished.",
            "la": "Vespere, si oratio hodie incepta non est perfecta.",
            "de": "Am Abend, wenn ein heute begonnenes Gebet nicht beendet wurde.",
            "fr": "Le soir, si une prière commencée aujourd’hui n’est pas terminée.",
            "it": "La sera, se una preghiera iniziata oggi non è stata completata.",
            "es": "Por la noche, si una oración empezada hoy no se ha terminado.",
            "pt": "À noite, se uma oração iniciada hoje não foi concluída.",
            "nl": "’s Avonds, als een vandaag begonnen gebed niet is afgemaakt.",
            "sv": "På kvällen, om en bön som påbörjats idag inte har avslutats.",
            "hr": "Navečer, ako molitva započeta danas nije dovršena.",
            "tr": "Akşam, bugün başlanan bir dua bitirilmediyse."
        ]
        t["ui_time"] = ["pl": "Godzina", "en": "Time", "la": "Hora", "de": "Uhrzeit", "fr": "Heure", "it": "Ora",
                        "es": "Hora", "pt": "Hora", "nl": "Tijd", "sv": "Tid", "hr": "Vrijeme", "tr": "Saat"]
        t["ui_notifications_denied"] = [
            "pl": "Powiadomienia są wyłączone w Ustawieniach iOS.",
            "en": "Notifications are turned off in iOS Settings.",
            "de": "Mitteilungen sind in den iOS-Einstellungen deaktiviert.",
            "fr": "Les notifications sont désactivées dans les Réglages iOS.",
            "it": "Le notifiche sono disattivate nelle Impostazioni di iOS.",
            "es": "Las notificaciones están desactivadas en Ajustes de iOS.",
            "pt": "As notificações estão desativadas nos Ajustes do iOS.",
            "nl": "Meldingen zijn uitgeschakeld in de iOS-instellingen.",
            "sv": "Notiser är avstängda i iOS-inställningarna.",
            "hr": "Obavijesti su isključene u postavkama iOS-a.",
            "tr": "Bildirimler iOS Ayarları’nda kapalı."
        ]
        t["notif_daily_body"] = ["pl": "Czas na modlitwę", "en": "Time to pray", "la": "Tempus orandi",
                                 "de": "Zeit zum Gebet", "fr": "C’est l’heure de prier", "it": "È ora di pregare",
                                 "es": "Es hora de rezar", "pt": "Hora de rezar", "nl": "Tijd om te bidden",
                                 "sv": "Dags att be", "hr": "Vrijeme je za molitvu", "tr": "Dua zamanı"]
        t["notif_unfinished_body"] = ["pl": "Nie dokończono: %@", "en": "Not finished yet: %@",
                                      "la": "Nondum perfecta: %@", "de": "Noch nicht beendet: %@",
                                      "fr": "Pas encore terminée : %@", "it": "Non ancora finita: %@",
                                      "es": "Aún sin terminar: %@", "pt": "Ainda não terminada: %@",
                                      "nl": "Nog niet afgemaakt: %@", "sv": "Inte avslutad än: %@",
                                      "hr": "Još nije dovršeno: %@", "tr": "Henüz bitmedi: %@"]

        // Achievements and sharing – 12 languages
        t["ui_achievements"] = ["pl": "Osiągnięcia", "en": "Achievements", "la": "Praemia", "de": "Erfolge", "fr": "Succès", "it": "Traguardi", "es": "Logros", "pt": "Conquistas", "nl": "Prestaties", "sv": "Utmärkelser", "hr": "Postignuća", "tr": "Başarılar"]
        t["ui_new_achievement"] = ["pl": "Nowe osiągnięcie", "en": "New achievement", "la": "Novum praemium", "de": "Neuer Erfolg", "fr": "Nouveau succès", "it": "Nuovo traguardo", "es": "Nuevo logro", "pt": "Nova conquista", "nl": "Nieuwe prestatie", "sv": "Ny utmärkelse", "hr": "Novo postignuće", "tr": "Yeni başarı"]
        t["ui_share"] = ["pl": "Udostępnij", "en": "Share", "la": "Communica", "de": "Teilen", "fr": "Partager", "it": "Condividi", "es": "Compartir", "pt": "Compartilhar", "nl": "Delen", "sv": "Dela", "hr": "Podijeli", "tr": "Paylaş"]
        t["ui_unlocked"] = ["pl": "Zdobyte", "en": "Unlocked", "la": "Adepta", "de": "Freigeschaltet", "fr": "Débloqués", "it": "Sbloccati", "es": "Desbloqueados", "pt": "Desbloqueadas", "nl": "Ontgrendeld", "sv": "Upplåsta", "hr": "Otključano", "tr": "Açılan"]
        t["ach_first"] = ["pl": "Pierwszy krok", "en": "First step", "la": "Primus gradus", "de": "Erster Schritt", "fr": "Premier pas", "it": "Primo passo", "es": "Primer paso", "pt": "Primeiro passo", "nl": "Eerste stap", "sv": "Första steget", "hr": "Prvi korak", "tr": "İlk adım"]
        t["ach_first_desc"] = ["pl": "Zakończ pierwszą modlitwę", "en": "Finish your first prayer", "la": "Primam orationem perfice", "de": "Beende dein erstes Gebet", "fr": "Termine ta première prière", "it": "Completa la tua prima preghiera", "es": "Termina tu primera oración", "pt": "Conclua sua primeira oração", "nl": "Voltooi je eerste gebed", "sv": "Avsluta din första bön", "hr": "Završi svoju prvu molitvu", "tr": "İlk duanı bitir"]
        t["ach_rosary"] = ["pl": "Miłośnik różańca", "en": "Rosary devotee", "la": "Rosarii cultor", "de": "Rosenkranzbeter", "fr": "Fidèle du rosaire", "it": "Devoto del rosario", "es": "Devoto del rosario", "pt": "Devoto do rosário", "nl": "Rozenkransbidder", "sv": "Rosenkransens vän", "hr": "Štovatelj krunice", "tr": "Tesbih dostu"]
        t["ach_rosary_desc"] = ["pl": "Odmówione różańce: %d", "en": "Rosaries completed: %d", "la": "Rosaria peracta: %d", "de": "Abgeschlossene Rosenkränze: %d", "fr": "Rosaires terminés : %d", "it": "Rosari completati: %d", "es": "Rosarios completados: %d", "pt": "Rosários concluídos: %d", "nl": "Voltooide rozenkransen: %d", "sv": "Avslutade rosenkransar: %d", "hr": "Izmoljene krunice: %d", "tr": "Tamamlanan tesbihler: %d"]
        t["ach_all_mysteries"] = ["pl": "Wszystkie tajemnice", "en": "All the mysteries", "la": "Omnia mysteria", "de": "Alle Geheimnisse", "fr": "Tous les mystères", "it": "Tutti i misteri", "es": "Todos los misterios", "pt": "Todos os mistérios", "nl": "Alle geheimen", "sv": "Alla mysterier", "hr": "Sva otajstva", "tr": "Tüm sırlar"]
        t["ach_all_mysteries_desc"] = ["pl": "Odmów każdą z czterech części różańca", "en": "Pray each of the four sets of mysteries", "la": "Singulas quattuor partes rosarii ora", "de": "Bete jeden der vier Rosenkranzteile", "fr": "Prie chacune des quatre séries de mystères", "it": "Prega ciascuna delle quattro serie di misteri", "es": "Reza cada una de las cuatro series de misterios", "pt": "Reze cada um dos quatro conjuntos de mistérios", "nl": "Bid elk van de vier reeksen geheimen", "sv": "Be var och en av de fyra mysterieserierna", "hr": "Izmoli sva četiri dijela krunice", "tr": "Dört sır grubunun her birini dua et"]
        t["ach_full_day"] = ["pl": "Cały różaniec", "en": "The whole rosary", "la": "Totum rosarium", "de": "Der ganze Rosenkranz", "fr": "Le rosaire entier", "it": "Il rosario intero", "es": "El rosario completo", "pt": "O rosário inteiro", "nl": "De hele rozenkrans", "sv": "Hela rosenkransen", "hr": "Cijela krunica", "tr": "Tüm tesbih"]
        t["ach_full_day_desc"] = ["pl": "Wszystkie cztery części jednego dnia", "en": "All four sets of mysteries in one day", "la": "Omnes quattuor partes uno die", "de": "Alle vier Teile an einem Tag", "fr": "Les quatre séries en un seul jour", "it": "Tutte e quattro le serie in un giorno", "es": "Las cuatro series en un solo día", "pt": "Os quatro conjuntos num só dia", "nl": "Alle vier reeksen op één dag", "sv": "Alla fyra serierna på en dag", "hr": "Sva četiri dijela u jednom danu", "tr": "Dört grubun hepsi tek günde"]
        t["ach_october"] = ["pl": "Miesiąc różańcowy", "en": "Month of the Rosary", "la": "Mensis rosarii", "de": "Rosenkranzmonat", "fr": "Mois du rosaire", "it": "Mese del rosario", "es": "Mes del rosario", "pt": "Mês do rosário", "nl": "Rozenkransmaand", "sv": "Rosenkransens månad", "hr": "Mjesec krunice", "tr": "Tesbih ayı"]
        t["ach_october_desc"] = ["pl": "Różańce w październiku: %d", "en": "Rosaries in October: %d", "la": "Rosaria mense Octobri: %d", "de": "Rosenkränze im Oktober: %d", "fr": "Rosaires en octobre : %d", "it": "Rosari in ottobre: %d", "es": "Rosarios en octubre: %d", "pt": "Rosários em outubro: %d", "nl": "Rozenkransen in oktober: %d", "sv": "Rosenkransar i oktober: %d", "hr": "Krunice u listopadu: %d", "tr": "Ekim ayında tesbih: %d"]
        t["ach_chaplet_first"] = ["pl": "Jezu, ufam Tobie", "en": "Jesus, I trust in You", "la": "Iesu, in te confido", "de": "Jesus, ich vertraue auf dich", "fr": "Jésus, j’ai confiance en toi", "it": "Gesù, confido in te", "es": "Jesús, en ti confío", "pt": "Jesus, eu confio em Vós", "nl": "Jezus, ik vertrouw op U", "sv": "Jesus, jag litar på dig", "hr": "Isuse, uzdam se u tebe", "tr": "İsa, sana güveniyorum"]
        t["ach_chaplet_first_desc"] = ["pl": "Zakończ pierwszą koronkę", "en": "Finish your first chaplet", "la": "Primam coronam perfice", "de": "Beende deinen ersten Barmherzigkeitsrosenkranz", "fr": "Termine ton premier chapelet", "it": "Completa la tua prima coroncina", "es": "Termina tu primera coronilla", "pt": "Conclua seu primeiro terço da misericórdia", "nl": "Voltooi je eerste rozenkrans van de barmhartigheid", "sv": "Avsluta din första barmhärtighetsrosenkrans", "hr": "Završi svoju prvu krunicu milosrđa", "tr": "İlk merhamet tespih duasını bitir"]
        t["ach_chaplet_hour"] = ["pl": "Godzina Miłosierdzia", "en": "Hour of Mercy", "la": "Hora Misericordiae", "de": "Stunde der Barmherzigkeit", "fr": "L’heure de la Miséricorde", "it": "L’ora della Misericordia", "es": "La hora de la Misericordia", "pt": "A hora da Misericórdia", "nl": "Het uur van de Barmhartigheid", "sv": "Barmhärtighetens timme", "hr": "Čas milosrđa", "tr": "Merhamet saati"]
        t["ach_chaplet_hour_desc"] = ["pl": "Odmów koronkę o godzinie 15:00", "en": "Pray the chaplet at 3 pm", "la": "Coronam hora tertia post meridiem ora", "de": "Bete den Barmherzigkeitsrosenkranz um 15 Uhr", "fr": "Prie le chapelet à 15 h", "it": "Prega la coroncina alle 15", "es": "Reza la coronilla a las 15:00", "pt": "Reze o terço às 15h", "nl": "Bid de rozenkrans om 15.00 uur", "sv": "Be rosenkransen klockan 15", "hr": "Izmoli krunicu u 15 sati", "tr": "Merhamet tespih duasını saat 15:00’te oku"]
        t["ach_chaplet_novena"] = ["pl": "Dziewięć dni Miłosierdzia", "en": "Nine days of Mercy", "la": "Novem dies Misericordiae", "de": "Neun Tage der Barmherzigkeit", "fr": "Neuf jours de Miséricorde", "it": "Nove giorni di Misericordia", "es": "Nueve días de Misericordia", "pt": "Nove dias de Misericórdia", "nl": "Negen dagen van Barmhartigheid", "sv": "Nio dagar av barmhärtighet", "hr": "Devet dana milosrđa", "tr": "Dokuz merhamet günü"]
        t["ach_chaplet_novena_desc"] = ["pl": "Koronka przez 9 dni z rzędu", "en": "The chaplet 9 days in a row", "la": "Corona novem dies continuos", "de": "9 Tage in Folge den Barmherzigkeitsrosenkranz", "fr": "Le chapelet 9 jours d’affilée", "it": "La coroncina per 9 giorni di fila", "es": "La coronilla 9 días seguidos", "pt": "O terço 9 dias seguidos", "nl": "9 dagen op rij de rozenkrans", "sv": "Rosenkransen 9 dagar i rad", "hr": "Krunica 9 dana zaredom", "tr": "9 gün üst üste merhamet tespih duası"]
        t["ach_streak"] = ["pl": "Wytrwałość", "en": "Perseverance", "la": "Perseverantia", "de": "Beharrlichkeit", "fr": "Persévérance", "it": "Perseveranza", "es": "Perseverancia", "pt": "Perseverança", "nl": "Volharding", "sv": "Uthållighet", "hr": "Ustrajnost", "tr": "Sebat"]
        t["ach_streak_desc"] = ["pl": "Dni z rzędu: %d", "en": "Days in a row: %d", "la": "Dies continui: %d", "de": "Tage in Folge: %d", "fr": "Jours d’affilée : %d", "it": "Giorni di fila: %d", "es": "Días seguidos: %d", "pt": "Dias seguidos: %d", "nl": "Dagen op rij: %d", "sv": "Dagar i rad: %d", "hr": "Dana zaredom: %d", "tr": "Ardışık gün: %d"]
        t["ach_pompeian_27"] = ["pl": "Część błagalna", "en": "Petition completed", "la": "Petitio perfecta", "de": "Bittnovene vollendet", "fr": "Neuvaine de demande achevée", "it": "Novena di richiesta compiuta", "es": "Petición completada", "pt": "Pedido concluído", "nl": "Smeekbede voltooid", "sv": "Bönen fullbordad", "hr": "Molba dovršena", "tr": "Dilek tamamlandı"]
        t["ach_pompeian_27_desc"] = ["pl": "Ukończ 27 dni nowenny pompejańskiej", "en": "Complete 27 days of the Pompeian novena", "la": "XXVII dies novenae Pompeianae perfice", "de": "Schließe 27 Tage der Pompejanischen Novene ab", "fr": "Accomplis 27 jours de la neuvaine de Pompéi", "it": "Completa 27 giorni della novena di Pompei", "es": "Completa 27 días de la novena de Pompeya", "pt": "Conclua 27 dias da novena de Pompeia", "nl": "Voltooi 27 dagen van de Pompejaanse noveen", "sv": "Fullborda 27 dagar av den pompejanska novenan", "hr": "Završi 27 dana pompejske devetnice", "tr": "Pompey novenasının 27 gününü tamamla"]
        t["ach_pompeian_54"] = ["pl": "Nowenna pompejańska", "en": "Pompeian novena", "la": "Novena Pompeiana", "de": "Pompejanische Novene", "fr": "Neuvaine de Pompéi", "it": "Novena di Pompei", "es": "Novena de Pompeya", "pt": "Novena de Pompeia", "nl": "Pompejaanse noveen", "sv": "Pompejanska novenan", "hr": "Pompejska devetnica", "tr": "Pompey novenası"]
        t["ach_pompeian_54_desc"] = ["pl": "Ukończ wszystkie 54 dni", "en": "Complete all 54 days", "la": "Omnes LIV dies perfice", "de": "Schließe alle 54 Tage ab", "fr": "Accomplis les 54 jours", "it": "Completa tutti i 54 giorni", "es": "Completa los 54 días", "pt": "Conclua os 54 dias", "nl": "Voltooi alle 54 dagen", "sv": "Fullborda alla 54 dagar", "hr": "Završi svih 54 dana", "tr": "54 günün hepsini tamamla"]
        t["ach_morning"] = ["pl": "Poranna modlitwa", "en": "Morning prayer", "la": "Oratio matutina", "de": "Morgengebet", "fr": "Prière du matin", "it": "Preghiera del mattino", "es": "Oración de la mañana", "pt": "Oração da manhã", "nl": "Ochtendgebed", "sv": "Morgonbön", "hr": "Jutarnja molitva", "tr": "Sabah duası"]
        t["ach_morning_desc"] = ["pl": "Zakończ modlitwę przed 7:00", "en": "Finish a prayer before 7 am", "la": "Orationem ante horam septimam perfice", "de": "Beende ein Gebet vor 7 Uhr", "fr": "Termine une prière avant 7 h", "it": "Completa una preghiera prima delle 7", "es": "Termina una oración antes de las 7:00", "pt": "Conclua uma oração antes das 7h", "nl": "Voltooi een gebed vóór 7.00 uur", "sv": "Avsluta en bön före klockan 7", "hr": "Završi molitvu prije 7 sati", "tr": "Saat 7:00’den önce bir dua bitir"]
        t["ach_evening"] = ["pl": "Wieczorna modlitwa", "en": "Evening prayer", "la": "Oratio vespertina", "de": "Abendgebet", "fr": "Prière du soir", "it": "Preghiera della sera", "es": "Oración de la noche", "pt": "Oração da noite", "nl": "Avondgebed", "sv": "Kvällsbön", "hr": "Večernja molitva", "tr": "Akşam duası"]
        t["ach_evening_desc"] = ["pl": "Zakończ modlitwę po 21:00", "en": "Finish a prayer after 9 pm", "la": "Orationem post horam nonam vespertinam perfice", "de": "Beende ein Gebet nach 21 Uhr", "fr": "Termine une prière après 21 h", "it": "Completa una preghiera dopo le 21", "es": "Termina una oración después de las 21:00", "pt": "Conclua uma oração depois das 21h", "nl": "Voltooi een gebed na 21.00 uur", "sv": "Avsluta en bön efter klockan 21", "hr": "Završi molitvu nakon 21 sat", "tr": "Saat 21:00’den sonra bir dua bitir"]
        t["ach_trio"] = ["pl": "Pełnia modlitwy", "en": "Fullness of prayer", "la": "Plenitudo orationis", "de": "Fülle des Gebets", "fr": "Plénitude de la prière", "it": "Pienezza della preghiera", "es": "Plenitud de la oración", "pt": "Plenitude da oração", "nl": "Volheid van gebed", "sv": "Bönens fullhet", "hr": "Punina molitve", "tr": "Duanın doluluğu"]
        t["ach_trio_desc"] = ["pl": "Różaniec, koronka i część nowenny pompejańskiej jednego dnia", "en": "A rosary, the chaplet and a Pompeian novena part in one day", "la": "Rosarium, corona et pars novenae Pompeianae uno die", "de": "Rosenkranz, Barmherzigkeitsrosenkranz und ein Teil der Pompejanischen Novene an einem Tag", "fr": "Un rosaire, le chapelet et une partie de la neuvaine de Pompéi en un jour", "it": "Un rosario, la coroncina e una parte della novena di Pompei in un giorno", "es": "Un rosario, la coronilla y una parte de la novena de Pompeya en un día", "pt": "Um rosário, o terço da misericórdia e uma parte da novena de Pompeia num dia", "nl": "Een rozenkrans, de barmhartigheidsrozenkrans en een deel van de Pompejaanse noveen op één dag", "sv": "En rosenkrans, barmhärtighetsrosenkransen och en del av den pompejanska novenan på en dag", "hr": "Krunica, krunica milosrđa i dio pompejske devetnice u jednom danu", "tr": "Bir günde tesbih, merhamet tespih duası ve Pompey novenasından bir bölüm"]
        t["ach_night_watch"] = ["pl": "Nocne czuwanie", "en": "Night vigil", "la": "Vigilia nocturna", "de": "Nachtwache", "fr": "Veille de nuit", "it": "Veglia notturna", "es": "Vigilia nocturna", "pt": "Vigília noturna", "nl": "Nachtwake", "sv": "Nattvaka", "hr": "Noćno bdjenje", "tr": "Gece nöbeti"]
        t["ach_night_watch_desc"] = ["pl": "Zakończ modlitwę między północą a 4:00", "en": "Finish a prayer between midnight and 4 am", "la": "Orationem inter mediam noctem et horam quartam perfice", "de": "Beende ein Gebet zwischen Mitternacht und 4 Uhr", "fr": "Termine une prière entre minuit et 4 h", "it": "Completa una preghiera tra mezzanotte e le 4", "es": "Termina una oración entre la medianoche y las 4:00", "pt": "Conclua uma oração entre a meia-noite e as 4h", "nl": "Voltooi een gebed tussen middernacht en 4.00 uur", "sv": "Avsluta en bön mellan midnatt och klockan 4", "hr": "Završi molitvu između ponoći i 4 sata", "tr": "Gece yarısı ile saat 4:00 arasında bir dua bitir"]
        t["ach_angelus_first"] = ["pl": "Anioł Pański", "en": "The Angelus", "la": "Angelus Domini", "de": "Der Engel des Herrn", "fr": "L’Angélus", "it": "L’Angelus", "es": "El Ángelus", "pt": "O Angelus", "nl": "Het Angelus", "sv": "Angelus", "hr": "Anđeo Gospodnji", "tr": "Angelus"]
        t["ach_angelus_first_desc"] = ["pl": "Odmów Anioł Pański lub Regina Caeli", "en": "Pray the Angelus or the Regina Caeli", "la": "Angelus vel Regina Caeli ora", "de": "Bete den Engel des Herrn oder das Regina Caeli", "fr": "Prie l’Angélus ou le Regina Caeli", "it": "Prega l’Angelus o il Regina Caeli", "es": "Reza el Ángelus o el Regina Caeli", "pt": "Reze o Angelus ou o Regina Caeli", "nl": "Bid het Angelus of het Regina Caeli", "sv": "Be Angelus eller Regina Caeli", "hr": "Izmoli Anđeo Gospodnji ili Kraljice neba", "tr": "Angelus veya Regina Caeli duasını et"]
        t["ach_angelus_noon"] = ["pl": "W samo południe", "en": "At noon", "la": "Meridie", "de": "Zur Mittagsstunde", "fr": "À midi", "it": "A mezzogiorno", "es": "Al mediodía", "pt": "Ao meio-dia", "nl": "Op het middaguur", "sv": "Vid middagstid", "hr": "U podne", "tr": "Öğle vakti"]
        t["ach_angelus_noon_desc"] = ["pl": "Odmów Anioł Pański w południe (12:00–12:59)", "en": "Pray the Angelus at noon (12:00–12:59)", "la": "Angelus meridie ora (12:00–12:59)", "de": "Bete den Engel des Herrn zu Mittag (12:00–12:59)", "fr": "Prie l’Angélus à midi (12 h 00–12 h 59)", "it": "Prega l’Angelus a mezzogiorno (12:00–12:59)", "es": "Reza el Ángelus al mediodía (12:00–12:59)", "pt": "Reze o Angelus ao meio-dia (12h00–12h59)", "nl": "Bid het Angelus op het middaguur (12.00–12.59 uur)", "sv": "Be Angelus vid middagstid (12.00–12.59)", "hr": "Izmoli Anđeo Gospodnji u podne (12:00–12:59)", "tr": "Angelus duasını öğlen et (12:00–12:59)"]
        t["ach_angelus"] = ["pl": "Dzwon na Anioł Pański", "en": "The Angelus bell", "la": "Campana Angeli", "de": "Angelusglocke", "fr": "La cloche de l’Angélus", "it": "La campana dell’Angelus", "es": "La campana del Ángelus", "pt": "O sino do Angelus", "nl": "De angelusklok", "sv": "Angelusklockan", "hr": "Zvono na Anđeo Gospodnji", "tr": "Angelus çanı"]
        t["ach_angelus_desc"] = ["pl": "Odmówione Anioł Pański lub Regina Caeli: %d", "en": "Angelus or Regina Caeli prayed: %d", "la": "Angelus vel Regina Caeli orata: %d", "de": "Gebetete Engel des Herrn oder Regina Caeli: %d", "fr": "Angélus ou Regina Caeli priés : %d", "it": "Angelus o Regina Caeli pregati: %d", "es": "Ángelus o Regina Caeli rezados: %d", "pt": "Angelus ou Regina Caeli rezados: %d", "nl": "Gebeden Angelus of Regina Caeli: %d", "sv": "Bedda Angelus eller Regina Caeli: %d", "hr": "Izmoljeni Anđeo Gospodnji ili Kraljice neba: %d", "tr": "Edilen Angelus veya Regina Caeli: %d"]
        t["ach_may"] = ["pl": "Miesiąc maryjny", "en": "Month of Mary", "la": "Mensis Marianus", "de": "Marienmonat", "fr": "Mois de Marie", "it": "Mese mariano", "es": "Mes de María", "pt": "Mês de Maria", "nl": "Mariamaand", "sv": "Mariamånaden", "hr": "Marijin mjesec", "tr": "Meryem ayı"]
        t["ach_may_desc"] = ["pl": "Różańce w maju: %d", "en": "Rosaries in May: %d", "la": "Rosaria mense Maio: %d", "de": "Rosenkränze im Mai: %d", "fr": "Rosaires en mai : %d", "it": "Rosari in maggio: %d", "es": "Rosarios en mayo: %d", "pt": "Rosários em maio: %d", "nl": "Rozenkransen in mei: %d", "sv": "Rosenkransar i maj: %d", "hr": "Krunice u svibnju: %d", "tr": "Mayıs ayında tesbih: %d"]
        t["ach_first_saturdays"] = ["pl": "Pierwsze soboty", "en": "First Saturdays", "la": "Primi sabbati", "de": "Herz-Mariä-Sühnesamstage", "fr": "Premiers samedis", "it": "Primi sabati", "es": "Primeros sábados", "pt": "Primeiros sábados", "nl": "Eerste zaterdagen", "sv": "Första lördagar", "hr": "Prve subote", "tr": "İlk Cumartesiler"]
        t["ach_first_saturdays_desc"] = ["pl": "Różaniec w pierwszą sobotę miesiąca przez %d miesięcy z rzędu", "en": "A rosary on the first Saturday of %d months in a row", "la": "Rosarium primo sabbato mensis per %d menses continuos", "de": "Ein Rosenkranz am ersten Samstag in %d Monaten hintereinander", "fr": "Un rosaire le premier samedi du mois pendant %d mois d’affilée", "it": "Un rosario il primo sabato del mese per %d mesi di fila", "es": "Un rosario el primer sábado del mes durante %d meses seguidos", "pt": "Um rosário no primeiro sábado do mês durante %d meses seguidos", "nl": "Een rozenkrans op de eerste zaterdag van %d maanden op rij", "sv": "En rosenkrans den första lördagen i %d månader i rad", "hr": "Krunica na prvu subotu u mjesecu %d mjeseci zaredom", "tr": "Art arda %d ay boyunca ayın ilk cumartesisi bir tesbih"]
        t["ach_first_fridays"] = ["pl": "Pierwsze piątki", "en": "First Fridays", "la": "Primae feriae sextae", "de": "Herz-Jesu-Freitage", "fr": "Premiers vendredis", "it": "Primi venerdì", "es": "Primeros viernes", "pt": "Primeiras sextas-feiras", "nl": "Eerste vrijdagen", "sv": "Första fredagar", "hr": "Prvi petci", "tr": "İlk Cumalar"]
        t["ach_first_fridays_desc"] = ["pl": "Modlitwa w pierwszy piątek miesiąca przez %d miesięcy z rzędu", "en": "A prayer on the first Friday of %d months in a row", "la": "Oratio prima feria sexta mensis per %d menses continuos", "de": "Ein Gebet am ersten Freitag in %d Monaten hintereinander", "fr": "Une prière le premier vendredi du mois pendant %d mois d’affilée", "it": "Una preghiera il primo venerdì del mese per %d mesi di fila", "es": "Una oración el primer viernes del mes durante %d meses seguidos", "pt": "Uma oração na primeira sexta-feira do mês durante %d meses seguidos", "nl": "Een gebed op de eerste vrijdag van %d maanden op rij", "sv": "En bön den första fredagen i %d månader i rad", "hr": "Molitva na prvi petak u mjesecu %d mjeseci zaredom", "tr": "Art arda %d ay boyunca ayın ilk cuması bir dua"]
        t["ach_christmas"] = ["pl": "Boże Narodzenie", "en": "Christmas", "la": "Nativitas Domini", "de": "Weihnachten", "fr": "Noël", "it": "Natale", "es": "Navidad", "pt": "Natal", "nl": "Kerstmis", "sv": "Jul", "hr": "Božić", "tr": "Noel"]
        t["ach_christmas_desc"] = ["pl": "Pomódl się w dniu Bożego Narodzenia (25 grudnia)", "en": "Pray on Christmas Day (25 December)", "la": "Ora in Nativitate Domini (25 Decembris)", "de": "Bete am Weihnachtstag (25. Dezember)", "fr": "Prie le jour de Noël (25 décembre)", "it": "Prega il giorno di Natale (25 dicembre)", "es": "Reza el día de Navidad (25 de diciembre)", "pt": "Reze no dia de Natal (25 de dezembro)", "nl": "Bid op eerste kerstdag (25 december)", "sv": "Be på juldagen (25 december)", "hr": "Moli na Božić (25. prosinca)", "tr": "Noel gününde dua et (25 Aralık)"]
        t["ach_easter"] = ["pl": "Zmartwychwstanie", "en": "Resurrection", "la": "Resurrectio", "de": "Auferstehung", "fr": "Résurrection", "it": "Risurrezione", "es": "Resurrección", "pt": "Ressurreição", "nl": "Verrijzenis", "sv": "Uppståndelsen", "hr": "Uskrsnuće", "tr": "Diriliş"]
        t["ach_easter_desc"] = ["pl": "Pomódl się w Niedzielę Wielkanocną", "en": "Pray on Easter Sunday", "la": "Ora Dominica Paschatis", "de": "Bete am Ostersonntag", "fr": "Prie le dimanche de Pâques", "it": "Prega la domenica di Pasqua", "es": "Reza el Domingo de Pascua", "pt": "Reze no Domingo de Páscoa", "nl": "Bid op Paaszondag", "sv": "Be på påskdagen", "hr": "Moli na Uskrsnu nedjelju", "tr": "Paskalya Pazarı dua et"]
        t["ach_intention_first"] = ["pl": "W intencji", "en": "For an intention", "la": "Ad intentionem", "de": "In einem Anliegen", "fr": "À une intention", "it": "Per un’intenzione", "es": "Por una intención", "pt": "Por uma intenção", "nl": "Voor een intentie", "sv": "För en avsikt", "hr": "Na nakanu", "tr": "Bir niyet için"]
        t["ach_intention_first_desc"] = ["pl": "Ofiaruj modlitwę w intencji", "en": "Offer a prayer for an intention", "la": "Orationem ad intentionem offer", "de": "Opfere ein Gebet in einem Anliegen auf", "fr": "Offre une prière à une intention", "it": "Offri una preghiera per un’intenzione", "es": "Ofrece una oración por una intención", "pt": "Ofereça uma oração por uma intenção", "nl": "Draag een gebed op voor een intentie", "sv": "Offra en bön för en avsikt", "hr": "Prinesi molitvu na nakanu", "tr": "Bir niyet için dua sun"]
        t["ach_intentions"] = ["pl": "Orędownik", "en": "Intercessor", "la": "Intercessor", "de": "Fürsprecher", "fr": "Intercesseur", "it": "Intercessore", "es": "Intercesor", "pt": "Intercessor", "nl": "Voorspreker", "sv": "Förebedjare", "hr": "Zagovornik", "tr": "Şefaatçi"]
        t["ach_intentions_desc"] = ["pl": "Modlitwy w intencjach: %d", "en": "Prayers for intentions: %d", "la": "Orationes ad intentiones: %d", "de": "Gebete in Anliegen: %d", "fr": "Prières à des intentions : %d", "it": "Preghiere per intenzioni: %d", "es": "Oraciones por intenciones: %d", "pt": "Orações por intenções: %d", "nl": "Gebeden voor intenties: %d", "sv": "Böner för avsikter: %d", "hr": "Molitve na nakane: %d", "tr": "Niyetler için dualar: %d"]
        t["ach_chaplets"] = ["pl": "Apostoł Miłosierdzia", "en": "Apostle of Mercy", "la": "Apostolus Misericordiae", "de": "Apostel der Barmherzigkeit", "fr": "Apôtre de la Miséricorde", "it": "Apostolo della Misericordia", "es": "Apóstol de la Misericordia", "pt": "Apóstolo da Misericórdia", "nl": "Apostel van de Barmhartigheid", "sv": "Barmhärtighetens apostel", "hr": "Apostol milosrđa", "tr": "Merhamet havarisi"]
        t["ach_chaplets_desc"] = ["pl": "Odmówione koronki: %d", "en": "Chaplets completed: %d", "la": "Coronae peractae: %d", "de": "Abgeschlossene Barmherzigkeitsrosenkränze: %d", "fr": "Chapelets terminés : %d", "it": "Coroncine completate: %d", "es": "Coronillas completadas: %d", "pt": "Terços da misericórdia concluídos: %d", "nl": "Voltooide barmhartigheidsrozenkransen: %d", "sv": "Avslutade barmhärtighetsrosenkransar: %d", "hr": "Izmoljene krunice milosrđa: %d", "tr": "Tamamlanan merhamet tespih duaları: %d"]
        t["ach_days"] = ["pl": "Dni modlitwy", "en": "Days of prayer", "la": "Dies orationis", "de": "Gebetstage", "fr": "Jours de prière", "it": "Giorni di preghiera", "es": "Días de oración", "pt": "Dias de oração", "nl": "Gebedsdagen", "sv": "Bönedagar", "hr": "Dani molitve", "tr": "Dua günleri"]
        t["ach_days_desc"] = ["pl": "Dni z ukończoną modlitwą: %d", "en": "Days with a finished prayer: %d", "la": "Dies cum oratione perfecta: %d", "de": "Tage mit beendetem Gebet: %d", "fr": "Jours avec une prière terminée : %d", "it": "Giorni con una preghiera completata: %d", "es": "Días con una oración terminada: %d", "pt": "Dias com uma oração concluída: %d", "nl": "Dagen met een voltooid gebed: %d", "sv": "Dagar med en avslutad bön: %d", "hr": "Dani s dovršenom molitvom: %d", "tr": "Dua bitirilen günler: %d"]
        t["ui_prayer_days"] = ["pl": "Dni modlitwy", "en": "Days of prayer", "la": "Dies orationis", "de": "Gebetstage", "fr": "Jours de prière", "it": "Giorni di preghiera", "es": "Días de oración", "pt": "Dias de oração", "nl": "Gebedsdagen", "sv": "Bönedagar", "hr": "Dani molitve", "tr": "Dua günleri"]
        t["ui_prayer_days_hint"] = ["pl": "Dzień liczy się, gdy modlitwa rozpoczęta danego dnia zostanie tego dnia ukończona.", "en": "A day counts when a prayer started that day is finished the same day.", "la": "Dies numeratur, cum oratio eo die incepta eodem die perficitur.", "de": "Ein Tag zählt, wenn ein an diesem Tag begonnenes Gebet am selben Tag beendet wird.", "fr": "Un jour compte lorsqu’une prière commencée ce jour-là est terminée le jour même.", "it": "Un giorno conta quando una preghiera iniziata quel giorno viene completata lo stesso giorno.", "es": "Un día cuenta cuando una oración empezada ese día se termina el mismo día.", "pt": "Um dia conta quando uma oração iniciada nesse dia é concluída no mesmo dia.", "nl": "Een dag telt als een gebed dat die dag is begonnen dezelfde dag wordt afgemaakt.", "sv": "En dag räknas när en bön som påbörjats den dagen avslutas samma dag.", "hr": "Dan se računa kada se molitva započeta tog dana dovrši istog dana.", "tr": "O gün başlanan bir dua aynı gün bitirildiğinde gün sayılır."]

        // Guide – 12 languages
        t["ui_guide"] = [
            "pl": "Instrukcja",
            "en": "Guide",
            "la": "Instructio",
            "de": "Anleitung",
            "fr": "Guide",
            "it": "Guida",
            "es": "Guía",
            "pt": "Guia",
            "nl": "Handleiding",
            "sv": "Guide",
            "hr": "Upute",
            "tr": "Kılavuz"
        ]
        t["guide_home_t"] = [
            "pl": "Ekran główny",
            "en": "Home screen",
            "la": "Pagina prima",
            "de": "Startbildschirm",
            "fr": "Écran d’accueil",
            "it": "Schermata iniziale",
            "es": "Pantalla de inicio",
            "pt": "Tela inicial",
            "nl": "Startscherm",
            "sv": "Startskärm",
            "hr": "Početni zaslon",
            "tr": "Ana ekran"
        ]
        t["guide_home_b"] = [
            "pl": "Po uruchomieniu przesuń palcem stronę tytułową w dowolną stronę. Kafelek „Modlitwy” otwiera wszystkie modlitwy: różaniec, różaniec z dopowiedzeniami, koronkę, nowennę pompejańską, Żywy Różaniec i Anioł Pański. Niżej widać ostatnie 7 dni z licznikiem dni modlitwy i serią oraz osiągnięcia. Globus zmienia naraz język aplikacji i wszystkich modlitw, zębatka otwiera ustawienia, a znak zapytania – tę instrukcję.",
            "en": "After launch, swipe the title screen in any direction. The “Prayers” tile opens all the prayers: the rosary, the rosary with additions, the chaplet, the Pompeian novena, the Living Rosary and the Angelus. Below you can see the last 7 days with your prayer day count and streak, and your achievements. The globe changes the language of the app and all prayers at once, the gear opens settings, and the question mark opens this guide.",
            "la": "Post initium paginam tituli in quamvis partem trahe. Tessera „Orationes” omnes orationes aperit: rosarium, rosarium cum additamentis, coronam, novenam Pompeianam, Rosarium Vivum et Angelum. Infra vides septem dies ultimos cum numero dierum orationis et serie, et praemia tua. Globus linguam applicationis et omnium orationum simul mutat, rota optiones aperit, signum interrogationis hanc instructionem.",
            "de": "Wische nach dem Start den Titelbildschirm in eine beliebige Richtung. Die Kachel „Gebete“ öffnet alle Gebete: den Rosenkranz, den Rosenkranz mit Einschüben, den Barmherzigkeitsrosenkranz, die Pompejanische Novene, den Lebendigen Rosenkranz und den Engel des Herrn. Darunter siehst du die letzten 7 Tage mit der Zahl der Gebetstage und deiner Serie sowie deine Erfolge. Der Globus ändert die Sprache der App und aller Gebete auf einmal, das Zahnrad öffnet die Einstellungen und das Fragezeichen diese Anleitung.",
            "fr": "Au lancement, fais glisser l’écran titre dans n’importe quelle direction. La tuile « Prières » ouvre toutes les prières : le rosaire, le rosaire avec ajouts, le chapelet, la neuvaine de Pompéi, le Rosaire vivant et l’Angélus. En dessous, tu vois les 7 derniers jours avec le nombre de jours de prière et ta série, ainsi que tes succès. Le globe change en une fois la langue de l’app et de toutes les prières, la roue dentée ouvre les réglages et le point d’interrogation ce guide.",
            "it": "All’avvio, scorri la schermata del titolo in qualsiasi direzione. Il riquadro «Preghiere» apre tutte le preghiere: il rosario, il rosario con le aggiunte, la coroncina, la novena di Pompei, il Rosario vivente e l’Angelus. Sotto vedi gli ultimi 7 giorni con il numero di giorni di preghiera e la serie, e i tuoi traguardi. Il globo cambia in una volta la lingua dell’app e di tutte le preghiere, l’ingranaggio apre le impostazioni e il punto interrogativo questa guida.",
            "es": "Al abrir la app, desliza la pantalla de título en cualquier dirección. El mosaico «Oraciones» abre todas las oraciones: el rosario, el rosario con añadidos, la coronilla, la novena de Pompeya, el Rosario viviente y el Ángelus. Debajo ves los últimos 7 días con el número de días de oración y tu racha, y tus logros. El globo cambia a la vez el idioma de la app y de todas las oraciones, el engranaje abre los ajustes y el signo de interrogación esta guía.",
            "pt": "Ao abrir o app, deslize a tela de título em qualquer direção. O bloco «Orações» abre todas as orações: o rosário, o rosário com acréscimos, o terço da misericórdia, a novena de Pompeia, o Rosário vivo e o Angelus. Abaixo você vê os últimos 7 dias com o número de dias de oração e a sequência, e suas conquistas. O globo muda de uma vez o idioma do app e de todas as orações, a engrenagem abre os ajustes e o ponto de interrogação este guia.",
            "nl": "Veeg na het starten het titelscherm in een willekeurige richting. De tegel ‘Gebeden’ opent alle gebeden: de rozenkrans, de rozenkrans met toevoegingen, de rozenkrans van de barmhartigheid, de Pompejaanse noveen, de Levende Rozenkrans en het Angelus. Daaronder zie je de laatste 7 dagen met het aantal gebedsdagen en je reeks, en je prestaties. De wereldbol wijzigt in één keer de taal van de app en alle gebeden, het tandwiel opent de instellingen en het vraagteken deze handleiding.",
            "sv": "Svep titelskärmen åt valfritt håll när appen startar. Rutan ”Böner” öppnar alla böner: rosenkransen, rosenkransen med tillägg, barmhärtighetens rosenkrans, den pompejanska novenan, den levande rosenkransen och Angelus. Nedanför ser du de senaste 7 dagarna med antalet bönedagar och din svit, samt dina utmärkelser. Jordgloben ändrar språket för appen och alla böner på en gång, kugghjulet öppnar inställningarna och frågetecknet den här guiden.",
            "hr": "Nakon pokretanja povuci naslovni zaslon prstom u bilo kojem smjeru. Pločica „Molitve” otvara sve molitve: krunicu, krunicu s dodacima, krunicu Božanskog milosrđa, pompejsku devetnicu, Živu krunicu i Anđeo Gospodnji. Ispod vidiš zadnjih 7 dana s brojem dana molitve i nizom te svoja postignuća. Globus odjednom mijenja jezik aplikacije i svih molitava, zupčanik otvara postavke, a upitnik ove upute.",
            "tr": "Uygulama açılınca başlık ekranını istediğin yöne kaydır. “Dualar” kutucuğu tüm duaları açar: tesbih, eklemeli tesbih, merhamet tespih duası, Pompey novenası, Yaşayan Tesbih ve Angelus. Altında dua günü sayısı ve serinle birlikte son 7 günü ve başarılarını görürsün. Küre uygulamanın ve tüm duaların dilini tek seferde değiştirir, dişli ayarları, soru işareti ise bu kılavuzu açar."
        ]
        t["guide_rosary_t"] = [
            "pl": "Różaniec",
            "en": "Rosary",
            "la": "Rosarium",
            "de": "Rosenkranz",
            "fr": "Rosaire",
            "it": "Rosario",
            "es": "Rosario",
            "pt": "Rosário",
            "nl": "Rozenkrans",
            "sv": "Rosenkrans",
            "hr": "Krunica",
            "tr": "Tesbih"
        ]
        t["guide_rosary_b"] = [
            "pl": "Najpierw wybierz część tajemnic – na górze jest ta sugerowana na dziś. Przed każdą dziesiątką zobaczysz tytuł tajemnicy i krótkie rozważanie. Przy każdej tajemnicy podany jest też jej owoc – łaska, o którą prosimy.",
            "en": "First choose a set of mysteries – the one suggested for today is at the top. Before each decade you will see the title of the mystery and a short meditation. Each mystery also shows its fruit – the grace we ask for.",
            "la": "Primum elige partem mysteriorum – summa est pars hodie suggesta. Ante singulas decades videbis titulum mysterii et brevem meditationem. Cuique mysterio etiam fructus adscribitur – gratia quam petimus.",
            "de": "Wähle zuerst die Geheimnisse – oben stehen die für heute empfohlenen. Vor jedem Gesätz siehst du den Titel des Geheimnisses und eine kurze Betrachtung. Zu jedem Geheimnis steht auch seine Frucht – die Gnade, um die wir bitten.",
            "fr": "Choisis d’abord une série de mystères – celle suggérée pour aujourd’hui est en haut. Avant chaque dizaine, tu verras le titre du mystère et une courte méditation. Chaque mystère indique aussi son fruit – la grâce que nous demandons.",
            "it": "Scegli prima una serie di misteri: in alto c’è quella consigliata per oggi. Prima di ogni decina vedrai il titolo del mistero e una breve meditazione. Ogni mistero indica anche il suo frutto – la grazia che chiediamo.",
            "es": "Primero elige una serie de misterios: arriba está la sugerida para hoy. Antes de cada decena verás el título del misterio y una breve meditación. Cada misterio muestra también su fruto: la gracia que pedimos.",
            "pt": "Primeiro escolha um conjunto de mistérios – no topo está o sugerido para hoje. Antes de cada dezena você verá o título do mistério e uma breve meditação. Cada mistério mostra também o seu fruto – a graça que pedimos.",
            "nl": "Kies eerst een reeks geheimen – bovenaan staat de reeks voor vandaag. Voor elk tientje zie je de titel van het geheim en een korte overweging. Bij elk geheim staat ook de vrucht – de genade waarom we vragen.",
            "sv": "Välj först en mysterieserie – den som föreslås för idag ligger överst. Före varje dekad ser du mysteriets titel och en kort betraktelse. Varje mysterium visar också sin frukt – den nåd vi ber om.",
            "hr": "Najprije odaberi otajstva – na vrhu su ona preporučena za danas. Prije svake desetice vidjet ćeš naslov otajstva i kratko razmatranje. Uz svako otajstvo naveden je i njegov plod – milost za koju molimo.",
            "tr": "Önce bir sır grubu seç – bugün için önerilen en üsttedir. Her onluktan önce sırrın başlığını ve kısa bir tefekkür görürsün. Her sırrın meyvesi de gösterilir – dilediğimiz lütuf."
        ]
        t["guide_praying_t"] = [
            "pl": "Podczas modlitwy",
            "en": "While praying",
            "la": "Inter orandum",
            "de": "Beim Beten",
            "fr": "Pendant la prière",
            "it": "Durante la preghiera",
            "es": "Durante la oración",
            "pt": "Durante a oração",
            "nl": "Tijdens het gebed",
            "sv": "Under bönen",
            "hr": "Tijekom molitve",
            "tr": "Dua sırasında"
        ]
        t["ui_counter_mode"] = ["pl": "Tryb liczenia", "en": "Counting mode", "la": "Modus numerandi", "de": "Zählmodus", "fr": "Mode comptage", "it": "Modalità conteggio", "es": "Modo de conteo", "pt": "Modo de contagem", "nl": "Telmodus", "sv": "Räkneläge", "hr": "Način brojanja", "tr": "Sayma modu"]
        t["ui_counter_hint"] = ["pl": "Stuknij w dowolnym miejscu – kolejny paciorek. Przesuń w prawo – wstecz.", "en": "Tap anywhere for the next bead. Swipe right to go back.", "la": "Ubivis tange – granum sequens. Dextrorsum trahe – retro.", "de": "Tippe irgendwo für die nächste Perle. Nach rechts wischen – zurück.", "fr": "Touche n’importe où pour le grain suivant. Balaie vers la droite pour revenir.", "it": "Tocca ovunque per il grano successivo. Scorri a destra per tornare indietro.", "es": "Toca en cualquier lugar para la siguiente cuenta. Desliza a la derecha para volver.", "pt": "Toque em qualquer lugar para a conta seguinte. Deslize para a direita para voltar.", "nl": "Tik ergens voor de volgende kraal. Veeg naar rechts om terug te gaan.", "sv": "Tryck var som helst för nästa pärla. Svep åt höger för att gå tillbaka.", "hr": "Dodirni bilo gdje za sljedeće zrno. Povuci udesno za natrag.", "tr": "Sonraki tane için herhangi bir yere dokun. Geri gitmek için sağa kaydır."]
        t["ui_counter_hint_steps"] = ["pl": "Stuknij w dowolnym miejscu – dalej. Przesuń w prawo – wstecz.", "en": "Tap anywhere to go on. Swipe right to go back.", "la": "Ubivis tange – procede. Dextrorsum trahe – retro.", "de": "Tippe irgendwo, um weiterzugehen. Nach rechts wischen – zurück.", "fr": "Touche n’importe où pour continuer. Balaie vers la droite pour revenir.", "it": "Tocca ovunque per andare avanti. Scorri a destra per tornare indietro.", "es": "Toca en cualquier lugar para seguir. Desliza a la derecha para volver.", "pt": "Toque em qualquer lugar para continuar. Deslize para a direita para voltar.", "nl": "Tik ergens om verder te gaan. Veeg naar rechts om terug te gaan.", "sv": "Tryck var som helst för att gå vidare. Svep åt höger för att gå tillbaka.", "hr": "Dodirni bilo gdje za dalje. Povuci udesno za natrag.", "tr": "Devam etmek için herhangi bir yere dokun. Geri gitmek için sağa kaydır."]
        t["guide_praying_b"] = [
            "pl": "Przesuwaj karty palcem albo używaj przycisków ze strzałkami na dole. Koraliki pokazują miejsce w dziesiątce. Stuknij licznik u góry, np. „12 / 80”, aby zobaczyć listę wszystkich kroków i przejść do wybranego. Strzałka w prawym górnym rogu zaczyna od nowa. Tryb liczenia (ikona dłoni) wygasza tekst – przydaje się, gdy modlisz się z różańcem w ręku: stuknięcie w dowolnym miejscu to kolejny paciorek, a wibracja wyczuwalnie zaznacza nową dziesiątkę.",
            "en": "Swipe the cards or use the arrow buttons at the bottom. The beads show your place in the decade. Tap the counter at the top, e.g. “12 / 80”, to see a list of all steps and jump to any of them. The arrow in the top right corner starts over. Counting mode (the hand icon) hides the text – useful when you pray with a rosary in hand: a tap anywhere is the next bead, and a stronger vibration marks each new decade.",
            "la": "Chartulas trahe aut globulis sagittarum infra utere. Grana locum tuum in decade monstrant. Numeratorem supra tange, e.g. «12 / 80», ut omnes gradus videas et ad quemlibet transeas. Sagitta in angulo dextro superiore ab initio incipit. Modus numerandi (icon manus) textum celat – utilis, cum rosarium in manu tenens oras: tactus ubivis granum sequens est, et vibratio fortior novam decadem notat.",
            "de": "Wische über die Karten oder nutze die Pfeiltasten unten. Die Perlen zeigen deine Stelle im Gesätz. Tippe oben auf den Zähler, z. B. „12 / 80“, um alle Schritte zu sehen und zu einem beliebigen zu springen. Der Pfeil oben rechts beginnt von vorn. Der Zählmodus (Hand-Symbol) blendet den Text aus – praktisch, wenn du mit dem Rosenkranz in der Hand betest: Ein Tippen irgendwo ist die nächste Perle, ein stärkeres Vibrieren markiert jedes neue Gesätz.",
            "fr": "Fais glisser les cartes ou utilise les boutons fléchés en bas. Les grains montrent où tu en es dans la dizaine. Touche le compteur en haut, par ex. « 12 / 80 », pour voir toutes les étapes et aller à celle de ton choix. La flèche en haut à droite recommence depuis le début. Le mode comptage (icône de la main) masque le texte – utile quand tu pries avec un chapelet en main : une touche n’importe où passe au grain suivant, et une vibration plus forte marque chaque nouvelle dizaine.",
            "it": "Scorri le schede o usa i pulsanti con le frecce in basso. I grani mostrano il punto della decina. Tocca il contatore in alto, ad es. «12 / 80», per vedere tutti i passi e andare a quello che vuoi. La freccia in alto a destra ricomincia da capo. La modalità conteggio (icona della mano) nasconde il testo – utile quando preghi con la corona in mano: un tocco ovunque è il grano successivo e una vibrazione più forte segna ogni nuova decina.",
            "es": "Desliza las tarjetas o usa los botones de flecha de abajo. Las cuentas muestran tu lugar en la decena. Toca el contador de arriba, p. ej. «12 / 80», para ver todos los pasos e ir al que quieras. La flecha de arriba a la derecha empieza de nuevo. El modo de conteo (icono de la mano) oculta el texto – útil cuando rezas con el rosario en la mano: un toque en cualquier lugar es la siguiente cuenta y una vibración más fuerte marca cada nuevo misterio.",
            "pt": "Deslize os cartões ou use os botões de seta embaixo. As contas mostram seu lugar na dezena. Toque no contador em cima, p. ex. «12 / 80», para ver todos os passos e ir a qualquer um deles. A seta no canto superior direito recomeça. O modo de contagem (ícone da mão) oculta o texto – útil quando reza com o terço na mão: um toque em qualquer lugar é a conta seguinte e uma vibração mais forte marca cada nova dezena.",
            "nl": "Veeg over de kaarten of gebruik de pijlknoppen onderaan. De kralen tonen je plaats in het tientje. Tik bovenaan op de teller, bijv. ‘12 / 80’, om alle stappen te zien en naar een stap naar keuze te gaan. De pijl rechtsboven begint opnieuw. De telmodus (handpictogram) verbergt de tekst – handig als je bidt met een rozenkrans in de hand: een tik ergens is de volgende kraal, en een sterkere trilling markeert elk nieuw tientje.",
            "sv": "Svep korten eller använd pilknapparna längst ner. Pärlorna visar var du är i dekaden. Tryck på räknaren högst upp, t.ex. ”12 / 80”, för att se alla steg och hoppa till valfritt. Pilen uppe till höger börjar om. Räkneläget (handikonen) döljer texten – praktiskt när du ber med radbandet i handen: ett tryck var som helst är nästa pärla, och en starkare vibration markerar varje ny dekad.",
            "hr": "Povlači kartice prstom ili koristi gumbe sa strelicama na dnu. Zrnca pokazuju tvoje mjesto u desetici. Dodirni brojač na vrhu, npr. „12 / 80”, da vidiš sve korake i prijeđeš na bilo koji. Strelica u gornjem desnom kutu počinje ispočetka. Način brojanja (ikona ruke) skriva tekst – korisno kad moliš s krunicom u ruci: dodir bilo gdje je sljedeće zrno, a jača vibracija označava svaku novu deseticu.",
            "tr": "Kartları kaydır ya da alttaki ok düğmelerini kullan. Boncuklar onluktaki yerini gösterir. Tüm adımları görmek ve istediğine geçmek için üstteki sayaca dokun, ör. “12 / 80”. Sağ üstteki ok baştan başlatır. Sayma modu (el simgesi) metni gizler – elinde tesbihle dua ederken kullanışlıdır: herhangi bir yere dokunmak sonraki tanedir, daha güçlü bir titreşim her yeni onluğu belirtir."
        ]
        t["guide_finish_t"] = [
            "pl": "Zakończenie i przerwa",
            "en": "Finishing and pausing",
            "la": "Finis et intermissio",
            "de": "Beenden und Pausieren",
            "fr": "Terminer et faire une pause",
            "it": "Concludere e interrompere",
            "es": "Terminar y pausar",
            "pt": "Concluir e pausar",
            "nl": "Afronden en onderbreken",
            "sv": "Avsluta och pausa",
            "hr": "Završetak i prekid",
            "tr": "Bitirme ve ara verme"
        ]
        t["guide_finish_b"] = [
            "pl": "Modlitwa trafia do historii dopiero po przycisku „Zakończ” na ostatniej karcie. Potem zobaczysz podsumowanie, które możesz udostępnić jako obrazek – także po każdej części i całym dniu nowenny. Możesz wyjść w dowolnym momencie – aplikacja zapamięta miejsce i oznaczy modlitwę jako „Wznów”.",
            "en": "A prayer is added to your history only after you tap “Finish” on the last card. You then see a summary that you can share as an image – also after each part and each full day of the novena. You can leave at any time – the app remembers your place and marks the prayer “Resume”.",
            "la": "Oratio in historiam tantum post globulum «Finis» in ultima chartula additur. Deinde summarium vides, quod ut imaginem communicare potes – etiam post singulas partes et totum diem novenae. Quovis tempore exire potes – applicatio locum meminit et orationem «Resume» notat.",
            "de": "Ein Gebet wird erst gespeichert, wenn du auf der letzten Karte „Beenden“ tippst. Danach siehst du eine Zusammenfassung, die du als Bild teilen kannst – auch nach jedem Teil und jedem ganzen Tag der Novene. Du kannst jederzeit aufhören – die App merkt sich die Stelle und zeigt „Fortsetzen“.",
            "fr": "Une prière est enregistrée seulement quand tu touches « Terminer » sur la dernière carte. Tu vois ensuite un résumé que tu peux partager en image – aussi après chaque partie et chaque journée complète de la neuvaine. Tu peux quitter à tout moment – l’app retient où tu en étais et affiche « Reprendre ».",
            "it": "Una preghiera viene salvata solo quando tocchi «Termina» sull’ultima scheda. Poi vedi un riepilogo che puoi condividere come immagine – anche dopo ogni parte e ogni giorno completo della novena. Puoi uscire quando vuoi – l’app ricorda il punto e mostra «Riprendi».",
            "es": "Una oración se guarda solo cuando tocas «Terminar» en la última tarjeta. Después ves un resumen que puedes compartir como imagen – también tras cada parte y cada día completo de la novena. Puedes salir cuando quieras – la app recuerda dónde estabas y muestra «Reanudar».",
            "pt": "Uma oração só é salva quando você toca em «Concluir» no último cartão. Depois você vê um resumo que pode compartilhar como imagem – também após cada parte e cada dia completo da novena. Você pode sair a qualquer momento – o app lembra onde você parou e mostra «Retomar».",
            "nl": "Een gebed wordt pas opgeslagen als je op de laatste kaart op ‘Afronden’ tikt. Daarna zie je een samenvatting die je als afbeelding kunt delen – ook na elk deel en elke volledige dag van de noveen. Je kunt op elk moment stoppen – de app onthoudt waar je was en toont ‘Hervatten’.",
            "sv": "En bön sparas först när du trycker på ”Avsluta” på sista kortet. Sedan ser du en sammanfattning som du kan dela som bild – även efter varje del och varje hel dag av novenan. Du kan sluta när som helst – appen minns var du var och visar ”Fortsätt”.",
            "hr": "Molitva se sprema tek kad na zadnjoj kartici dodirneš „Završi”. Zatim vidiš sažetak koji možeš podijeliti kao sliku – i nakon svakog dijela i cijelog dana devetnice. Možeš izaći bilo kada – aplikacija pamti mjesto i prikazuje „Nastavi”.",
            "tr": "Bir dua, son kartta “Bitir”e dokunduktan sonra kaydedilir. Ardından resim olarak paylaşabileceğin bir özet görürsün – novenanın her bölümünden ve her tam gününden sonra da. İstediğin zaman çıkabilirsin – uygulama yerini hatırlar ve “Devam et” gösterir."
        ]
        t["guide_outside_t"] = [
            "pl": "Odmówione poza aplikacją",
            "en": "Prayed outside the app",
            "la": "Extra applicationem oratum",
            "de": "Außerhalb der App gebetet",
            "fr": "Priée en dehors de l’app",
            "it": "Pregata fuori dall’app",
            "es": "Rezada fuera de la app",
            "pt": "Rezada fora do app",
            "nl": "Buiten de app gebeden",
            "sv": "Bett utanför appen",
            "hr": "Izmoljeno izvan aplikacije",
            "tr": "Uygulama dışında okundu"
        ]
        t["guide_outside_b"] = [
            "pl": "Jeśli modlitwa została odmówiona gdzie indziej, np. w kościele, otwórz ją i stuknij ✓ u góry ekranu modlitwy. Po potwierdzeniu trafi do historii i zostanie wliczona do dni modlitwy, serii i osiągnięć – bez przechodzenia przez wszystkie karty. W historii jest oznaczona jako „poza aplikacją”. Zaznaczaj ją zgodnie z sumieniem. Modlitwę możesz też dopisać później: w historii stuknij dany dzień i wybierz „Dodaj odmówioną modlitwę” (różaniec lub koronkę). Taki wpis usuniesz, przytrzymując go. Dni modlitwy, seria i osiągnięcia przeliczą się same. Przyszłych dni nie można uzupełniać, a nowennę pompejańską zaznacza się tylko w dniu modlitwy, bo ma własny licznik dni. Wpis dopisany do minionego dnia nie ma godziny, więc nie liczy się do osiągnięć zależnych od pory dnia.",
            "en": "If a prayer was prayed somewhere else, e.g. in church, open it and tap ✓ at the top of the prayer screen. After you confirm, it is added to your history and counts towards days of prayer, streaks and achievements – without going through all the cards. In the history it is marked “outside the app”. Mark it in good conscience. You can also add a prayer later: in the history, tap the day and choose “Add a prayer you prayed” (the rosary or the chaplet). Touch and hold such an entry to delete it. Days of prayer, your streak and achievements are recalculated automatically. Future days can’t be filled in, and the Pompeian novena can only be marked on the day itself, because it has its own day count. An entry added to an earlier day has no time, so it doesn’t count towards time-of-day achievements.",
            "la": "Si oratio alibi orata est, exempli gratia in ecclesia, eam aperi et ✓ in summa pagina orationis tange. Postquam confirmaveris, in historiam additur et ad dies orationis, dies continuos et praemia numeratur – sine omnibus chartulis percurrendis. In historia «extra applicationem» notatur. Secundum conscientiam nota. Orationem etiam postea addere potes: in historia diem tange et «Adde orationem oratam» elige (rosarium vel coronulam). Talem inscriptionem diu premendo deles. Dies orationis, dies continui et praemia sponte denuo computantur. Dies futuri compleri non possunt, et novena Pompeiana tantum ipso die notatur, quia suum dierum numerum habet. Inscriptio diei praeterito addita horam non habet, itaque ad praemia horae diei non numeratur.",
            "de": "Wenn ein Gebet anderswo gebetet wurde, z. B. in der Kirche, öffne es und tippe oben auf dem Gebetsbildschirm auf ✓. Nach der Bestätigung wird es im Verlauf gespeichert und zählt für Gebetstage, Serien und Erfolge – ohne alle Karten durchzugehen. Im Verlauf ist es mit „außerhalb der App“ gekennzeichnet. Markiere es nach bestem Gewissen. Du kannst ein Gebet auch später nachtragen: Tippe im Verlauf auf den Tag und wähle „Gebetetes Gebet hinzufügen“ (Rosenkranz oder Barmherzigkeitsrosenkranz). Halte einen solchen Eintrag gedrückt, um ihn zu löschen. Gebetstage, Serie und Erfolge werden automatisch neu berechnet. Künftige Tage lassen sich nicht nachtragen, und die Pompeji-Novene kann nur am Tag selbst markiert werden, weil sie ihre eigene Tageszählung hat. Ein nachgetragener Eintrag für einen früheren Tag hat keine Uhrzeit und zählt daher nicht für Erfolge, die von der Tageszeit abhängen.",
            "fr": "Si une prière a été priée ailleurs, par exemple à l’église, ouvre-la et touche ✓ en haut de l’écran de prière. Après confirmation, elle est ajoutée à l’historique et compte pour les jours de prière, les séries et les succès – sans passer par toutes les cartes. Dans l’historique, elle est marquée « hors de l’app ». Marque-la en conscience. Tu peux aussi ajouter une prière plus tard : dans l’historique, touche le jour et choisis « Ajouter une prière priée » (le chapelet ou le chapelet de la Miséricorde). Maintiens le doigt sur une telle entrée pour la supprimer. Les jours de prière, la série et les succès sont recalculés automatiquement. Les jours futurs ne peuvent pas être complétés, et la neuvaine de Pompéi ne se marque que le jour même, car elle a son propre décompte de jours. Une entrée ajoutée à un jour passé n’a pas d’heure ; elle ne compte donc pas pour les succès liés au moment de la journée.",
            "it": "Se una preghiera è stata pregata altrove, ad esempio in chiesa, aprila e tocca ✓ in alto nella schermata della preghiera. Dopo la conferma viene aggiunta alla cronologia e conta per i giorni di preghiera, le serie e i traguardi – senza scorrere tutte le schede. Nella cronologia è indicata come «fuori dall’app». Segnala secondo coscienza. Puoi anche aggiungere una preghiera in seguito: nella cronologia tocca il giorno e scegli «Aggiungi una preghiera recitata» (il rosario o la coroncina). Tieni premuta una voce simile per eliminarla. I giorni di preghiera, la serie e i traguardi vengono ricalcolati automaticamente. I giorni futuri non si possono completare e la novena di Pompei si segna solo nel giorno stesso, perché ha un proprio conteggio dei giorni. Una voce aggiunta a un giorno passato non ha orario, quindi non conta per i traguardi legati al momento della giornata.",
            "es": "Si una oración se rezó en otro lugar, por ejemplo en la iglesia, ábrela y toca ✓ arriba en la pantalla de la oración. Tras confirmar, se añade al historial y cuenta para los días de oración, las rachas y los logros – sin pasar por todas las tarjetas. En el historial aparece como «fuera de la app». Márcala según tu conciencia. También puedes añadir una oración más tarde: en el historial, toca el día y elige «Añadir una oración rezada» (el rosario o la coronilla). Mantén pulsada una entrada así para eliminarla. Los días de oración, la racha y los logros se recalculan automáticamente. Los días futuros no se pueden completar, y la novena de Pompeya solo se marca el mismo día, porque tiene su propio recuento de días. Una entrada añadida a un día anterior no tiene hora, así que no cuenta para los logros que dependen del momento del día.",
            "pt": "Se uma oração foi rezada em outro lugar, por exemplo na igreja, abra-a e toque em ✓ no topo da tela da oração. Depois de confirmar, ela é adicionada ao histórico e conta para os dias de oração, as sequências e as conquistas – sem passar por todos os cartões. No histórico ela aparece como «fora do app». Marque-a de acordo com a sua consciência. Você também pode adicionar uma oração depois: no histórico, toque no dia e escolha «Adicionar uma oração rezada» (o terço ou o terço da Misericórdia). Toque e segure um registro assim para excluí-lo. Os dias de oração, a sequência e as conquistas são recalculados automaticamente. Dias futuros não podem ser preenchidos, e a novena de Pompeia só é marcada no próprio dia, pois tem sua própria contagem de dias. Um registro adicionado a um dia anterior não tem horário, por isso não conta para conquistas que dependem do momento do dia.",
            "nl": "Als een gebed ergens anders is gebeden, bijvoorbeeld in de kerk, open het dan en tik bovenaan het gebedsscherm op ✓. Na bevestiging wordt het aan je geschiedenis toegevoegd en telt het mee voor gebedsdagen, reeksen en prestaties – zonder alle kaarten door te lopen. In de geschiedenis staat het als ‘buiten de app’. Markeer het naar eer en geweten. Je kunt een gebed ook later toevoegen: tik in de geschiedenis op de dag en kies ‘Gebeden gebed toevoegen’ (de rozenkrans of de barmhartigheidsrozenkrans). Houd zo’n vermelding ingedrukt om haar te verwijderen. Gebedsdagen, je reeks en prestaties worden automatisch opnieuw berekend. Toekomstige dagen kun je niet invullen, en de noveen van Pompeji markeer je alleen op de dag zelf, omdat die een eigen dagtelling heeft. Een vermelding die aan een eerdere dag is toegevoegd heeft geen tijd en telt dus niet mee voor prestaties die van het tijdstip afhangen.",
            "sv": "Om en bön har betts någon annanstans, till exempel i kyrkan, öppna den och tryck på ✓ överst på böneskärmen. När du bekräftar läggs den till i historiken och räknas till bönedagar, serier och utmärkelser – utan att gå igenom alla kort. I historiken märks den ”utanför appen”. Markera den med gott samvete. Du kan också lägga till en bön senare: tryck på dagen i historiken och välj ”Lägg till en bedd bön” (rosenkransen eller barmhärtighetskransen). Håll in en sådan post för att ta bort den. Bönedagar, serie och utmärkelser räknas om automatiskt. Framtida dagar går inte att fylla i, och Pompejinovenan markeras bara samma dag, eftersom den har en egen dagräkning. En post som läggs till en tidigare dag har ingen tid och räknas därför inte till utmärkelser som beror på tid på dygnet.",
            "hr": "Ako je molitva izmoljena negdje drugdje, npr. u crkvi, otvori je i dodirni ✓ na vrhu zaslona molitve. Nakon potvrde dodaje se u povijest i računa se u dane molitve, nizove i postignuća – bez prolaska kroz sve kartice. U povijesti je označena kao „izvan aplikacije”. Označi je savjesno. Molitvu možeš dodati i kasnije: u povijesti dodirni dan i odaberi „Dodaj izmoljenu molitvu” (krunicu ili krunicu Božanskog milosrđa). Takav unos izbrišeš dugim pritiskom. Dani molitve, niz i postignuća sami se ponovno izračunavaju. Buduće dane nije moguće popunjavati, a Pompejska devetnica označava se samo na sam dan jer ima vlastito brojanje dana. Unos dodan prošlom danu nema vrijeme, pa se ne računa u postignuća koja ovise o dobu dana.",
            "tr": "Bir dua başka bir yerde, örneğin kilisede okunduysa, onu aç ve dua ekranının üstündeki ✓ işaretine dokun. Onayladıktan sonra geçmişe eklenir ve tüm kartlardan geçmeden dua günlerine, serilere ve başarılara sayılır. Geçmişte “uygulama dışında” olarak işaretlenir. Vicdanına göre işaretle. Bir duayı sonradan da ekleyebilirsin: geçmişte güne dokun ve “Okunan bir dua ekle”yi seç (tespih ya da merhamet tespihi). Böyle bir kaydı silmek için üzerine basılı tut. Dua günleri, serin ve başarılar otomatik olarak yeniden hesaplanır. Gelecek günler doldurulamaz; Pompei novenası ise kendi gün sayacı olduğu için yalnızca o gün işaretlenebilir. Geçmiş bir güne eklenen kaydın saati yoktur, bu yüzden günün saatine bağlı başarılara sayılmaz."
        ]
        t["guide_settings_t"] = [
            "pl": "Ustawienia fabryczne",
            "en": "Factory settings",
            "la": "Optiones primigeniae",
            "de": "Werkseinstellungen",
            "fr": "Réglages d’usine",
            "it": "Impostazioni di fabbrica",
            "es": "Ajustes de fábrica",
            "pt": "Ajustes de fábrica",
            "nl": "Fabrieksinstellingen",
            "sv": "Fabriksinställningar",
            "hr": "Tvorničke postavke",
            "tr": "Fabrika ayarları"
        ]
        t["guide_settings_b"] = [
            "pl": "Na dole ustawień przycisk „Przywróć ustawienia fabryczne” przywraca wszystko jak po instalacji: wszędzie język systemu, motyw systemowy, fioletowa ikona, kolorowe kolory, czcionkę systemową, włączone dźwięki i wibracje oraz wyłączone przypomnienia i ekran blokady. Historia modlitw, postęp i osiągnięcia zostają nietknięte.",
            "en": "At the bottom of settings, “Restore factory settings” puts everything back as after installing: the system language everywhere, system theme, purple icon, color, system font, sounds and haptics on, reminders and Lock Screen off. Your prayer history, progress and achievements stay untouched.",
            "la": "In imo optionum globulus «Optiones primigenias restitue» omnia ut post installationem reponit: linguam systematis ubique, thema systematis, icon purpurea, colorata, typum litterarum systematis, sonos et vibrationes accensos, admonitiones et paginam clausam exstinctas. Historia orationum, progressus et praemia intacta manent.",
            "de": "Unten in den Einstellungen setzt „Werkseinstellungen wiederherstellen“ alles wie nach der Installation zurück: überall die Systemsprache, System-Thema, violettes Symbol, farbig, Systemschrift, Töne und Vibration an, Erinnerungen und Sperrbildschirm aus. Gebetsverlauf, Fortschritt und Erfolge bleiben unberührt.",
            "fr": "En bas des réglages, « Restaurer les réglages d’usine » remet tout comme après l’installation : la langue du système partout, thème du système, icône violette, couleur, police du système, sons et vibrations activés, rappels et écran verrouillé désactivés. L’historique de prière, la progression et les succès restent intacts.",
            "it": "In fondo alle impostazioni, «Ripristina le impostazioni di fabbrica» riporta tutto come dopo l’installazione: la lingua di sistema ovunque, tema di sistema, icona viola, a colori, carattere di sistema, suoni e vibrazioni attivi, promemoria e schermata di blocco disattivati. Cronologia, progressi e traguardi restano intatti.",
            "es": "Al final de los ajustes, «Restaurar los ajustes de fábrica» deja todo como tras la instalación: el idioma del sistema en todo, tema del sistema, icono morado, en color, fuente del sistema, sonidos y vibración activados, recordatorios y pantalla bloqueada desactivados. El historial, el progreso y los logros quedan intactos.",
            "pt": "No fim dos ajustes, «Restaurar os ajustes de fábrica» deixa tudo como após a instalação: o idioma do sistema em tudo, tema do sistema, ícone roxo, coloridas, fonte do sistema, sons e vibração ligados, lembretes e tela bloqueada desligados. O histórico, o progresso e as conquistas ficam intactos.",
            "nl": "Onderaan de instellingen zet ‘Fabrieksinstellingen herstellen’ alles terug zoals na de installatie: overal de systeemtaal, systeemthema, paars symbool, kleur, systeemlettertype, geluiden en trillingen aan, herinneringen en toegangsscherm uit. Je geschiedenis, voortgang en prestaties blijven onaangeroerd.",
            "sv": "Längst ned i inställningarna återställer ”Återställ fabriksinställningar” allt som efter installationen: systemspråket överallt, systemtema, lila symbol, färg, systemtypsnitt, ljud och vibrationer på, påminnelser och låsskärm av. Bönehistorik, framsteg och utmärkelser lämnas orörda.",
            "hr": "Na dnu postavki gumb „Vrati tvorničke postavke” vraća sve kao nakon instalacije: jezik sustava posvuda, sustavska tema, ljubičasta ikona, u boji, sustavski font, zvukovi i vibracija uključeni, podsjetnici i zaključani zaslon isključeni. Povijest molitava, napredak i postignuća ostaju netaknuti.",
            "tr": "Ayarların en altındaki “Fabrika ayarlarına dön” her şeyi kurulumdan sonraki haline getirir: her yerde sistem dili, sistem teması, mor simge, renkli, sistem yazı tipi, sesler ve titreşim açık, hatırlatıcılar ve kilit ekranı kapalı. Dua geçmişin, ilerlemen ve başarıların dokunulmadan kalır."
        ]
        t["guide_chaplet_t"] = [
            "pl": "Koronka do Miłosierdzia Bożego",
            "en": "Chaplet of Divine Mercy",
            "la": "Corona Divinae Misericordiae",
            "de": "Barmherzigkeitsrosenkranz",
            "fr": "Chapelet de la Divine Miséricorde",
            "it": "Coroncina della Divina Misericordia",
            "es": "Coronilla de la Divina Misericordia",
            "pt": "Terço da Divina Misericórdia",
            "nl": "Rozenkrans van de Goddelijke Barmhartigheid",
            "sv": "Barmhärtighetens Rosenkrans",
            "hr": "Krunica Božanskog Milosrđa",
            "tr": "Merhamet Tespih Duası"
        ]
        t["guide_chaplet_b"] = [
            "pl": "Prowadzi przez wszystkie modlitwy koronki, z pięcioma dziesiątkami na koralikach. Teksty koronki są dostępne we wszystkich językach aplikacji; wersja turecka nie zawiera dwóch modlitw nieobowiązkowych na końcu.",
            "en": "Guides you through all the prayers of the chaplet, with five decades on the beads. The chaplet texts are available in all app languages; the Turkish version does not include the two optional prayers at the end.",
            "la": "Te per omnes orationes coronae ducit, cum quinque decadibus in granis. Textus coronae omnibus linguis applicationis praesto sunt; versio Turcica duas orationes ad libitum in fine non continet.",
            "de": "Führt durch alle Gebete, mit fünf Gesätzen an den Perlen. Die Texte gibt es in allen Sprachen der App; die türkische Fassung enthält die zwei optionalen Gebete am Ende nicht.",
            "fr": "Il te guide à travers toutes les prières du chapelet, avec cinq dizaines sur les grains. Les textes sont disponibles dans toutes les langues de l’app ; la version turque ne contient pas les deux prières facultatives de la fin.",
            "it": "Ti guida in tutte le preghiere della coroncina, con cinque decine sui grani. I testi sono disponibili in tutte le lingue dell’app; la versione turca non contiene le due preghiere facoltative finali.",
            "es": "Te guía por todas las oraciones de la coronilla, con cinco decenas en las cuentas. Los textos están en todos los idiomas de la app; la versión turca no incluye las dos oraciones opcionales del final.",
            "pt": "Guia você por todas as orações do terço, com cinco dezenas nas contas. Os textos estão disponíveis em todos os idiomas do app; a versão turca não inclui as duas orações opcionais do final.",
            "nl": "Leidt je door alle gebeden, met vijf tientjes op de kralen. De teksten zijn beschikbaar in alle talen van de app; de Turkse versie bevat de twee optionele gebeden aan het einde niet.",
            "sv": "Leder dig genom alla böner, med fem dekader på pärlorna. Texterna finns på alla appens språk; den turkiska versionen saknar de två valfria bönerna i slutet.",
            "hr": "Vodi te kroz sve molitve krunice, s pet desetica na zrncima. Tekstovi su dostupni na svim jezicima aplikacije; turska verzija ne sadrži dvije neobavezne molitve na kraju.",
            "tr": "Boncuklarda beş onlukla tüm dualarda sana rehberlik eder. Metinler uygulamanın tüm dillerinde mevcuttur; Türkçe sürümde sondaki iki isteğe bağlı dua yoktur."
        ]
        t["guide_pompeian_t"] = [
            "pl": "Nowenna Pompejańska",
            "en": "Pompeian Novena",
            "la": "Novena Pompeiana",
            "de": "Pompejanische Novene",
            "fr": "Neuvaine de Pompéi",
            "it": "Novena di Pompei",
            "es": "Novena de Pompeya",
            "pt": "Novena de Pompeia",
            "nl": "Pompejaanse Noveen",
            "sv": "Pompejanska Novenan",
            "hr": "Pompejska Devetnica",
            "tr": "Pompey Novenası"
        ]
        t["guide_pompeian_b"] = [
            "pl": "Trwa 54 dni: 27 dni części błagalnej i 27 dziękczynnej. Każdego dnia odmawiasz trzy części różańca: radosną, bolesną i chwalebną. Po trzeciej aplikacja przechodzi do kolejnego dnia. Licznik wyzerujesz na dole ekranu.",
            "en": "It lasts 54 days: 27 days of petition and 27 of thanksgiving. Each day you pray three sets of mysteries: joyful, sorrowful and glorious. After the third, the app moves to the next day. You can reset the counter at the bottom of the screen.",
            "la": "Durat LIV dies: XXVII dies petitionis et XXVII gratiarum actionis. Cotidie tres partes rosarii oras: gaudiosam, dolorosam, gloriosam. Post tertiam applicatio ad diem sequentem transit. Numerum in imo paginae renovare potes.",
            "de": "Sie dauert 54 Tage: 27 Tage Bitte und 27 Tage Danksagung. Jeden Tag betest du drei Teile des Rosenkranzes: den freudenreichen, den schmerzhaften und den glorreichen. Nach dem dritten geht die App zum nächsten Tag. Den Zähler kannst du unten zurücksetzen.",
            "fr": "Elle dure 54 jours : 27 jours de demande et 27 d’action de grâce. Chaque jour, tu pries trois séries de mystères : joyeux, douloureux et glorieux. Après la troisième, l’app passe au jour suivant. Tu peux remettre le compteur à zéro en bas de l’écran.",
            "it": "Dura 54 giorni: 27 di richiesta e 27 di ringraziamento. Ogni giorno preghi tre serie di misteri: gaudiosi, dolorosi e gloriosi. Dopo la terza l’app passa al giorno successivo. Puoi azzerare il contatore in fondo alla schermata.",
            "es": "Dura 54 días: 27 de petición y 27 de acción de gracias. Cada día rezas tres series de misterios: gozosos, dolorosos y gloriosos. Después de la tercera, la app pasa al día siguiente. Puedes reiniciar el contador al final de la pantalla.",
            "pt": "Dura 54 dias: 27 de pedido e 27 de ação de graças. Todo dia você reza três conjuntos de mistérios: gozosos, dolorosos e gloriosos. Depois do terceiro, o app passa para o dia seguinte. Você pode zerar o contador no fim da tela.",
            "nl": "Die duurt 54 dagen: 27 dagen smeekbede en 27 dagen dankzegging. Elke dag bid je drie reeksen geheimen: blijde, droevige en glorierijke. Na de derde gaat de app naar de volgende dag. Onderaan het scherm kun je de teller terugzetten.",
            "sv": "Den varar i 54 dagar: 27 dagars bön och 27 dagars tacksägelse. Varje dag ber du tre mysterieserier: de glädjerika, smärtrika och ärorika. Efter den tredje går appen till nästa dag. Räknaren kan nollställas längst ner på skärmen.",
            "hr": "Traje 54 dana: 27 dana molbe i 27 dana zahvale. Svaki dan moliš tri dijela krunice: radosna, žalosna i slavna otajstva. Nakon trećeg aplikacija prelazi na sljedeći dan. Brojač možeš poništiti na dnu zaslona.",
            "tr": "54 gün sürer: 27 gün dilek ve 27 gün şükran. Her gün üç sır grubu dua edersin: neşe dolu, kederli ve görkemli. Üçüncüden sonra uygulama bir sonraki güne geçer. Sayacı ekranın altından sıfırlayabilirsin."
        ]
        t["guide_history_t"] = [
            "pl": "Historia",
            "en": "History",
            "la": "Historia",
            "de": "Verlauf",
            "fr": "Historique",
            "it": "Cronologia",
            "es": "Historial",
            "pt": "Histórico",
            "nl": "Geschiedenis",
            "sv": "Historik",
            "hr": "Povijest",
            "tr": "Geçmiş"
        ]
        t["ui_streak_protected"] = ["pl": "Seria chroniona – pomódl się dziś, aby ją utrzymać", "en": "Streak protected – pray today to keep it", "la": "Series custodita – hodie ora, ut eam serves", "de": "Serie geschützt – bete heute, um sie zu halten", "fr": "Série protégée – prie aujourd’hui pour la garder", "it": "Serie protetta – prega oggi per mantenerla", "es": "Racha protegida – reza hoy para mantenerla", "pt": "Sequência protegida – reze hoje para mantê-la", "nl": "Reeks beschermd – bid vandaag om hem te houden", "sv": "Sviten skyddad – be i dag för att behålla den", "hr": "Niz je zaštićen – pomoli se danas da ga zadržiš", "tr": "Seri korunuyor – sürdürmek için bugün dua et"]
        t["guide_history_b"] = [
            "pl": "Kalendarz pokazuje dni z modlitwą kolorowymi kropkami. Stuknij dzień, aby zobaczyć listę modlitw z godzinami. Dzień modlitwy liczy się, gdy modlitwa rozpoczęta danego dnia zostanie tego dnia ukończona – z takich dni powstaje licznik i seria dni z rzędu. Jeden opuszczony dzień w miesiącu nie przerywa serii – jest chroniony i liczy się do niej. Przycisk udostępniania wysyła krótkie podsumowanie.",
            "en": "The calendar marks days of prayer with colored dots. Tap a day to see its prayers and times. A day counts as a prayer day when a prayer started that day is finished the same day – these days make up the counter and your streak of days in a row. One missed day a month does not break the streak – it is protected and counts towards it. The share button sends a short summary.",
            "la": "Calendarium dies orationis punctis coloratis notat. Diem tange, ut orationes cum horis videas. Dies orationis numeratur, cum oratio eo die incepta eodem die perficitur – ex his diebus numerus et series dierum continuorum fiunt. Unus dies omissus in mense seriem non abrumpit – custoditur et in eam numeratur. Globulus communicandi breve summarium mittit.",
            "de": "Der Kalender markiert Gebetstage mit farbigen Punkten. Tippe auf einen Tag, um seine Gebete mit Uhrzeiten zu sehen. Ein Tag zählt als Gebetstag, wenn ein an diesem Tag begonnenes Gebet am selben Tag beendet wird – daraus entstehen der Zähler und deine Serie von Tagen in Folge. Ein verpasster Tag im Monat unterbricht die Serie nicht – er ist geschützt und zählt mit. Die Teilen-Taste sendet eine kurze Zusammenfassung.",
            "fr": "Le calendrier marque les jours de prière par des points colorés. Touche un jour pour voir ses prières et leurs heures. Un jour compte comme jour de prière quand une prière commencée ce jour-là est terminée le jour même – ces jours forment le compteur et ta série de jours d’affilée. Un jour manqué par mois n’interrompt pas la série – il est protégé et compte dans la série. Le bouton de partage envoie un court résumé.",
            "it": "Il calendario segna i giorni di preghiera con punti colorati. Tocca un giorno per vedere le preghiere e gli orari. Un giorno conta come giorno di preghiera quando una preghiera iniziata quel giorno viene completata lo stesso giorno – da questi giorni nascono il contatore e la serie di giorni di fila. Un giorno saltato al mese non interrompe la serie – è protetto e conta nella serie. Il pulsante di condivisione invia un breve riepilogo.",
            "es": "El calendario marca los días de oración con puntos de color. Toca un día para ver sus oraciones y horas. Un día cuenta como día de oración cuando una oración empezada ese día se termina el mismo día – con esos días se forman el contador y tu racha de días seguidos. Un día perdido al mes no rompe la racha – está protegido y cuenta en ella. El botón de compartir envía un breve resumen.",
            "pt": "O calendário marca os dias de oração com pontos coloridos. Toque em um dia para ver as orações e os horários. Um dia conta como dia de oração quando uma oração iniciada nesse dia é concluída no mesmo dia – esses dias formam o contador e a sua sequência de dias seguidos. Um dia perdido por mês não interrompe a sequência – fica protegido e conta para ela. O botão de compartilhar envia um breve resumo.",
            "nl": "De kalender markeert gebedsdagen met gekleurde stippen. Tik op een dag om de gebeden en tijden te zien. Een dag telt als gebedsdag als een gebed dat die dag is begonnen dezelfde dag wordt afgemaakt – uit die dagen bestaan de teller en je reeks dagen op rij. Eén gemiste dag per maand onderbreekt de reeks niet – die is beschermd en telt mee. De deelknop stuurt een korte samenvatting.",
            "sv": "Kalendern markerar bönedagar med färgade prickar. Tryck på en dag för att se dess böner och tider. En dag räknas som bönedag när en bön som påbörjats den dagen avslutas samma dag – av dessa dagar bildas räknaren och din svit av dagar i rad. En missad dag i månaden bryter inte sviten – den är skyddad och räknas med. Delningsknappen skickar en kort sammanfattning.",
            "hr": "Kalendar označava dane molitve obojenim točkama. Dodirni dan da vidiš molitve i vremena. Dan se računa kao dan molitve kada se molitva započeta tog dana dovrši istog dana – od tih dana nastaju brojač i niz dana zaredom. Jedan propušteni dan u mjesecu ne prekida niz – zaštićen je i računa se u niz. Gumb za dijeljenje šalje kratki sažetak.",
            "tr": "Takvim dua günlerini renkli noktalarla gösterir. Bir günün dualarını ve saatlerini görmek için o güne dokun. O gün başlanan bir dua aynı gün bitirildiğinde gün, dua günü sayılır – sayaç ve ardışık gün serin bu günlerden oluşur. Ayda bir kaçırılan gün seriyi bozmaz – korunur ve seriye sayılır. Paylaş düğmesi kısa bir özet gönderir."
        ]
        t["guide_achievements_t"] = [
            "pl": "Osiągnięcia",
            "en": "Achievements",
            "la": "Praemia",
            "de": "Erfolge",
            "fr": "Succès",
            "it": "Traguardi",
            "es": "Logros",
            "pt": "Conquistas",
            "nl": "Prestaties",
            "sv": "Utmärkelser",
            "hr": "Postignuća",
            "tr": "Başarılar"
        ]
        t["guide_achievements_b"] = [
            "pl": "Zdobywa się je za modlitwę: za kolejne różańce, koronki i Anioł Pański, dni modlitwy, serie dni z rzędu, nowennę, pierwsze piątki i soboty, modlitwę w intencjach, święta i szczególne chwile, np. Godzinę Miłosierdzia. Stuknij odznakę, aby zobaczyć szczegóły i postęp. Zdobyte osiągnięcie możesz udostępnić jako obrazek.",
            "en": "You earn them by praying: for more rosaries, chaplets and Angelus prayers, prayer days, streaks of days in a row, the novena, first Fridays and Saturdays, prayers for intentions, feasts and special moments such as the Hour of Mercy. Tap a badge to see details and progress. You can share an unlocked achievement as an image.",
            "la": "Orando ea acquiris: pro rosariis, coronis et Angelus, diebus orationis, seriebus dierum continuorum, novena, primis feriis sextis et sabbatis, orationibus ad intentiones, festis et momentis peculiaribus, ut Hora Misericordiae. Insigne tange, ut singula et progressum videas. Praemium adeptum ut imaginem communicare potes.",
            "de": "Du erhältst sie durch Beten: für weitere Rosenkränze, Barmherzigkeitsrosenkränze und Engel des Herrn, Gebetstage, Serien von Tagen in Folge, die Novene, Herz-Jesu-Freitage und Sühnesamstage, Gebete in Anliegen, Feste und besondere Momente wie die Stunde der Barmherzigkeit. Tippe auf ein Abzeichen, um Details und Fortschritt zu sehen. Einen freigeschalteten Erfolg kannst du als Bild teilen.",
            "fr": "Tu les obtiens en priant : pour les rosaires, chapelets et Angélus, les jours de prière, les séries de jours d’affilée, la neuvaine, les premiers vendredis et samedis, les prières à des intentions, les fêtes et des moments particuliers comme l’heure de la Miséricorde. Touche un badge pour voir les détails et la progression. Tu peux partager un succès débloqué sous forme d’image.",
            "it": "Li ottieni pregando: per rosari, coroncine e Angelus, giorni di preghiera, serie di giorni di fila, la novena, i primi venerdì e sabati, le preghiere per intenzioni, le feste e momenti speciali come l’Ora della Misericordia. Tocca un badge per vedere dettagli e progressi. Puoi condividere un traguardo sbloccato come immagine.",
            "es": "Los consigues rezando: por rosarios, coronillas y Ángelus, días de oración, rachas de días seguidos, la novena, los primeros viernes y sábados, las oraciones por intenciones, las fiestas y momentos especiales como la Hora de la Misericordia. Toca una insignia para ver los detalles y el progreso. Puedes compartir un logro desbloqueado como imagen.",
            "pt": "Você as conquista rezando: por rosários, terços e Angelus, dias de oração, sequências de dias seguidos, a novena, as primeiras sextas-feiras e sábados, orações por intenções, festas e momentos especiais como a Hora da Misericórdia. Toque em um emblema para ver detalhes e progresso. Você pode compartilhar uma conquista desbloqueada como imagem.",
            "nl": "Je verdient ze door te bidden: voor rozenkransen, het Angelus, dagen van gebed, reeksen dagen op rij, de noveen, eerste vrijdagen en zaterdagen, gebeden voor intenties, feestdagen en bijzondere momenten zoals het Uur van de Barmhartigheid. Tik op een badge voor details en voortgang. Een behaalde prestatie kun je als afbeelding delen.",
            "sv": "Du får dem genom att be: för rosenkransar, Angelus, bönedagar, sviter av dagar i rad, novenan, första fredagar och lördagar, böner för avsikter, högtider och särskilda stunder som Barmhärtighetens timme. Tryck på ett märke för att se detaljer och framsteg. En upplåst utmärkelse kan du dela som bild.",
            "hr": "Osvajaju se molitvom: za krunice, Anđeo Gospodnji, dane molitve, nizove dana zaredom, devetnicu, prve petke i subote, molitve na nakane, blagdane i posebne trenutke poput Časa milosrđa. Dodirni značku da vidiš pojedinosti i napredak. Osvojeno postignuće možeš podijeliti kao sliku.",
            "tr": "Dua ederek kazanırsın: tesbihler, merhamet tespih duaları ve Angelus, dua günleri, ardışık gün serileri, novena, ilk Cuma ve Cumartesiler, niyetler için dualar, bayramlar ve Merhamet Saati gibi özel anlar için. Ayrıntıları ve ilerlemeyi görmek için bir rozete dokun. Açılan bir başarıyı resim olarak paylaşabilirsin."
        ]
        t["guide_languages_t"] = [
            "pl": "Języki",
            "en": "Languages",
            "la": "Linguae",
            "de": "Sprachen",
            "fr": "Langues",
            "it": "Lingue",
            "es": "Idiomas",
            "pt": "Idiomas",
            "nl": "Talen",
            "sv": "Språk",
            "hr": "Jezici",
            "tr": "Diller"
        ]
        t["guide_languages_b"] = [
            "pl": "Globus na ekranie głównym zmienia naraz wszystkie języki. W ustawieniach wybierzesz osobno język aplikacji, różańca, nowenny i koronki. Wybór zostaje po ponownym uruchomieniu. Domyślnie aplikacja używa języka systemu – na górze listy, pod nagłówkiem „Systemowy” – a jeśli go nie obsługuje, angielskiego. Wybranie języka systemu sprawia, że aplikacja znów podąża za telefonem, tak jak motyw systemowy. „Przywróć język domyślny” ustawia go wszędzie.",
            "en": "The globe on the home screen changes all languages at once. In settings you can choose the language of the app, the rosary, the novena and the chaplet separately. Your choice stays after restarting. By default the app uses the system language – at the top of the list, under “System” – or English if the app doesn’t support it. Choosing the system language makes the app follow the phone again, like the system theme. “Restore default language” brings it back everywhere.",
            "la": "Globus in pagina prima omnes linguas simul mutat. In optionibus separatim eligis linguam applicationis, rosarii, novenae et coronae. Electio post iteratam initiationem manet. Ex praedefinito applicatio lingua systematis utitur – in summo indice, sub titulo «Systematis» – aut Anglica, si eam non habet. Lingua systematis electa, applicatio iterum telephonum sequitur, sicut thema systematis. «Linguam praedefinitam restitue» eam ubique reponit.",
            "de": "Der Globus auf dem Startbildschirm ändert alle Sprachen auf einmal. In den Einstellungen wählst du die Sprache der App, des Rosenkranzes, der Novene und des Barmherzigkeitsrosenkranzes getrennt. Die Auswahl bleibt nach dem Neustart erhalten. Standardmäßig nutzt die App die Systemsprache – ganz oben in der Liste, unter „System“ – oder Englisch, wenn sie diese nicht unterstützt. Wählst du die Systemsprache, folgt die App wieder dem iPhone, wie beim System-Thema. „Standardsprache wiederherstellen“ stellt sie überall wieder her.",
            "fr": "Le globe de l’écran d’accueil change toutes les langues en une fois. Dans les réglages, tu choisis séparément la langue de l’app, du rosaire, de la neuvaine et du chapelet. Ton choix est conservé après redémarrage. Par défaut, l’app utilise la langue du système – en haut de la liste, sous « Système » – ou l’anglais si elle ne la prend pas en charge. En choisissant la langue du système, l’app suit de nouveau le téléphone, comme avec le thème du système. « Rétablir la langue par défaut » la remet partout.",
            "it": "Il globo nella schermata iniziale cambia tutte le lingue in una volta. Nelle impostazioni scegli separatamente la lingua dell’app, del rosario, della novena e della coroncina. La scelta resta anche dopo il riavvio. Di norma l’app usa la lingua di sistema – in cima alla lista, sotto «Sistema» – oppure l’inglese se non la supporta. Scegliendo la lingua di sistema, l’app torna a seguire il telefono, come con il tema di sistema. «Ripristina la lingua predefinita» la reimposta ovunque.",
            "es": "El globo de la pantalla de inicio cambia todos los idiomas a la vez. En los ajustes eliges por separado el idioma de la app, del rosario, de la novena y de la coronilla. La elección se mantiene al reiniciar. Por defecto, la app usa el idioma del sistema – arriba en la lista, bajo «Sistema» – o el inglés si no lo admite. Al elegir el idioma del sistema, la app vuelve a seguir al teléfono, como con el tema del sistema. «Restaurar el idioma predeterminado» lo vuelve a poner en todo.",
            "pt": "O globo da tela inicial muda todos os idiomas de uma vez. Nos ajustes você escolhe separadamente o idioma do app, do rosário, da novena e do terço. A escolha continua após reiniciar. Por padrão, o app usa o idioma do sistema – no topo da lista, em «Sistema» – ou o inglês, se não o suportar. Ao escolher o idioma do sistema, o app volta a seguir o telefone, como no tema do sistema. «Restaurar o idioma padrão» o coloca de volta em tudo.",
            "nl": "De wereldbol op het startscherm wijzigt alle talen in één keer. In de instellingen kies je apart de taal van de app, de rozenkrans, de noveen en de rozenkrans van de barmhartigheid. Je keuze blijft na herstarten. Standaard gebruikt de app de systeemtaal – bovenaan de lijst, onder ‘Systeem’ – of Engels als de app die niet ondersteunt. Kies je de systeemtaal, dan volgt de app weer je telefoon, net als bij het systeemthema. ‘Standaardtaal herstellen’ zet die overal terug.",
            "sv": "Jordgloben på startskärmen ändrar alla språk på en gång. I inställningarna väljer du separat språk för appen, rosenkransen, novenan och barmhärtighetens rosenkrans. Valet sparas efter omstart. Som standard använder appen systemspråket – överst i listan, under ”System” – eller engelska om appen inte stöder det. Väljer du systemspråket följer appen telefonen igen, som med systemtemat. ”Återställ standardspråk” sätter tillbaka det överallt.",
            "hr": "Globus na početnom zaslonu odjednom mijenja sve jezike. U postavkama zasebno biraš jezik aplikacije, krunice, devetnice i krunice milosrđa. Izbor ostaje i nakon ponovnog pokretanja. Zadano aplikacija koristi jezik sustava – na vrhu popisa, pod „Sustav” – ili engleski ako ga ne podržava. Odabirom jezika sustava aplikacija ponovno prati telefon, kao i kod sustavske teme. „Vrati zadani jezik” vraća ga posvuda.",
            "tr": "Ana ekrandaki küre tüm dilleri tek seferde değiştirir. Ayarlarda uygulama, tesbih, novena ve merhamet tespih duası dilini ayrı ayrı seçersin. Seçimin yeniden başlatınca da kalır. Uygulama varsayılan olarak sistem dilini kullanır – listenin en üstünde, “Sistem” başlığı altında – desteklemiyorsa İngilizceyi. Sistem dilini seçtiğinde uygulama, sistem temasında olduğu gibi yeniden telefonu izler. “Varsayılan dili geri yükle” onu her yerde geri getirir."
        ]
        t["guide_siri_t"] = ["pl": "Siri i Skróty", "en": "Siri and Shortcuts", "la": "Siri et Compendia", "de": "Siri und Kurzbefehle",
                             "fr": "Siri et Raccourcis", "it": "Siri e Comandi", "es": "Siri y Atajos", "pt": "Siri e Atalhos",
                             "nl": "Siri en Opdrachten", "sv": "Siri och Genvägar", "hr": "Siri i Prečaci", "tr": "Siri ve Kestirmeler"]
        t["guide_siri_b"] = [
            "pl": "Powiedz „Hej Siri, odmów różaniec w Pray” albo wyszukaj „różaniec” w wyszukiwarce telefonu. W aplikacji Skróty znajdziesz gotowe skróty: różaniec (z tajemnicami dnia lub wybranymi), koronkę, nowennę pompejańską i serię dni modlitwy – możesz je dodać do automatyzacji, np. codziennie o tej samej porze.",
            "en": "Say “Hey Siri, pray the rosary in Pray” or search for “rosary” on your iPhone. The Shortcuts app has ready-made shortcuts: the rosary (with the mysteries of the day or the ones you choose), the chaplet, the Pompeian Novena and your prayer streak – you can add them to an automation, e.g. every day at the same time.",
            "la": "Dic «Hey Siri» cum mandato vel quaere «rosarium» in telephono. In applicatione Compendia inveniuntur compendia parata: rosarium (cum mysteriis diei vel electis), corona, novena Pompeiana et series dierum orationis – ea in automationem addere potes, e.g. cotidie eadem hora.",
            "de": "Sag „Hey Siri, bete den Rosenkranz in Pray“ oder suche auf dem iPhone nach „Rosenkranz“. In der App Kurzbefehle findest du fertige Kurzbefehle: Rosenkranz (mit den Geheimnissen des Tages oder deiner Wahl), Barmherzigkeitsrosenkranz, pompejanische Novene und Gebetsserie – du kannst sie in eine Automation einbauen, z. B. täglich zur gleichen Zeit.",
            "fr": "Dis « Dis Siri, prier le rosaire dans Pray » ou cherche « rosaire » sur ton iPhone. L’app Raccourcis propose des raccourcis prêts : le rosaire (avec les mystères du jour ou ceux de ton choix), le chapelet, la neuvaine de Pompéi et ta série de prière – tu peux les ajouter à une automatisation, p. ex. chaque jour à la même heure.",
            "it": "Di’ «Ehi Siri, prega il rosario con Pray» o cerca «rosario» sull’iPhone. Nell’app Comandi trovi comandi pronti: il rosario (con i misteri del giorno o quelli scelti), la coroncina, la novena di Pompei e la tua serie di preghiera – puoi aggiungerli a un’automazione, ad es. ogni giorno alla stessa ora.",
            "es": "Di «Oye Siri, rezar el rosario en Pray» o busca «rosario» en tu iPhone. La app Atajos tiene atajos listos: el rosario (con los misterios del día o los que elijas), la coronilla, la novena de Pompeya y tu racha de oración; puedes añadirlos a una automatización, p. ej. cada día a la misma hora.",
            "pt": "Diga «E aí Siri, rezar o rosário no Pray» ou procure «rosário» no iPhone. O app Atalhos tem atalhos prontos: o rosário (com os mistérios do dia ou os que você escolher), o terço da misericórdia, a novena de Pompeia e sua sequência de oração – você pode adicioná-los a uma automação, por ex. todo dia no mesmo horário.",
            "nl": "Zeg ‘Hé Siri, bid de rozenkrans in Pray’ of zoek op je iPhone naar ‘rozenkrans’. In de app Opdrachten vind je kant-en-klare opdrachten: de rozenkrans (met de geheimen van de dag of die je kiest), de barmhartigheidsrozenkrans, de pompejaanse noveen en je gebedsreeks – je kunt ze aan een automatisering toevoegen, bijv. elke dag op hetzelfde tijdstip.",
            "sv": "Säg ”Hej Siri, be rosenkransen i Pray” eller sök efter ”rosenkrans” på iPhone. I appen Genvägar finns färdiga genvägar: rosenkransen (med dagens mysterier eller de du väljer), barmhärtighetens rosenkrans, den pompejanska novenan och din bönesvit – du kan lägga till dem i en automation, t.ex. varje dag vid samma tid.",
            "hr": "Reci „Hey Siri, moli krunicu u Pray” ili potraži „krunica” na iPhoneu. U aplikaciji Prečaci nalaze se gotovi prečaci: krunica (s otajstvima dana ili odabranima), krunica milosrđa, Pompejska devetnica i tvoj niz dana molitve – možeš ih dodati u automatizaciju, npr. svaki dan u isto vrijeme.",
            "tr": "“Hey Siri, Pray ile tesbih duası et” de ya da iPhone’da “tesbih” ara. Kestirmeler uygulamasında hazır kestirmeler var: tesbih (günün sırlarıyla ya da seçtiklerinle), merhamet tespihi, Pompey novenası ve dua serin – bunları bir otomasyona ekleyebilirsin, ör. her gün aynı saatte."
        ]
        t["ui_intentions"] = [
            "pl": "Intencje",
            "en": "Intentions",
            "la": "Intentiones",
            "de": "Anliegen",
            "fr": "Intentions",
            "it": "Intenzioni",
            "es": "Intenciones",
            "pt": "Intenções",
            "nl": "Intenties",
            "sv": "Böneämnen",
            "hr": "Nakane",
            "tr": "Niyetler"
        ]
        t["ui_intention"] = [
            "pl": "Intencja",
            "en": "Intention",
            "la": "Intentio",
            "de": "Anliegen",
            "fr": "Intention",
            "it": "Intenzione",
            "es": "Intención",
            "pt": "Intenção",
            "nl": "Intentie",
            "sv": "Böneämne",
            "hr": "Nakana",
            "tr": "Niyet"
        ]
        t["ui_intention_none"] = [
            "pl": "Bez intencji",
            "en": "No intention",
            "la": "Sine intentione",
            "de": "Ohne Anliegen",
            "fr": "Sans intention",
            "it": "Nessuna intenzione",
            "es": "Sin intención",
            "pt": "Sem intenção",
            "nl": "Geen intentie",
            "sv": "Inget böneämne",
            "hr": "Bez nakane",
            "tr": "Niyetsiz"
        ]
        t["ui_intention_add"] = [
            "pl": "Dodaj intencję",
            "en": "Add intention",
            "la": "Adde intentionem",
            "de": "Anliegen hinzufügen",
            "fr": "Ajouter une intention",
            "it": "Aggiungi intenzione",
            "es": "Añadir intención",
            "pt": "Adicionar intenção",
            "nl": "Intentie toevoegen",
            "sv": "Lägg till böneämne",
            "hr": "Dodaj nakanu",
            "tr": "Niyet ekle"
        ]
        t["ui_intention_new"] = [
            "pl": "Nowa intencja",
            "en": "New intention",
            "la": "Nova intentio",
            "de": "Neues Anliegen",
            "fr": "Nouvelle intention",
            "it": "Nuova intenzione",
            "es": "Nueva intención",
            "pt": "Nova intenção",
            "nl": "Nieuwe intentie",
            "sv": "Nytt böneämne",
            "hr": "Nova nakana",
            "tr": "Yeni niyet"
        ]
        t["ui_intention_edit"] = [
            "pl": "Edytuj intencję",
            "en": "Edit intention",
            "la": "Muta intentionem",
            "de": "Anliegen bearbeiten",
            "fr": "Modifier l’intention",
            "it": "Modifica intenzione",
            "es": "Editar intención",
            "pt": "Editar intenção",
            "nl": "Intentie bewerken",
            "sv": "Redigera böneämne",
            "hr": "Uredi nakanu",
            "tr": "Niyeti düzenle"
        ]
        t["ui_intention_placeholder"] = [
            "pl": "Np. za zdrowie mamy",
            "en": "E.g. for Mom’s health",
            "la": "E.g. pro valetudine matris",
            "de": "Z. B. für Mamas Gesundheit",
            "fr": "P. ex. pour la santé de maman",
            "it": "Es. per la salute della mamma",
            "es": "P. ej. por la salud de mamá",
            "pt": "Ex.: pela saúde da mãe",
            "nl": "Bijv. voor de gezondheid van mama",
            "sv": "T.ex. för mammas hälsa",
            "hr": "Npr. za mamino zdravlje",
            "tr": "Ör. annemin sağlığı için"
        ]
        t["ui_intentions_active"] = [
            "pl": "Moje intencje",
            "en": "My intentions",
            "la": "Intentiones meae",
            "de": "Meine Anliegen",
            "fr": "Mes intentions",
            "it": "Le mie intenzioni",
            "es": "Mis intenciones",
            "pt": "Minhas intenções",
            "nl": "Mijn intenties",
            "sv": "Mina böneämnen",
            "hr": "Moje nakane",
            "tr": "Niyetlerim"
        ]
        t["ui_intentions_answered"] = [
            "pl": "Wysłuchane",
            "en": "Answered",
            "la": "Exauditae",
            "de": "Erhört",
            "fr": "Exaucées",
            "it": "Esaudite",
            "es": "Escuchadas",
            "pt": "Atendidas",
            "nl": "Verhoord",
            "sv": "Bönhörda",
            "hr": "Uslišane",
            "tr": "Kabul olanlar"
        ]
        t["ui_intentions_hint"] = [
            "pl": "Wybierzesz intencję w trakcie modlitwy – serce u góry ekranu. Przesuń intencję w prawo, gdy zostanie wysłuchana.",
            "en": "Choose an intention while praying – the heart at the top of the screen. Swipe an intention right when it is answered.",
            "la": "Intentionem inter orandum elige – cor in summa pagina. Intentionem dextrorsum trahe, cum exaudita est.",
            "de": "Wähle ein Anliegen beim Beten – das Herz oben auf dem Bildschirm. Wische ein Anliegen nach rechts, wenn es erhört wurde.",
            "fr": "Choisis une intention pendant la prière – le cœur en haut de l’écran. Balaie une intention vers la droite quand elle est exaucée.",
            "it": "Scegli un’intenzione mentre preghi – il cuore in alto sullo schermo. Scorri un’intenzione a destra quando è esaudita.",
            "es": "Elige una intención mientras rezas: el corazón arriba en la pantalla. Desliza una intención a la derecha cuando sea escuchada.",
            "pt": "Escolha uma intenção enquanto reza – o coração no alto da tela. Deslize uma intenção para a direita quando for atendida.",
            "nl": "Kies een intentie tijdens het bidden – het hartje boven aan het scherm. Veeg een intentie naar rechts als ze verhoord is.",
            "sv": "Välj ett böneämne medan du ber – hjärtat högst upp på skärmen. Svep ett böneämne åt höger när det är bönhört.",
            "hr": "Nakanu biraš tijekom molitve – srce na vrhu zaslona. Povuci nakanu udesno kad bude uslišana.",
            "tr": "Dua ederken bir niyet seç – ekranın üstündeki kalp. Kabul olunca niyeti sağa kaydır."
        ]
        t["ui_intentions_empty"] = [
            "pl": "Dodaj intencję, w której się modlisz, przyciskiem +.",
            "en": "Add an intention you pray for with the + button.",
            "la": "Adde intentionem, pro qua oras, globulo +.",
            "de": "Füge mit + ein Anliegen hinzu, für das du betest.",
            "fr": "Ajoute avec + une intention pour laquelle tu pries.",
            "it": "Aggiungi con + un’intenzione per cui preghi.",
            "es": "Añade con + una intención por la que rezas.",
            "pt": "Adicione com + uma intenção pela qual você reza.",
            "nl": "Voeg met + een intentie toe waarvoor je bidt.",
            "sv": "Lägg till ett böneämne med +.",
            "hr": "Dodaj nakanu za koju se moliš tipkom +.",
            "tr": "Dua ettiğin bir niyeti + ile ekle."
        ]
        t["ui_intentions_home_hint"] = [
            "pl": "Módl się w swoich intencjach",
            "en": "Pray for your intentions",
            "la": "Ora pro intentionibus tuis",
            "de": "Bete für deine Anliegen",
            "fr": "Prie à tes intentions",
            "it": "Prega per le tue intenzioni",
            "es": "Reza por tus intenciones",
            "pt": "Reze por suas intenções",
            "nl": "Bid voor je intenties",
            "sv": "Be för dina böneämnen",
            "hr": "Moli na svoje nakane",
            "tr": "Niyetlerin için dua et"
        ]
        t["ui_intention_mark_answered"] = [
            "pl": "Wysłuchana",
            "en": "Answered",
            "la": "Exaudita",
            "de": "Erhört",
            "fr": "Exaucée",
            "it": "Esaudita",
            "es": "Escuchada",
            "pt": "Atendida",
            "nl": "Verhoord",
            "sv": "Bönhörd",
            "hr": "Uslišana",
            "tr": "Kabul oldu"
        ]
        t["ui_intention_mark_active"] = [
            "pl": "Przywróć",
            "en": "Restore",
            "la": "Restitue",
            "de": "Zurückholen",
            "fr": "Rétablir",
            "it": "Ripristina",
            "es": "Restaurar",
            "pt": "Restaurar",
            "nl": "Terugzetten",
            "sv": "Återställ",
            "hr": "Vrati",
            "tr": "Geri al"
        ]
        t["ui_intention_prayers"] = [
            "pl": "Modlitwy",
            "en": "Prayers",
            "la": "Orationes",
            "de": "Gebete",
            "fr": "Prières",
            "it": "Preghiere",
            "es": "Oraciones",
            "pt": "Orações",
            "nl": "Gebeden",
            "sv": "Böner",
            "hr": "Molitve",
            "tr": "Dualar"
        ]
        t["ui_in_intention"] = [
            "pl": "W intencji",
            "en": "For",
            "la": "Pro",
            "de": "Für",
            "fr": "À l’intention",
            "it": "Per",
            "es": "Por",
            "pt": "Pela intenção",
            "nl": "Voor",
            "sv": "För",
            "hr": "Na nakanu",
            "tr": "Niyet"
        ]
        t["ui_intention_delete"] = [
            "pl": "Usuń intencję",
            "en": "Delete intention",
            "la": "Dele intentionem",
            "de": "Anliegen löschen",
            "fr": "Supprimer l’intention",
            "it": "Elimina intenzione",
            "es": "Eliminar intención",
            "pt": "Apagar intenção",
            "nl": "Intentie verwijderen",
            "sv": "Radera böneämne",
            "hr": "Izbriši nakanu",
            "tr": "Niyeti sil"
        ]
        t["ui_intention_delete_title"] = [
            "pl": "Usunąć intencję?",
            "en": "Delete the intention?",
            "la": "Delerene intentionem?",
            "de": "Anliegen löschen?",
            "fr": "Supprimer l’intention ?",
            "it": "Eliminare l’intenzione?",
            "es": "¿Eliminar la intención?",
            "pt": "Apagar a intenção?",
            "nl": "Intentie verwijderen?",
            "sv": "Radera böneämnet?",
            "hr": "Izbrisati nakanu?",
            "tr": "Niyet silinsin mi?"
        ]
        t["ui_intention_delete_message"] = [
            "pl": "Modlitwy odmówione w tej intencji zostaną w historii.",
            "en": "Prayers offered for this intention stay in your history.",
            "la": "Orationes pro hac intentione in historia manent.",
            "de": "Gebete für dieses Anliegen bleiben im Verlauf.",
            "fr": "Les prières offertes à cette intention restent dans l’historique.",
            "it": "Le preghiere offerte per questa intenzione restano nella cronologia.",
            "es": "Las oraciones por esta intención se quedan en el historial.",
            "pt": "As orações por esta intenção continuam no histórico.",
            "nl": "Gebeden voor deze intentie blijven in de geschiedenis.",
            "sv": "Böner för detta böneämne finns kvar i historiken.",
            "hr": "Molitve za ovu nakanu ostaju u povijesti.",
            "tr": "Bu niyetle edilen dualar geçmişte kalır."
        ]
        t["guide_intentions_t"] = [
            "pl": "Intencje",
            "en": "Intentions",
            "la": "Intentiones",
            "de": "Anliegen",
            "fr": "Intentions",
            "it": "Intenzioni",
            "es": "Intenciones",
            "pt": "Intenções",
            "nl": "Intenties",
            "sv": "Böneämnen",
            "hr": "Nakane",
            "tr": "Niyetler"
        ]
        t["guide_intentions_b"] = [
            "pl": "Na ekranie głównym w „Intencjach” zapiszesz własne intencje, np. „za zdrowie mamy”. W trakcie modlitwy stuknij serce u góry ekranu i wybierz intencję – zostanie zapisana razem z modlitwą w historii, a przy intencji zobaczysz, ile modlitw w niej odmówiłeś. Gdy intencja zostanie wysłuchana, przesuń ją w prawo. Intencje zostają tylko na Twoim telefonie. Przytrzymaj intencję i wybierz „Poproś o modlitwę”, aby wysłać ją bliskim – link doda ją do ich listy w aplikacji.",
            "en": "In “Intentions” on the home screen you can write down your own intentions, e.g. “for Mom’s health”. While praying, tap the heart at the top of the screen and choose an intention – it is saved with the prayer in your history, and each intention shows how many prayers you have offered for it. When an intention is answered, swipe it right. Intentions stay only on your phone. Touch and hold an intention and choose “Ask others to pray” to send it to family or friends – the link adds it to their list in the app.",
            "la": "In «Intentionibus» in pagina prima tuas intentiones scribis, e.g. «pro valetudine matris». Inter orandum cor in summa pagina tange et intentionem elige – cum oratione in historia servatur, et apud intentionem vides quot orationes pro ea obtulisti. Cum intentio exaudita est, eam dextrorsum trahe. Intentiones solum in telephono tuo manent. Intentionem diu preme et „Orationem pete” elige, ut eam propinquis mittas – nexus eam indici eorum addit.",
            "de": "Unter „Anliegen“ auf dem Startbildschirm schreibst du eigene Anliegen auf, z. B. „für Mamas Gesundheit“. Tippe beim Beten oben auf das Herz und wähle ein Anliegen – es wird mit dem Gebet im Verlauf gespeichert, und beim Anliegen siehst du, wie viele Gebete du dafür gebetet hast. Wenn ein Anliegen erhört wurde, wische es nach rechts. Die Anliegen bleiben nur auf deinem Telefon. Halte ein Anliegen gedrückt und wähle „Um Gebet bitten“, um es Familie oder Freunden zu schicken – der Link fügt es ihrer Liste in der App hinzu.",
            "fr": "Dans « Intentions » sur l’écran d’accueil, tu notes tes propres intentions, p. ex. « pour la santé de maman ». Pendant la prière, touche le cœur en haut de l’écran et choisis une intention – elle est enregistrée avec la prière dans l’historique, et chaque intention montre combien de prières tu as offertes. Quand une intention est exaucée, balaie-la vers la droite. Les intentions restent uniquement sur ton téléphone. Appuie longuement sur une intention et choisis « Demander la prière » pour l’envoyer à tes proches – le lien l’ajoute à leur liste dans l’app.",
            "it": "In «Intenzioni» nella schermata iniziale annoti le tue intenzioni, ad es. «per la salute della mamma». Mentre preghi tocca il cuore in alto e scegli un’intenzione – viene salvata con la preghiera nella cronologia, e accanto a ogni intenzione vedi quante preghiere hai offerto. Quando un’intenzione è esaudita, scorrila a destra. Le intenzioni restano solo sul tuo telefono. Tieni premuta un’intenzione e scegli «Chiedi una preghiera» per inviarla ai tuoi cari – il link la aggiunge alla loro lista nell’app.",
            "es": "En «Intenciones», en la pantalla de inicio, anotas tus propias intenciones, p. ej. «por la salud de mamá». Mientras rezas, toca el corazón arriba y elige una intención: se guarda con la oración en el historial y en cada intención ves cuántas oraciones has ofrecido. Cuando una intención sea escuchada, deslízala a la derecha. Las intenciones se quedan solo en tu teléfono. Mantén pulsada una intención y elige «Pedir oración» para enviarla a los tuyos – el enlace la añade a su lista en la app.",
            "pt": "Em «Intenções», na tela inicial, você anota suas próprias intenções, por ex. «pela saúde da mãe». Enquanto reza, toque no coração no alto da tela e escolha uma intenção – ela fica salva com a oração no histórico, e em cada intenção você vê quantas orações ofereceu. Quando uma intenção for atendida, deslize-a para a direita. As intenções ficam só no seu telefone. Mantenha premida uma intenção e escolha «Pedir oração» para a enviar aos seus – a ligação junta-a à lista deles na app.",
            "nl": "Bij ‘Intenties’ op het startscherm schrijf je je eigen intenties op, bijv. ‘voor de gezondheid van mama’. Tik tijdens het bidden op het hartje bovenaan en kies een intentie – die wordt met het gebed in de geschiedenis bewaard, en bij elke intentie zie je hoeveel gebeden je ervoor hebt gebeden. Als een intentie verhoord is, veeg je haar naar rechts. Intenties blijven alleen op je telefoon. Houd een intentie ingedrukt en kies „Om gebed vragen” om haar naar familie of vrienden te sturen – de link voegt haar toe aan hun lijst in de app.",
            "sv": "Under ”Böneämnen” på startskärmen skriver du ner egna böneämnen, t.ex. ”för mammas hälsa”. Tryck på hjärtat högst upp medan du ber och välj ett böneämne – det sparas med bönen i historiken, och vid varje böneämne ser du hur många böner du har bett för det. När ett böneämne är bönhört sveper du det åt höger. Böneämnena stannar bara på din telefon. Håll kvar på en avsikt och välj ”Be om förbön” för att skicka den till familj eller vänner – länken lägger till den i deras lista i appen.",
            "hr": "U „Nakanama” na početnom zaslonu zapisuješ svoje nakane, npr. „za mamino zdravlje”. Tijekom molitve dodirni srce na vrhu zaslona i odaberi nakanu – sprema se s molitvom u povijest, a uz svaku nakanu vidiš koliko si molitava za nju izmolio. Kad nakana bude uslišana, povuci je udesno. Nakane ostaju samo na tvom telefonu. Zadrži prst na nakani i odaberi „Zamoli za molitvu” da je pošalješ bližnjima – poveznica je dodaje na njihov popis u aplikaciji.",
            "tr": "Ana ekrandaki “Niyetler” bölümünde kendi niyetlerini yazarsın, ör. “annemin sağlığı için”. Dua ederken ekranın üstündeki kalbe dokunup bir niyet seç – dua ile birlikte geçmişe kaydedilir ve her niyette kaç dua ettiğini görürsün. Bir niyet kabul olunca onu sağa kaydır. Niyetler yalnızca telefonunda kalır. Bir niyete basılı tutup „Dua iste”yi seçerek onu yakınlarına gönder – bağlantı onu uygulamadaki listelerine ekler."
        ]
        t["ui_angelus_reminder"] = [
            "pl": "Anioł Pański",
            "en": "Angelus",
            "la": "Angelus Domini",
            "de": "Engel des Herrn",
            "fr": "Angélus",
            "it": "Angelus",
            "es": "Ángelus",
            "pt": "Ângelus",
            "nl": "Angelus",
            "sv": "Angelus",
            "hr": "Anđeo Gospodnji",
            "tr": "Angelus duası"
        ]
        t["ui_saint_reminder"] = ["pl": "Święty dnia", "en": "Saint of the day", "la": "Sanctus diei", "de": "Heiliger des Tages", "fr": "Saint du jour", "it": "Santo del giorno", "es": "Santo del día", "pt": "Santo do dia", "nl": "Heilige van de dag", "sv": "Dagens helgon", "hr": "Svetac dana", "tr": "Günün azizi"]
        t["ui_saint_reminder_hint"] = ["pl": "Święty dnia: w dniu wspomnienia świętego z kolekcji przypomnienie, kogo dziś wspominamy.", "en": "Saint of the day: on the memorial of a saint from the collection, a reminder of who is remembered today.", "la": "Sanctus diei: in memoria sancti e collectione monitio, quis hodie commemoratur.", "de": "Heiliger des Tages: am Gedenktag eines Heiligen aus der Sammlung eine Erinnerung, an wen heute gedacht wird.", "fr": "Saint du jour : le jour de la fête d’un saint de la collection, un rappel de celui que l’on fête aujourd’hui.", "it": "Santo del giorno: nel giorno della memoria di un santo della collezione, un promemoria di chi si ricorda oggi.", "es": "Santo del día: en la memoria de un santo de la colección, un recordatorio de quién se recuerda hoy.", "pt": "Santo do dia: na memória de um santo da coleção, um lembrete de quem se recorda hoje.", "nl": "Heilige van de dag: op de gedachtenis van een heilige uit de verzameling een herinnering aan wie vandaag wordt herdacht.", "sv": "Dagens helgon: på minnesdagen för ett helgon i samlingen en påminnelse om vem som firas i dag.", "hr": "Svetac dana: na spomendan sveca iz zbirke podsjetnik koga se danas spominjemo.", "tr": "Günün azizi: koleksiyondaki bir azizin anma gününde, bugün kimin anıldığını hatırlatır."]
        t["notif_saint_title"] = ["pl": "Dziś wspominamy", "en": "Today we remember", "la": "Hodie commemoramus", "de": "Heute gedenken wir", "fr": "Aujourd’hui, nous fêtons", "it": "Oggi ricordiamo", "es": "Hoy recordamos", "pt": "Hoje recordamos", "nl": "Vandaag gedenken we", "sv": "I dag minns vi", "hr": "Danas se spominjemo", "tr": "Bugün anıyoruz"]
        t["notif_saint_missing"] = ["pl": "Pomódl się dziś, a ta karta trafi do Twojej kolekcji.", "en": "Pray today and this card will join your collection.", "la": "Hodie ora, et haec charta in collectionem tuam veniet.", "de": "Bete heute, und diese Karte kommt in deine Sammlung.", "fr": "Prie aujourd’hui et cette carte rejoindra ta collection.", "it": "Prega oggi e questa carta entrerà nella tua collezione.", "es": "Reza hoy y esta carta entrará en tu colección.", "pt": "Reze hoje e esta carta entrará na sua coleção.", "nl": "Bid vandaag en deze kaart komt in je verzameling.", "sv": "Be i dag så kommer kortet till din samling.", "hr": "Pomoli se danas i ova će karta ući u tvoju zbirku.", "tr": "Bugün dua et, bu kart koleksiyonuna katılsın."]
        t["ui_angelus_hint"] = [
            "pl": "Anioł Pański przypomina o modlitwie w południe; od Wielkanocy do Zesłania Ducha Świętego – Królowo nieba.",
            "en": "The Angelus reminds you to pray at noon; from Easter to Pentecost it is the Regina Caeli.",
            "la": "Angelus Domini meridie ad orationem admonet; a Paschate usque ad Pentecosten – Regina Caeli.",
            "de": "Der Engel des Herrn erinnert mittags an das Gebet; von Ostern bis Pfingsten das Regina Caeli.",
            "fr": "L’Angélus rappelle la prière de midi ; de Pâques à la Pentecôte, c’est le Regina Caeli.",
            "it": "L’Angelus ricorda la preghiera di mezzogiorno; da Pasqua a Pentecoste, il Regina Caeli.",
            "es": "El Ángelus recuerda la oración del mediodía; de Pascua a Pentecostés, el Regina Caeli.",
            "pt": "O Ângelus lembra a oração do meio-dia; da Páscoa a Pentecostes, o Regina Caeli.",
            "nl": "Het Angelus herinnert aan het middaggebed; van Pasen tot Pinksteren het Regina Caeli.",
            "sv": "Angelus påminner om middagsbönen; från påsk till pingst är det Regina Caeli.",
            "hr": "Anđeo Gospodnji podsjeća na podnevnu molitvu; od Uskrsa do Duhova – Kraljice neba.",
            "tr": "Angelus öğle duasını hatırlatır; Paskalya’dan Pentekost’a kadar Regina Caeli."
        ]
        t["notif_angelus_body"] = [
            "pl": "Czas na Anioł Pański.",
            "en": "Time for the Angelus.",
            "la": "Tempus est Angelus Domini.",
            "de": "Zeit für den Engel des Herrn.",
            "fr": "C’est l’heure de l’Angélus.",
            "it": "È l’ora dell’Angelus.",
            "es": "Es la hora del Ángelus.",
            "pt": "É hora do Ângelus.",
            "nl": "Tijd voor het Angelus.",
            "sv": "Dags för Angelus.",
            "hr": "Vrijeme je za Anđeo Gospodnji.",
            "tr": "Angelus duası zamanı."
        ]
        t["notif_regina_body"] = [
            "pl": "Czas na Królowo nieba.",
            "en": "Time for the Regina Caeli.",
            "la": "Tempus est Regina Caeli.",
            "de": "Zeit für das Regina Caeli.",
            "fr": "C’est l’heure du Regina Caeli.",
            "it": "È l’ora del Regina Caeli.",
            "es": "Es la hora del Regina Caeli.",
            "pt": "É hora do Regina Caeli.",
            "nl": "Tijd voor het Regina Caeli.",
            "sv": "Dags för Regina Caeli.",
            "hr": "Vrijeme je za Kraljice neba.",
            "tr": "Regina Caeli duası zamanı."
        ]
        t["ui_icloud_sync"] = [
            "pl": "Synchronizacja z iCloud",
            "en": "Sync with iCloud",
            "la": "Synchronizatio cum iCloud",
            "de": "Mit iCloud synchronisieren",
            "fr": "Synchroniser avec iCloud",
            "it": "Sincronizza con iCloud",
            "es": "Sincronizar con iCloud",
            "pt": "Sincronizar com o iCloud",
            "nl": "Synchroniseren met iCloud",
            "sv": "Synka med iCloud",
            "hr": "Sinkronizacija s iCloudom",
            "tr": "iCloud ile eşzamanla"
        ]
        t["ui_icloud_hint"] = [
            "pl": "Historia modlitw, intencje, nowenna i róże na wszystkich Twoich urządzeniach z tym samym kontem Apple. Dane trafiają tylko do Twojego iCloud. Ustawienia zostają osobno na każdym urządzeniu.",
            "en": "Your prayer history, intentions, novena and roses on all your devices with the same Apple Account. The data goes only to your own iCloud. Settings stay separate on each device.",
            "la": "Historia orationum, intentiones, novena et rosae in omnibus instrumentis tuis cum eadem ratione Apple. Data solum in tuum iCloud eunt. Optiones in unoquoque instrumento separatim manent.",
            "de": "Gebetsverlauf, Anliegen, Novene und Rosen auf allen deinen Geräten mit demselben Apple Account. Die Daten gehen nur in dein eigenes iCloud. Die Einstellungen bleiben auf jedem Gerät getrennt.",
            "fr": "Ton historique de prière, tes intentions, la neuvaine et les roses sur tous tes appareils avec le même compte Apple. Les données vont seulement dans ton iCloud. Les réglages restent propres à chaque appareil.",
            "it": "Cronologia delle preghiere, intenzioni, novena e rose su tutti i tuoi dispositivi con lo stesso Account Apple. I dati vanno solo nel tuo iCloud. Le impostazioni restano separate su ogni dispositivo.",
            "es": "Tu historial de oración, intenciones, novena y rosas en todos tus dispositivos con la misma cuenta de Apple. Los datos van solo a tu iCloud. Los ajustes se quedan en cada dispositivo.",
            "pt": "Seu histórico de oração, intenções, novena e rosas em todos os seus dispositivos com a mesma Conta Apple. Os dados vão só para o seu iCloud. Os ajustes ficam separados em cada dispositivo.",
            "nl": "Je gebedsgeschiedenis, intenties, noveen en rozen op al je apparaten met hetzelfde Apple Account. De gegevens gaan alleen naar je eigen iCloud. Instellingen blijven per apparaat apart.",
            "sv": "Bönehistorik, böneämnen, novena och rosor på alla dina enheter med samma Apple-konto. Datan går bara till ditt eget iCloud. Inställningarna stannar separat på varje enhet.",
            "hr": "Povijest molitava, nakane, devetnica i ruže na svim tvojim uređajima s istim Apple računom. Podaci idu samo u tvoj iCloud. Postavke ostaju zasebno na svakom uređaju.",
            "tr": "Dua geçmişin, niyetlerin, novena ve güller aynı Apple Hesabı’na sahip tüm aygıtlarında. Veriler yalnızca kendi iCloud’una gider. Ayarlar her aygıtta ayrı kalır."
        ]
        t["ui_icloud_unavailable"] = [
            "pl": "Zaloguj się do iCloud w Ustawieniach iPhone’a, aby synchronizować.",
            "en": "Sign in to iCloud in your iPhone’s Settings to sync.",
            "la": "In iCloud in optionibus iPhone intra, ut synchronizes.",
            "de": "Melde dich in den iPhone-Einstellungen bei iCloud an, um zu synchronisieren.",
            "fr": "Connecte-toi à iCloud dans les Réglages de l’iPhone pour synchroniser.",
            "it": "Accedi a iCloud nelle Impostazioni dell’iPhone per sincronizzare.",
            "es": "Inicia sesión en iCloud en los Ajustes del iPhone para sincronizar.",
            "pt": "Inicie sessão no iCloud nos Ajustes do iPhone para sincronizar.",
            "nl": "Log in bij iCloud in de iPhone-instellingen om te synchroniseren.",
            "sv": "Logga in på iCloud i iPhones inställningar för att synka.",
            "hr": "Prijavi se na iCloud u postavkama iPhonea za sinkronizaciju.",
            "tr": "Eşzamanlamak için iPhone Ayarları’nda iCloud’a giriş yap."
        ]
        t["guide_icloud_t"] = [
            "pl": "iCloud",
            "en": "iCloud",
            "la": "iCloud",
            "de": "iCloud",
            "fr": "iCloud",
            "it": "iCloud",
            "es": "iCloud",
            "pt": "iCloud",
            "nl": "iCloud",
            "sv": "iCloud",
            "hr": "iCloud",
            "tr": "iCloud"
        ]
        t["guide_icloud_b"] = [
            "pl": "Masz iPhone’a i iPada? Włącz w ustawieniach „Synchronizacja z iCloud” na obu – historia modlitw, intencje, nowenna pompejańska i róże będą wszędzie takie same. Dane trafiają tylko do Twojego iCloud, a nie do autora aplikacji. Bez włączenia wszystko zostaje na tym urządzeniu.",
            "en": "Have an iPhone and an iPad? Turn on “Sync with iCloud” in settings on both – your prayer history, intentions, Pompeian Novena and roses will be the same everywhere. The data goes only to your own iCloud, not to the app’s author. Without it, everything stays on this device.",
            "la": "Habes iPhone et iPad? In optionibus utriusque «Synchronizatio cum iCloud» accende – historia orationum, intentiones, novena Pompeiana et rosae ubique eaedem erunt. Data solum in tuum iCloud eunt, non ad auctorem. Sine ea omnia in hoc instrumento manent.",
            "de": "Du hast ein iPhone und ein iPad? Schalte auf beiden „Mit iCloud synchronisieren“ ein – Gebetsverlauf, Anliegen, pompejanische Novene und Rosen sind dann überall gleich. Die Daten gehen nur in dein iCloud, nicht an den Entwickler. Ohne das bleibt alles auf diesem Gerät.",
            "fr": "Tu as un iPhone et un iPad ? Active « Synchroniser avec iCloud » dans les réglages des deux – historique, intentions, neuvaine de Pompéi et roses seront partout les mêmes. Les données vont seulement dans ton iCloud, pas à l’auteur de l’app. Sinon, tout reste sur cet appareil.",
            "it": "Hai un iPhone e un iPad? Attiva «Sincronizza con iCloud» nelle impostazioni di entrambi – cronologia, intenzioni, novena di Pompei e rose saranno ovunque uguali. I dati vanno solo nel tuo iCloud, non all’autore dell’app. Altrimenti tutto resta su questo dispositivo.",
            "es": "¿Tienes iPhone y iPad? Activa «Sincronizar con iCloud» en los ajustes de ambos: historial, intenciones, novena de Pompeya y rosas serán iguales en todos. Los datos van solo a tu iCloud, no al autor de la app. Si no, todo se queda en este dispositivo.",
            "pt": "Tem iPhone e iPad? Ative «Sincronizar com o iCloud» nos ajustes dos dois – histórico, intenções, novena de Pompeia e rosas ficarão iguais em todos. Os dados vão só para o seu iCloud, não para o autor do app. Sem isso, tudo fica neste dispositivo.",
            "nl": "Heb je een iPhone en een iPad? Zet op beide ‘Synchroniseren met iCloud’ aan – gebedsgeschiedenis, intenties, pompejaanse noveen en rozen zijn dan overal gelijk. De gegevens gaan alleen naar je eigen iCloud, niet naar de maker van de app. Zonder dit blijft alles op dit apparaat.",
            "sv": "Har du iPhone och iPad? Slå på ”Synka med iCloud” i inställningarna på båda – bönehistorik, böneämnen, den pompejanska novenan och rosor blir likadana överallt. Datan går bara till ditt iCloud, inte till appens skapare. Annars stannar allt på den här enheten.",
            "hr": "Imaš iPhone i iPad? Uključi „Sinkronizacija s iCloudom” u postavkama na oba – povijest molitava, nakane, Pompejska devetnica i ruže bit će posvuda iste. Podaci idu samo u tvoj iCloud, a ne autoru aplikacije. Bez toga sve ostaje na ovom uređaju.",
            "tr": "iPhone ve iPad’in mi var? İkisinde de ayarlardan “iCloud ile eşzamanla”yı aç – dua geçmişin, niyetlerin, Pompey novenası ve güller her yerde aynı olur. Veriler yalnızca kendi iCloud’una gider, uygulamanın yapımcısına değil. Açmazsan her şey bu aygıtta kalır."
        ]
        t["ui_read_aloud"] = [
            "pl": "Czytaj na głos",
            "en": "Read aloud",
            "la": "Lege voce",
            "de": "Vorlesen",
            "fr": "Lire à voix haute",
            "it": "Leggi ad alta voce",
            "es": "Leer en voz alta",
            "pt": "Ler em voz alta",
            "nl": "Voorlezen",
            "sv": "Läs upp",
            "hr": "Čitaj naglas",
            "tr": "Sesli oku"
        ]
        t["ui_stop_reading"] = [
            "pl": "Zatrzymaj czytanie",
            "en": "Stop reading",
            "la": "Desine legere",
            "de": "Vorlesen beenden",
            "fr": "Arrêter la lecture",
            "it": "Interrompi la lettura",
            "es": "Detener la lectura",
            "pt": "Parar a leitura",
            "nl": "Stoppen met voorlezen",
            "sv": "Sluta läsa upp",
            "hr": "Zaustavi čitanje",
            "tr": "Okumayı durdur"
        ]
        t["ui_no_voice_title"] = [
            "pl": "Brak głosu",
            "en": "No voice",
            "la": "Nulla vox",
            "de": "Keine Stimme",
            "fr": "Aucune voix",
            "it": "Nessuna voce",
            "es": "Sin voz",
            "pt": "Sem voz",
            "nl": "Geen stem",
            "sv": "Ingen röst",
            "hr": "Nema glasa",
            "tr": "Ses yok"
        ]
        t["ui_no_voice_message"] = [
            "pl": "iPhone nie ma głosu w języku tej modlitwy (np. po łacinie nie ma żadnego). Głosy pobierzesz w Ustawieniach: Dostępność → Treść mówiona → Głosy.",
            "en": "Your iPhone has no voice in the language of this prayer (Latin has none at all). You can download voices in Settings: Accessibility → Spoken Content → Voices.",
            "la": "iPhone vocem in lingua huius orationis non habet (Latina nullam habet). Voces in optionibus deponere potes: Accessibility → Spoken Content → Voices.",
            "de": "Dein iPhone hat keine Stimme in der Sprache dieses Gebets (für Latein gibt es keine). Stimmen lädst du in den Einstellungen: Bedienungshilfen → Gesprochene Inhalte → Stimmen.",
            "fr": "Ton iPhone n’a pas de voix dans la langue de cette prière (le latin n’en a aucune). Télécharge des voix dans Réglages : Accessibilité → Contenu énoncé → Voix.",
            "it": "L’iPhone non ha una voce nella lingua di questa preghiera (per il latino non ce n’è). Scarica le voci in Impostazioni: Accessibilità → Contenuto letto → Voci.",
            "es": "Tu iPhone no tiene voz en el idioma de esta oración (el latín no tiene ninguna). Descarga voces en Ajustes: Accesibilidad → Contenido leído → Voces.",
            "pt": "Seu iPhone não tem voz no idioma desta oração (o latim não tem nenhuma). Baixe vozes em Ajustes: Acessibilidade → Conteúdo Falado → Vozes.",
            "nl": "Je iPhone heeft geen stem in de taal van dit gebed (Latijn heeft er geen). Download stemmen via Instellingen: Toegankelijkheid → Gesproken materiaal → Stemmen.",
            "sv": "Din iPhone har ingen röst på bönens språk (latin har ingen alls). Hämta röster i Inställningar: Hjälpmedel → Uppläst innehåll → Röster.",
            "hr": "iPhone nema glas na jeziku ove molitve (latinski nema nijedan). Glasove preuzmi u Postavkama: Pristupačnost → Izgovoreni sadržaj → Glasovi.",
            "tr": "iPhone’unda bu duanın dilinde ses yok (Latince için hiç yok). Sesleri Ayarlar’dan indirebilirsin: Erişilebilirlik → Sesli İçerik → Sesler."
        ]
        t["guide_voice_t"] = [
            "pl": "Modlitwa na głos",
            "en": "Prayer read aloud",
            "la": "Oratio voce lecta",
            "de": "Gebet vorlesen",
            "fr": "Prière à voix haute",
            "it": "Preghiera ad alta voce",
            "es": "Oración en voz alta",
            "pt": "Oração em voz alta",
            "nl": "Gebed voorlezen",
            "sv": "Bön som läses upp",
            "hr": "Molitva naglas",
            "tr": "Sesli dua"
        ]
        t["guide_voice_b"] = [
            "pl": "W trakcie modlitwy stuknij głośnik u góry ekranu: telefon czyta modlitwę głosem systemowym, a po każdej sama przechodzi do następnej – możesz modlić się bez patrzenia, np. w drodze. Ponowne stuknięcie zatrzymuje czytanie. Głos działa bez internetu; łacina nie ma głosu w iPhonie. Czytanie trwa także przy zablokowanym ekranie – na ekranie blokady i w słuchawkach możesz je wstrzymać albo przejść dalej lub wstecz.",
            "en": "While praying, tap the speaker at the top of the screen: your phone reads the prayer with a system voice and moves on to the next one by itself – you can pray without looking, e.g. on the way. Tap again to stop. The voice works without the internet; there is no Latin voice on iPhone. Reading goes on with the screen locked – on the Lock Screen and with your headphones you can pause it or go forward or back.",
            "la": "Inter orandum altoloquens in summa pagina tange: telephonum orationem voce systematis legit et ipsum ad sequentem transit – sine aspectu orare potes. Iterum tange ut desinat. Vox sine interreti operatur; Latina vocem in iPhone non habet. Lectio etiam clauso screno pergit – in screno clauso et auriculis eam sistere vel progredi aut redire potes.",
            "de": "Tippe beim Beten oben auf den Lautsprecher: Das Telefon liest das Gebet mit einer Systemstimme vor und geht von selbst zum nächsten – du kannst ohne hinzusehen beten, z. B. unterwegs. Erneut tippen beendet das Vorlesen. Die Stimme funktioniert ohne Internet; für Latein gibt es auf dem iPhone keine Stimme. Das Vorlesen geht auch bei gesperrtem Bildschirm weiter – auf dem Sperrbildschirm und mit Kopfhörern kannst du es anhalten oder vor- und zurückspringen.",
            "fr": "Pendant la prière, touche le haut-parleur en haut de l’écran : le téléphone lit la prière avec une voix du système et passe seul à la suivante – tu peux prier sans regarder, p. ex. en chemin. Touche à nouveau pour arrêter. La voix fonctionne sans internet ; il n’y a pas de voix latine sur iPhone. La lecture continue écran verrouillé – sur l’écran verrouillé et avec tes écouteurs, tu peux la mettre en pause, avancer ou revenir.",
            "it": "Mentre preghi tocca l’altoparlante in alto: il telefono legge la preghiera con una voce di sistema e passa da solo alla successiva – puoi pregare senza guardare, ad es. in cammino. Tocca di nuovo per fermare. La voce funziona senza internet; per il latino non c’è voce sull’iPhone. La lettura continua anche a schermo bloccato – dalla schermata di blocco e dalle cuffie puoi metterla in pausa, andare avanti o tornare indietro.",
            "es": "Mientras rezas, toca el altavoz arriba: el teléfono lee la oración con una voz del sistema y pasa sola a la siguiente; puedes rezar sin mirar, p. ej. de camino. Toca otra vez para detener. La voz funciona sin internet; no hay voz en latín en el iPhone. La lectura sigue con la pantalla bloqueada – desde la pantalla de bloqueo y los auriculares puedes pausarla, avanzar o retroceder.",
            "pt": "Enquanto reza, toque no alto-falante no topo da tela: o telefone lê a oração com uma voz do sistema e passa sozinho para a próxima – você pode rezar sem olhar, por ex. no caminho. Toque de novo para parar. A voz funciona sem internet; não há voz em latim no iPhone. A leitura continua com o ecrã bloqueado – no ecrã de bloqueio e nos auscultadores pode pausá-la, avançar ou recuar.",
            "nl": "Tik tijdens het bidden bovenaan op de luidspreker: je telefoon leest het gebed voor met een systeemstem en gaat zelf door naar het volgende – je kunt bidden zonder te kijken, bijv. onderweg. Tik nogmaals om te stoppen. De stem werkt zonder internet; voor Latijn is er geen stem op de iPhone. Het voorlezen gaat door met een vergrendeld scherm – op het toegangsscherm en met je koptelefoon kun je pauzeren of vooruit en terug gaan.",
            "sv": "Tryck på högtalaren högst upp medan du ber: telefonen läser bönen med en systemröst och går själv vidare till nästa – du kan be utan att titta, t.ex. på väg. Tryck igen för att sluta. Rösten fungerar utan internet; det finns ingen latinsk röst på iPhone. Uppläsningen fortsätter med låst skärm – på låsskärmen och med hörlurarna kan du pausa eller gå framåt och bakåt.",
            "hr": "Tijekom molitve dodirni zvučnik na vrhu zaslona: telefon čita molitvu glasom sustava i sam prelazi na sljedeću – možeš moliti bez gledanja, npr. na putu. Ponovni dodir zaustavlja čitanje. Glas radi bez interneta; latinski nema glas na iPhoneu. Čitanje se nastavlja i kad je zaslon zaključan – na zaključanom zaslonu i slušalicama možeš ga pauzirati ili ići naprijed i natrag.",
            "tr": "Dua ederken ekranın üstündeki hoparlöre dokun: telefon duayı sistem sesiyle okur ve kendiliğinden sonrakine geçer – bakmadan dua edebilirsin, ör. yolda. Durdurmak için yeniden dokun. Ses internetsiz çalışır; iPhone’da Latince ses yoktur. Kilitli ekranda da okuma devam eder – kilit ekranından ve kulaklıktan duraklatabilir, ileri veya geri gidebilirsin."
        ]
        t["guide_watch_t"] = [
            "pl": "Apple Watch",
            "en": "Apple Watch",
            "la": "Apple Watch",
            "de": "Apple Watch",
            "fr": "Apple Watch",
            "it": "Apple Watch",
            "es": "Apple Watch",
            "pt": "Apple Watch",
            "nl": "Apple Watch",
            "sv": "Apple Watch",
            "hr": "Apple Watch",
            "tr": "Apple Watch"
        ]
        t["guide_watch_b"] = [
            "pl": "Na zegarku Apple Watch są te same modlitwy co w telefonie: różaniec (dzisiejsze tajemnice są pierwsze), różaniec z dopowiedzeniami, koronka, nowenna pompejańska, Twoje róże i Anioł Pański – krok po kroku, od znaku krzyża, z tajemnicą, nazwą modlitwy, paciorkami i całym tekstem. Stuknij tekst albo strzałkę, aby przejść dalej (albo zrób podwójne stuknięcie palcami); koronka zegarka przewija dłuższy tekst. Zegarek delikatnie wibruje przy każdym kroku, a mocniej przy nowej dziesiątce. Modlitwy w Twoich językach zegarek dostaje z iPhone’a, a odmówiona modlitwa trafia do historii na iPhonie. Na tarczę zegarka dodasz też komplikację Pray z tajemnicami dnia i serią dni modlitwy.",
            "en": "Apple Watch has the same prayers as your phone: the rosary (today’s mysteries come first), the rosary with additions, the chaplet, the Pompeian novena, your roses and the Angelus – step by step, from the Sign of the Cross, with the mystery, the name of the prayer, the beads and the whole text. Tap the text or the arrow to go on (or double tap with your fingers); the Digital Crown scrolls a longer text. The watch taps gently at each step and more strongly at a new decade. The watch gets the prayers in your languages from your iPhone, and a finished prayer goes into the history on your iPhone. You can also add the Pray complication to your watch face, with the mysteries of the day and your prayer streak.",
            "la": "In Apple Watch eaedem orationes sunt quae in telephono: rosarium (mysteria hodierna prima), rosarium cum additamentis, corona, novena Pompeiana, rosae tuae et Angelus – gradatim, a signo crucis, cum mysterio, nomine orationis, granis et toto textu. Textum vel sagittam tange ut pergas; corona horologii longiorem textum volvit. Horologium leniter ad singulos gradus vibrat, fortius in nova decade. Orationes in linguis tuis ab iPhone accipit, et oratio perfecta in historiam iPhone transit. In faciem horologii etiam complicationem Pray addere potes cum mysteriis diei et serie dierum orationis.",
            "de": "Auf der Apple Watch gibt es dieselben Gebete wie auf dem Telefon: den Rosenkranz (die heutigen Geheimnisse zuerst), den Rosenkranz mit Einschüben, den Barmherzigkeitsrosenkranz, die Pompeji-Novene, deine Rosen und den Engel des Herrn – Schritt für Schritt, vom Kreuzzeichen an, mit Geheimnis, Name des Gebets, Perlen und ganzem Text. Tippe auf den Text oder den Pfeil, um weiterzugehen (oder tippe zweimal mit den Fingern); die Digital Crown blättert durch längere Texte. Die Uhr tippt bei jedem Schritt sanft und bei einem neuen Gesätz stärker. Die Gebete in deinen Sprachen kommen vom iPhone, und ein beendetes Gebet landet im Verlauf auf dem iPhone. Auf dem Zifferblatt kannst du auch die Pray-Komplikation mit den Geheimnissen des Tages und deiner Gebetsserie hinzufügen.",
            "fr": "L’Apple Watch a les mêmes prières que le téléphone : le rosaire (les mystères du jour en premier), le rosaire avec ajouts, le chapelet de la Miséricorde, la neuvaine de Pompéi, tes roses et l’Angélus – pas à pas, depuis le signe de croix, avec le mystère, le nom de la prière, les grains et tout le texte. Touche le texte ou la flèche pour avancer (ou fais un double toucher avec les doigts) ; la Digital Crown fait défiler un texte plus long. La montre tapote doucement à chaque étape et plus fort à une nouvelle dizaine. Les prières dans tes langues viennent de l’iPhone, et une prière terminée va dans l’historique de l’iPhone. Tu peux aussi ajouter la complication Pray au cadran, avec les mystères du jour et ta série de prière.",
            "it": "Su Apple Watch ci sono le stesse preghiere del telefono: il rosario (i misteri di oggi per primi), il rosario con le aggiunte, la coroncina, la novena di Pompei, le tue rose e l’Angelus – passo dopo passo, dal segno della croce, con il mistero, il nome della preghiera, i grani e tutto il testo. Tocca il testo o la freccia per andare avanti (o fai un doppio tocco con le dita); la Digital Crown scorre un testo più lungo. L’orologio vibra leggermente a ogni passo e più forte a una nuova decina. Le preghiere nelle tue lingue arrivano dall’iPhone, e la preghiera finita va nella cronologia dell’iPhone. Puoi anche aggiungere al quadrante la complicazione Pray con i misteri del giorno e la tua serie di preghiera.",
            "es": "En el Apple Watch están las mismas oraciones que en el teléfono: el rosario (los misterios de hoy primero), el rosario con añadidos, la coronilla, la novena de Pompeya, tus rosas y el Ángelus – paso a paso, desde la señal de la cruz, con el misterio, el nombre de la oración, las cuentas y todo el texto. Toca el texto o la flecha para avanzar (o haz un doble toque con los dedos); la Digital Crown desplaza un texto más largo. El reloj vibra suavemente en cada paso y más fuerte en una nueva decena. Las oraciones en tus idiomas llegan del iPhone, y la oración terminada pasa al historial del iPhone. También puedes añadir a la esfera la complicación de Pray con los misterios del día y tu racha de oración.",
            "pt": "No Apple Watch estão as mesmas orações do telefone: o rosário (os mistérios de hoje primeiro), o rosário com acréscimos, o terço da Misericórdia, a novena de Pompeia, as suas rosas e o Angelus – passo a passo, desde o sinal da cruz, com o mistério, o nome da oração, as contas e o texto inteiro. Toque no texto ou na seta para avançar (ou faça um toque duplo com os dedos); a Digital Crown rola um texto mais longo. O relógio vibra levemente a cada passo e mais forte numa nova dezena. As orações nos seus idiomas vêm do iPhone, e a oração terminada vai para o histórico do iPhone. Também pode juntar ao mostrador a complicação Pray com os mistérios do dia e a sua sequência de oração.",
            "nl": "Op de Apple Watch staan dezelfde gebeden als op de telefoon: de rozenkrans (de geheimen van vandaag eerst), de rozenkrans met toevoegingen, de rozenkrans van de Goddelijke Barmhartigheid, de noveen van Pompeï, je rozen en het Angelus – stap voor stap, vanaf het kruisteken, met het geheim, de naam van het gebed, de kralen en de hele tekst. Tik op de tekst of de pijl om verder te gaan (of tik twee keer met je vingers); de Digital Crown scrolt door een langere tekst. Het horloge tikt zacht bij elke stap en sterker bij een nieuw tientje. De gebeden in jouw talen komen van je iPhone, en een voltooid gebed komt in de geschiedenis op je iPhone. Je kunt ook de Pray-complicatie aan je wijzerplaat toevoegen, met de mysteries van de dag en je gebedsreeks.",
            "sv": "På Apple Watch finns samma böner som i telefonen: rosenkransen (dagens mysterier först), rosenkransen med tillägg, barmhärtighetskransen, novenan till Pompeji, dina rosor och Angelus – steg för steg, från korstecknet, med mysteriet, bönens namn, pärlorna och hela texten. Tryck på texten eller pilen för att gå vidare (eller dubbeltryck med fingrarna); Digital Crown rullar en längre text. Klockan knackar lätt vid varje steg och kraftigare vid en ny dekad. Bönerna på dina språk kommer från iPhone, och en avslutad bön hamnar i historiken på iPhone. Du kan också lägga till Pray-komplikationen på urtavlan, med dagens mysterier och din bönesvit.",
            "hr": "Na Apple Watchu su iste molitve kao na telefonu: krunica (današnja otajstva prva), krunica s dodacima, krunica Božanskom milosrđu, pompejanska devetnica, tvoje ruže i Anđeo Gospodnji – korak po korak, od znaka križa, s otajstvom, nazivom molitve, zrncima i cijelim tekstom. Dodirni tekst ili strelicu za dalje (ili dvaput dodirni prstima); krunica sata pomiče dulji tekst. Sat lagano vibrira na svakom koraku i jače na novoj desetici. Molitve na tvojim jezicima sat dobiva s iPhonea, a izmoljena molitva ide u povijest na iPhoneu. Na brojčanik sata možeš dodati i komplikaciju Pray s otajstvima dana i nizom dana molitve.",
            "tr": "Apple Watch’ta telefondaki duaların aynısı var: tesbih (bugünün sırları önce gelir), eklemeli tesbih, merhamet tesbihi, Pompei novenası, gülerin ve Angelus – haç işaretinden başlayarak adım adım, sır, duanın adı, boncuklar ve tüm metinle. İlerlemek için metne ya da oka dokun (ya da parmaklarınla çift dokun); Digital Crown uzun metni kaydırır. Saat her adımda hafifçe, yeni bir onlukta daha güçlü titrer. Dualar senin dillerinde iPhone’dan gelir, tamamlanan dua iPhone’daki geçmişe eklenir. Saat kadranına günün gizemlerini ve dua serini gösteren Pray komplikasyonunu da ekleyebilirsin."
        ]
        t["ui_year_summary"] = [
            "pl": "Podsumowanie roku",
            "en": "Year in review",
            "la": "Annus recensitus",
            "de": "Jahresrückblick",
            "fr": "Bilan de l’année",
            "it": "Riepilogo dell’anno",
            "es": "Resumen del año",
            "pt": "Retrospectiva do ano",
            "nl": "Jaaroverzicht",
            "sv": "Året i korthet",
            "hr": "Pregled godine",
            "tr": "Yılın özeti"
        ]
        t["ui_year_summary_title"] = [
            "pl": "Twój rok w modlitwie",
            "en": "Your year in prayer",
            "la": "Annus tuus in oratione",
            "de": "Dein Jahr im Gebet",
            "fr": "Ton année de prière",
            "it": "Il tuo anno di preghiera",
            "es": "Tu año de oración",
            "pt": "Seu ano de oração",
            "nl": "Jouw jaar in gebed",
            "sv": "Ditt år i bön",
            "hr": "Tvoja godina u molitvi",
            "tr": "Duayla geçen yılın"
        ]
        t["ui_year_summary_home_hint"] = [
            "pl": "Zobacz, jak się modliłeś w tym roku",
            "en": "See how you prayed this year",
            "la": "Vide quomodo hoc anno orasti",
            "de": "Sieh, wie du dieses Jahr gebetet hast",
            "fr": "Vois comment tu as prié cette année",
            "it": "Guarda come hai pregato quest’anno",
            "es": "Mira cómo has rezado este año",
            "pt": "Veja como você rezou neste ano",
            "nl": "Bekijk hoe je dit jaar hebt gebeden",
            "sv": "Se hur du har bett i år",
            "hr": "Pogledaj kako si se molio ove godine",
            "tr": "Bu yıl nasıl dua ettiğine bak"
        ]
        t["ui_month"] = ["pl": "Miesiąc", "en": "Month", "la": "Mensis", "de": "Monat", "fr": "Mois", "it": "Mese", "es": "Mes", "pt": "Mês", "nl": "Maand", "sv": "Månad", "hr": "Mjesec", "tr": "Ay"]
        t["ui_month_summary_home_hint"] = ["pl": "Podsumowanie modlitwy z minionego miesiąca – do udostępnienia", "en": "Your prayer in the month just ended – to share", "la": "Oratio mensis praeteriti – ad communicandum", "de": "Dein Gebet im vergangenen Monat – zum Teilen", "fr": "Ta prière du mois écoulé – à partager", "it": "La tua preghiera nel mese appena trascorso – da condividere", "es": "Tu oración del mes pasado – para compartir", "pt": "A tua oração no mês que passou – para partilhar", "nl": "Je gebed in de afgelopen maand – om te delen", "sv": "Din bön under månaden som gått – att dela", "hr": "Tvoja molitva u proteklom mjesecu – za dijeljenje", "tr": "Geçen ayki duaların – paylaşmak için"]
        t["ui_year"] = [
            "pl": "Rok",
            "en": "Year",
            "la": "Annus",
            "de": "Jahr",
            "fr": "Année",
            "it": "Anno",
            "es": "Año",
            "pt": "Ano",
            "nl": "Jaar",
            "sv": "År",
            "hr": "Godina",
            "tr": "Yıl"
        ]
        t["ui_year_empty"] = [
            "pl": "W tym roku nie ma jeszcze modlitw w historii.",
            "en": "There are no prayers in the history for this year yet.",
            "la": "Hoc anno nullae adhuc orationes in historia sunt.",
            "de": "In diesem Jahr gibt es noch keine Gebete im Verlauf.",
            "fr": "Il n’y a pas encore de prières dans l’historique cette année.",
            "it": "Quest’anno non ci sono ancora preghiere nella cronologia.",
            "es": "Este año aún no hay oraciones en el historial.",
            "pt": "Ainda não há orações no histórico deste ano.",
            "nl": "Dit jaar staan er nog geen gebeden in de geschiedenis.",
            "sv": "Det finns inga böner i historiken för i år ännu.",
            "hr": "Ove godine još nema molitava u povijesti.",
            "tr": "Bu yıl geçmişte henüz dua yok."
        ]
        t["ui_year_prayers"] = [
            "pl": "Wszystkie modlitwy",
            "en": "All prayers",
            "la": "Orationes",
            "de": "Gebete",
            "fr": "Prières",
            "it": "Preghiere",
            "es": "Oraciones",
            "pt": "Orações",
            "nl": "Gebeden",
            "sv": "Böner",
            "hr": "Molitve",
            "tr": "Dualar"
        ]
        t["ui_year_rosaries"] = [
            "pl": "Różańce",
            "en": "Rosaries",
            "la": "Rosaria",
            "de": "Rosenkränze",
            "fr": "Rosaires",
            "it": "Rosari",
            "es": "Rosarios",
            "pt": "Rosários",
            "nl": "Rozenkransen",
            "sv": "Rosenkransar",
            "hr": "Krunice",
            "tr": "Tesbihler"
        ]
        t["ui_year_chaplets"] = [
            "pl": "Koronki",
            "en": "Chaplets",
            "la": "Coronae",
            "de": "Barmherzigkeitsrosenkränze",
            "fr": "Chapelets",
            "it": "Coroncine",
            "es": "Coronillas",
            "pt": "Terços da misericórdia",
            "nl": "Barmhartigheidsrozenkransen",
            "sv": "Barmhärtighetens rosenkransar",
            "hr": "Krunice milosrđa",
            "tr": "Merhamet tespihleri"
        ]
        t["ui_year_pompeian"] = [
            "pl": "Części nowenny pompejańskiej",
            "en": "Pompeian Novena parts",
            "la": "Partes novenae Pompeianae",
            "de": "Teile der pompejanischen Novene",
            "fr": "Parties de la neuvaine de Pompéi",
            "it": "Parti della novena di Pompei",
            "es": "Partes de la novena de Pompeya",
            "pt": "Partes da novena de Pompeia",
            "nl": "Delen van de pompejaanse noveen",
            "sv": "Delar av den pompejanska novenan",
            "hr": "Dijelovi Pompejske devetnice",
            "tr": "Pompey novenası bölümleri"
        ]
        t["ui_year_rose"] = [
            "pl": "Dziesiątki Róży Różańcowej",
            "en": "Living Rosary decades",
            "la": "Decades Rosarii Viventis",
            "de": "Gesätze im Lebendigen Rosenkranz",
            "fr": "Dizaines du Rosaire vivant",
            "it": "Decine del Rosario vivente",
            "es": "Decenas del Rosario viviente",
            "pt": "Dezenas do Rosário vivo",
            "nl": "Tientjes van de Levende Rozenkrans",
            "sv": "Dekader i Levande rosenkransen",
            "hr": "Desetice Živoga ružarija",
            "tr": "Yaşayan Tesbih onlukları"
        ]
        t["ui_year_longest_streak"] = [
            "pl": "Najdłuższa seria dni",
            "en": "Longest streak in days",
            "la": "Longissima series dierum",
            "de": "Längste Serie in Tagen",
            "fr": "Plus longue série de jours",
            "it": "Serie più lunga di giorni",
            "es": "Racha más larga de días",
            "pt": "Maior sequência de dias",
            "nl": "Langste reeks dagen",
            "sv": "Längsta svit i dagar",
            "hr": "Najdulji niz dana",
            "tr": "En uzun gün serisi"
        ]
        t["ui_year_answered"] = [
            "pl": "Wysłuchane intencje",
            "en": "Answered intentions",
            "la": "Intentiones exauditae",
            "de": "Erhörte Anliegen",
            "fr": "Intentions exaucées",
            "it": "Intenzioni esaudite",
            "es": "Intenciones escuchadas",
            "pt": "Intenções atendidas",
            "nl": "Verhoorde intenties",
            "sv": "Bönhörda böneämnen",
            "hr": "Uslišane nakane",
            "tr": "Kabul olan niyetler"
        ]
        t["ui_year_top_mysteries"] = [
            "pl": "Najczęściej odmawiane",
            "en": "Prayed most often",
            "la": "Saepissime orata",
            "de": "Am häufigsten gebetet",
            "fr": "Priés le plus souvent",
            "it": "Pregati più spesso",
            "es": "Rezados con más frecuencia",
            "pt": "Rezados com mais frequência",
            "nl": "Het vaakst gebeden",
            "sv": "Oftast bedda",
            "hr": "Najčešće moljena",
            "tr": "En sık dua edilen"
        ]
        t["ui_year_time_of_day"] = [
            "pl": "Najczęstsza pora modlitwy",
            "en": "Your usual time to pray",
            "la": "Hora orandi solita",
            "de": "Deine übliche Gebetszeit",
            "fr": "Ton moment habituel de prière",
            "it": "Il tuo momento abituale di preghiera",
            "es": "Tu momento habitual de oración",
            "pt": "Seu horário habitual de oração",
            "nl": "Je gebruikelijke gebedsmoment",
            "sv": "Din vanliga bönetid",
            "hr": "Tvoje uobičajeno vrijeme molitve",
            "tr": "Genelde dua ettiğin vakit"
        ]
        t["ui_year_busiest_month"] = [
            "pl": "Najbardziej modlitewny miesiąc",
            "en": "Month with the most prayers",
            "la": "Mensis plurimarum orationum",
            "de": "Monat mit den meisten Gebeten",
            "fr": "Mois avec le plus de prières",
            "it": "Mese con più preghiere",
            "es": "Mes con más oraciones",
            "pt": "Mês com mais orações",
            "nl": "Maand met de meeste gebeden",
            "sv": "Månaden med flest böner",
            "hr": "Mjesec s najviše molitava",
            "tr": "En çok dua edilen ay"
        ]
        t["ui_time_morning"] = [
            "pl": "Rano",
            "en": "Morning",
            "la": "Mane",
            "de": "Morgens",
            "fr": "Le matin",
            "it": "Al mattino",
            "es": "Por la mañana",
            "pt": "De manhã",
            "nl": "’s Ochtends",
            "sv": "På morgonen",
            "hr": "Ujutro",
            "tr": "Sabah"
        ]
        t["ui_time_afternoon"] = [
            "pl": "Po południu",
            "en": "Afternoon",
            "la": "Post meridiem",
            "de": "Nachmittags",
            "fr": "L’après-midi",
            "it": "Al pomeriggio",
            "es": "Por la tarde",
            "pt": "À tarde",
            "nl": "’s Middags",
            "sv": "På eftermiddagen",
            "hr": "Poslijepodne",
            "tr": "Öğleden sonra"
        ]
        t["ui_time_evening"] = [
            "pl": "Wieczorem",
            "en": "Evening",
            "la": "Vesperi",
            "de": "Abends",
            "fr": "Le soir",
            "it": "La sera",
            "es": "Por la noche",
            "pt": "À noite",
            "nl": "’s Avonds",
            "sv": "På kvällen",
            "hr": "Navečer",
            "tr": "Akşam"
        ]
        t["ui_time_night"] = [
            "pl": "W nocy",
            "en": "Night",
            "la": "Noctu",
            "de": "Nachts",
            "fr": "La nuit",
            "it": "Di notte",
            "es": "De madrugada",
            "pt": "De madrugada",
            "nl": "’s Nachts",
            "sv": "På natten",
            "hr": "Noću",
            "tr": "Gece"
        ]
        t["guide_year_t"] = [
            "pl": "Podsumowanie roku",
            "en": "Year in review",
            "la": "Annus recensitus",
            "de": "Jahresrückblick",
            "fr": "Bilan de l’année",
            "it": "Riepilogo dell’anno",
            "es": "Resumen del año",
            "pt": "Retrospectiva do ano",
            "nl": "Jaaroverzicht",
            "sv": "Året i korthet",
            "hr": "Pregled godine",
            "tr": "Yılın özeti"
        ]
        t["guide_year_b"] = [
            "pl": "W historii (ikona wykresu u góry) zobaczysz swój rok w modlitwie: ile modlitw, różańców i dni modlitwy, najdłuższą serię, najczęściej odmawiane tajemnice, ulubioną porę i wysłuchane intencje. Możesz je udostępnić jako obrazek. W grudniu i na początku stycznia zaproszenie pojawia się też na ekranie głównym. Na ekranie podsumowania wybierzesz też pojedynczy miesiąc, a w pierwszym tygodniu miesiąca ekran główny zaprasza do podsumowania poprzedniego.",
            "en": "In the history (the chart icon at the top) you can see your year in prayer: how many prayers, rosaries and days of prayer, your longest streak, the mysteries you prayed most, your usual time and your answered intentions. You can share it as a picture. In December and early January an invitation also appears on the home screen. On the summary screen you can also choose a single month, and in the first week of a month Home invites you to look back at the month before.",
            "la": "In historia (icon diagrammatis in summo) annum tuum in oratione vides: quot orationes, rosaria et dies orationis, longissimam seriem, mysteria saepissime orata, horam solitam et intentiones exauditas. Ut imaginem communicare potes. Mense Decembri et ineunte Ianuario invitatio etiam in pagina prima apparet. In pagina summarii etiam singulum mensem eligere potes; prima mensis hebdomade pagina prima ad summarium mensis praeteriti invitat.",
            "de": "Im Verlauf (Diagramm-Symbol oben) siehst du dein Jahr im Gebet: wie viele Gebete, Rosenkränze und Gebetstage, deine längste Serie, die häufigsten Geheimnisse, deine übliche Zeit und erhörte Anliegen. Du kannst es als Bild teilen. Im Dezember und Anfang Januar erscheint auch eine Einladung auf dem Startbildschirm. In der Übersicht kannst du auch einen einzelnen Monat wählen; in der ersten Woche eines Monats lädt der Startbildschirm zum Rückblick auf den Vormonat ein.",
            "fr": "Dans l’historique (icône de graphique en haut), tu vois ton année de prière : combien de prières, de rosaires et de jours de prière, ta plus longue série, les mystères les plus priés, ton moment habituel et les intentions exaucées. Tu peux la partager en image. En décembre et début janvier, une invitation apparaît aussi sur l’écran d’accueil. Dans le résumé, tu peux aussi choisir un seul mois ; la première semaine du mois, l’accueil t’invite à revoir le mois précédent.",
            "it": "Nella cronologia (icona del grafico in alto) vedi il tuo anno di preghiera: quante preghiere, rosari e giorni di preghiera, la serie più lunga, i misteri più pregati, il momento abituale e le intenzioni esaudite. Puoi condividerlo come immagine. A dicembre e a inizio gennaio un invito appare anche nella schermata iniziale. Nel riepilogo puoi anche scegliere un singolo mese; nella prima settimana del mese la schermata iniziale invita a rivedere il mese precedente.",
            "es": "En el historial (icono de gráfico arriba) ves tu año de oración: cuántas oraciones, rosarios y días de oración, tu racha más larga, los misterios más rezados, tu momento habitual y las intenciones escuchadas. Puedes compartirlo como imagen. En diciembre y a principios de enero aparece también una invitación en la pantalla de inicio. En el resumen también puedes elegir un solo mes; en la primera semana del mes, el inicio te invita a repasar el mes anterior.",
            "pt": "No histórico (ícone de gráfico no alto) você vê seu ano de oração: quantas orações, rosários e dias de oração, sua maior sequência, os mistérios mais rezados, seu horário habitual e as intenções atendidas. Você pode compartilhá-lo como imagem. Em dezembro e no início de janeiro, um convite aparece também na tela inicial. No resumo também pode escolher um só mês; na primeira semana do mês, o início convida a rever o mês anterior.",
            "nl": "In de geschiedenis (grafiekpictogram bovenaan) zie je jouw jaar in gebed: hoeveel gebeden, rozenkransen en gebedsdagen, je langste reeks, de meest gebeden geheimen, je gebruikelijke moment en verhoorde intenties. Je kunt het als afbeelding delen. In december en begin januari verschijnt ook een uitnodiging op het startscherm. In het overzicht kun je ook één maand kiezen; in de eerste week van een maand nodigt het beginscherm uit om op de vorige maand terug te kijken.",
            "sv": "I historiken (diagramsymbolen högst upp) ser du ditt år i bön: hur många böner, rosenkransar och bönedagar, din längsta svit, de mest bedda mysterierna, din vanliga tid och bönhörda böneämnen. Du kan dela det som en bild. I december och i början av januari visas också en inbjudan på startskärmen. I sammanfattningen kan du också välja en enskild månad; första veckan i månaden bjuder startskärmen in till en tillbakablick på förra månaden.",
            "hr": "U povijesti (ikona grafikona na vrhu) vidiš svoju godinu u molitvi: koliko molitava, krunica i dana molitve, najdulji niz, najčešće moljena otajstva, uobičajeno vrijeme i uslišane nakane. Možeš je podijeliti kao sliku. U prosincu i početkom siječnja poziv se pojavljuje i na početnom zaslonu. U pregledu možeš odabrati i jedan mjesec; u prvom tjednu mjeseca početni zaslon poziva na pregled prethodnog mjeseca.",
            "tr": "Geçmişte (üstteki grafik simgesi) duayla geçen yılını görürsün: kaç dua, tesbih ve dua günü, en uzun serin, en sık dua edilen sırlar, genelde dua ettiğin vakit ve kabul olan niyetler. Bunu resim olarak paylaşabilirsin. Aralık ve ocak başında ana ekranda da bir davet görünür. Özette tek bir ay da seçebilirsin; ayın ilk haftasında ana ekran önceki aya göz atmaya davet eder."
        ]
        t["lit_season_advent"] = [
            "pl": "Adwent",
            "en": "Advent",
            "la": "Adventus",
            "de": "Advent",
            "fr": "Avent",
            "it": "Avvento",
            "es": "Adviento",
            "pt": "Advento",
            "nl": "Advent",
            "sv": "Advent",
            "hr": "Došašće",
            "tr": "Advent"
        ]
        t["lit_season_christmas"] = [
            "pl": "Okres Bożego Narodzenia",
            "en": "Christmas season",
            "la": "Tempus Nativitatis",
            "de": "Weihnachtszeit",
            "fr": "Temps de Noël",
            "it": "Tempo di Natale",
            "es": "Tiempo de Navidad",
            "pt": "Tempo do Natal",
            "nl": "Kersttijd",
            "sv": "Jultiden",
            "hr": "Božićno vrijeme",
            "tr": "Noel dönemi"
        ]
        t["lit_season_lent"] = [
            "pl": "Wielki Post",
            "en": "Lent",
            "la": "Quadragesima",
            "de": "Fastenzeit",
            "fr": "Carême",
            "it": "Quaresima",
            "es": "Cuaresma",
            "pt": "Quaresma",
            "nl": "Veertigdagentijd",
            "sv": "Fastan",
            "hr": "Korizma",
            "tr": "Büyük Perhiz"
        ]
        t["lit_season_triduum"] = [
            "pl": "Triduum Paschalne",
            "en": "Easter Triduum",
            "la": "Triduum Paschale",
            "de": "Österliches Triduum",
            "fr": "Triduum pascal",
            "it": "Triduo pasquale",
            "es": "Triduo pascual",
            "pt": "Tríduo pascal",
            "nl": "Paastriduüm",
            "sv": "Påskens tre dagar",
            "hr": "Vazmeno trodnevlje",
            "tr": "Paskalya Üç Günü"
        ]
        t["lit_season_easter"] = [
            "pl": "Okres Wielkanocny",
            "en": "Easter season",
            "la": "Tempus Paschale",
            "de": "Osterzeit",
            "fr": "Temps pascal",
            "it": "Tempo di Pasqua",
            "es": "Tiempo de Pascua",
            "pt": "Tempo pascal",
            "nl": "Paastijd",
            "sv": "Påsktiden",
            "hr": "Vazmeno vrijeme",
            "tr": "Paskalya dönemi"
        ]
        t["lit_season_ordinary"] = [
            "pl": "Okres zwykły",
            "en": "Ordinary Time",
            "la": "Tempus per annum",
            "de": "Zeit im Jahreskreis",
            "fr": "Temps ordinaire",
            "it": "Tempo ordinario",
            "es": "Tiempo ordinario",
            "pt": "Tempo comum",
            "nl": "Door het jaar",
            "sv": "Tiden under året",
            "hr": "Kroz godinu",
            "tr": "Olağan dönem"
        ]
        t["lit_maryMotherOfGod"] = [
            "pl": "Świętej Bożej Rodzicielki Maryi",
            "en": "Mary, Mother of God",
            "la": "Sanctae Dei Genetricis Mariae",
            "de": "Hochfest der Gottesmutter Maria",
            "fr": "Sainte Marie, Mère de Dieu",
            "it": "Maria Santissima Madre di Dio",
            "es": "Santa María, Madre de Dios",
            "pt": "Santa Maria, Mãe de Deus",
            "nl": "Maria, Moeder van God",
            "sv": "Guds moder Maria",
            "hr": "Sveta Marija Bogorodica",
            "tr": "Tanrı’nın Annesi Meryem"
        ]
        t["lit_epiphany"] = [
            "pl": "Objawienie Pańskie",
            "en": "Epiphany of the Lord",
            "la": "Epiphania Domini",
            "de": "Erscheinung des Herrn",
            "fr": "Épiphanie du Seigneur",
            "it": "Epifania del Signore",
            "es": "Epifanía del Señor",
            "pt": "Epifania do Senhor",
            "nl": "Openbaring des Heren",
            "sv": "Trettondedag jul",
            "hr": "Bogojavljenje",
            "tr": "Rab’bin Görünümü"
        ]
        t["lit_baptismOfTheLord"] = [
            "pl": "Chrzest Pański",
            "en": "Baptism of the Lord",
            "la": "Baptismatis Domini",
            "de": "Taufe des Herrn",
            "fr": "Baptême du Seigneur",
            "it": "Battesimo del Signore",
            "es": "Bautismo del Señor",
            "pt": "Batismo do Senhor",
            "nl": "Doop van de Heer",
            "sv": "Herrens dop",
            "hr": "Krštenje Gospodinovo",
            "tr": "Rab’bin Vaftizi"
        ]
        t["lit_presentation"] = [
            "pl": "Ofiarowanie Pańskie",
            "en": "Presentation of the Lord",
            "la": "Praesentationis Domini",
            "de": "Darstellung des Herrn",
            "fr": "Présentation du Seigneur",
            "it": "Presentazione del Signore",
            "es": "Presentación del Señor",
            "pt": "Apresentação do Senhor",
            "nl": "Opdracht van de Heer",
            "sv": "Kyndelsmässodagen",
            "hr": "Prikazanje Gospodinovo",
            "tr": "Rab’bin Tapınağa Sunuluşu"
        ]
        t["lit_stJoseph"] = [
            "pl": "Świętego Józefa",
            "en": "Saint Joseph",
            "la": "Sancti Ioseph",
            "de": "Heiliger Josef",
            "fr": "Saint Joseph",
            "it": "San Giuseppe",
            "es": "San José",
            "pt": "São José",
            "nl": "Heilige Jozef",
            "sv": "Den helige Josef",
            "hr": "Sveti Josip",
            "tr": "Aziz Yusuf"
        ]
        t["lit_annunciation"] = [
            "pl": "Zwiastowanie Pańskie",
            "en": "Annunciation of the Lord",
            "la": "Annuntiationis Domini",
            "de": "Verkündigung des Herrn",
            "fr": "Annonciation du Seigneur",
            "it": "Annunciazione del Signore",
            "es": "Anunciación del Señor",
            "pt": "Anunciação do Senhor",
            "nl": "Aankondiging van de Heer",
            "sv": "Jungfru Marie bebådelsedag",
            "hr": "Navještenje Gospodinovo",
            "tr": "Müjde Bayramı"
        ]
        t["lit_ashWednesday"] = [
            "pl": "Środa Popielcowa",
            "en": "Ash Wednesday",
            "la": "Feria IV Cinerum",
            "de": "Aschermittwoch",
            "fr": "Mercredi des Cendres",
            "it": "Mercoledì delle Ceneri",
            "es": "Miércoles de Ceniza",
            "pt": "Quarta-feira de Cinzas",
            "nl": "Aswoensdag",
            "sv": "Askonsdagen",
            "hr": "Čista srijeda",
            "tr": "Kül Çarşambası"
        ]
        t["lit_palmSunday"] = [
            "pl": "Niedziela Palmowa",
            "en": "Palm Sunday",
            "la": "Dominica in Palmis",
            "de": "Palmsonntag",
            "fr": "Dimanche des Rameaux",
            "it": "Domenica delle Palme",
            "es": "Domingo de Ramos",
            "pt": "Domingo de Ramos",
            "nl": "Palmzondag",
            "sv": "Palmsöndagen",
            "hr": "Cvjetnica",
            "tr": "Hurma Pazarı"
        ]
        t["lit_holyThursday"] = [
            "pl": "Wielki Czwartek",
            "en": "Holy Thursday",
            "la": "Feria V in Cena Domini",
            "de": "Gründonnerstag",
            "fr": "Jeudi saint",
            "it": "Giovedì santo",
            "es": "Jueves Santo",
            "pt": "Quinta-feira Santa",
            "nl": "Witte Donderdag",
            "sv": "Skärtorsdagen",
            "hr": "Veliki četvrtak",
            "tr": "Kutsal Perşembe"
        ]
        t["lit_goodFriday"] = [
            "pl": "Wielki Piątek",
            "en": "Good Friday",
            "la": "Feria VI in Passione Domini",
            "de": "Karfreitag",
            "fr": "Vendredi saint",
            "it": "Venerdì santo",
            "es": "Viernes Santo",
            "pt": "Sexta-feira Santa",
            "nl": "Goede Vrijdag",
            "sv": "Långfredagen",
            "hr": "Veliki petak",
            "tr": "Kutsal Cuma"
        ]
        t["lit_holySaturday"] = [
            "pl": "Wielka Sobota",
            "en": "Holy Saturday",
            "la": "Sabbatum Sanctum",
            "de": "Karsamstag",
            "fr": "Samedi saint",
            "it": "Sabato santo",
            "es": "Sábado Santo",
            "pt": "Sábado Santo",
            "nl": "Stille Zaterdag",
            "sv": "Påskafton",
            "hr": "Velika subota",
            "tr": "Kutsal Cumartesi"
        ]
        t["lit_easter"] = [
            "pl": "Niedziela Zmartwychwstania Pańskiego",
            "en": "Easter Sunday",
            "la": "Dominica Resurrectionis",
            "de": "Ostersonntag",
            "fr": "Dimanche de Pâques",
            "it": "Domenica di Pasqua",
            "es": "Domingo de Resurrección",
            "pt": "Domingo de Páscoa",
            "nl": "Paaszondag",
            "sv": "Påskdagen",
            "hr": "Uskrs",
            "tr": "Paskalya Pazarı"
        ]
        t["lit_divineMercy"] = [
            "pl": "Niedziela Miłosierdzia Bożego",
            "en": "Divine Mercy Sunday",
            "la": "Dominica de Divina Misericordia",
            "de": "Sonntag der Barmherzigkeit",
            "fr": "Dimanche de la Divine Miséricorde",
            "it": "Domenica della Divina Misericordia",
            "es": "Domingo de la Divina Misericordia",
            "pt": "Domingo da Divina Misericórdia",
            "nl": "Zondag van de Goddelijke Barmhartigheid",
            "sv": "Den gudomliga barmhärtighetens söndag",
            "hr": "Nedjelja Božanskog milosrđa",
            "tr": "İlahi Merhamet Pazarı"
        ]
        t["lit_ascension"] = [
            "pl": "Wniebowstąpienie Pańskie",
            "en": "Ascension of the Lord",
            "la": "Ascensio Domini",
            "de": "Christi Himmelfahrt",
            "fr": "Ascension du Seigneur",
            "it": "Ascensione del Signore",
            "es": "Ascensión del Señor",
            "pt": "Ascensão do Senhor",
            "nl": "Hemelvaart van de Heer",
            "sv": "Kristi himmelsfärds dag",
            "hr": "Uzašašće Gospodinovo",
            "tr": "Rab’bin Göğe Yükselişi"
        ]
        t["lit_pentecost"] = [
            "pl": "Zesłanie Ducha Świętego",
            "en": "Pentecost",
            "la": "Dominica Pentecostes",
            "de": "Pfingsten",
            "fr": "Pentecôte",
            "it": "Pentecoste",
            "es": "Pentecostés",
            "pt": "Pentecostes",
            "nl": "Pinksteren",
            "sv": "Pingstdagen",
            "hr": "Duhovi",
            "tr": "Pentekost"
        ]
        t["lit_trinity"] = [
            "pl": "Najświętszej Trójcy",
            "en": "Most Holy Trinity",
            "la": "Sanctissimae Trinitatis",
            "de": "Dreifaltigkeitssonntag",
            "fr": "Sainte Trinité",
            "it": "Santissima Trinità",
            "es": "Santísima Trinidad",
            "pt": "Santíssima Trindade",
            "nl": "Heilige Drie-eenheid",
            "sv": "Heliga trefaldighets dag",
            "hr": "Presveto Trojstvo",
            "tr": "Kutsal Üçlü"
        ]
        t["lit_corpusChristi"] = [
            "pl": "Boże Ciało",
            "en": "Corpus Christi",
            "la": "Sanctissimi Corporis et Sanguinis Christi",
            "de": "Fronleichnam",
            "fr": "Fête-Dieu",
            "it": "Corpus Domini",
            "es": "Corpus Christi",
            "pt": "Corpus Christi",
            "nl": "Sacramentsdag",
            "sv": "Kristi kropps och blods högtid",
            "hr": "Tijelovo",
            "tr": "Mesih’in Bedeni ve Kanı"
        ]
        t["lit_sacredHeart"] = [
            "pl": "Najświętszego Serca Pana Jezusa",
            "en": "Sacred Heart of Jesus",
            "la": "Sacratissimi Cordis Iesu",
            "de": "Heiligstes Herz Jesu",
            "fr": "Sacré-Cœur de Jésus",
            "it": "Sacratissimo Cuore di Gesù",
            "es": "Sagrado Corazón de Jesús",
            "pt": "Sagrado Coração de Jesus",
            "nl": "Heilig Hart van Jezus",
            "sv": "Jesu heliga hjärta",
            "hr": "Presveto Srce Isusovo",
            "tr": "İsa’nın Kutsal Kalbi"
        ]
        t["lit_peterAndPaul"] = [
            "pl": "Świętych Apostołów Piotra i Pawła",
            "en": "Saints Peter and Paul",
            "la": "Sanctorum Petri et Pauli",
            "de": "Heilige Petrus und Paulus",
            "fr": "Saints Pierre et Paul",
            "it": "Santi Pietro e Paolo",
            "es": "San Pedro y San Pablo",
            "pt": "São Pedro e São Paulo",
            "nl": "Heiligen Petrus en Paulus",
            "sv": "Apostlarna Petrus och Paulus",
            "hr": "Sveti Petar i Pavao",
            "tr": "Aziz Petrus ve Pavlus"
        ]
        t["lit_transfiguration"] = [
            "pl": "Przemienienie Pańskie",
            "en": "Transfiguration of the Lord",
            "la": "In Transfiguratione Domini",
            "de": "Verklärung des Herrn",
            "fr": "Transfiguration du Seigneur",
            "it": "Trasfigurazione del Signore",
            "es": "Transfiguración del Señor",
            "pt": "Transfiguração do Senhor",
            "nl": "Gedaanteverandering van de Heer",
            "sv": "Kristi förklarings dag",
            "hr": "Preobraženje Gospodinovo",
            "tr": "Rab’bin Görünüm Değiştirmesi"
        ]
        t["lit_assumption"] = [
            "pl": "Wniebowzięcie Najświętszej Maryi Panny",
            "en": "Assumption of Mary",
            "la": "In Assumptione Beatae Mariae Virginis",
            "de": "Mariä Himmelfahrt",
            "fr": "Assomption de la Vierge Marie",
            "it": "Assunzione della Beata Vergine Maria",
            "es": "Asunción de la Virgen María",
            "pt": "Assunção de Nossa Senhora",
            "nl": "Maria-Tenhemelopneming",
            "sv": "Jungfru Marie upptagning i himlen",
            "hr": "Uznesenje Blažene Djevice Marije",
            "tr": "Meryem’in Göğe Alınışı"
        ]
        t["lit_nativityOfMary"] = [
            "pl": "Narodzenie Najświętszej Maryi Panny",
            "en": "Nativity of Mary",
            "la": "In Nativitate Beatae Mariae Virginis",
            "de": "Mariä Geburt",
            "fr": "Nativité de la Vierge Marie",
            "it": "Natività della Beata Vergine Maria",
            "es": "Natividad de la Virgen María",
            "pt": "Natividade de Nossa Senhora",
            "nl": "Maria-Geboorte",
            "sv": "Jungfru Marie födelse",
            "hr": "Rođenje Blažene Djevice Marije",
            "tr": "Meryem’in Doğumu"
        ]
        t["lit_ourLadyOfTheRosary"] = [
            "pl": "Najświętszej Maryi Panny Różańcowej",
            "en": "Our Lady of the Rosary",
            "la": "Beatae Mariae Virginis a Rosario",
            "de": "Unsere Liebe Frau vom Rosenkranz",
            "fr": "Notre-Dame du Rosaire",
            "it": "Beata Vergine Maria del Rosario",
            "es": "Nuestra Señora del Rosario",
            "pt": "Nossa Senhora do Rosário",
            "nl": "Onze-Lieve-Vrouw van de Rozenkrans",
            "sv": "Vår Fru av rosenkransen",
            "hr": "Blažena Djevica Marija od Krunice",
            "tr": "Tesbih Meryem Ana’sı"
        ]
        t["lit_allSaints"] = [
            "pl": "Wszystkich Świętych",
            "en": "All Saints",
            "la": "Omnium Sanctorum",
            "de": "Allerheiligen",
            "fr": "Toussaint",
            "it": "Tutti i Santi",
            "es": "Todos los Santos",
            "pt": "Todos os Santos",
            "nl": "Allerheiligen",
            "sv": "Alla helgons dag",
            "hr": "Svi sveti",
            "tr": "Tüm Azizler"
        ]
        t["lit_allSouls"] = [
            "pl": "Wspomnienie Wszystkich Wiernych Zmarłych",
            "en": "All Souls",
            "la": "Commemoratio Omnium Fidelium Defunctorum",
            "de": "Allerseelen",
            "fr": "Commémoration des fidèles défunts",
            "it": "Commemorazione dei defunti",
            "es": "Fieles Difuntos",
            "pt": "Fiéis Defuntos",
            "nl": "Allerzielen",
            "sv": "Alla själars dag",
            "hr": "Dušni dan",
            "tr": "Tüm Ölülerin Anması"
        ]
        t["lit_christTheKing"] = [
            "pl": "Jezusa Chrystusa, Króla Wszechświata",
            "en": "Christ the King",
            "la": "Domini Nostri Iesu Christi Universorum Regis",
            "de": "Christkönigssonntag",
            "fr": "Christ, Roi de l’Univers",
            "it": "Cristo Re dell’Universo",
            "es": "Jesucristo, Rey del Universo",
            "pt": "Cristo Rei do Universo",
            "nl": "Christus Koning",
            "sv": "Kristi konungadömes dag",
            "hr": "Krist Kralj",
            "tr": "Evrenin Kralı Mesih"
        ]
        t["lit_firstSundayOfAdvent"] = [
            "pl": "Pierwsza Niedziela Adwentu",
            "en": "First Sunday of Advent",
            "la": "Dominica I Adventus",
            "de": "Erster Adventssonntag",
            "fr": "Premier dimanche de l’Avent",
            "it": "Prima domenica di Avvento",
            "es": "Primer domingo de Adviento",
            "pt": "Primeiro domingo do Advento",
            "nl": "Eerste zondag van de advent",
            "sv": "Första söndagen i advent",
            "hr": "Prva nedjelja došašća",
            "tr": "Advent’in ilk Pazarı"
        ]
        t["lit_immaculateConception"] = [
            "pl": "Niepokalane Poczęcie Najświętszej Maryi Panny",
            "en": "Immaculate Conception",
            "la": "In Conceptione Immaculata Beatae Mariae Virginis",
            "de": "Mariä Empfängnis",
            "fr": "Immaculée Conception",
            "it": "Immacolata Concezione",
            "es": "Inmaculada Concepción",
            "pt": "Imaculada Conceição",
            "nl": "Onbevlekte Ontvangenis",
            "sv": "Jungfru Marie obefläckade avlelse",
            "hr": "Bezgrešno začeće Blažene Djevice Marije",
            "tr": "Lekesiz Gebelik"
        ]
        t["lit_christmas"] = [
            "pl": "Boże Narodzenie",
            "en": "Christmas",
            "la": "Nativitas Domini",
            "de": "Weihnachten",
            "fr": "Noël",
            "it": "Natale del Signore",
            "es": "Navidad",
            "pt": "Natal do Senhor",
            "nl": "Kerstmis",
            "sv": "Juldagen",
            "hr": "Božić",
            "tr": "Noel"
        ]
        t["ui_liturgy"] = [
            "pl": "Kalendarz liturgiczny",
            "en": "Liturgical calendar",
            "la": "Calendarium liturgicum",
            "de": "Liturgischer Kalender",
            "fr": "Calendrier liturgique",
            "it": "Calendario liturgico",
            "es": "Calendario litúrgico",
            "pt": "Calendário litúrgico",
            "nl": "Liturgische kalender",
            "sv": "Liturgisk kalender",
            "hr": "Liturgijski kalendar",
            "tr": "Litürji takvimi"
        ]
        t["ui_liturgy_today"] = [
            "pl": "Dziś",
            "en": "Today",
            "la": "Hodie",
            "de": "Heute",
            "fr": "Aujourd’hui",
            "it": "Oggi",
            "es": "Hoy",
            "pt": "Hoje",
            "nl": "Vandaag",
            "sv": "I dag",
            "hr": "Danas",
            "tr": "Bugün"
        ]
        t["ui_liturgy_upcoming"] = [
            "pl": "Najbliższe uroczystości i święta",
            "en": "Coming solemnities and feasts",
            "la": "Proximae sollemnitates et festa",
            "de": "Kommende Hochfeste und Feste",
            "fr": "Prochaines solennités et fêtes",
            "it": "Prossime solennità e feste",
            "es": "Próximas solemnidades y fiestas",
            "pt": "Próximas solenidades e festas",
            "nl": "Komende hoogfeesten en feesten",
            "sv": "Kommande högtider och fester",
            "hr": "Nadolazeće svetkovine i blagdani",
            "tr": "Yaklaşan bayramlar"
        ]
        t["ui_liturgy_suggested"] = [
            "pl": "Modlitwa na dziś",
            "en": "Prayer for today",
            "la": "Oratio hodierna",
            "de": "Gebet für heute",
            "fr": "Prière pour aujourd’hui",
            "it": "Preghiera per oggi",
            "es": "Oración para hoy",
            "pt": "Oração para hoje",
            "nl": "Gebed voor vandaag",
            "sv": "Bön för i dag",
            "hr": "Molitva za danas",
            "tr": "Bugünün duası"
        ]
        t["ui_liturgy_hint"] = [
            "pl": "Według kalendarza liturgicznego Kościoła w Polsce: z uroczystościami patronów Polski i Wniebowstąpieniem w niedzielę. Daty świąt ruchomych aplikacja liczy sama, bez internetu.",
            "en": "Following the General Roman Calendar. Some countries keep certain feasts on another day (e.g. the Ascension on Sunday).",
            "la": "Secundum Calendarium Romanum Generale. In quibusdam nationibus quaedam festa alio die celebrantur (e.g. Ascensio Dominica).",
            "de": "Nach dem Allgemeinen Römischen Kalender. Manche Länder feiern einige Feste an einem anderen Tag (z. B. Christi Himmelfahrt am Sonntag).",
            "fr": "Selon le calendrier romain général. Certains pays célèbrent quelques fêtes un autre jour (p. ex. l’Ascension le dimanche).",
            "it": "Secondo il Calendario romano generale. Alcuni Paesi celebrano certe feste in un altro giorno (ad es. l’Ascensione la domenica).",
            "es": "Según el Calendario romano general. Algunos países celebran ciertas fiestas otro día (p. ej. la Ascensión en domingo).",
            "pt": "Segundo o Calendário Romano Geral. Alguns países celebram certas festas em outro dia (p. ex. a Ascensão no domingo).",
            "nl": "Volgens de algemene Romeinse kalender. Sommige landen vieren bepaalde feesten op een andere dag (bijv. Hemelvaart op zondag).",
            "sv": "Enligt den allmänna romerska kalendern. Vissa länder firar en del fester en annan dag (t.ex. Kristi himmelsfärd på söndag).",
            "hr": "Prema općem rimskom kalendaru. Neke zemlje slave pojedine blagdane drugoga dana (npr. Uzašašće u nedjelju).",
            "tr": "Genel Roma Takvimi’ne göre. Bazı ülkeler bazı bayramları başka bir günde kutlar (ör. Göğe Yükseliş’i Pazar günü)."
        ]
        t["lit_tip_mercy_novena"] = [
            "pl": "Nowenna przed Niedzielą Miłosierdzia – odmów koronkę",
            "en": "Novena before Divine Mercy Sunday – pray the chaplet",
            "la": "Novena ante Dominicam de Divina Misericordia – coronam ora",
            "de": "Novene vor dem Barmherzigkeitssonntag – bete den Barmherzigkeitsrosenkranz",
            "fr": "Neuvaine avant le dimanche de la Miséricorde – prie le chapelet",
            "it": "Novena prima della Domenica della Misericordia – prega la coroncina",
            "es": "Novena antes del Domingo de la Misericordia – reza la coronilla",
            "pt": "Novena antes do Domingo da Misericórdia – reze o terço",
            "nl": "Noveen voor de Barmhartigheidszondag – bid de rozenkrans",
            "sv": "Novena före barmhärtighetens söndag – be rosenkransen",
            "hr": "Devetnica prije Nedjelje milosrđa – moli krunicu",
            "tr": "Merhamet Pazarı öncesi novena – merhamet tespihini dua et"
        ]
        t["lit_tip_friday"] = [
            "pl": "Piątek – Godzina Miłosierdzia o 15:00",
            "en": "Friday – the Hour of Mercy at 3 pm",
            "la": "Feria VI – Hora Misericordiae hora XV",
            "de": "Freitag – Stunde der Barmherzigkeit um 15 Uhr",
            "fr": "Vendredi – l’Heure de la Miséricorde à 15 h",
            "it": "Venerdì – l’Ora della Misericordia alle 15",
            "es": "Viernes – la Hora de la Misericordia a las 15",
            "pt": "Sexta-feira – a Hora da Misericórdia às 15h",
            "nl": "Vrijdag – het Uur van de Barmhartigheid om 15 uur",
            "sv": "Fredag – barmhärtighetens timme kl. 15",
            "hr": "Petak – Čas milosrđa u 15 sati",
            "tr": "Cuma – saat 15’te Merhamet Saati"
        ]
        t["lit_tip_october"] = [
            "pl": "Październik – miesiąc różańca",
            "en": "October – the month of the rosary",
            "la": "October – mensis rosarii",
            "de": "Oktober – Rosenkranzmonat",
            "fr": "Octobre – mois du rosaire",
            "it": "Ottobre – mese del rosario",
            "es": "Octubre – mes del rosario",
            "pt": "Outubro – mês do rosário",
            "nl": "Oktober – rozenkransmaand",
            "sv": "Oktober – rosenkransens månad",
            "hr": "Listopad – mjesec krunice",
            "tr": "Ekim – tesbih ayı"
        ]
        t["lit_tip_may"] = [
            "pl": "Maj – miesiąc maryjny",
            "en": "May – the month of Mary",
            "la": "Maius – mensis Marianus",
            "de": "Mai – Marienmonat",
            "fr": "Mai – mois de Marie",
            "it": "Maggio – mese mariano",
            "es": "Mayo – mes de María",
            "pt": "Maio – mês de Maria",
            "nl": "Mei – Mariamaand",
            "sv": "Maj – Marias månad",
            "hr": "Svibanj – Marijin mjesec",
            "tr": "Mayıs – Meryem ayı"
        ]
        t["lit_tip_angelus"] = [
            "pl": "W południe – Anioł Pański",
            "en": "At noon – the Angelus",
            "la": "Meridie – Angelus Domini",
            "de": "Am Mittag – Engel des Herrn",
            "fr": "À midi – l’Angélus",
            "it": "A mezzogiorno – l’Angelus",
            "es": "Al mediodía – el Ángelus",
            "pt": "Ao meio-dia – o Ângelus",
            "nl": "Om twaalf uur – het Angelus",
            "sv": "Vid middagstid – Angelus",
            "hr": "U podne – Anđeo Gospodnji",
            "tr": "Öğlen – Angelus duası"
        ]
        t["lit_tip_regina"] = [
            "pl": "W południe – Królowo nieba",
            "en": "At noon – the Regina Caeli",
            "la": "Meridie – Regina Caeli",
            "de": "Am Mittag – Regina Caeli",
            "fr": "À midi – le Regina Caeli",
            "it": "A mezzogiorno – il Regina Caeli",
            "es": "Al mediodía – el Regina Caeli",
            "pt": "Ao meio-dia – o Regina Caeli",
            "nl": "Om twaalf uur – het Regina Caeli",
            "sv": "Vid middagstid – Regina Caeli",
            "hr": "U podne – Kraljice neba",
            "tr": "Öğlen – Regina Caeli"
        ]
        t["guide_liturgy_t"] = [
            "pl": "Kalendarz liturgiczny",
            "en": "Liturgical calendar",
            "la": "Calendarium liturgicum",
            "de": "Liturgischer Kalender",
            "fr": "Calendrier liturgique",
            "it": "Calendario liturgico",
            "es": "Calendario litúrgico",
            "pt": "Calendário litúrgico",
            "nl": "Liturgische kalender",
            "sv": "Liturgisk kalender",
            "hr": "Liturgijski kalendar",
            "tr": "Litürji takvimi"
        ]
        t["guide_liturgy_b"] = [
            "pl": "Na ekranie głównym znajdziesz okres liturgiczny z jego kolorem, dzisiejszą uroczystość i najbliższe święta – liczone w telefonie, bez internetu. Aplikacja podpowiada też modlitwy z tego, co w niej jest: koronkę w nowennie przed Niedzielą Miłosierdzia i w piątki, różaniec w październiku i maju.",
            "en": "On the home screen you will find the liturgical season with its color, today’s celebration and the coming feasts – worked out on the phone, without the internet. The app also suggests prayers it has: the chaplet in the novena before Divine Mercy Sunday and on Fridays, the rosary in October and May.",
            "la": "In pagina prima tempus liturgicum cum colore, celebrationem hodiernam et festa proxima invenies – in telephono computata, sine interreti. Applicatio etiam orationes suas suggerit: coronam in novena ante Dominicam de Divina Misericordia et feriis VI, rosarium mensibus Octobri et Maio.",
            "de": "Auf dem Startbildschirm findest du die liturgische Zeit mit ihrer Farbe, die heutige Feier und die nächsten Feste – auf dem Telefon berechnet, ohne Internet. Die App schlägt auch Gebete vor, die sie hat: den Barmherzigkeitsrosenkranz in der Novene vor dem Barmherzigkeitssonntag und freitags, den Rosenkranz im Oktober und Mai.",
            "fr": "Sur l’écran d’accueil, tu trouves le temps liturgique avec sa couleur, la célébration du jour et les prochaines fêtes – calculés sur le téléphone, sans internet. L’app suggère aussi ses prières : le chapelet pendant la neuvaine avant le dimanche de la Miséricorde et le vendredi, le rosaire en octobre et en mai.",
            "it": "Nella schermata iniziale trovi il tempo liturgico con il suo colore, la celebrazione di oggi e le prossime feste – calcolati sul telefono, senza internet. L’app suggerisce anche le sue preghiere: la coroncina nella novena prima della Domenica della Misericordia e il venerdì, il rosario a ottobre e maggio.",
            "es": "En la pantalla de inicio encuentras el tiempo litúrgico con su color, la celebración de hoy y las próximas fiestas, calculados en el teléfono, sin internet. La app también sugiere sus oraciones: la coronilla en la novena antes del Domingo de la Misericordia y los viernes, el rosario en octubre y mayo.",
            "pt": "Na tela inicial você encontra o tempo litúrgico com sua cor, a celebração de hoje e as próximas festas – calculados no telefone, sem internet. O app também sugere suas orações: o terço da misericórdia na novena antes do Domingo da Misericórdia e às sextas, o rosário em outubro e maio.",
            "nl": "Op het startscherm vind je de liturgische tijd met zijn kleur, de viering van vandaag en de komende feesten – berekend op de telefoon, zonder internet. De app stelt ook gebeden voor die erin staan: de barmhartigheidsrozenkrans in de noveen voor de Barmhartigheidszondag en op vrijdag, de rozenkrans in oktober en mei.",
            "sv": "På startskärmen hittar du kyrkoårets tid med dess färg, dagens högtid och de kommande festerna – beräknade i telefonen, utan internet. Appen föreslår också böner den har: barmhärtighetens rosenkrans i novenan före barmhärtighetens söndag och på fredagar, rosenkransen i oktober och maj.",
            "hr": "Na početnom zaslonu naći ćeš liturgijsko vrijeme s njegovom bojom, današnje slavlje i nadolazeće blagdane – izračunate na telefonu, bez interneta. Aplikacija predlaže i svoje molitve: krunicu milosrđa u devetnici prije Nedjelje milosrđa i petkom, krunicu u listopadu i svibnju.",
            "tr": "Ana ekranda litürji dönemini rengiyle, bugünün kutlamasını ve yaklaşan bayramları bulursun – telefonda, internetsiz hesaplanır. Uygulama içindeki duaları da önerir: Merhamet Pazarı öncesi novenada ve cumaları merhamet tespihi, ekim ve mayısta tesbih."
        ]
        t["text_regina_caeli"] = [
            "pl": "Królowo nieba",
            "en": "Regina Caeli",
            "la": "Regina Caeli",
            "de": "Regina Caeli",
            "fr": "Regina Caeli",
            "it": "Regina Caeli",
            "es": "Regina Caeli",
            "pt": "Rainha do Céu",
            "nl": "Koningin des hemels",
            "sv": "Regina caeli",
            "hr": "Kraljice neba",
            "tr": "Regina Caeli"
        ]
        t["challenge_advent"] = ["pl": "Wyzwanie adwentowe", "en": "Advent challenge", "la": "Propositum Adventus", "de": "Advents-Challenge", "fr": "Défi de l’Avent", "it": "Sfida d’Avvento", "es": "Reto de Adviento", "pt": "Desafio do Advento", "nl": "Adventsuitdaging", "sv": "Adventsutmaning", "hr": "Adventski izazov", "tr": "Advent meydan okuması"]
        t["challenge_advent_desc"] = ["pl": "Módl się każdego dnia Adwentu – dni: %d", "en": "Pray every day of Advent – %d days", "la": "Ora omni die Adventus – dies: %d", "de": "Bete an jedem Tag des Advents – %d Tage", "fr": "Prie chaque jour de l’Avent – %d jours", "it": "Prega ogni giorno d’Avvento – %d giorni", "es": "Reza cada día de Adviento – %d días", "pt": "Reze todos os dias do Advento – %d dias", "nl": "Bid elke dag van de advent – %d dagen", "sv": "Be varje dag i advent – %d dagar", "hr": "Moli svaki dan došašća – %d dana", "tr": "Advent’in her günü dua et – %d gün"]
        t["challenge_lent"] = ["pl": "Wyzwanie wielkopostne", "en": "Lent challenge", "la": "Propositum Quadragesimae", "de": "Fasten-Challenge", "fr": "Défi du Carême", "it": "Sfida di Quaresima", "es": "Reto de Cuaresma", "pt": "Desafio da Quaresma", "nl": "Vastenuitdaging", "sv": "Fasteutmaning", "hr": "Korizmeni izazov", "tr": "Büyük Perhiz meydan okuması"]
        t["challenge_lent_desc"] = ["pl": "Módl się przez %d dni Wielkiego Postu", "en": "Pray on %d days of Lent", "la": "Ora %d diebus Quadragesimae", "de": "Bete an %d Tagen der Fastenzeit", "fr": "Prie pendant %d jours du Carême", "it": "Prega per %d giorni di Quaresima", "es": "Reza durante %d días de Cuaresma", "pt": "Reze durante %d dias da Quaresma", "nl": "Bid op %d dagen van de veertigdagentijd", "sv": "Be under %d dagar i fastan", "hr": "Moli %d dana korizme", "tr": "Büyük Perhiz’in %d gününde dua et"]
        t["challenge_may"] = ["pl": "Maj z Maryją", "en": "May with Mary", "la": "Maius cum Maria", "de": "Mai mit Maria", "fr": "Mai avec Marie", "it": "Maggio con Maria", "es": "Mayo con María", "pt": "Maio com Maria", "nl": "Mei met Maria", "sv": "Maj med Maria", "hr": "Svibanj s Marijom", "tr": "Meryem ile Mayıs"]
        t["challenge_may_desc"] = ["pl": "Różaniec lub Litania Loretańska każdego dnia maja – dni: %d", "en": "The rosary or the Litany of Loreto every day of May – %d days", "la": "Rosarium vel Litaniae Lauretanae omni die Maii – dies: %d", "de": "Rosenkranz oder Lauretanische Litanei an jedem Tag im Mai – %d Tage", "fr": "Le rosaire ou les litanies de Lorette chaque jour de mai – %d jours", "it": "Il rosario o le Litanie Lauretane ogni giorno di maggio – %d giorni", "es": "El rosario o las letanías lauretanas cada día de mayo – %d días", "pt": "O rosário ou a Ladainha de Nossa Senhora todos os dias de maio – %d dias", "nl": "De rozenkrans of de Litanie van Loreto elke dag in mei – %d dagen", "sv": "Rosenkransen eller Lauretanska litanian varje dag i maj – %d dagar", "hr": "Krunica ili Lauretanske litanije svaki dan svibnja – %d dana", "tr": "Mayıs’ın her günü tesbih veya Loreto Litanisi – %d gün"]
        t["challenge_october"] = ["pl": "Październik z różańcem", "en": "October with the rosary", "la": "October cum rosario", "de": "Oktober mit dem Rosenkranz", "fr": "Octobre avec le rosaire", "it": "Ottobre con il rosario", "es": "Octubre con el rosario", "pt": "Outubro com o rosário", "nl": "Oktober met de rozenkrans", "sv": "Oktober med rosenkransen", "hr": "Listopad s krunicom", "tr": "Tesbihle Ekim"]
        t["challenge_october_desc"] = ["pl": "Różaniec każdego dnia października – dni: %d", "en": "The rosary every day of October – %d days", "la": "Rosarium omni die Octobris – dies: %d", "de": "Der Rosenkranz an jedem Tag im Oktober – %d Tage", "fr": "Le rosaire chaque jour d’octobre – %d jours", "it": "Il rosario ogni giorno di ottobre – %d giorni", "es": "El rosario cada día de octubre – %d días", "pt": "O rosário todos os dias de outubro – %d dias", "nl": "De rozenkrans elke dag in oktober – %d dagen", "sv": "Rosenkransen varje dag i oktober – %d dagar", "hr": "Krunica svaki dan listopada – %d dana", "tr": "Ekim’in her günü tesbih – %d gün"]
        t["ach_challenge_desc"] = ["pl": "Ukończ wyzwanie tego okresu", "en": "Complete the challenge of this season", "la": "Propositum huius temporis perfice", "de": "Schließe die Challenge dieser Zeit ab", "fr": "Termine le défi de ce temps", "it": "Completa la sfida di questo tempo", "es": "Completa el reto de este tiempo", "pt": "Conclua o desafio deste tempo", "nl": "Voltooi de uitdaging van deze periode", "sv": "Fullfölj utmaningen för denna tid", "hr": "Završi izazov ovog razdoblja", "tr": "Bu dönemin meydan okumasını tamamla"]
        t["ui_rose_invite"] = ["pl": "Zaproś do róży", "en": "Invite to the rose", "la": "Ad rosam invita", "de": "Zur Rose einladen", "fr": "Inviter dans la rose", "it": "Invita nella rosa", "es": "Invitar a la rosa", "pt": "Convidar para a rosa", "nl": "Uitnodigen voor de roos", "sv": "Bjud in till rosen", "hr": "Pozovi u ružu", "tr": "Güle davet et"]
        t["ui_rose_invite_message"] = ["pl": "Zapraszam Cię do róży Żywego Różańca – każdego dnia odmawiamy razem jedną dziesiątkę.", "en": "Join our rose of the Living Rosary – each of us prays one decade every day.", "la": "Te invito ad rosam Rosarii Viventis – unusquisque cotidie unam decadem orat.", "de": "Komm in unsere Rose des Lebendigen Rosenkranzes – jeder betet jeden Tag ein Gesätz.", "fr": "Rejoins notre rose du Rosaire vivant – chacun prie une dizaine chaque jour.", "it": "Unisciti alla nostra rosa del Rosario Vivente – ognuno prega una decina ogni giorno.", "es": "Únete a nuestra rosa del Rosario Viviente – cada uno reza un misterio cada día.", "pt": "Junta-te à nossa rosa do Rosário Vivo – cada um reza uma dezena todos os dias.", "nl": "Doe mee met onze roos van de Levende Rozenkrans – ieder bidt elke dag één tientje.", "sv": "Gå med i vår ros i det Levande rosenkransen – var och en ber en dekad varje dag.", "hr": "Pridruži se našoj ruži Žive krunice – svatko svaki dan moli jednu deseticu.", "tr": "Yaşayan Tesbih gülümüze katıl – her birimiz her gün bir onluk dua ediyoruz."]
        t["ui_rose_invite_install"] = ["pl": "Zainstaluj aplikację Pray", "en": "Install the Pray app", "la": "Applicationem Pray institue", "de": "Installiere die App Pray", "fr": "Installe l’app Pray", "it": "Installa l’app Pray", "es": "Instala la app Pray", "pt": "Instala a app Pray", "nl": "Installeer de app Pray", "sv": "Installera appen Pray", "hr": "Instaliraj aplikaciju Pray", "tr": "Pray uygulamasını yükle"]
        t["ui_rose_invite_open"] = ["pl": "Potem otwórz ten link, aby dołączyć", "en": "Then open this link to join", "la": "Deinde hunc nexum aperi, ut adiungaris", "de": "Öffne dann diesen Link, um beizutreten", "fr": "Puis ouvre ce lien pour rejoindre", "it": "Poi apri questo link per unirti", "es": "Después abre este enlace para unirte", "pt": "Depois abre esta ligação para te juntares", "nl": "Open daarna deze link om mee te doen", "sv": "Öppna sedan den här länken för att gå med", "hr": "Zatim otvori ovu poveznicu da se pridružiš", "tr": "Sonra katılmak için bu bağlantıyı aç"]
        t["ui_intention_share"] = ["pl": "Poproś o modlitwę", "en": "Ask others to pray", "la": "Orationem pete", "de": "Um Gebet bitten", "fr": "Demander la prière", "it": "Chiedi una preghiera", "es": "Pedir oración", "pt": "Pedir oração", "nl": "Om gebed vragen", "sv": "Be om förbön", "hr": "Zamoli za molitvu", "tr": "Dua iste"]
        t["ui_intention_share_message"] = ["pl": "Proszę, pomódl się w mojej intencji", "en": "Please pray for my intention", "la": "Quaeso, pro intentione mea ora", "de": "Bitte bete in meinem Anliegen", "fr": "S’il te plaît, prie à mon intention", "it": "Per favore, prega per la mia intenzione", "es": "Por favor, reza por mi intención", "pt": "Por favor, reza pela minha intenção", "nl": "Bid alsjeblieft voor mijn intentie", "sv": "Snälla, be för min avsikt", "hr": "Molim te, pomoli se na moju nakanu", "tr": "Lütfen niyetim için dua et"]
        t["ui_intention_share_add"] = ["pl": "Dodaj ją do swoich intencji w aplikacji Pray", "en": "Add it to your intentions in the Pray app", "la": "Eam intentionibus tuis in applicatione Pray adde", "de": "Füge es deinen Anliegen in der App Pray hinzu", "fr": "Ajoute-la à tes intentions dans l’app Pray", "it": "Aggiungila alle tue intenzioni nell’app Pray", "es": "Añádela a tus intenciones en la app Pray", "pt": "Adiciona-a às tuas intenções na app Pray", "nl": "Voeg haar toe aan je intenties in de app Pray", "sv": "Lägg till den bland dina avsikter i appen Pray", "hr": "Dodaj je svojim nakanama u aplikaciji Pray", "tr": "Pray uygulamasında niyetlerine ekle"]
        t["ui_ambient"] = ["pl": "Tło dźwiękowe", "en": "Background sound", "la": "Sonus subiectus", "de": "Hintergrundklang", "fr": "Fond sonore", "it": "Sottofondo", "es": "Sonido de fondo", "pt": "Som de fundo", "nl": "Achtergrondgeluid", "sv": "Bakgrundsljud", "hr": "Zvučna pozadina", "tr": "Arka plan sesi"]
        t["ui_ambient_off"] = ["pl": "Brak", "en": "None", "la": "Nullus", "de": "Aus", "fr": "Aucun", "it": "Nessuno", "es": "Ninguno", "pt": "Nenhum", "nl": "Geen", "sv": "Inget", "hr": "Bez", "tr": "Yok"]
        t["ui_ambient_rain"] = ["pl": "Deszcz", "en": "Rain", "la": "Pluvia", "de": "Regen", "fr": "Pluie", "it": "Pioggia", "es": "Lluvia", "pt": "Chuva", "nl": "Regen", "sv": "Regn", "hr": "Kiša", "tr": "Yağmur"]
        t["ui_ambient_wind"] = ["pl": "Wiatr", "en": "Wind", "la": "Ventus", "de": "Wind", "fr": "Vent", "it": "Vento", "es": "Viento", "pt": "Vento", "nl": "Wind", "sv": "Vind", "hr": "Vjetar", "tr": "Rüzgâr"]
        t["ui_ambient_organ"] = ["pl": "Organy", "en": "Organ", "la": "Organum", "de": "Orgel", "fr": "Orgue", "it": "Organo", "es": "Órgano", "pt": "Órgão", "nl": "Orgel", "sv": "Orgel", "hr": "Orgulje", "tr": "Org"]
        t["text_way_of_cross"] = ["pl": "Droga Krzyżowa", "en": "Way of the Cross", "la": "Via Crucis", "de": "Kreuzweg", "fr": "Chemin de croix", "it": "Via Crucis", "es": "Vía Crucis", "pt": "Via-Sacra", "nl": "Kruisweg", "sv": "Korsvägen", "hr": "Križni put", "tr": "Haç Yolu"]
        t["ui_way_of_cross_hint"] = ["pl": "Z dawnego modlitewnika", "en": "From an old prayer book", "la": "Ex vetere libro precum", "de": "Aus einem alten Gebetbuch", "fr": "D’un ancien livre de prières", "it": "Da un antico libro di preghiere", "es": "De un antiguo devocionario", "pt": "De um antigo livro de orações", "nl": "Uit een oud gebedenboek", "sv": "Ur en gammal bönbok", "hr": "Iz starog molitvenika", "tr": "Eski bir dua kitabından"]
        t["ach_viacrucis_first"] = ["pl": "Droga Krzyżowa", "en": "Way of the Cross", "la": "Via Crucis", "de": "Kreuzweg", "fr": "Chemin de croix", "it": "Via Crucis", "es": "Vía Crucis", "pt": "Via-Sacra", "nl": "Kruisweg", "sv": "Korsvägen", "hr": "Križni put", "tr": "Haç Yolu"]
        t["ach_viacrucis_first_desc"] = ["pl": "Przejdź Drogę Krzyżową", "en": "Pray the Way of the Cross", "la": "Viam Crucis perage", "de": "Bete den Kreuzweg", "fr": "Prie le chemin de croix", "it": "Prega la Via Crucis", "es": "Reza el Vía Crucis", "pt": "Reze a Via-Sacra", "nl": "Bid de kruisweg", "sv": "Be korsvägen", "hr": "Izmoli Križni put", "tr": "Haç Yolu duasını et"]
        t["ach_good_friday"] = ["pl": "Wielki Piątek", "en": "Good Friday", "la": "Feria VI in Passione Domini", "de": "Karfreitag", "fr": "Vendredi saint", "it": "Venerdì santo", "es": "Viernes Santo", "pt": "Sexta-feira Santa", "nl": "Goede Vrijdag", "sv": "Långfredagen", "hr": "Veliki petak", "tr": "Kutsal Cuma"]
        t["ach_good_friday_desc"] = ["pl": "Przejdź Drogę Krzyżową w Wielki Piątek", "en": "Pray the Way of the Cross on Good Friday", "la": "Viam Crucis perage feria VI in Passione Domini", "de": "Bete den Kreuzweg am Karfreitag", "fr": "Prie le chemin de croix le Vendredi saint", "it": "Prega la Via Crucis il Venerdì santo", "es": "Reza el Vía Crucis el Viernes Santo", "pt": "Reze a Via-Sacra na Sexta-feira Santa", "nl": "Bid de kruisweg op Goede Vrijdag", "sv": "Be korsvägen på långfredagen", "hr": "Izmoli Križni put na Veliki petak", "tr": "Kutsal Cuma günü Haç Yolu duasını et"]
        t["text_litany_loreto"] = ["pl": "Litania Loretańska", "en": "Litany of Loreto", "la": "Litaniae Lauretanae", "de": "Lauretanische Litanei", "fr": "Litanies de Lorette", "it": "Litanie Lauretane", "es": "Letanías lauretanas", "pt": "Ladainha de Nossa Senhora", "nl": "Litanie van Loreto", "sv": "Lauretanska litanian", "hr": "Lauretanske litanije", "tr": "Loreto Litanisi"]
        t["ach_litany_first"] = ["pl": "Pierwsza litania", "en": "First litany", "la": "Prima litania", "de": "Erste Litanei", "fr": "Première litanie", "it": "Prima litania", "es": "Primera letanía", "pt": "Primeira ladainha", "nl": "Eerste litanie", "sv": "Första litanian", "hr": "Prve litanije", "tr": "İlk litani"]
        t["ach_litany_first_desc"] = ["pl": "Odmów litanię", "en": "Pray a litany", "la": "Litaniam ora", "de": "Bete eine Litanei", "fr": "Prie une litanie", "it": "Prega una litania", "es": "Reza una letanía", "pt": "Reze uma ladainha", "nl": "Bid een litanie", "sv": "Be en litania", "hr": "Izmoli litanije", "tr": "Bir litani dua et"]
        t["ach_litanies"] = ["pl": "Wezwania", "en": "Invocations", "la": "Invocationes", "de": "Anrufungen", "fr": "Invocations", "it": "Invocazioni", "es": "Invocaciones", "pt": "Invocações", "nl": "Aanroepingen", "sv": "Åkallanden", "hr": "Zazivi", "tr": "Yakarışlar"]
        t["ach_litanies_desc"] = ["pl": "Odmówione litanie: %d", "en": "Litanies prayed: %d", "la": "Litaniae oratae: %d", "de": "Gebetete Litaneien: %d", "fr": "Litanies priées : %d", "it": "Litanie pregate: %d", "es": "Letanías rezadas: %d", "pt": "Ladainhas rezadas: %d", "nl": "Gebeden litanieën: %d", "sv": "Bedda litanior: %d", "hr": "Izmoljene litanije: %d", "tr": "Edilen litaniler: %d"]
        t["guide_litany_t"] = ["pl": "Litania Loretańska", "en": "Litany of Loreto", "la": "Litaniae Lauretanae", "de": "Lauretanische Litanei", "fr": "Litanies de Lorette", "it": "Litanie Lauretane", "es": "Letanías lauretanas", "pt": "Ladainha de Nossa Senhora", "nl": "Litanie van Loreto", "sv": "Lauretanska litanian", "hr": "Lauretanske litanije", "tr": "Loreto Litanisi"]
        t["guide_litany_b"] = ["pl": "W „Modlitwach” znajdziesz Litanię Loretańską: wezwania po kilka na karcie, a pod nimi odpowiedź. Tekst pochodzi ze starych, zatwierdzonych modlitewników w domenie publicznej; nowsze wezwania są dopisane. W maju litania liczy się do wyzwania „Maj z Maryją”.", "en": "In “Prayers” you will find the Litany of Loreto: a few invocations on each card with the response below. The text comes from old approved prayer books in the public domain, with the newer invocations added. In May the litany counts towards the “May with Mary” challenge.", "la": "In „Orationibus” Litanias Lauretanas invenies: pauca invocationes in quaque charta cum responso. Textus ex veteribus libris precum approbatis sumptus est; recentiores invocationes additae sunt. Mense Maio litaniae ad propositum „Maius cum Maria” numerantur.", "de": "Unter „Gebete“ findest du die Lauretanische Litanei: einige Anrufungen auf jeder Karte, darunter die Antwort. Der Text stammt aus alten, approbierten Gebetbüchern (gemeinfrei); die neueren Anrufungen sind ergänzt. Im Mai zählt die Litanei zur Challenge „Mai mit Maria“.", "fr": "Dans « Prières », tu trouveras les litanies de Lorette : quelques invocations par carte avec la réponse en dessous. Le texte vient d’anciens livres de prières approuvés, dans le domaine public ; les invocations plus récentes y sont ajoutées. En mai, les litanies comptent pour le défi « Mai avec Marie ».", "it": "In «Preghiere» trovi le Litanie Lauretane: alcune invocazioni per carta con la risposta sotto. Il testo proviene da antichi libri di preghiere approvati, di pubblico dominio; le invocazioni più recenti sono aggiunte. A maggio le litanie valgono per la sfida «Maggio con Maria».", "es": "En «Oraciones» encontrarás las letanías lauretanas: algunas invocaciones por carta con la respuesta debajo. El texto procede de antiguos devocionarios aprobados, de dominio público; las invocaciones más recientes están añadidas. En mayo las letanías cuentan para el reto «Mayo con María».", "pt": "Em «Orações» encontra a Ladainha de Nossa Senhora: algumas invocações por cartão com a resposta por baixo. O texto vem de antigos livros de orações aprovados, de domínio público; as invocações mais recentes foram acrescentadas. Em maio a ladainha conta para o desafio «Maio com Maria».", "nl": "Bij „Gebeden” vind je de Litanie van Loreto: een paar aanroepingen per kaart met het antwoord eronder. De tekst komt uit oude, goedgekeurde gebedenboeken in het publieke domein; de nieuwere aanroepingen zijn toegevoegd. In mei telt de litanie mee voor de uitdaging „Mei met Maria”.", "sv": "Under ”Böner” finns Lauretanska litanian: några åkallanden per kort med svaret under. Texten kommer från gamla godkända bönböcker i allmän egendom; de nyare åkallandena är tillagda. I maj räknas litanian till utmaningen ”Maj med Maria”.", "hr": "U „Molitvama” su Lauretanske litanije: nekoliko zaziva na svakoj kartici s odgovorom ispod. Tekst je iz starih odobrenih molitvenika u javnom vlasništvu; noviji zazivi su dodani. U svibnju se litanije računaju u izazov „Svibanj s Marijom”.", "tr": "„Dualar” bölümünde Loreto Litanisi var: her kartta birkaç yakarış ve altında yanıt. Metin, kamu malı olan eski onaylı dua kitaplarından alınmıştır; yeni yakarışlar eklenmiştir. Mayıs ayında litani „Meryem ile Mayıs” meydan okumasına sayılır."]
        t["guide_viacrucis_t"] = ["pl": "Droga Krzyżowa", "en": "Way of the Cross", "la": "Via Crucis", "de": "Kreuzweg", "fr": "Chemin de croix", "it": "Via Crucis", "es": "Vía Crucis", "pt": "Via-Sacra", "nl": "Kruisweg", "sv": "Korsvägen", "hr": "Križni put", "tr": "Haç Yolu"]
        t["guide_viacrucis_b"] = ["pl": "W „Modlitwach” jest Droga Krzyżowa z dawnego modlitewnika: modlitwa na początek, 14 stacji z rozważaniem i modlitwą oraz zakończenie. Długi tekst przewiniesz na karcie. Liczy się do historii, a za Drogę Krzyżową w Wielki Piątek jest osobne osiągnięcie.", "en": "In “Prayers” there is the Way of the Cross from an old prayer book: an opening prayer, 14 stations with a meditation and a prayer, and a conclusion. Scroll a card for its long text. It counts in your history, and there is an achievement for the Way of the Cross on Good Friday.", "la": "In „Orationibus” est Via Crucis ex vetere libro precum: oratio initialis, 14 stationes cum meditatione et oratione, conclusio. Longum textum in charta volvere potes. In historia numeratur, et praemium est pro Via Crucis feria VI in Passione Domini.", "de": "Unter „Gebete“ gibt es den Kreuzweg aus einem alten Gebetbuch: ein Gebet zu Beginn, 14 Stationen mit Betrachtung und Gebet und einen Abschluss. Längere Texte scrollst du auf der Karte. Er zählt in deinem Verlauf, und für den Kreuzweg am Karfreitag gibt es einen Erfolg.", "fr": "Dans « Prières », il y a le chemin de croix d’un ancien livre de prières : une prière d’ouverture, 14 stations avec méditation et prière, et une conclusion. Fais défiler la carte pour les longs textes. Il compte dans ton historique, et un succès récompense le chemin de croix du Vendredi saint.", "it": "In «Preghiere» c’è la Via Crucis da un antico libro di preghiere: una preghiera iniziale, 14 stazioni con meditazione e preghiera e una conclusione. Scorri la carta per i testi lunghi. Conta nella cronologia, e c’è un traguardo per la Via Crucis del Venerdì santo.", "es": "En «Oraciones» está el Vía Crucis de un antiguo devocionario: una oración inicial, 14 estaciones con meditación y oración, y una conclusión. Desliza la carta para los textos largos. Cuenta en tu historial, y hay un logro por el Vía Crucis del Viernes Santo.", "pt": "Em «Orações» está a Via-Sacra de um antigo livro de orações: uma oração inicial, 14 estações com meditação e oração, e uma conclusão. Deslize o cartão nos textos longos. Conta no histórico, e há uma conquista pela Via-Sacra na Sexta-feira Santa.", "nl": "Bij „Gebeden” staat de kruisweg uit een oud gebedenboek: een openingsgebed, 14 staties met overweging en gebed, en een slot. Scroll in de kaart voor lange teksten. Hij telt mee in je geschiedenis, en er is een prestatie voor de kruisweg op Goede Vrijdag.", "sv": "Under ”Böner” finns korsvägen ur en gammal bönbok: en inledande bön, 14 stationer med betraktelse och bön samt ett avslut. Rulla kortet för långa texter. Den räknas i historiken, och det finns en utmärkelse för korsvägen på långfredagen.", "hr": "U „Molitvama” je Križni put iz starog molitvenika: početna molitva, 14 postaja s razmatranjem i molitvom te završetak. Dugi tekst pomakni na kartici. Računa se u povijest, a za Križni put na Veliki petak postoji postignuće.", "tr": "„Dualar” bölümünde eski bir dua kitabından Haç Yolu var: açılış duası, tefekkür ve duayla 14 istasyon ve kapanış. Uzun metni kartta kaydırabilirsin. Geçmişe sayılır ve Kutsal Cuma’daki Haç Yolu için bir başarı vardır."]
        t["guide_challenges_t"] = ["pl": "Wyzwania", "en": "Challenges", "la": "Proposita", "de": "Challenges", "fr": "Défis", "it": "Sfide", "es": "Retos", "pt": "Desafios", "nl": "Uitdagingen", "sv": "Utmaningar", "hr": "Izazovi", "tr": "Meydan okumalar"]
        t["guide_challenges_b"] = ["pl": "W Adwencie, Wielkim Poście, maju i październiku na ekranie głównym pojawia się wyzwanie z paskiem postępu: modlitwa każdego dnia Adwentu, 40 dni modlitwy w Wielkim Poście, różaniec lub Litania Loretańska każdego dnia maja, różaniec każdego dnia października. Ukończone wyzwanie daje osiągnięcie.", "en": "In Advent, Lent, May and October a challenge with a progress bar appears on Home: a prayer every day of Advent, 40 days of prayer in Lent, the rosary or the Litany of Loreto every day of May, the rosary every day of October. A completed challenge brings an achievement.", "la": "Adventu, Quadragesima, mensibus Maio et Octobri in pagina prima propositum cum progressu apparet: oratio omni die Adventus, 40 dies orationis in Quadragesima, rosarium vel Litaniae Lauretanae omni die Maii, rosarium omni die Octobris. Propositum perfectum praemium affert.", "de": "Im Advent, in der Fastenzeit, im Mai und im Oktober erscheint auf dem Startbildschirm eine Challenge mit Fortschritt: jeden Tag im Advent beten, 40 Gebetstage in der Fastenzeit, jeden Tag im Mai Rosenkranz oder Lauretanische Litanei, jeden Tag im Oktober Rosenkranz. Eine geschaffte Challenge bringt einen Erfolg.", "fr": "Pendant l’Avent, le Carême, mai et octobre, un défi avec sa progression apparaît sur l’accueil : prier chaque jour de l’Avent, 40 jours de prière en Carême, le rosaire ou les litanies de Lorette chaque jour de mai, le rosaire chaque jour d’octobre. Un défi réussi apporte un succès.", "it": "In Avvento, Quaresima, maggio e ottobre sulla schermata iniziale compare una sfida con l’avanzamento: pregare ogni giorno d’Avvento, 40 giorni di preghiera in Quaresima, il rosario o le Litanie Lauretane ogni giorno di maggio, il rosario ogni giorno di ottobre. Una sfida completata porta un traguardo.", "es": "En Adviento, Cuaresma, mayo y octubre aparece en el inicio un reto con su progreso: rezar cada día de Adviento, 40 días de oración en Cuaresma, el rosario o las letanías lauretanas cada día de mayo, el rosario cada día de octubre. Un reto completado da un logro.", "pt": "No Advento, na Quaresma, em maio e em outubro aparece no início um desafio com o progresso: rezar todos os dias do Advento, 40 dias de oração na Quaresma, o rosário ou a Ladainha de Nossa Senhora todos os dias de maio, o rosário todos os dias de outubro. Um desafio concluído dá uma conquista.", "nl": "In de advent, de veertigdagentijd, mei en oktober verschijnt op het beginscherm een uitdaging met voortgang: elke dag van de advent bidden, 40 dagen gebed in de veertigdagentijd, elke dag in mei de rozenkrans of de Litanie van Loreto, elke dag in oktober de rozenkrans. Een voltooide uitdaging geeft een prestatie.", "sv": "Under advent, fastan, maj och oktober visas en utmaning med framsteg på startskärmen: be varje dag i advent, 40 bönedagar i fastan, rosenkransen eller Lauretanska litanian varje dag i maj, rosenkransen varje dag i oktober. En fullföljd utmaning ger en utmärkelse.", "hr": "U došašću, korizmi, svibnju i listopadu na početnom zaslonu pojavljuje se izazov s napretkom: molitva svaki dan došašća, 40 dana molitve u korizmi, krunica ili Lauretanske litanije svaki dan svibnja, krunica svaki dan listopada. Završeni izazov donosi postignuće.", "tr": "Advent, Büyük Perhiz, Mayıs ve Ekim’de ana ekranda ilerlemesiyle bir meydan okuma görünür: Advent’in her günü dua, Büyük Perhiz’de 40 gün dua, Mayıs’ın her günü tesbih veya Loreto Litanisi, Ekim’in her günü tesbih. Tamamlanan meydan okuma bir başarı getirir."]
        t["ui_angelus_english_note"] = [
            "pl": "Ta modlitwa nie ma oficjalnego tłumaczenia w tym języku, dlatego jest po angielsku.",
            "en": "This prayer has no official translation in this language, so it is in English.",
            "la": "Haec oratio in hac lingua translationem officialem non habet, itaque Anglice est.",
            "de": "Für dieses Gebet gibt es in dieser Sprache keine offizielle Übersetzung, daher steht es auf Englisch.",
            "fr": "Cette prière n’a pas de traduction officielle dans cette langue ; elle est donc en anglais.",
            "it": "Questa preghiera non ha una traduzione ufficiale in questa lingua, perciò è in inglese.",
            "es": "Esta oración no tiene traducción oficial en este idioma, por eso está en inglés.",
            "pt": "Esta oração não tem tradução oficial neste idioma, por isso está em inglês.",
            "nl": "Dit gebed heeft geen officiële vertaling in deze taal, daarom staat het in het Engels.",
            "sv": "Den här bönen har ingen officiell översättning på det här språket, därför är den på engelska.",
            "hr": "Ova molitva nema službeni prijevod na ovom jeziku, stoga je na engleskom.",
            "tr": "Bu duanın bu dilde resmî bir çevirisi olmadığı için İngilizce verilmiştir."
        ]
        t["guide_widget_t"] = ["pl": "Widżet", "en": "Widget", "la": "Instrumentum", "de": "Widget", "fr": "Widget", "it": "Widget",
                               "es": "Widget", "pt": "Widget", "nl": "Widget", "sv": "Widget", "hr": "Widget", "tr": "Widget"]
        t["guide_widget_b"] = [
            "pl": "Dodaj widżet „Modlitwa na dziś” na ekran początkowy lub ekran blokady: przytrzymaj palec na ekranie, stuknij „Edytuj” i „Dodaj widżet”, a potem wybierz Pray. Pokazuje tajemnice dnia, serię dni modlitwy i nowennę pompejańską, w wyglądzie aplikacji. Stuknięcie od razu otwiera różaniec.",
            "en": "Add the “Today's prayer” widget to the Home Screen or the Lock Screen: touch and hold the screen, tap “Edit” and “Add Widget”, then choose Pray. It shows the mysteries of the day, your prayer streak and the Pompeian Novena, in the look of the app. A tap opens the rosary right away.",
            "la": "Adde instrumentum «Oratio hodierna» in paginam primam vel paginam clausam: tene digitum in pagina, tange «Edit» et «Add Widget», deinde elige Pray. Mysteria diei, seriem dierum orationis et novenam Pompeianam ostendit, specie applicationis. Tactus statim rosarium aperit.",
            "de": "Füge das Widget „Gebet für heute“ zum Home-Bildschirm oder Sperrbildschirm hinzu: Bildschirm gedrückt halten, „Bearbeiten“ und „Widget hinzufügen“ tippen, dann Pray wählen. Es zeigt die Geheimnisse des Tages, deine Gebetsserie und die pompejanische Novene im Aussehen der App. Ein Tippen öffnet sofort den Rosenkranz.",
            "fr": "Ajoute le widget « Prière du jour » à l’écran d’accueil ou à l’écran verrouillé : maintiens le doigt sur l’écran, touche « Modifier » puis « Ajouter un widget », et choisis Pray. Il montre les mystères du jour, ta série de jours de prière et la neuvaine de Pompéi, dans l’apparence de l’app. Un toucher ouvre aussitôt le rosaire.",
            "it": "Aggiungi il widget «Preghiera di oggi» alla schermata Home o alla schermata di blocco: tieni premuto lo schermo, tocca «Modifica» e «Aggiungi widget», poi scegli Pray. Mostra i misteri del giorno, la tua serie di giorni di preghiera e la novena di Pompei, con l’aspetto dell’app. Un tocco apre subito il rosario.",
            "es": "Añade el widget «Oración de hoy» a la pantalla de inicio o a la pantalla bloqueada: mantén pulsada la pantalla, toca «Editar» y «Añadir widget» y elige Pray. Muestra los misterios del día, tu racha de oración y la novena de Pompeya, con el aspecto de la app. Al tocarlo se abre el rosario.",
            "pt": "Adicione o widget «Oração de hoje» à tela de início ou à tela bloqueada: mantenha o dedo na tela, toque em «Editar» e «Adicionar widget» e escolha Pray. Ele mostra os mistérios do dia, sua sequência de oração e a novena de Pompeia, com a aparência do app. Um toque abre o rosário na hora.",
            "nl": "Voeg de widget ‘Gebed voor vandaag’ toe aan het beginscherm of het toegangsscherm: houd je vinger op het scherm, tik op ‘Wijzig’ en ‘Voeg widget toe’ en kies Pray. Hij toont de geheimen van de dag, je gebedsreeks en de pompejaanse noveen, in de stijl van de app. Een tik opent meteen de rozenkrans.",
            "sv": "Lägg till widgeten ”Dagens bön” på hemskärmen eller låsskärmen: håll fingret på skärmen, tryck på ”Redigera” och ”Lägg till widget” och välj Pray. Den visar dagens mysterier, din bönesvit och den pompejanska novenan, i appens utseende. Ett tryck öppnar rosenkransen direkt.",
            "hr": "Dodaj widget „Molitva za danas” na početni ili zaključani zaslon: drži prst na zaslonu, dodirni „Uredi” i „Dodaj widget”, zatim odaberi Pray. Prikazuje otajstva dana, tvoj niz dana molitve i Pompejsku devetnicu, u izgledu aplikacije. Dodir odmah otvara krunicu.",
            "tr": "“Bugünün duası” widget’ını ana ekrana veya kilit ekranına ekle: ekrana basılı tut, “Düzenle” ve “Widget ekle”ye dokun, sonra Pray’i seç. Günün gizemlerini, dua serini ve Pompey novenasını uygulamanın görünümünde gösterir. Dokununca tesbih hemen açılır."
        ]
        t["guide_appearance_t"] = [
            "pl": "Wygląd",
            "en": "Appearance",
            "la": "Species",
            "de": "Erscheinungsbild",
            "fr": "Apparence",
            "it": "Aspetto",
            "es": "Apariencia",
            "pt": "Aparência",
            "nl": "Weergave",
            "sv": "Utseende",
            "hr": "Izgled",
            "tr": "Görünüm"
        ]
        t["guide_appearance_b"] = [
            "pl": "W ustawieniach, w sekcji „Motyw”, wybierzesz wygląd jasny, ciemny albo systemowy – zgodny z ustawieniem telefonu – oraz kolory: kolorowe, odcienie szarości lub odcienie piasku (brązy i kremy). Czcionkę – systemową, szeryfową, zaokrągloną, wąską, szeroką lub maszynową – wybierzesz w sekcji „Czcionka”; po rozwinięciu listy każda opcja jest pokazana na przykładzie modlitwy. W sekcji „Ikona” wybierzesz wygląd ikony aplikacji na ekranie początkowym: fioletową (domyślną), jasną, piaskową lub szarą (iOS potwierdza zmianę ikony komunikatem).",
            "en": "In settings, under “Theme”, you can choose a light or dark appearance, or the system one that follows your phone, and the colors: color, grayscale or sand (browns and creams). Under “Font” you can choose the system, serif, rounded, condensed, expanded or monospaced font; when the list is open, each option is shown with a sample of a prayer. Under “App icon” you can choose how the app icon looks on the Home Screen: purple (the default), light, sand or gray (iOS confirms an icon change with a message).",
            "la": "In optionibus, sub «Thema», speciem claram, obscuram aut systematis eligis, quae telephonum tuum sequitur, et colores: coloratos, gradus cinerei aut colores arenae. Sub «Typus litterarum» typum systematis, cum apicibus, rotundum, angustum, latum vel machinalem eligis; indice aperto quisque exemplo orationis ostenditur. Sub «Icon» speciem iconis in pagina prima eligis: purpuream (praedefinitam), claram, arenaceam aut cineream (iOS mutationem iconis nuntio confirmat).",
            "de": "In den Einstellungen wählst du unter „Thema“ ein helles oder dunkles Erscheinungsbild oder das des Systems, das deinem Telefon folgt, und die Farben: farbig, Graustufen oder Sandtöne (Braun- und Cremetöne). Unter „Schrift“ wählst du die System-, Serifen-, abgerundete, schmale, breite oder Schreibmaschinenschrift; in der geöffneten Liste wird jede an einem Gebetsbeispiel gezeigt. Unter „App-Symbol“ wählst du, wie das Symbol auf dem Home-Bildschirm aussieht: violett (Standard), hell, Sand oder grau (iOS bestätigt den Wechsel mit einer Meldung).",
            "fr": "Dans les réglages, sous « Thème », tu choisis une apparence claire, sombre ou celle du système, qui suit ton téléphone, ainsi que les couleurs : couleur, niveaux de gris ou tons sable (bruns et crèmes). Sous « Police », tu choisis la police du système, avec empattements, arrondie, étroite, large ou machine à écrire ; liste ouverte, chacune est montrée avec un extrait de prière. Sous « Icône », tu choisis l’apparence de l’icône sur l’écran d’accueil : violette (par défaut), claire, sable ou grise (iOS confirme le changement d’icône par un message).",
            "it": "Nelle impostazioni, in «Tema», scegli un aspetto chiaro, scuro o quello di sistema, che segue il telefono, e i colori: a colori, scala di grigi o toni sabbia (marroni e crema). In «Carattere» scegli il carattere di sistema, graziato, arrotondato, stretto, largo o da macchina da scrivere; con l’elenco aperto ognuno è mostrato con un esempio di preghiera. In «Icona» scegli l’aspetto dell’icona nella schermata Home: viola (predefinita), chiara, sabbia o grigia (iOS conferma il cambio di icona con un messaggio).",
            "es": "En los ajustes, en «Tema», eliges una apariencia clara, oscura o la del sistema, que sigue a tu teléfono, y los colores: en color, escala de grises o tonos arena (marrones y cremas). En «Fuente» eliges la fuente del sistema, con serifa, redondeada, estrecha, ancha o de máquina de escribir; con la lista abierta, cada una se muestra con un ejemplo de oración. En «Icono» eliges cómo se ve el icono en la pantalla de inicio: morado (predeterminado), claro, arena o gris (iOS confirma el cambio de icono con un mensaje).",
            "pt": "Nos ajustes, em «Tema», você escolhe uma aparência clara, escura ou a do sistema, que acompanha o telefone, e as cores: coloridas, tons de cinza ou tons de areia (marrons e cremes). Em «Fonte» você escolhe a fonte do sistema, serifada, arredondada, estreita, larga ou de máquina de escrever; com a lista aberta, cada uma aparece com um exemplo de oração. Em «Ícone» você escolhe a aparência do ícone na tela de início: roxo (padrão), claro, areia ou cinza (o iOS confirma a troca de ícone com uma mensagem).",
            "nl": "In de instellingen kies je bij ‘Thema’ een lichte of donkere weergave, of die van het systeem, die je telefoon volgt, en de kleuren: kleur, grijstinten of zandtinten (bruin en crème). Bij ‘Lettertype’ kies je het systeem-, schreef-, afgeronde, smalle, brede of typemachinelettertype; in de geopende lijst zie je elk met een voorbeeld van een gebed. Bij ‘App-symbool’ kies je hoe het symbool op het beginscherm eruitziet: paars (standaard), licht, zand of grijs (iOS bevestigt de wijziging met een melding).",
            "sv": "I inställningarna under ”Tema” väljer du ljust eller mörkt utseende, eller systemets som följer telefonen, och färgerna: färg, gråskala eller sandtoner (bruna och krämiga toner). Under ”Typsnitt” väljer du system-, seriff-, rundat, smalt, brett eller skrivmaskinstypsnitt; i den öppna listan visas vart och ett med ett exempel på en bön. Under ”Appsymbol” väljer du hur symbolen ser ut på hemskärmen: lila (standard), ljus, sand eller grå (iOS bekräftar bytet med ett meddelande).",
            "hr": "U postavkama, pod „Tema”, biraš svijetli ili tamni izgled ili sustavski, koji prati telefon, te boje: u boji, nijanse sive ili nijanse pijeska (smeđe i krem). Pod „Font” biraš sustavski, serifni, zaobljeni, uski, široki ili font pisaćeg stroja; u otvorenom popisu svaki je prikazan na primjeru molitve. Pod „Ikona” biraš izgled ikone na početnom zaslonu: ljubičastu (zadanu), svijetlu, pješčanu ili sivu (iOS potvrđuje promjenu ikone porukom).",
            "tr": "Ayarlarda “Tema” altında açık, koyu ya da telefonunu izleyen sistem görünümünü ve renkleri seçersin: renkli, gri tonlamalı ya da kum tonları (kahverengi ve krem). “Yazı tipi” altında sistem, tırnaklı, yuvarlak, dar, geniş ya da daktilo yazı tipini seçersin; liste açıkken her biri bir dua örneğiyle gösterilir. “Uygulama simgesi” altında ana ekrandaki simgenin görünümünü seçersin: mor (varsayılan), açık, kum ya da gri (iOS simge değişikliğini bir mesajla onaylar)."
        ]
        t["guide_sounds_t"] = [
            "pl": "Dźwięki i wibracje",
            "en": "Sounds and haptics",
            "la": "Soni et vibrationes",
            "de": "Töne und Haptik",
            "fr": "Sons et vibrations",
            "it": "Suoni e vibrazioni",
            "es": "Sonidos y vibración",
            "pt": "Sons e vibração",
            "nl": "Geluiden en trillingen",
            "sv": "Ljud och haptik",
            "hr": "Zvukovi i vibracije",
            "tr": "Sesler ve titreşim"
        ]
        t["guide_sounds_b"] = [
            "pl": "Przy przejściu do kolejnej modlitwy słychać kliknięcie i czuć delikatną wibrację. Na początek dziesiątki brzmi dzwonek, a na jej zakończenie cichy dzwon kościelny. Dźwięki milkną w trybie cichym. Oba możesz wyłączyć w ustawieniach. W ustawieniach wybierzesz też ciche tło dźwiękowe podczas modlitwy: deszcz, wiatr albo organy.",
            "en": "Moving to the next prayer gives a click and a gentle vibration. A bell sounds at the start of each decade and a quiet church bell at its end. Sounds are muted in silent mode. You can turn both off in settings. In Settings you can also choose a quiet background sound while praying: rain, wind or organ.",
            "la": "Ad proximam orationem transeundo sonitus et lenis vibratio fiunt. Initio decadis campana sonat, in fine campana ecclesiae lenis. Soni in modo tacito silent. Utrumque in optionibus exstinguere potes. In optionibus etiam sonum lenem subiectum orationi eligere potes: pluviam, ventum vel organum.",
            "de": "Beim Wechsel zum nächsten Gebet hörst du einen Klick und spürst eine leichte Vibration. Am Anfang jedes Gesätzes erklingt eine Glocke, am Ende eine leise Kirchenglocke. Im Lautlos-Modus sind die Töne stumm. Beides kannst du in den Einstellungen ausschalten. In den Einstellungen kannst du auch einen leisen Hintergrundklang beim Beten wählen: Regen, Wind oder Orgel.",
            "fr": "En passant à la prière suivante, tu entends un clic et sens une légère vibration. Une cloche sonne au début de chaque dizaine et une douce cloche d’église à la fin. Les sons sont muets en mode silencieux. Tu peux désactiver les deux dans les réglages. Dans les réglages, tu peux aussi choisir un fond sonore discret pendant la prière : pluie, vent ou orgue.",
            "it": "Passando alla preghiera successiva senti un clic e una leggera vibrazione. All’inizio di ogni decina suona una campana e alla fine una lieve campana di chiesa. In modalità silenziosa i suoni tacciono. Puoi disattivare entrambi nelle impostazioni. Nelle impostazioni puoi scegliere anche un sottofondo leggero durante la preghiera: pioggia, vento o organo.",
            "es": "Al pasar a la siguiente oración oyes un clic y sientes una ligera vibración. Al inicio de cada decena suena una campana y al final una suave campana de iglesia. En modo silencio los sonidos se apagan. Puedes desactivar ambos en los ajustes. En los ajustes también puedes elegir un sonido de fondo suave al rezar: lluvia, viento u órgano.",
            "pt": "Ao passar para a próxima oração você ouve um clique e sente uma leve vibração. No início de cada dezena toca um sino e no final um suave sino de igreja. No modo silencioso os sons ficam mudos. Você pode desligar ambos nos ajustes. Nas definições também pode escolher um som de fundo suave durante a oração: chuva, vento ou órgão.",
            "nl": "Bij het volgende gebed hoor je een klik en voel je een lichte trilling. Aan het begin van elk tientje klinkt een klok en aan het eind een zachte kerkklok. Op stil zijn de geluiden gedempt. Je kunt beide uitzetten in de instellingen. In de instellingen kun je ook een zacht achtergrondgeluid bij het bidden kiezen: regen, wind of orgel.",
            "sv": "När du går till nästa bön hörs ett klick och du känner en lätt vibration. I början av varje dekad ljuder en klocka och i slutet en stilla kyrkklocka. I ljudlöst läge är ljuden tysta. Du kan stänga av båda i inställningarna. I inställningarna kan du också välja ett stilla bakgrundsljud under bönen: regn, vind eller orgel.",
            "hr": "Pri prijelazu na sljedeću molitvu čuje se klik i osjeti lagana vibracija. Na početku desetice oglasi se zvono, a na kraju tiho crkveno zvono. U bešumnom načinu zvukovi su utišani. Oboje možeš isključiti u postavkama. U postavkama možeš odabrati i tihu zvučnu pozadinu tijekom molitve: kišu, vjetar ili orgulje.",
            "tr": "Bir sonraki duaya geçerken bir tık duyar ve hafif bir titreşim hissedersin. Her onlunun başında bir çan, sonunda ise sessiz bir kilise çanı çalar. Sessiz modda sesler susar. İkisini de ayarlarda kapatabilirsin. Ayarlardan dua sırasında hafif bir arka plan sesi de seçebilirsin: yağmur, rüzgâr veya org."
        ]
        t["guide_lockscreen_t"] = [
            "pl": "Ekran blokady",
            "en": "Lock Screen",
            "la": "Pagina clausa",
            "de": "Sperrbildschirm",
            "fr": "Écran verrouillé",
            "it": "Schermata di blocco",
            "es": "Pantalla bloqueada",
            "pt": "Tela bloqueada",
            "nl": "Toegangsscherm",
            "sv": "Låsskärm",
            "hr": "Zaključani zaslon",
            "tr": "Kilit ekranı"
        ]
        t["guide_lockscreen_b"] = [
            "pl": "Po włączeniu „Modlitwy na ekranie blokady” w ustawieniach możesz modlić się przy zablokowanym telefonie. Gdy zablokujesz go w trakcie modlitwy, zobaczysz nazwę bieżącej modlitwy, koraliki i przyciski wstecz i dalej. Tekst modlitwy jest ukryty – stuknij przycisk z linijkami tekstu, a pojawi się małą czcionką; stuknij ponownie, aby go schować. Dłuższe modlitwy są podzielone na części – strzałki najpierw przechodzą przez kolejne części, a w aplikacji to nadal jeden krok. Każda nowa modlitwa zaczyna się z ukrytym tekstem. Zakończenie modlitwy zapisuje się w aplikacji. Domyślnie ta opcja jest wyłączona.",
            "en": "After turning on “Prayer on the Lock Screen” in settings, you can pray with the phone locked. When you lock it during a prayer, you see the name of the current prayer, the beads and back and next buttons. The prayer text is hidden – tap the button with lines of text and it appears in a small font; tap again to hide it. Longer prayers are split into parts – the arrows first go through the parts, and in the app it is still one step. Every new prayer starts with the text hidden. Finishing the prayer is saved in the app. This option is off by default.",
            "la": "Postquam «Oratio in pagina clausa» in optionibus accenderis, telephono clauso orare potes. Cum inter orandum claudis, nomen orationis praesentis, grana et globulos retro et procede vides. Textus orationis celatur – globulum cum lineis textus tange, et parvis litteris apparet; iterum tange ut celes. Longiores orationes in partes dividuntur – sagittae primum partes percurrunt, in applicatione tamen unus gradus manet. Omnis nova oratio textu celato incipit. Oratio in applicatione perficitur. Haec optio initio exstincta est.",
            "de": "Wenn du „Gebet auf dem Sperrbildschirm“ in den Einstellungen einschaltest, kannst du bei gesperrtem Telefon beten. Sperrst du es während eines Gebets, siehst du den Namen des aktuellen Gebets, die Perlen und Zurück- und Weiter-Tasten. Der Gebetstext ist ausgeblendet – tippe auf die Taste mit den Textzeilen, dann erscheint er in kleiner Schrift; tippe erneut, um ihn auszublenden. Längere Gebete sind in Teile aufgeteilt – die Pfeile gehen zuerst durch die Teile, in der App bleibt es ein Schritt. Jedes neue Gebet beginnt mit ausgeblendetem Text. Das Beenden des Gebets geschieht in der App. Diese Option ist standardmäßig aus.",
            "fr": "Après avoir activé « Prière sur l’écran verrouillé » dans les réglages, tu peux prier téléphone verrouillé. Quand tu le verrouilles pendant une prière, tu vois le nom de la prière en cours, les grains et des boutons précédent et suivant. Le texte de la prière est masqué – touche le bouton avec les lignes de texte et il apparaît en petits caractères ; touche à nouveau pour le masquer. Les prières plus longues sont divisées en parties – les flèches passent d’abord par les parties, et dans l’app cela reste une seule étape. Chaque nouvelle prière commence avec le texte masqué. La prière se termine dans l’app. Cette option est désactivée par défaut.",
            "it": "Dopo aver attivato «Preghiera nella schermata di blocco» nelle impostazioni, puoi pregare con il telefono bloccato. Quando lo blocchi durante una preghiera, vedi il nome della preghiera corrente, i grani e i pulsanti indietro e avanti. Il testo della preghiera è nascosto – tocca il pulsante con le righe di testo e appare in caratteri piccoli; tocca di nuovo per nasconderlo. Le preghiere più lunghe sono divise in parti – le frecce passano prima per le parti, e nell’app resta un solo passo. Ogni nuova preghiera inizia con il testo nascosto. La preghiera si conclude nell’app. Questa opzione è disattivata per impostazione predefinita.",
            "es": "Tras activar «Oración en la pantalla bloqueada» en los ajustes, puedes rezar con el teléfono bloqueado. Si lo bloqueas durante una oración, ves el nombre de la oración actual, las cuentas y botones de anterior y siguiente. El texto de la oración está oculto – toca el botón con líneas de texto y aparece en letra pequeña; tócalo de nuevo para ocultarlo. Las oraciones más largas se dividen en partes – las flechas recorren primero las partes, y en la app sigue siendo un solo paso. Cada nueva oración empieza con el texto oculto. La oración se termina en la app. Esta opción está desactivada por defecto.",
            "pt": "Depois de ativar «Oração na tela bloqueada» nos ajustes, você pode rezar com o telefone bloqueado. Ao bloqueá-lo durante uma oração, você vê o nome da oração atual, as contas e botões de voltar e avançar. O texto da oração fica oculto – toque no botão com linhas de texto e ele aparece em letra pequena; toque de novo para ocultá-lo. Orações mais longas são divididas em partes – as setas passam primeiro pelas partes, e no app continua sendo um só passo. Cada nova oração começa com o texto oculto. A oração é concluída no app. Esta opção vem desativada.",
            "nl": "Als je ‘Gebed op het toegangsscherm’ aanzet in de instellingen, kun je bidden met een vergrendelde telefoon. Vergrendel je hem tijdens een gebed, dan zie je de naam van het huidige gebed, de kralen en knoppen voor vorige en volgende. De gebedstekst is verborgen – tik op de knop met tekstregels en hij verschijnt in een kleine letter; tik opnieuw om hem te verbergen. Langere gebeden zijn in delen verdeeld – de pijlen gaan eerst door de delen, in de app blijft het één stap. Elk nieuw gebed begint met verborgen tekst. Het gebed rond je af in de app. Deze optie staat standaard uit.",
            "sv": "När du har slagit på ”Bön på låsskärmen” i inställningarna kan du be med låst telefon. Låser du den under en bön ser du namnet på den aktuella bönen, pärlorna och knappar för föregående och nästa. Bönetexten är dold – tryck på knappen med textrader så visas den med liten stil; tryck igen för att dölja den. Längre böner delas upp i delar – pilarna går först igenom delarna, och i appen är det fortfarande ett steg. Varje ny bön börjar med dold text. Bönen avslutas i appen. Alternativet är avstängt som standard.",
            "hr": "Nakon uključivanja „Molitve na zaključanom zaslonu” u postavkama možeš moliti sa zaključanim telefonom. Kad ga zaključaš tijekom molitve, vidiš naziv trenutne molitve, zrnca i gumbe natrag i dalje. Tekst molitve je skriven – dodirni gumb s retcima teksta i pojavit će se sitnim slovima; dodirni ponovno da ga sakriješ. Dulje molitve podijeljene su na dijelove – strelice najprije prolaze kroz dijelove, a u aplikaciji to je i dalje jedan korak. Svaka nova molitva počinje sa skrivenim tekstom. Molitva se završava u aplikaciji. Ova je opcija zadano isključena.",
            "tr": "Ayarlarda “Kilit ekranında dua”yı açtıktan sonra telefon kilitliyken dua edebilirsin. Dua sırasında kilitlediğinde mevcut duanın adını, boncukları ve geri ve ileri düğmelerini görürsün. Dua metni gizlidir – metin satırları olan düğmeye dokun, küçük yazıyla görünür; gizlemek için tekrar dokun. Uzun dualar bölümlere ayrılır – oklar önce bölümlerden geçer, uygulamada ise yine tek adımdır. Her yeni dua gizli metinle başlar. Dua uygulamada bitirilir. Bu seçenek varsayılan olarak kapalıdır."
        ]
        t["guide_notifications_t"] = [
            "pl": "Powiadomienia",
            "en": "Notifications",
            "la": "Monitiones",
            "de": "Mitteilungen",
            "fr": "Notifications",
            "it": "Notifiche",
            "es": "Notificaciones",
            "pt": "Notificações",
            "nl": "Meldingen",
            "sv": "Notiser",
            "hr": "Obavijesti",
            "tr": "Bildirimler"
        ]
        t["guide_notifications_b"] = [
            "pl": "W ustawieniach włączysz codzienne przypomnienie o wybranej godzinie oraz wieczorne przypomnienie o modlitwie rozpoczętej dziś i niedokończonej. Możesz też włączyć Anioł Pański w południe – od Wielkanocy do Zesłania Ducha Świętego przypomnienie nazywa się Królowo nieba. „Święty dnia” przypomni rano o świętym z kolekcji, którego dziś wspominamy – a jeśli nie masz jeszcze jego karty, że modlitwa dziś ją przyniesie.",
            "en": "In settings you can turn on a daily reminder at a chosen time and an evening reminder about a prayer started today but not finished. You can also turn on the Angelus at noon – from Easter to Pentecost the reminder is for the Regina Caeli. “Saint of the day” reminds you in the morning of the saint from the collection remembered today – and, if you don’t have the card yet, that a prayer today brings it.",
            "la": "In optionibus monitionem cotidianam hora electa et monitionem vespertinam de oratione hodie incepta nec perfecta accendere potes. Etiam Angelus Domini meridie accendere potes – a Paschate usque ad Pentecosten monitio est Regina Caeli. „Sanctus diei” mane de sancto collectionis hodie commemorato monet – et, si chartam nondum habes, orationem hodiernam eam afferre.",
            "de": "In den Einstellungen kannst du eine tägliche Erinnerung zur gewählten Uhrzeit einschalten und eine abendliche Erinnerung an ein heute begonnenes, nicht beendetes Gebet. Du kannst auch den Engel des Herrn am Mittag einschalten – von Ostern bis Pfingsten erinnert er an das Regina Caeli. „Heiliger des Tages“ erinnert morgens an den Heiligen aus der Sammlung, an den heute gedacht wird – und, falls dir die Karte noch fehlt, dass ein Gebet heute sie bringt.",
            "fr": "Dans les réglages, tu peux activer un rappel quotidien à l’heure choisie et un rappel le soir pour une prière commencée aujourd’hui mais non terminée. Tu peux aussi activer l’Angélus à midi – de Pâques à la Pentecôte, le rappel est pour le Regina Caeli. « Saint du jour » te rappelle le matin le saint de la collection fêté aujourd’hui – et, si tu n’as pas encore sa carte, qu’une prière aujourd’hui te l’apporte.",
            "it": "Nelle impostazioni puoi attivare un promemoria giornaliero all’ora scelta e un promemoria serale per una preghiera iniziata oggi e non finita. Puoi anche attivare l’Angelus a mezzogiorno – da Pasqua a Pentecoste il promemoria è per il Regina Caeli. «Santo del giorno» ricorda al mattino il santo della collezione di cui oggi si fa memoria – e, se non hai ancora la sua carta, che una preghiera oggi te la porta.",
            "es": "En los ajustes puedes activar un recordatorio diario a la hora elegida y un recordatorio por la noche de una oración empezada hoy y sin terminar. También puedes activar el Ángelus al mediodía; de Pascua a Pentecostés el recordatorio es para el Regina Caeli. «Santo del día» te recuerda por la mañana al santo de la colección que se celebra hoy – y, si aún no tienes su carta, que una oración hoy te la trae.",
            "pt": "Nos ajustes você pode ativar um lembrete diário no horário escolhido e um lembrete à noite de uma oração iniciada hoje e não concluída. Você também pode ativar o Ângelus ao meio-dia – da Páscoa a Pentecostes o lembrete é para o Regina Caeli. «Santo do dia» lembra de manhã o santo da coleção que hoje se recorda – e, se ainda não tem o seu cartão, que uma oração hoje o traz.",
            "nl": "In de instellingen zet je een dagelijkse herinnering op een gekozen tijd aan, en een avondherinnering voor een gebed dat vandaag begonnen maar niet afgemaakt is. Je kunt ook het Angelus om twaalf uur aanzetten – van Pasen tot Pinksteren is de herinnering voor het Regina Caeli. „Heilige van de dag” herinnert je ’s ochtends aan de heilige uit de verzameling die vandaag wordt herdacht – en, als je de kaart nog niet hebt, dat een gebed vandaag hem brengt.",
            "sv": "I inställningarna kan du slå på en daglig påminnelse vid vald tid och en kvällspåminnelse om en bön som påbörjats idag men inte avslutats. Du kan också slå på Angelus vid middagstid – från påsk till pingst gäller påminnelsen Regina Caeli. ”Dagens helgon” påminner på morgonen om helgonet i samlingen som firas i dag – och, om du saknar kortet, att en bön i dag ger dig det.",
            "hr": "U postavkama možeš uključiti dnevni podsjetnik u odabrano vrijeme i večernji podsjetnik za molitvu započetu danas, a nedovršenu. Možeš uključiti i Anđeo Gospodnji u podne – od Uskrsa do Duhova podsjetnik je za Kraljice neba. „Svetac dana” ujutro podsjeća na sveca iz zbirke kojega se danas spominjemo – a ako još nemaš njegovu kartu, da je današnja molitva donosi.",
            "tr": "Ayarlarda seçtiğin saatte günlük bir hatırlatma ve bugün başlanıp bitirilmeyen bir dua için akşam hatırlatması açabilirsin. Öğle vakti Angelus duasını da açabilirsin – Paskalya’dan Pentekost’a kadar hatırlatıcı Regina Caeli içindir. „Günün azizi” sabah, koleksiyondan bugün anılan azizi hatırlatır – kartı henüz yoksa bugünkü duanın onu getireceğini de."
        ]
        t["guide_privacy_t"] = [
            "pl": "Twoje dane",
            "en": "Your data",
            "la": "Data tua",
            "de": "Deine Daten",
            "fr": "Tes données",
            "it": "I tuoi dati",
            "es": "Tus datos",
            "pt": "Seus dados",
            "nl": "Je gegevens",
            "sv": "Dina data",
            "hr": "Tvoji podaci",
            "tr": "Verilerin"
        ]
        t["guide_privacy_b"] = [
            "pl": "Historia i ustawienia są zapisane tylko na tym telefonie. Aplikacja nie wymaga konta ani internetu. Usunięcie aplikacji usuwa też historię. Wyjątek: gdy włączysz synchronizację z iCloud, kopia historii i intencji trafia do Twojego własnego iCloud.",
            "en": "Your history and settings are stored only on this phone. The app needs no account or internet. Deleting the app also deletes your history. The exception: if you turn on iCloud sync, a copy of your history and intentions goes to your own iCloud.",
            "la": "Historia et optiones tantum in hoc telephono servantur. Applicatio nec rationem nec interretem requirit. Deleta applicatione historia quoque deletur. Exceptio: si synchronizationem cum iCloud accendis, exemplar historiae et intentionum in tuum iCloud it.",
            "de": "Verlauf und Einstellungen werden nur auf diesem Telefon gespeichert. Die App braucht kein Konto und kein Internet. Wenn du die App löschst, wird auch der Verlauf gelöscht. Ausnahme: Wenn du die iCloud-Synchronisierung einschaltest, geht eine Kopie von Verlauf und Anliegen in dein eigenes iCloud.",
            "fr": "L’historique et les réglages sont enregistrés uniquement sur ce téléphone. L’app ne demande ni compte ni internet. Supprimer l’app supprime aussi l’historique. Exception : si tu actives la synchronisation iCloud, une copie de l’historique et des intentions va dans ton propre iCloud.",
            "it": "Cronologia e impostazioni sono salvate solo su questo telefono. L’app non richiede account né internet. Eliminando l’app si cancella anche la cronologia. Eccezione: se attivi la sincronizzazione con iCloud, una copia di cronologia e intenzioni va nel tuo iCloud.",
            "es": "El historial y los ajustes se guardan solo en este teléfono. La app no necesita cuenta ni internet. Al borrar la app también se borra el historial. Excepción: si activas la sincronización con iCloud, una copia del historial y las intenciones va a tu propio iCloud.",
            "pt": "O histórico e os ajustes ficam salvos só neste telefone. O app não precisa de conta nem de internet. Apagar o app também apaga o histórico. Exceção: se você ativar a sincronização com o iCloud, uma cópia do histórico e das intenções vai para o seu próprio iCloud.",
            "nl": "Geschiedenis en instellingen worden alleen op deze telefoon bewaard. De app heeft geen account of internet nodig. Als je de app verwijdert, verdwijnt ook de geschiedenis. Uitzondering: als je iCloud-synchronisatie aanzet, gaat een kopie van je geschiedenis en intenties naar je eigen iCloud.",
            "sv": "Historik och inställningar sparas bara på den här telefonen. Appen behöver inget konto eller internet. Om du tar bort appen raderas även historiken. Undantag: om du slår på iCloud-synkning går en kopia av historiken och böneämnena till ditt eget iCloud.",
            "hr": "Povijest i postavke spremaju se samo na ovom telefonu. Aplikacija ne traži račun ni internet. Brisanjem aplikacije briše se i povijest. Iznimka: ako uključiš sinkronizaciju s iCloudom, kopija povijesti i nakana ide u tvoj vlastiti iCloud.",
            "tr": "Geçmiş ve ayarlar yalnızca bu telefonda saklanır. Uygulama hesap ya da internet gerektirmez. Uygulamayı silmek geçmişi de siler. İstisna: iCloud eşzamanlamayı açarsan geçmişinin ve niyetlerinin bir kopyası kendi iCloud’una gider."
        ]

        // Fruits of the mysteries – 12 languages
        t["ui_fruit"] = ["pl": "Owoc", "en": "Fruit", "la": "Fructus", "de": "Frucht", "fr": "Fruit", "it": "Frutto", "es": "Fruto", "pt": "Fruto", "nl": "Vrucht", "sv": "Frukt", "hr": "Plod", "tr": "Meyve"]
        t["joyfull_mystery_1_fruit"] = ["pl": "Pokora", "en": "Humility", "la": "Humilitas", "de": "Demut", "fr": "Humilité", "it": "Umiltà", "es": "Humildad", "pt": "Humildade", "nl": "Nederigheid", "sv": "Ödmjukhet", "hr": "Poniznost", "tr": "Alçakgönüllülük"]
        t["joyfull_mystery_2_fruit"] = ["pl": "Miłość bliźniego", "en": "Love of neighbor", "la": "Caritas erga proximum", "de": "Nächstenliebe", "fr": "Amour du prochain", "it": "Amore del prossimo", "es": "Amor al prójimo", "pt": "Amor ao próximo", "nl": "Naastenliefde", "sv": "Kärlek till nästan", "hr": "Ljubav prema bližnjemu", "tr": "Komşu sevgisi"]
        t["joyfull_mystery_3_fruit"] = ["pl": "Ubóstwo ducha", "en": "Poverty of spirit", "la": "Paupertas spiritus", "de": "Armut im Geiste", "fr": "Pauvreté de cœur", "it": "Povertà di spirito", "es": "Pobreza de espíritu", "pt": "Pobreza de espírito", "nl": "Armoede van geest", "sv": "Andlig fattigdom", "hr": "Siromaštvo duha", "tr": "Ruhun yoksulluğu"]
        t["joyfull_mystery_4_fruit"] = ["pl": "Posłuszeństwo", "en": "Obedience", "la": "Oboedientia", "de": "Gehorsam", "fr": "Obéissance", "it": "Obbedienza", "es": "Obediencia", "pt": "Obediência", "nl": "Gehoorzaamheid", "sv": "Lydnad", "hr": "Poslušnost", "tr": "İtaat"]
        t["joyfull_mystery_5_fruit"] = ["pl": "Radość odnalezienia Jezusa", "en": "Joy of finding Jesus", "la": "Gaudium Iesum inveniendi", "de": "Freude, Jesus zu finden", "fr": "Joie de trouver Jésus", "it": "Gioia di trovare Gesù", "es": "Alegría de encontrar a Jesús", "pt": "Alegria de encontrar Jesus", "nl": "Vreugde om Jezus te vinden", "sv": "Glädjen att finna Jesus", "hr": "Radost pronalaska Isusa", "tr": "İsa’yı bulmanın sevinci"]
        t["luminous_mystery_1_fruit"] = ["pl": "Otwarcie na Ducha Świętego", "en": "Openness to the Holy Spirit", "la": "Docilitas Spiritui Sancto", "de": "Offenheit für den Heiligen Geist", "fr": "Ouverture à l’Esprit Saint", "it": "Apertura allo Spirito Santo", "es": "Apertura al Espíritu Santo", "pt": "Abertura ao Espírito Santo", "nl": "Openheid voor de Heilige Geest", "sv": "Öppenhet för den helige Ande", "hr": "Otvorenost Duhu Svetomu", "tr": "Kutsal Ruh’a açıklık"]
        t["luminous_mystery_2_fruit"] = ["pl": "Ufność we wstawiennictwo Maryi", "en": "Trust in Mary’s intercession", "la": "Fiducia in intercessione Mariae", "de": "Vertrauen auf Marias Fürsprache", "fr": "Confiance en l’intercession de Marie", "it": "Fiducia nell’intercessione di Maria", "es": "Confianza en la intercesión de María", "pt": "Confiança na intercessão de Maria", "nl": "Vertrouwen op Maria’s voorspraak", "sv": "Tillit till Marias förbön", "hr": "Pouzdanje u Marijin zagovor", "tr": "Meryem’in şefaatine güven"]
        t["luminous_mystery_3_fruit"] = ["pl": "Nawrócenie", "en": "Conversion", "la": "Conversio", "de": "Umkehr", "fr": "Conversion", "it": "Conversione", "es": "Conversión", "pt": "Conversão", "nl": "Bekering", "sv": "Omvändelse", "hr": "Obraćenje", "tr": "Tövbe"]
        t["luminous_mystery_4_fruit"] = ["pl": "Pragnienie świętości", "en": "Desire for holiness", "la": "Desiderium sanctitatis", "de": "Sehnsucht nach Heiligkeit", "fr": "Désir de sainteté", "it": "Desiderio di santità", "es": "Deseo de santidad", "pt": "Desejo de santidade", "nl": "Verlangen naar heiligheid", "sv": "Längtan efter helighet", "hr": "Želja za svetošću", "tr": "Kutsallık arzusu"]
        t["luminous_mystery_5_fruit"] = ["pl": "Miłość do Eucharystii", "en": "Love of the Eucharist", "la": "Amor Eucharistiae", "de": "Liebe zur Eucharistie", "fr": "Amour de l’Eucharistie", "it": "Amore per l’Eucaristia", "es": "Amor a la Eucaristía", "pt": "Amor à Eucaristia", "nl": "Liefde voor de Eucharistie", "sv": "Kärlek till eukaristin", "hr": "Ljubav prema euharistiji", "tr": "Efkaristiya sevgisi"]
        t["sorrowful_mystery_1_fruit"] = ["pl": "Żal za grzechy", "en": "Sorrow for sin", "la": "Contritio peccatorum", "de": "Reue über die Sünden", "fr": "Contrition des péchés", "it": "Pentimento dei peccati", "es": "Dolor de los pecados", "pt": "Arrependimento dos pecados", "nl": "Berouw over de zonden", "sv": "Ånger över synden", "hr": "Kajanje za grijehe", "tr": "Günahlar için pişmanlık"]
        t["sorrowful_mystery_2_fruit"] = ["pl": "Czystość", "en": "Purity", "la": "Castitas", "de": "Reinheit", "fr": "Pureté", "it": "Purezza", "es": "Pureza", "pt": "Pureza", "nl": "Zuiverheid", "sv": "Renhet", "hr": "Čistoća", "tr": "Saflık"]
        t["sorrowful_mystery_3_fruit"] = ["pl": "Odwaga moralna", "en": "Moral courage", "la": "Fortitudo animi", "de": "Mut zum Guten", "fr": "Courage moral", "it": "Coraggio morale", "es": "Valentía moral", "pt": "Coragem moral", "nl": "Morele moed", "sv": "Moraliskt mod", "hr": "Moralna hrabrost", "tr": "Ahlaki cesaret"]
        t["sorrowful_mystery_4_fruit"] = ["pl": "Cierpliwość", "en": "Patience", "la": "Patientia", "de": "Geduld", "fr": "Patience", "it": "Pazienza", "es": "Paciencia", "pt": "Paciência", "nl": "Geduld", "sv": "Tålamod", "hr": "Strpljivost", "tr": "Sabır"]
        t["sorrowful_mystery_5_fruit"] = ["pl": "Wytrwałość", "en": "Perseverance", "la": "Perseverantia", "de": "Beharrlichkeit", "fr": "Persévérance", "it": "Perseveranza", "es": "Perseverancia", "pt": "Perseverança", "nl": "Volharding", "sv": "Uthållighet", "hr": "Ustrajnost", "tr": "Sebat"]
        t["glorious_mystery_1_fruit"] = ["pl": "Wiara", "en": "Faith", "la": "Fides", "de": "Glaube", "fr": "Foi", "it": "Fede", "es": "Fe", "pt": "Fé", "nl": "Geloof", "sv": "Tro", "hr": "Vjera", "tr": "İman"]
        t["glorious_mystery_2_fruit"] = ["pl": "Nadzieja", "en": "Hope", "la": "Spes", "de": "Hoffnung", "fr": "Espérance", "it": "Speranza", "es": "Esperanza", "pt": "Esperança", "nl": "Hoop", "sv": "Hopp", "hr": "Nada", "tr": "Umut"]
        t["glorious_mystery_3_fruit"] = ["pl": "Miłość Boga", "en": "Love of God", "la": "Amor Dei", "de": "Liebe zu Gott", "fr": "Amour de Dieu", "it": "Amore di Dio", "es": "Amor de Dios", "pt": "Amor de Deus", "nl": "Liefde tot God", "sv": "Kärlek till Gud", "hr": "Ljubav prema Bogu", "tr": "Tanrı sevgisi"]
        t["glorious_mystery_4_fruit"] = ["pl": "Łaska dobrej śmierci", "en": "Grace of a happy death", "la": "Gratia bonae mortis", "de": "Gnade einer guten Sterbestunde", "fr": "Grâce d’une bonne mort", "it": "Grazia di una buona morte", "es": "Gracia de una buena muerte", "pt": "Graça de uma boa morte", "nl": "Genade van een goede dood", "sv": "Nåden av en god död", "hr": "Milost dobre smrti", "tr": "İyi bir ölüm lütfu"]
        t["glorious_mystery_5_fruit"] = ["pl": "Nabożeństwo do Maryi", "en": "Devotion to Mary", "la": "Devotio erga Mariam", "de": "Marienverehrung", "fr": "Dévotion à Marie", "it": "Devozione a Maria", "es": "Devoción a María", "pt": "Devoção a Maria", "nl": "Verering van Maria", "sv": "Vördnad för Maria", "hr": "Pobožnost prema Mariji", "tr": "Meryem’e bağlılık"]

        t["ui_swipe_hint"] = ["pl": "Przesuń, aby rozpocząć", "en": "Swipe to begin", "la": "Trahe ut incipias", "de": "Wischen, um zu beginnen", "fr": "Fais glisser pour commencer", "it": "Scorri per iniziare", "es": "Desliza para empezar", "pt": "Deslize para começar", "nl": "Veeg om te beginnen", "sv": "Svep för att börja", "hr": "Povuci prstom za početak", "tr": "Başlamak için kaydır"]

        // Chaplet of Divine Mercy – all 12 languages.
        // Texts other than pl/en/sv: rozance-i-koronki.blogspot.com (2017); accents restored in Italian.
        // Swedish: st-andreas.se (leader and response parts joined into one text).
        // Turkish: dirilen.com (Catholic parish in Istanbul). The source has no optional prayers
        // (“O Blood and Water”, “Jesus, I trust in You”), so they are skipped in the Turkish chaplet.
        // Sign of the Cross, Our Father, Hail Mary and the Creed come from prayers.json – the same as in the rosary.
        t["chaplet_eternal_father"] = [
            "pl": "Ojcze Przedwieczny", "en": "Eternal Father", "la": "Pater æterne", "de": "Ewiger Vater",
            "fr": "Père Éternel", "it": "Eterno Padre", "es": "Padre Eterno", "pt": "Eterno Pai",
            "nl": "Eeuwige Vader", "hr": "Vječni Oče", "sv": "Evige Fader", "tr": "Ebedi Peder"
        ]
        t["chaplet_eternal_father_prayer"] = [
            "pl": "Ojcze Przedwieczny, ofiaruję Ci Ciało i Krew, Duszę i Bóstwo najmilszego Syna Twojego, a Pana naszego Jezusa Chrystusa, na przebłaganie za grzechy nasze i całego świata.",
            "en": "Eternal Father, I offer you the Body and Blood, Soul and Divinity of Your Dearly Beloved Son, Our Lord, Jesus Christ, in atonement for our sins and those of the whole world.",
            "la": "Pater æterne, offero Tibi Corpus et Sanguinem, Animam et Deitatem carissimi Filii Tui, et Domini nostri Iesu Christi, ad expiationem pro peccatis nostris et totius mundi.",
            "de": "Ewiger Vater, ich opfere Dir auf den Leib und das Blut, die Seele und die Gottheit Deines über alles geliebten Sohnes, unseres Herrn Jesus Christus, zur Sühne für unsere Sünden und die Sünden der ganzen Welt.",
            "fr": "Père Éternel, je T’offre le Corps et le Sang, l’Âme et la Divinité de Ton Fils bien-aimé, notre Seigneur Jésus-Christ, en réparation de nos péchés et de ceux du monde entier.",
            "it": "Eterno Padre, Ti offro il Corpo e il Sangue, l’Anima e la Divinità del Tuo dilettissimo Figlio e Signore nostro Gesù Cristo, in espiazione dei nostri peccati e di quelli del mondo intero.",
            "es": "Padre Eterno, Te ofrezco el Cuerpo y la Sangre, el Alma y la Divinidad de Tu amadísimo Hijo, nuestro Señor Jesucristo, como propiciación de nuestros pecados y los del mundo entero.",
            "pt": "Eterno Pai, eu Vos ofereço o Corpo e o Sangue, a Alma e a Divindade do Vosso Diletíssimo Filho, Nosso Senhor Jesus Cristo, em expiação dos nossos pecados e dos do mundo inteiro.",
            "nl": "Eeuwige Vader, ik offer U op het Lichaam en Bloed, de Ziel en de Godheid van uw Welbeminde Zoon, Onze Heer Jezus Christus, tot vergeving van onze zonden en die van heel de wereld.",
            "hr": "Vječni Oče, prikazujem Ti Tijelo i Krv, Dušu i Božanstvo Tvoga preljubljenoga Sina, Gospodina našega Isusa Krista, kao zadovoljštinu za naše grijehe i grijehe cijelog svijeta.", "sv": "Evige Fader, vi frambär till dig din älskade Sons, vår Herres Jesu Kristi kropp och blod, själ och gudom, till försoning för vår och hela världens synd.", "tr": "Ebedi Peder, bizim ve tüm dünyanın günahlarının kefareti olarak, çok sevgili Oğlun, Rab’bimiz İsa Mesih’in bedenini, kanını, ruhunu ve Tanrılığını sana adıyorum."
        ]
        t["chaplet_passion"] = [
            "pl": "Dla Jego bolesnej męki", "en": "For the sake of His Passion", "la": "Propter Eius dolorosam Passionem",
            "de": "Durch Sein schmerzhaftes Leiden", "fr": "Par Sa douloureuse Passion", "it": "Per la Sua dolorosa Passione",
            "es": "Por Su dolorosa Pasión", "pt": "Pela Sua dolorosa Paixão", "nl": "Door het smartelijk lijden",
            "hr": "Po gorkoj Muci Isusovoj", "sv": "För hans smärtsamma lidandes skull", "tr": "O’nun acı dolu Çilesi uğruna"
        ]
        t["chaplet_passion_prayer"] = [
            "pl": "Dla Jego bolesnej męki, miej miłosierdzie dla nas i całego świata.",
            "en": "For the sake of His sorrowful Passion, have mercy on us and on the whole world.",
            "la": "Propter Eius dolorosam Passionem, habe misericordiam pro nobis et toto mundo.",
            "de": "Durch Sein schmerzhaftes Leiden habe Erbarmen mit uns und mit der ganzen Welt.",
            "fr": "Par Sa douloureuse Passion, sois miséricordieux pour nous et pour le monde entier.",
            "it": "Per la Sua dolorosa Passione, abbi misericordia di noi e del mondo intero.",
            "es": "Por Su dolorosa Pasión, ten misericordia de nosotros y del mundo entero.",
            "pt": "Pela Sua dolorosa Paixão, tende misericórdia de nós e do mundo inteiro.",
            "nl": "Door het smartelijk lijden van uw Zoon, heb medelijden met ons en met heel de wereld.",
            "hr": "Po gorkoj Muci Isusovoj, smiluj se nama i cijelom svijetu.", "sv": "För hans smärtsamma lidandes skull, förbarma dig över oss och hela världen.", "tr": "O’nun acı dolu Çilesi uğruna, bize ve tüm dünyaya merhamet et."
        ]
        t["chaplet_holy_god"] = [
            "pl": "Święty Boże", "en": "Holy God", "la": "Sanctus Deus", "de": "Heiliger Gott", "fr": "Dieu Saint",
            "it": "Santo Dio", "es": "Santo Dios", "pt": "Deus Santo", "nl": "Heilige God", "hr": "Sveti Bože", "sv": "Helige Herre Gud", "tr": "Kutsal Tanrım"
        ]
        t["chaplet_holy_god_prayer"] = [
            "pl": "Święty Boże, Święty Mocny, Święty Nieśmiertelny, zmiłuj się nad nami i nad całym światem.",
            "en": "Holy God, Holy Mighty One, Holy Immortal One, have mercy on us and on the whole world.",
            "la": "Sanctus Deus, Sanctus Fortis, Sanctus Immortalis, miserere nobis et toto mundo.",
            "de": "Heiliger Gott, heiliger starker Gott, heiliger unsterblicher Gott, habe Erbarmen mit uns und mit der ganzen Welt.",
            "fr": "Dieu Saint, Dieu Fort, Dieu Éternel, prends pitié de nous et du monde entier.",
            "it": "Santo Dio, Santo Forte, Santo Immortale, abbi pietà di noi e del mondo intero.",
            "es": "Santo Dios, Santo Fuerte, Santo Inmortal, ten piedad de nosotros y del mundo entero.",
            "pt": "Deus Santo, Deus Forte, Deus Imortal, tende piedade de nós e do mundo inteiro.",
            "nl": "Heilige God, Heilige Almachtige God, Heilige Eeuwige God, ontferm U over ons en over heel de wereld.",
            "hr": "Sveti Bože, Sveti Jaki Bože, Sveti Besmrtni Bože, smiluj se nama i cijelom svijetu.", "sv": "Helige Herre Gud, helige starke Gud, helige Odödlige, förbarma dig över oss och hela världen.", "tr": "Kutsal Tanrım, Kutsal Güçlü Tanrım, Kutsal Ölümsüz Tanrım, bize ve tüm dünyaya merhamet et."
        ]
        t["chaplet_blood_water"] = [
            "pl": "O Krwi i Wodo (3×)", "en": "O Blood and Water (3×)", "la": "O Sanguis et Aqua (3×)",
            "de": "O Blut und Wasser (3×)", "fr": "Ô Sang et Eau (3×)", "it": "O Sangue e Acqua (3×)",
            "es": "Oh, Sangre y Agua (3×)", "pt": "Ó Sangue e Água (3×)", "nl": "O Bloed en Water (3×)",
            "hr": "O Krvi i Vodo (3×)", "sv": "O blod och vatten (3×)"
        ]
        t["chaplet_blood_water_prayer"] = [
            "pl": "O Krwi i Wodo, któraś wytrysnęła z Najświętszego Serca Jezusowego jako zdrój Miłosierdzia dla nas – ufamy Tobie.",
            "en": "O Blood and Water, which gushed forth from the Most Sacred Heart of Jesus as a fount of Mercy for us – we trust in You.",
            "la": "O Sanguis et Aqua, qui ex Sacratissimo Corde Iesu effluxistis, ut fons misericordiæ pro nobis, in Vobis confido.",
            "de": "O Blut und Wasser, aus dem Herzen Jesu als Quelle der Barmherzigkeit für uns entströmt, ich vertraue auf Dich!",
            "fr": "Ô Sang et Eau, qui avez jailli du Cœur de Jésus comme source de Miséricorde pour nous, j’ai confiance en Vous.",
            "it": "O Sangue e Acqua, che scaturisti dal Cuore di Gesù come sorgente di misericordia per noi, confido in Te!",
            "es": "Oh, Sangre y Agua que brotasteis del Sagrado Corazón de Jesús como una fuente de misericordia para nosotros, confío en Ti.",
            "pt": "Ó Sangue e Água que jorrastes do Coração de Jesus, como fonte de misericórdia para nós, eu confio em Vós.",
            "nl": "O Bloed en Water die uit het Hart van Jezus stroomden als Bron van Barmhartigheid voor ons, ik vertrouw op U.",
            "hr": "O Krvi i Vodo, što potekoste iz Srca Isusova kao izvor milosrđa za nas, u vas se uzdam!", "sv": "O blod och vatten som strömmat ur Jesu Heliga Hjärta, som en barmhärtighetens källa för oss, vi förtröstar på dig."
        ]
        t["chaplet_trust"] = [
            "pl": "Jezu, ufam Tobie (3×)", "en": "Jesus, I trust in You (3×)", "la": "Iesu, in Te confido (3×)",
            "de": "Jesus, ich vertraue auf Dich (3×)", "fr": "Jésus, j’ai confiance en Toi (3×)",
            "it": "Gesù, confido in Te (3×)", "es": "Jesús, confío en Ti (3×)", "pt": "Jesus, eu confio em Vós (3×)",
            "nl": "Jezus, ik vertrouw op U (3×)", "hr": "Isuse, ja se uzdam u Tebe (3×)", "sv": "Jesus, jag förtröstar på dig (3×)"
        ]
        t["chaplet_trust_prayer"] = [
            "pl": "Jezu, ufam Tobie.", "en": "Jesus, I trust in You.", "la": "Iesu, in Te confido!",
            "de": "Jesus, ich vertraue auf Dich!", "fr": "Jésus, j’ai confiance en Toi !", "it": "Gesù, confido in Te!",
            "es": "¡Jesús, confío en Ti!", "pt": "Jesus, eu confio em Vós!", "nl": "Jezus, ik vertrouw op U!",
            "hr": "Isuse, ja se uzdam u Tebe!", "sv": "Jesus, jag förtröstar på dig."
        ]

        t["ui_optional"] = ["pl": "Opcjonalnie", "en": "Optional", "la": "Ad libitum", "de": "Optional",
                            "fr": "Facultatif", "it": "Facoltativo", "es": "Opcional", "pt": "Opcional",
                            "nl": "Optioneel", "sv": "Valfritt", "hr": "Neobavezno", "tr": "İsteğe bağlı"]

        // Rosary with additions
        t["text_rosary_additions"] = [
            "pl": "różaniec z dopowiedzeniami", "en": "rosary with additions", "la": "rosarium cum clausulis",
            "de": "Rosenkranz mit Einschüben", "fr": "chapelet médité", "it": "rosario con le clausole",
            "es": "rosario con cláusulas", "pt": "terço com cláusulas", "nl": "rozenkrans met invoegingen",
            "sv": "rosenkrans med tillägg", "hr": "krunica s dodacima", "tr": "eklemeli tespih"
        ]
        t["ui_additions_mode"] = [
            "pl": "Dopowiedzenia", "en": "Additions", "la": "Clausulae", "de": "Einschübe", "fr": "Clausules",
            "it": "Clausole", "es": "Cláusulas", "pt": "Cláusulas", "nl": "Invoegingen", "sv": "Tillägg",
            "hr": "Dodaci", "tr": "Eklemeler"
        ]
        t["ui_additions_ready"] = [
            "pl": "Z asystą", "en": "Assisted", "la": "Cum auxilio", "de": "Assistiert", "fr": "Assistée",
            "it": "Assistita", "es": "Asistida", "pt": "Assistida", "nl": "Begeleid", "sv": "Assisterad",
            "hr": "Uz asistenciju", "tr": "Yardımlı"
        ]
        t["ui_additions_own"] = [
            "pl": "Własne", "en": "My own", "la": "Propriae", "de": "Eigene", "fr": "Personnelles", "it": "Mie",
            "es": "Propias", "pt": "Minhas", "nl": "Eigen", "sv": "Egna", "hr": "Vlastiti", "tr": "Kendi"
        ]
        t["ui_additions_ready_hint"] = [
            "pl": "W każdym „Zdrowaś Maryjo” po imieniu Jezus pojawia się krótkie zdanie o rozważanej tajemnicy – przy każdym paciorku inne. Dla każdej dziesiątki losowany jest jeden z kilku zestawów dopowiedzeń i zostaje do końca różańca. Trzy pierwsze „Zdrowaś Maryjo” mają stałe dopowiedzenia: o wiarę, nadzieję i miłość.",
            "en": "In every Hail Mary, after the name of Jesus, a short phrase about the mystery appears – a different one on every bead. For each decade one of several sets of additions is drawn, and it stays until the end of the rosary. The first three Hail Marys have fixed additions: for faith, hope and love.",
            "la": "In omni Ave Maria post nomen Iesu brevis clausula de mysterio apparet – in omni grano alia. Pro omni decade una ex pluribus seriebus clausularum sorte eligitur et usque ad finem rosarii manet. Tria prima Ave Maria clausulas fixas habent: pro fide, spe et caritate.",
            "de": "In jedem Ave Maria erscheint nach dem Namen Jesus ein kurzer Satz zum betrachteten Geheimnis – auf jeder Perle ein anderer. Für jedes Gesätz wird einer von mehreren Sätzen von Einschüben ausgelost und bleibt bis zum Ende des Rosenkranzes. Die ersten drei Ave Maria haben feste Einschübe: um Glauben, Hoffnung und Liebe.",
            "fr": "Dans chaque Je vous salue Marie, après le nom de Jésus, apparaît une courte phrase sur le mystère médité – une autre à chaque grain. Pour chaque dizaine, un ensemble de clausules parmi plusieurs est tiré au sort et reste jusqu’à la fin du chapelet. Les trois premiers Je vous salue Marie ont des clausules fixes : pour la foi, l’espérance et la charité.",
            "it": "In ogni Ave Maria, dopo il nome di Gesù, compare una breve frase sul mistero meditato – diversa a ogni grano. Per ogni decina viene estratto uno tra più gruppi di clausole, che resta fino alla fine del rosario. Le prime tre Ave Maria hanno clausole fisse: per la fede, la speranza e la carità.",
            "es": "En cada Avemaría, después del nombre de Jesús, aparece una frase breve sobre el misterio – distinta en cada cuenta. Para cada decena se sortea uno de varios conjuntos de cláusulas, que se mantiene hasta el final del rosario. Las tres primeras Avemarías tienen cláusulas fijas: por la fe, la esperanza y la caridad.",
            "pt": "Em cada Ave-Maria, depois do nome de Jesus, aparece uma frase curta sobre o mistério – diferente em cada conta. Para cada dezena é sorteado um de vários conjuntos de cláusulas, que se mantém até ao fim do terço. As três primeiras Ave-Marias têm cláusulas fixas: pela fé, pela esperança e pela caridade.",
            "nl": "In elk Weesgegroet verschijnt na de naam Jezus een korte zin over het overwogen mysterie – op elke kraal een andere. Voor elk tientje wordt een van meerdere reeksen invoegingen geloot, die blijft tot het einde van de rozenkrans. De eerste drie Weesgegroeten hebben vaste invoegingen: om geloof, hoop en liefde.",
            "sv": "I varje Hell dig Maria visas efter Jesu namn en kort mening om mysteriet – en annan på varje pärla. För varje dekad lottas en av flera serier tillägg, som gäller till rosenkransens slut. De tre första Hell dig Maria har fasta tillägg: om tro, hopp och kärlek.",
            "hr": "U svakoj Zdravoj Mariji nakon imena Isus pojavljuje se kratka rečenica o otajstvu koje se razmatra – na svakom zrnu druga. Za svaku deseticu izvlači se jedan od nekoliko nizova dodataka i ostaje do kraja krunice. Prve tri Zdravo Marijo imaju stalne dodatke: za vjeru, ufanje i ljubav.",
            "tr": "Her Selam Sana Meryem duasında İsa adından sonra düşünülen gizemle ilgili kısa bir cümle belirir – her tanede farklı. Her onlu için birkaç ekleme dizisinden biri kurayla seçilir ve tespihin sonuna dek aynı kalır. İlk üç Selam Sana Meryem’in sabit eklemeleri vardır: iman, umut ve sevgi için."
        ]
        t["ui_additions_own_hint"] = [
            "pl": "Sam dopowiadasz: przy każdym „Zdrowaś Maryjo” po imieniu Jezus wpisz własne zdanie o tajemnicy. Gdy brakuje słów, przycisk podpowiedzi wstawi gotowe dopowiedzenie. Wpisane dopowiedzenia zostają tylko na czas tego różańca – po rozpoczęciu od nowa, po zakończeniu albo następnego dnia pola są znowu puste.",
            "en": "You add your own words: in every Hail Mary, after the name of Jesus, write your own phrase about the mystery. When words fail, the hint button puts in a ready addition. What you write stays only for this rosary – after starting again, finishing or on the next day the fields are empty again.",
            "la": "Ipse addis: in omni Ave Maria post nomen Iesu propriam clausulam de mysterio scribe. Si verba desunt, globulus monitionis clausulam paratam inserit. Quae scribis tantum in hoc rosario manent – post novum initium, finem vel postero die campi iterum vacui sunt.",
            "de": "Du ergänzt selbst: Schreibe in jedem Ave Maria nach dem Namen Jesus deinen eigenen Satz zum Geheimnis. Wenn dir die Worte fehlen, setzt die Hinweistaste einen vorgegebenen Einschub ein. Was du schreibst, bleibt nur für diesen Rosenkranz – nach einem Neubeginn, nach dem Ende oder am nächsten Tag sind die Felder wieder leer.",
            "fr": "C’est toi qui complètes : dans chaque Je vous salue Marie, après le nom de Jésus, écris ta propre phrase sur le mystère. Quand les mots manquent, le bouton d’aide insère une clausule proposée. Ce que tu écris reste seulement pour ce chapelet – après un nouveau départ, à la fin ou le lendemain, les champs sont de nouveau vides.",
            "it": "Sei tu ad aggiungere: in ogni Ave Maria, dopo il nome di Gesù, scrivi la tua frase sul mistero. Quando mancano le parole, il pulsante del suggerimento inserisce una clausola pronta. Ciò che scrivi resta solo per questo rosario – ricominciando, alla fine o il giorno dopo i campi sono di nuovo vuoti.",
            "es": "Tú completas: en cada Avemaría, después del nombre de Jesús, escribe tu propia frase sobre el misterio. Si te faltan palabras, el botón de sugerencia inserta una cláusula preparada. Lo que escribes se mantiene solo en este rosario – al empezar de nuevo, al terminar o al día siguiente los campos vuelven a estar vacíos.",
            "pt": "Você mesmo completa: em cada Ave-Maria, depois do nome de Jesus, escreva a sua própria frase sobre o mistério. Quando faltarem palavras, o botão de sugestão insere uma cláusula pronta. O que escreve fica só para este terço – ao recomeçar, ao terminar ou no dia seguinte os campos voltam a ficar vazios.",
            "nl": "Je vult zelf aan: schrijf in elk Weesgegroet na de naam Jezus je eigen zin over het mysterie. Als woorden ontbreken, zet de hintknop er een kant-en-klare invoeging in. Wat je schrijft blijft alleen voor deze rozenkrans – na opnieuw beginnen, na het einde of de volgende dag zijn de velden weer leeg.",
            "sv": "Du lägger själv till: skriv i varje Hell dig Maria efter Jesu namn din egen mening om mysteriet. När orden tryter lägger tipsknappen in ett färdigt tillägg. Det du skriver finns kvar bara under denna rosenkrans – när du börjar om, avslutar eller nästa dag är fälten tomma igen.",
            "hr": "Sam dodaješ: u svakoj Zdravoj Mariji nakon imena Isus upiši vlastitu rečenicu o otajstvu. Kad nedostaje riječi, gumb za savjet umetne gotovi dodatak. Ono što upišeš ostaje samo za ovu krunicu – kad počneš ispočetka, završiš ili sljedećeg dana polja su opet prazna.",
            "tr": "Eklemeyi sen yaparsın: her Selam Sana Meryem duasında İsa adından sonra gizemle ilgili kendi cümleni yaz. Söz bulamadığında ipucu düğmesi hazır bir ekleme koyar. Yazdıkların yalnızca bu tespih için kalır – yeniden başladığında, bitirdiğinde ya da ertesi gün alanlar yine boş olur."
        ]
        t["ui_additions_intro_1"] = [
            "pl": "O przymnożenie wiary",
            "en": "For an increase of faith",
            "la": "Pro augmento fidei",
            "de": "Um die Vermehrung des Glaubens",
            "fr": "Pour l’accroissement de la foi",
            "it": "Per l’aumento della fede",
            "es": "Por el aumento de la fe",
            "pt": "Pelo aumento da fé",
            "nl": "Om vermeerdering van het geloof",
            "sv": "Om en ökad tro",
            "hr": "Za umnoženje vjere",
            "tr": "İmanın artması için"
        ]
        t["ui_additions_intro_2"] = [
            "pl": "O utwierdzenie nadziei",
            "en": "For a steadfast hope",
            "la": "Pro confirmatione spei",
            "de": "Um die Festigung der Hoffnung",
            "fr": "Pour l’affermissement de l’espérance",
            "it": "Per la fermezza della speranza",
            "es": "Por la firmeza de la esperanza",
            "pt": "Pela firmeza da esperança",
            "nl": "Om bevestiging van de hoop",
            "sv": "Om ett fast hopp",
            "hr": "Za učvršćenje ufanja",
            "tr": "Umudun pekişmesi için"
        ]
        t["ui_additions_intro_3"] = [
            "pl": "O rozpalenie miłości",
            "en": "For a burning love",
            "la": "Pro accensione caritatis",
            "de": "Um die Entzündung der Liebe",
            "fr": "Pour l’embrasement de la charité",
            "it": "Per l’ardore della carità",
            "es": "Por el ardor de la caridad",
            "pt": "Pelo ardor da caridade",
            "nl": "Om ontsteking van de liefde",
            "sv": "Om en brinnande kärlek",
            "hr": "Za raspaljenje ljubavi",
            "tr": "Sevginin alevlenmesi için"
        ]
        t["ui_cancel"] = [
            "pl": "Anuluj", "en": "Cancel", "la": "Abroga", "de": "Abbrechen", "fr": "Annuler", "it": "Annulla",
            "es": "Cancelar", "pt": "Cancelar", "nl": "Annuleren", "sv": "Avbryt", "hr": "Odustani", "tr": "Vazgeç"
        ]
        t["ui_additions_placeholder"] = [
            "pl": "Twoje dopowiedzenie…", "en": "Your addition…", "la": "Clausula tua…", "de": "Dein Einschub…",
            "fr": "Ta clausule…", "it": "La tua clausola…", "es": "Tu cláusula…", "pt": "A sua cláusula…",
            "nl": "Jouw invoeging…", "sv": "Ditt tillägg…", "hr": "Tvoj dodatak…", "tr": "Senin eklemen…"
        ]
        t["ui_additions_hint"] = [
            "pl": "Podpowiedź", "en": "Hint", "la": "Monitio", "de": "Hinweis", "fr": "Suggestion", "it": "Suggerimento",
            "es": "Sugerencia", "pt": "Sugestão", "nl": "Hint", "sv": "Tips", "hr": "Savjet", "tr": "İpucu"
        ]
        t["ui_additions_form"] = [
            "pl": "Forma", "en": "Form", "la": "Forma", "de": "Form", "fr": "Forme", "it": "Forma", "es": "Forma",
            "pt": "Forma", "nl": "Vorm", "sv": "Form", "hr": "Oblik", "tr": "Biçim"
        ]
        t["ui_additions_form_full"] = [
            "pl": "Pełna", "en": "Full", "la": "Plena", "de": "Vollständig", "fr": "Complète", "it": "Completa",
            "es": "Completa", "pt": "Completa", "nl": "Volledig", "sv": "Fullständig", "hr": "Puni", "tr": "Tam"
        ]
        t["ui_additions_form_short"] = [
            "pl": "Skrócona", "en": "Short", "la": "Brevis", "de": "Verkürzt", "fr": "Abrégée", "it": "Breve",
            "es": "Abreviada", "pt": "Abreviada", "nl": "Verkort", "sv": "Förkortad", "hr": "Skraćeni", "tr": "Kısa"
        ]
        t["ui_additions_form_full_hint"] = [
            "pl": "Na każdym paciorku całe „Zdrowaś Maryjo” z dopowiedzeniem i „Święta Maryjo”. Tak modli się Ruch Światło-Życie i Domowy Kościół – we wspólnocie prowadzący mówi pierwszą część, dopowiedzenie wszyscy razem, a „Święta Maryjo” reszta.",
            "en": "On every bead the whole Hail Mary with the addition and “Holy Mary”. This is how the Light-Life Movement and the Domestic Church pray – in a group the leader says the first part, everyone says the addition together and the others answer “Holy Mary”.",
            "la": "In omni grano totum Ave Maria cum clausula et „Sancta Maria”. Sic orat Motus Lux-Vita et Ecclesia Domestica – in communitate dux primam partem dicit, clausulam omnes simul, ceteri „Sancta Maria” respondent.",
            "de": "Auf jeder Perle das ganze Ave Maria mit dem Einschub und „Heilige Maria“. So beten die Bewegung Licht-Leben und die Hauskirche – in der Gruppe spricht der Vorbeter den ersten Teil, den Einschub alle gemeinsam, und die anderen antworten „Heilige Maria“.",
            "fr": "Sur chaque grain, tout le Je vous salue Marie avec la clausule et « Sainte Marie ». C’est ainsi que prient le Mouvement Lumière-Vie et l’Église domestique – en groupe, celui qui conduit dit la première partie, tous disent ensemble la clausule et les autres répondent « Sainte Marie ».",
            "it": "Su ogni grano l’intera Ave Maria con la clausola e «Santa Maria». Così pregano il Movimento Luce-Vita e la Chiesa Domestica – in gruppo chi guida dice la prima parte, la clausola tutti insieme e gli altri rispondono «Santa Maria».",
            "es": "En cada cuenta, el Avemaría entero con la cláusula y «Santa María». Así rezan el Movimiento Luz-Vida y la Iglesia Doméstica – en grupo quien guía dice la primera parte, la cláusula todos juntos y los demás responden «Santa María».",
            "pt": "Em cada conta, a Ave-Maria inteira com a cláusula e «Santa Maria». Assim rezam o Movimento Luz-Vida e a Igreja Doméstica – em grupo quem conduz diz a primeira parte, a cláusula todos juntos e os outros respondem «Santa Maria».",
            "nl": "Op elke kraal het hele Weesgegroet met de invoeging en ‘Heilige Maria’. Zo bidden de Beweging Licht-Leven en de Huiskerk – in een groep zegt de voorganger het eerste deel, de invoeging iedereen samen en de anderen antwoorden ‘Heilige Maria’.",
            "sv": "På varje pärla hela Hell dig Maria med tillägget och ”Heliga Maria”. Så ber rörelsen Ljus-Liv och Hemmets kyrka – i en grupp säger ledaren första delen, tillägget alla tillsammans och de andra svarar ”Heliga Maria”.",
            "hr": "Na svakom zrnu cijela Zdravo Marijo s dodatkom i „Sveta Marijo”. Tako moli Pokret Svjetlo-Život i Kućna Crkva – u zajednici predvoditelj govori prvi dio, dodatak svi zajedno, a ostali odgovaraju „Sveta Marijo”.",
            "tr": "Her tanede eklemesiyle birlikte bütün Selam Sana Meryem ve “Aziz Meryem”. Işık-Yaşam Hareketi ve Ev Kilisesi böyle dua eder – toplulukta yöneten ilk kısmı söyler, eklemeyi herkes birlikte söyler, diğerleri “Aziz Meryem” diye karşılık verir."
        ]
        t["ui_additions_form_short_hint"] = [
            "pl": "Przy paciorkach 1–9 tylko pierwsza część z dopowiedzeniem, „Święta Maryjo” dopiero przy 10. paciorku. Ks. Franciszek Blachnicki dopuszczał tę formę w dużych grupach, gdy brakuje czasu.",
            "en": "On beads 1–9 only the first part with the addition, “Holy Mary” only on the 10th bead. Fr. Franciszek Blachnicki allowed this form in large groups when time is short.",
            "la": "In granis 1–9 tantum prima pars cum clausula, „Sancta Maria” demum in decimo grano. P. Franciscus Blachnicki hanc formam in magnis coetibus admisit, cum tempus deest.",
            "de": "Auf den Perlen 1–9 nur der erste Teil mit dem Einschub, „Heilige Maria“ erst auf der 10. Perle. P. Franciszek Blachnicki ließ diese Form in großen Gruppen zu, wenn die Zeit knapp ist.",
            "fr": "Sur les grains 1 à 9, seulement la première partie avec la clausule, « Sainte Marie » au 10e grain seulement. Le P. Franciszek Blachnicki admettait cette forme dans les grands groupes, quand le temps manque.",
            "it": "Sui grani 1–9 solo la prima parte con la clausola, «Santa Maria» solo al 10° grano. Don Franciszek Blachnicki ammetteva questa forma nei grandi gruppi, quando manca il tempo.",
            "es": "En las cuentas 1–9 solo la primera parte con la cláusula, «Santa María» solo en la 10.ª cuenta. El P. Franciszek Blachnicki admitía esta forma en grupos grandes, cuando falta tiempo.",
            "pt": "Nas contas 1–9 só a primeira parte com a cláusula, «Santa Maria» só na 10.ª conta. O Pe. Franciszek Blachnicki admitia esta forma em grupos grandes, quando falta tempo.",
            "nl": "Op de kralen 1–9 alleen het eerste deel met de invoeging, ‘Heilige Maria’ pas op de 10e kraal. P. Franciszek Blachnicki stond deze vorm toe in grote groepen, als er weinig tijd is.",
            "sv": "På pärlorna 1–9 bara första delen med tillägget, ”Heliga Maria” först på den 10:e pärlan. P. Franciszek Blachnicki tillät denna form i stora grupper när tiden är knapp.",
            "hr": "Na zrnima 1–9 samo prvi dio s dodatkom, „Sveta Marijo” tek na 10. zrnu. Vlč. Franciszek Blachnicki dopuštao je ovaj oblik u velikim skupinama kad nedostaje vremena.",
            "tr": "1–9. tanelerde yalnızca eklemeli ilk kısım, “Aziz Meryem” ancak 10. tanede. Peder Franciszek Blachnicki bu biçime zaman kısıtlı olduğunda büyük gruplarda izin verirdi."
        ]
        t["guide_additions_t"] = [
            "pl": "Różaniec z dopowiedzeniami", "en": "Rosary with additions", "la": "Rosarium cum clausulis",
            "de": "Rosenkranz mit Einschüben", "fr": "Chapelet médité", "it": "Rosario con le clausole",
            "es": "Rosario con cláusulas", "pt": "Terço com cláusulas", "nl": "Rozenkrans met invoegingen",
            "sv": "Rosenkrans med tillägg", "hr": "Krunica s dodacima", "tr": "Eklemeli tespih"
        ]
        t["guide_additions_b"] = [
            "pl": "Ten sam różaniec, ale w każdym „Zdrowaś Maryjo” po imieniu Jezus dodaje się krótkie zdanie o tajemnicy – na osobnej karcie. Tryb „Z asystą” losuje dla każdej dziesiątki jeden z zestawów gotowych dopowiedzeń, tryb „Własne” pozwala wpisać własne – zostają do końca tego różańca. Trzy pierwsze „Zdrowaś Maryjo” są o wiarę, nadzieję i miłość. Forma pełna to całe „Zdrowaś Maryjo” na każdym paciorku, skrócona – „Święta Maryjo” tylko przy 10. paciorku. Liczy się jak zwykły różaniec w historii i osiągnięciach.",
            "en": "The same rosary, but in every Hail Mary a short phrase about the mystery is added after the name of Jesus – on a card of its own. “Assisted” draws one of the sets of ready additions for each decade, “My own” lets you write your own – they stay until the end of this rosary. The first three Hail Marys are for faith, hope and love. The full form is the whole Hail Mary on every bead, the short form says “Holy Mary” only on the 10th bead. It counts as a regular rosary in the history and achievements.",
            "la": "Idem rosarium, sed in omni Ave Maria post nomen Iesu brevis clausula de mysterio additur – in tabella propria. Modus „Cum auxilio” pro omni decade unam ex seriebus clausularum paratarum sorte eligit, modus „Propriae” tuas scribere sinit – usque ad finem huius rosarii manent. Tria prima Ave Maria sunt pro fide, spe et caritate. Forma plena est totum Ave Maria in omni grano, brevis „Sancta Maria” tantum in decimo grano. In historia et praemiis ut rosarium commune numeratur.",
            "de": "Derselbe Rosenkranz, aber in jedem Ave Maria wird nach dem Namen Jesus ein kurzer Satz zum Geheimnis eingefügt – auf einer eigenen Karte. „Assistiert“ lost für jedes Gesätz einen der Sätze vorgegebener Einschübe aus, „Eigene“ lässt dich eigene schreiben – sie bleiben bis zum Ende dieses Rosenkranzes. Die ersten drei Ave Maria sind um Glauben, Hoffnung und Liebe. Die vollständige Form ist das ganze Ave Maria auf jeder Perle, die verkürzte betet „Heilige Maria“ nur auf der 10. Perle. Er zählt im Verlauf und bei den Erfolgen wie ein gewöhnlicher Rosenkranz.",
            "fr": "Le même chapelet, mais dans chaque Je vous salue Marie on ajoute après le nom de Jésus une courte phrase sur le mystère – sur une carte à part. « Assistée » tire au sort pour chaque dizaine un des ensembles de clausules proposées, « Personnelles » te permet d’écrire les tiennes – elles restent jusqu’à la fin de ce chapelet. Les trois premiers Je vous salue Marie sont pour la foi, l’espérance et la charité. La forme complète, c’est tout le Je vous salue Marie sur chaque grain, la forme abrégée ne dit « Sainte Marie » qu’au 10e grain. Il compte comme un chapelet ordinaire dans l’historique et les succès.",
            "it": "Lo stesso rosario, ma in ogni Ave Maria dopo il nome di Gesù si aggiunge una breve frase sul mistero – su una scheda a parte. «Assistita» estrae per ogni decina uno dei gruppi di clausole pronte, «Mie» ti permette di scrivere le tue – restano fino alla fine di questo rosario. Le prime tre Ave Maria sono per la fede, la speranza e la carità. La forma completa è l’intera Ave Maria su ogni grano, quella breve dice «Santa Maria» solo al 10° grano. Conta come un rosario normale nella cronologia e nei traguardi.",
            "es": "El mismo rosario, pero en cada Avemaría se añade después del nombre de Jesús una frase breve sobre el misterio – en una tarjeta aparte. «Asistida» sortea para cada decena uno de los conjuntos de cláusulas preparadas, «Propias» te deja escribir las tuyas – se mantienen hasta el final de este rosario. Las tres primeras Avemarías son por la fe, la esperanza y la caridad. La forma completa es el Avemaría entero en cada cuenta, la abreviada dice «Santa María» solo en la 10.ª cuenta. Cuenta como un rosario normal en el historial y los logros.",
            "pt": "O mesmo terço, mas em cada Ave-Maria acrescenta-se depois do nome de Jesus uma frase curta sobre o mistério – num cartão à parte. «Assistida» sorteia para cada dezena um dos conjuntos de cláusulas prontas, «Minhas» permite escrever as suas – mantêm-se até ao fim deste terço. As três primeiras Ave-Marias são pela fé, pela esperança e pela caridade. A forma completa é a Ave-Maria inteira em cada conta, a abreviada diz «Santa Maria» só na 10.ª conta. Conta como um terço comum no histórico e nas conquistas.",
            "nl": "Dezelfde rozenkrans, maar in elk Weesgegroet wordt na de naam Jezus een korte zin over het mysterie ingevoegd – op een eigen kaart. ‘Begeleid’ loot voor elk tientje een van de reeksen kant-en-klare invoegingen, ‘Eigen’ laat je je eigen schrijven – ze blijven tot het einde van deze rozenkrans. De eerste drie Weesgegroeten zijn om geloof, hoop en liefde. De volledige vorm is het hele Weesgegroet op elke kraal, de verkorte zegt ‘Heilige Maria’ alleen op de 10e kraal. Hij telt als een gewone rozenkrans in de geschiedenis en de prestaties.",
            "sv": "Samma rosenkrans, men i varje Hell dig Maria läggs efter Jesu namn en kort mening om mysteriet till – på ett eget kort. ”Assisterad” lottar för varje dekad en av serierna med färdiga tillägg, ”Egna” låter dig skriva dina egna – de finns kvar till slutet av denna rosenkrans. De tre första Hell dig Maria är om tro, hopp och kärlek. Den fullständiga formen är hela Hell dig Maria på varje pärla, den förkortade säger ”Heliga Maria” bara på den 10:e pärlan. Den räknas som en vanlig rosenkrans i historiken och prestationerna.",
            "hr": "Ista krunica, ali u svakoj Zdravoj Mariji nakon imena Isus dodaje se kratka rečenica o otajstvu – na zasebnoj kartici. „Uz asistenciju” za svaku deseticu izvlači jedan od nizova gotovih dodataka, „Vlastiti” ti omogućuje da upišeš svoje – ostaju do kraja ove krunice. Prve tri Zdravo Marijo su za vjeru, ufanje i ljubav. Puni oblik je cijela Zdravo Marijo na svakom zrnu, skraćeni govori „Sveta Marijo” samo na 10. zrnu. Računa se kao obična krunica u povijesti i postignućima.",
            "tr": "Aynı tespih, ama her Selam Sana Meryem duasında İsa adından sonra gizemle ilgili kısa bir cümle eklenir – ayrı bir kartta. “Yardımlı” her onlu için hazır ekleme dizilerinden birini kurayla seçer, “Kendi” kendi eklemelerini yazmana izin verir – bu tespihin sonuna dek kalır. İlk üç Selam Sana Meryem iman, umut ve sevgi içindir. Tam biçim her tanede bütün Selam Sana Meryem’dir, kısa biçim “Aziz Meryem”i yalnızca 10. tanede söyler. Geçmişte ve başarılarda normal bir tespih gibi sayılır."
        ]

        t["ui_accessibility"] = [
            "pl": "Ułatwienia dostępu",
            "en": "Accessibility",
            "la": "Accessibilitas",
            "de": "Bedienungshilfen",
            "fr": "Accessibilité",
            "it": "Accessibilità",
            "es": "Accesibilidad",
            "pt": "Acessibilidade",
            "nl": "Toegankelijkheid",
            "sv": "Hjälpmedel",
            "hr": "Pristupačnost",
            "tr": "Erişilebilirlik"
        ]
        t["ui_prayer_text_size"] = [
            "pl": "Wielkość tekstu modlitw",
            "en": "Prayer text size",
            "la": "Magnitudo textus orationum",
            "de": "Textgröße der Gebete",
            "fr": "Taille du texte des prières",
            "it": "Dimensione del testo delle preghiere",
            "es": "Tamaño del texto de las oraciones",
            "pt": "Tamanho do texto das orações",
            "nl": "Tekstgrootte van de gebeden",
            "sv": "Textstorlek för bönerna",
            "hr": "Veličina teksta molitava",
            "tr": "Dua metni boyutu"
        ]
        t["ui_reading_mode"] = [
            "pl": "Tryb czytania (wysoki kontrast)",
            "en": "Reading mode (high contrast)",
            "la": "Modus legendi (magnus contrarius)",
            "de": "Lesemodus (hoher Kontrast)",
            "fr": "Mode lecture (contraste élevé)",
            "it": "Modalità lettura (alto contrasto)",
            "es": "Modo lectura (alto contraste)",
            "pt": "Modo leitura (alto contraste)",
            "nl": "Leesmodus (hoog contrast)",
            "sv": "Läsläge (hög kontrast)",
            "hr": "Način čitanja (visoki kontrast)",
            "tr": "Okuma modu (yüksek kontrast)"
        ]
        t["ui_bold_prayers"] = [
            "pl": "Pogrubiony tekst modlitw",
            "en": "Bold prayer text",
            "la": "Textus orationum crassus",
            "de": "Gebete in Fettschrift",
            "fr": "Prières en gras",
            "it": "Preghiere in grassetto",
            "es": "Oraciones en negrita",
            "pt": "Orações em negrito",
            "nl": "Gebeden vetgedrukt",
            "sv": "Böner i fetstil",
            "hr": "Podebljani tekst molitava",
            "tr": "Kalın dua metni"
        ]
        t["ui_tap_to_advance"] = [
            "pl": "Stuknij tekst, aby przejść dalej",
            "en": "Tap the text to go on",
            "la": "Textum tange ut pergas",
            "de": "Auf den Text tippen, um weiterzugehen",
            "fr": "Toucher le texte pour avancer",
            "it": "Tocca il testo per andare avanti",
            "es": "Toca el texto para avanzar",
            "pt": "Toque no texto para avançar",
            "nl": "Tik op de tekst om verder te gaan",
            "sv": "Tryck på texten för att gå vidare",
            "hr": "Dodirni tekst za dalje",
            "tr": "İlerlemek için metne dokun"
        ]
        t["ui_speech_rate"] = [
            "pl": "Tempo czytania na głos",
            "en": "Reading aloud speed",
            "la": "Celeritas lectionis",
            "de": "Vorlesetempo",
            "fr": "Vitesse de lecture à voix haute",
            "it": "Velocità di lettura ad alta voce",
            "es": "Velocidad de lectura en voz alta",
            "pt": "Velocidade da leitura em voz alta",
            "nl": "Voorleessnelheid",
            "sv": "Uppläsningstempo",
            "hr": "Brzina čitanja naglas",
            "tr": "Sesli okuma hızı"
        ]
        t["ui_auto_read"] = [
            "pl": "Czytaj od razu po otwarciu modlitwy",
            "en": "Read aloud as soon as a prayer opens",
            "la": "Statim lege cum oratio aperitur",
            "de": "Sofort vorlesen, wenn ein Gebet geöffnet wird",
            "fr": "Lire dès l’ouverture d’une prière",
            "it": "Leggi subito quando si apre una preghiera",
            "es": "Leer en cuanto se abre una oración",
            "pt": "Ler assim que uma oração abrir",
            "nl": "Meteen voorlezen als een gebed opent",
            "sv": "Läs upp direkt när en bön öppnas",
            "hr": "Čitaj odmah kad se molitva otvori",
            "tr": "Dua açılınca hemen sesli oku"
        ]
        t["ui_simple_home"] = [
            "pl": "Uproszczony ekran główny",
            "en": "Simplified home screen",
            "la": "Pagina principalis simplex",
            "de": "Vereinfachter Startbildschirm",
            "fr": "Écran d’accueil simplifié",
            "it": "Schermata principale semplificata",
            "es": "Pantalla de inicio simplificada",
            "pt": "Tela inicial simplificada",
            "nl": "Vereenvoudigd beginscherm",
            "sv": "Förenklad startskärm",
            "hr": "Pojednostavljeni početni zaslon",
            "tr": "Sadeleştirilmiş ana ekran"
        ]
        t["ui_accessibility_hint"] = [
            "pl": "Tryb czytania pokazuje modlitwę na jednolitym tle, bez ruchu i szkła. Aplikacja korzysta też z ustawień iPhone’a: Większy tekst, VoiceOver (podwójne stuknięcie dwoma palcami przechodzi dalej), Ogranicz ruch i Zwiększ kontrast.",
            "en": "Reading mode shows the prayer on a plain background, without motion or glass. The app also follows your iPhone’s settings: Larger Text, VoiceOver (a two-finger double tap goes on), Reduce Motion and Increase Contrast.",
            "la": "Modus legendi orationem in fundo simplici sine motu et vitro ostendit. Applicatio etiam optiones iPhone sequitur: Larger Text, VoiceOver (duplex tactus duobus digitis pergit), Reduce Motion et Increase Contrast.",
            "de": "Der Lesemodus zeigt das Gebet auf einfarbigem Hintergrund, ohne Bewegung und Glas. Die App folgt auch den iPhone-Einstellungen: Größerer Text, VoiceOver (zweimal mit zwei Fingern tippen geht weiter), Bewegung reduzieren und Kontrast erhöhen.",
            "fr": "Le mode lecture affiche la prière sur un fond uni, sans mouvement ni verre. L’app suit aussi les réglages de l’iPhone : Texte plus grand, VoiceOver (un double toucher à deux doigts fait avancer), Réduire les animations et Augmenter le contraste.",
            "it": "La modalità lettura mostra la preghiera su uno sfondo uniforme, senza movimento né vetro. L’app segue anche le impostazioni dell’iPhone: Testo più grande, VoiceOver (un doppio tocco con due dita va avanti), Riduci movimento e Aumenta contrasto.",
            "es": "El modo lectura muestra la oración sobre un fondo liso, sin movimiento ni cristal. La app también sigue los ajustes del iPhone: Texto más grande, VoiceOver (un doble toque con dos dedos avanza), Reducir movimiento y Aumentar contraste.",
            "pt": "O modo leitura mostra a oração num fundo liso, sem movimento nem vidro. O app também segue os ajustes do iPhone: Texto Maior, VoiceOver (um toque duplo com dois dedos avança), Reduzir Movimento e Aumentar Contraste.",
            "nl": "De leesmodus toont het gebed op een effen achtergrond, zonder beweging en glas. De app volgt ook de instellingen van je iPhone: Grotere tekst, VoiceOver (twee keer tikken met twee vingers gaat verder), Verminder beweging en Verhoog contrast.",
            "sv": "Läsläget visar bönen på en enfärgad bakgrund, utan rörelse och glas. Appen följer också iPhones inställningar: Större text, VoiceOver (dubbeltryck med två fingrar går vidare), Minska rörelse och Öka kontrast.",
            "hr": "Način čitanja prikazuje molitvu na jednobojnoj pozadini, bez pokreta i stakla. Aplikacija prati i postavke iPhonea: Veći tekst, VoiceOver (dvostruki dodir s dva prsta ide dalje), Smanji pokrete i Povećaj kontrast.",
            "tr": "Okuma modu duayı hareket ve cam olmadan düz bir arka planda gösterir. Uygulama iPhone ayarlarını da izler: Daha Büyük Metin, VoiceOver (iki parmakla çift dokunma ilerletir), Hareketi Azalt ve Kontrastı Artır."
        ]
        t["guide_accessibility_t"] = [
            "pl": "Ułatwienia dostępu",
            "en": "Accessibility",
            "la": "Accessibilitas",
            "de": "Bedienungshilfen",
            "fr": "Accessibilité",
            "it": "Accessibilità",
            "es": "Accesibilidad",
            "pt": "Acessibilidade",
            "nl": "Toegankelijkheid",
            "sv": "Hjälpmedel",
            "hr": "Pristupačnost",
            "tr": "Erişilebilirlik"
        ]
        t["guide_accessibility_b"] = [
            "pl": "W ustawieniach, w sekcji „Ułatwienia dostępu”, powiększysz sam tekst modlitw (suwak z podglądem), włączysz tryb czytania z wysokim kontrastem i pogrubiony tekst. Możesz też przechodzić dalej stuknięciem w tekst modlitwy zamiast w przycisk, ustawić tempo czytania na głos i sprawić, by modlitwa była czytana od razu po otwarciu – wtedy można się modlić bez patrzenia. Przy każdym kroku telefon delikatnie wibruje, a mocniej na początku nowej dziesiątki. Aplikacja działa z VoiceOver (podwójne stuknięcie dwoma palcami przechodzi do następnej modlitwy) i korzysta z ustawień Większy tekst, Ogranicz ruch i Zwiększ kontrast. Zegarek pokazuje modlitwy w tej samej wielkości i grubości.",
            "en": "In settings, under “Accessibility”, you can enlarge just the prayer text (a slider with a preview) and turn on a high-contrast reading mode and bold text. You can also go on by tapping the prayer text instead of the button, set the reading aloud speed and have a prayer read as soon as it opens – so you can pray without looking. The phone taps gently at each step and more strongly at the start of a new decade. The app works with VoiceOver (a two-finger double tap goes to the next prayer) and follows Larger Text, Reduce Motion and Increase Contrast. The watch shows the prayers in the same size and weight.",
            "la": "In optionibus, sub „Accessibilitas”, solum textum orationum augere potes (cum exemplo), modum legendi cum magno contrario et textum crassum accendere. Etiam textum orationis tangendo pergere potes, celeritatem lectionis statuere et orationem statim legi cum aperitur – sic sine aspectu orare potes. Telephonum ad singulos gradus leniter vibrat, fortius in initio novae decadis. Applicatio cum VoiceOver operatur et optiones Larger Text, Reduce Motion, Increase Contrast sequitur. Horologium orationes eadem magnitudine ostendit.",
            "de": "In den Einstellungen unter „Bedienungshilfen“ vergrößerst du nur den Gebetstext (Schieberegler mit Vorschau) und schaltest einen Lesemodus mit hohem Kontrast und Fettschrift ein. Du kannst auch durch Tippen auf den Gebetstext statt auf die Taste weitergehen, das Vorlesetempo einstellen und ein Gebet sofort beim Öffnen vorlesen lassen – so kannst du beten, ohne hinzusehen. Das Telefon tippt bei jedem Schritt sanft und am Anfang eines neuen Gesätzes stärker. Die App funktioniert mit VoiceOver (zweimal mit zwei Fingern tippen geht zum nächsten Gebet) und folgt Größerer Text, Bewegung reduzieren und Kontrast erhöhen. Die Uhr zeigt die Gebete in derselben Größe und Stärke.",
            "fr": "Dans les réglages, sous « Accessibilité », tu peux agrandir seulement le texte des prières (curseur avec aperçu) et activer un mode lecture à contraste élevé et le texte en gras. Tu peux aussi avancer en touchant le texte de la prière plutôt que le bouton, régler la vitesse de lecture à voix haute et faire lire une prière dès son ouverture – pour prier sans regarder. Le téléphone tapote doucement à chaque étape et plus fort au début d’une nouvelle dizaine. L’app fonctionne avec VoiceOver (un double toucher à deux doigts passe à la prière suivante) et suit Texte plus grand, Réduire les animations et Augmenter le contraste. La montre affiche les prières dans la même taille et la même graisse.",
            "it": "Nelle impostazioni, in «Accessibilità», puoi ingrandire solo il testo delle preghiere (cursore con anteprima) e attivare una modalità lettura ad alto contrasto e il grassetto. Puoi anche andare avanti toccando il testo della preghiera invece del pulsante, impostare la velocità della lettura ad alta voce e far leggere una preghiera appena si apre – così puoi pregare senza guardare. Il telefono vibra leggermente a ogni passo e più forte all’inizio di una nuova decina. L’app funziona con VoiceOver (un doppio tocco con due dita passa alla preghiera successiva) e segue Testo più grande, Riduci movimento e Aumenta contrasto. L’orologio mostra le preghiere nella stessa dimensione e nello stesso spessore.",
            "es": "En los ajustes, en «Accesibilidad», puedes agrandar solo el texto de las oraciones (control deslizante con vista previa) y activar un modo lectura de alto contraste y el texto en negrita. También puedes avanzar tocando el texto de la oración en lugar del botón, ajustar la velocidad de lectura en voz alta y hacer que una oración se lea en cuanto se abre, para rezar sin mirar. El teléfono vibra suavemente en cada paso y más fuerte al empezar una nueva decena. La app funciona con VoiceOver (un doble toque con dos dedos pasa a la siguiente oración) y sigue Texto más grande, Reducir movimiento y Aumentar contraste. El reloj muestra las oraciones con el mismo tamaño y grosor.",
            "pt": "Nos ajustes, em «Acessibilidade», você pode aumentar só o texto das orações (controle deslizante com pré-visualização) e ativar um modo leitura de alto contraste e o texto em negrito. Também pode avançar tocando no texto da oração em vez do botão, ajustar a velocidade da leitura em voz alta e fazer uma oração ser lida assim que abrir – para rezar sem olhar. O telefone vibra levemente a cada passo e mais forte no início de uma nova dezena. O app funciona com VoiceOver (um toque duplo com dois dedos passa para a oração seguinte) e segue Texto Maior, Reduzir Movimento e Aumentar Contraste. O relógio mostra as orações no mesmo tamanho e espessura.",
            "nl": "In de instellingen, onder ‘Toegankelijkheid’, vergroot je alleen de gebedstekst (schuifknop met voorbeeld) en zet je een leesmodus met hoog contrast en vetgedrukte tekst aan. Je kunt ook verder gaan door op de gebedstekst te tikken in plaats van op de knop, de voorleessnelheid instellen en een gebed meteen laten voorlezen als het opent – zo kun je bidden zonder te kijken. De telefoon tikt zacht bij elke stap en sterker aan het begin van een nieuw tientje. De app werkt met VoiceOver (twee keer tikken met twee vingers gaat naar het volgende gebed) en volgt Grotere tekst, Verminder beweging en Verhoog contrast. Het horloge toont de gebeden in dezelfde grootte en dikte.",
            "sv": "I inställningarna, under ”Hjälpmedel”, kan du förstora bara bönetexten (reglage med förhandsvisning) och slå på ett läsläge med hög kontrast och fetstil. Du kan också gå vidare genom att trycka på bönetexten i stället för på knappen, ställa in uppläsningstempot och låta en bön läsas upp direkt när den öppnas – så kan du be utan att titta. Telefonen knackar lätt vid varje steg och kraftigare i början av en ny dekad. Appen fungerar med VoiceOver (dubbeltryck med två fingrar går till nästa bön) och följer Större text, Minska rörelse och Öka kontrast. Klockan visar bönerna i samma storlek och tjocklek.",
            "hr": "U postavkama, pod „Pristupačnost”, možeš povećati samo tekst molitava (klizač s pregledom) i uključiti način čitanja s visokim kontrastom i podebljani tekst. Možeš i ići dalje dodirom teksta molitve umjesto gumba, podesiti brzinu čitanja naglas i dati da se molitva čita čim se otvori – tako možeš moliti bez gledanja. Telefon lagano vibrira na svakom koraku i jače na početku nove desetice. Aplikacija radi s VoiceOverom (dvostruki dodir s dva prsta ide na sljedeću molitvu) i prati Veći tekst, Smanji pokrete i Povećaj kontrast. Sat prikazuje molitve iste veličine i debljine.",
            "tr": "Ayarlarda “Erişilebilirlik” bölümünde yalnızca dua metnini büyütebilir (önizlemeli kaydırıcı), yüksek kontrastlı okuma modunu ve kalın metni açabilirsin. Düğme yerine dua metnine dokunarak ilerleyebilir, sesli okuma hızını ayarlayabilir ve dua açılır açılmaz sesli okunmasını sağlayabilirsin – böylece bakmadan dua edebilirsin. Telefon her adımda hafifçe, yeni bir onluğun başında daha güçlü titrer. Uygulama VoiceOver ile çalışır (iki parmakla çift dokunma sonraki duaya geçer) ve Daha Büyük Metin, Hareketi Azalt ve Kontrastı Artır ayarlarını izler. Saat duaları aynı boyut ve kalınlıkta gösterir."
        ]
        t["lit_easterMonday"] = [
            "pl": "Poniedziałek Wielkanocny",
            "en": "Easter Monday",
            "la": "Feria II infra octavam Paschae",
            "de": "Ostermontag",
            "fr": "Lundi de Pâques",
            "it": "Lunedì dell’Angelo",
            "es": "Lunes de Pascua",
            "pt": "Segunda-feira de Páscoa",
            "nl": "Tweede Paasdag",
            "sv": "Annandag påsk",
            "hr": "Uskrsni ponedjeljak",
            "tr": "Paskalya Pazartesi"
        ]
        t["lit_stStephen"] = [
            "pl": "Świętego Szczepana – drugi dzień Bożego Narodzenia",
            "en": "Saint Stephen, the first martyr",
            "la": "Sancti Stephani, protomartyris",
            "de": "Heiliger Stephanus – Zweiter Weihnachtstag",
            "fr": "Saint Étienne, premier martyr",
            "it": "Santo Stefano, primo martire",
            "es": "San Esteban, protomártir",
            "pt": "Santo Estêvão, primeiro mártir",
            "nl": "Heilige Stefanus – Tweede Kerstdag",
            "sv": "Den helige Stefanos – Annandag jul",
            "hr": "Sveti Stjepan, prvomučenik",
            "tr": "Aziz İstefanos, ilk şehit"
        ]
        t["lit_stAdalbert"] = [
            "pl": "Świętego Wojciecha, patrona Polski",
            "en": "Saint Adalbert, patron of Poland",
            "la": "Sancti Adalberti, patroni Poloniae",
            "de": "Heiliger Adalbert, Patron Polens",
            "fr": "Saint Adalbert, patron de la Pologne",
            "it": "Sant’Adalberto, patrono della Polonia",
            "es": "San Adalberto, patrono de Polonia",
            "pt": "Santo Adalberto, padroeiro da Polônia",
            "nl": "Heilige Adalbert, patroon van Polen",
            "sv": "Den helige Adalbert, Polens skyddshelgon",
            "hr": "Sveti Vojtjeh, zaštitnik Poljske",
            "tr": "Aziz Adalbert, Polonya’nın koruyucusu"
        ]
        t["lit_ourLadyQueenOfPoland"] = [
            "pl": "Najświętszej Maryi Panny, Królowej Polski",
            "en": "Our Lady, Queen of Poland",
            "la": "Beatae Mariae Virginis, Reginae Poloniae",
            "de": "Maria, Königin Polens",
            "fr": "Notre-Dame, Reine de la Pologne",
            "it": "Beata Vergine Maria, Regina della Polonia",
            "es": "Nuestra Señora, Reina de Polonia",
            "pt": "Nossa Senhora, Rainha da Polônia",
            "nl": "Onze-Lieve-Vrouw, Koningin van Polen",
            "sv": "Jungfru Maria, Polens drottning",
            "hr": "Blažena Djevica Marija, Kraljica Poljske",
            "tr": "Polonya Kraliçesi Meryem Ana"
        ]
        t["lit_stStanislaus"] = [
            "pl": "Świętego Stanisława, patrona Polski",
            "en": "Saint Stanislaus, patron of Poland",
            "la": "Sancti Stanislai, patroni Poloniae",
            "de": "Heiliger Stanislaus, Patron Polens",
            "fr": "Saint Stanislas, patron de la Pologne",
            "it": "San Stanislao, patrono della Polonia",
            "es": "San Estanislao, patrono de Polonia",
            "pt": "Santo Estanislau, padroeiro da Polônia",
            "nl": "Heilige Stanislaus, patroon van Polen",
            "sv": "Den helige Stanislaus, Polens skyddshelgon",
            "hr": "Sveti Stanislav, zaštitnik Poljske",
            "tr": "Aziz Stanislaus, Polonya’nın koruyucusu"
        ]
        t["lit_ourLadyOfCzestochowa"] = [
            "pl": "Najświętszej Maryi Panny Częstochowskiej",
            "en": "Our Lady of Częstochowa",
            "la": "Beatae Mariae Virginis Claromontanae",
            "de": "Unsere Liebe Frau von Tschenstochau",
            "fr": "Notre-Dame de Częstochowa",
            "it": "Madonna di Częstochowa",
            "es": "Nuestra Señora de Częstochowa",
            "pt": "Nossa Senhora de Częstochowa",
            "nl": "Onze-Lieve-Vrouw van Częstochowa",
            "sv": "Jungfru Maria av Częstochowa",
            "hr": "Gospa Čenstohovska",
            "tr": "Częstochowa Meryem Ana"
        ]
        t["ui_no_voice_latin_title"] = [
            "pl": "Czytanie po łacinie niedostępne",
            "en": "Reading aloud is not available in Latin",
            "la": "Lectio Latina non praesto est",
            "de": "Vorlesen auf Latein nicht verfügbar",
            "fr": "Lecture en latin indisponible",
            "it": "Lettura in latino non disponibile",
            "es": "Lectura en latín no disponible",
            "pt": "Leitura em latim indisponível",
            "nl": "Voorlezen in het Latijn niet beschikbaar",
            "sv": "Uppläsning på latin är inte tillgänglig",
            "hr": "Čitanje na latinskom nije dostupno",
            "tr": "Latince sesli okuma yok"
        ]
        t["ui_no_voice_latin_message"] = [
            "pl": "iPhone nie ma głosu łacińskiego, więc modlitw po łacinie nie da się czytać na głos. Aby słuchać modlitwy, wybierz inny język modlitw na ekranie głównym albo w ustawieniach.",
            "en": "iPhone has no Latin voice, so prayers in Latin cannot be read aloud. To listen to a prayer, choose another prayer language on the home screen or in settings.",
            "la": "iPhone vocem Latinam non habet, itaque orationes Latinae voce legi non possunt. Ut orationem audias, aliam linguam orationum in pagina principali vel in optionibus elige.",
            "de": "Das iPhone hat keine lateinische Stimme, daher können Gebete auf Latein nicht vorgelesen werden. Um ein Gebet zu hören, wähle auf dem Startbildschirm oder in den Einstellungen eine andere Gebetssprache.",
            "fr": "L’iPhone n’a pas de voix latine : les prières en latin ne peuvent pas être lues à voix haute. Pour écouter une prière, choisis une autre langue de prière sur l’écran d’accueil ou dans les réglages.",
            "it": "L’iPhone non ha una voce latina, quindi le preghiere in latino non possono essere lette ad alta voce. Per ascoltare una preghiera, scegli un’altra lingua delle preghiere nella schermata principale o nelle impostazioni.",
            "es": "El iPhone no tiene voz en latín, así que las oraciones en latín no se pueden leer en voz alta. Para escuchar una oración, elige otro idioma de oración en la pantalla de inicio o en los ajustes.",
            "pt": "O iPhone não tem voz em latim, por isso as orações em latim não podem ser lidas em voz alta. Para ouvir uma oração, escolha outro idioma de oração na tela inicial ou nos ajustes.",
            "nl": "De iPhone heeft geen Latijnse stem, dus gebeden in het Latijn kunnen niet worden voorgelezen. Kies op het beginscherm of in de instellingen een andere gebedstaal om een gebed te beluisteren.",
            "sv": "iPhone har ingen latinsk röst, så böner på latin kan inte läsas upp. Välj ett annat bönespråk på startskärmen eller i inställningarna för att lyssna på en bön.",
            "hr": "iPhone nema latinski glas pa se molitve na latinskom ne mogu čitati naglas. Za slušanje molitve odaberi drugi jezik molitava na početnom zaslonu ili u postavkama.",
            "tr": "iPhone’da Latince ses yok, bu yüzden Latince dualar sesli okunamaz. Bir duayı dinlemek için ana ekrandan ya da ayarlardan başka bir dua dili seç."
        ]
        t["ui_prayers"] = [
            "pl": "Modlitwy",
            "en": "Prayers",
            "la": "Orationes",
            "de": "Gebete",
            "fr": "Prières",
            "it": "Preghiere",
            "es": "Oraciones",
            "pt": "Orações",
            "nl": "Gebeden",
            "sv": "Böner",
            "hr": "Molitve",
            "tr": "Dualar"
        ]
        t["ui_prayers_hint"] = [
            "pl": "Wybierz modlitwę na dziś",
            "en": "Choose a prayer for today",
            "la": "Elige orationem hodiernam",
            "de": "Wähle ein Gebet für heute",
            "fr": "Choisis une prière pour aujourd’hui",
            "it": "Scegli una preghiera per oggi",
            "es": "Elige una oración para hoy",
            "pt": "Escolha uma oração para hoje",
            "nl": "Kies een gebed voor vandaag",
            "sv": "Välj en bön för i dag",
            "hr": "Odaberi molitvu za danas",
            "tr": "Bugün için bir dua seç"
        ]
        t["ui_saints"] = [
            "pl": "Święci",
            "en": "Saints",
            "la": "Sancti",
            "de": "Heilige",
            "fr": "Saints",
            "it": "Santi",
            "es": "Santos",
            "pt": "Santos",
            "nl": "Heiligen",
            "sv": "Helgon",
            "hr": "Sveci",
            "tr": "Azizler"
        ]
        t["ui_saints_hint"] = [
            "pl": "Każdy dzień modlitwy odkrywa nową kartę – w dniu wspomnienia świętego właśnie jego. Kilka kart czeka na osiągnięcia.",
            "en": "Every day of prayer reveals a new card – on a saint’s day, that very saint. A few cards wait for achievements.",
            "la": "Quisque dies orationis novam chartam aperit – in die festo sancti ipsum. Paucae chartae praemia exspectant.",
            "de": "Jeder Gebetstag deckt eine neue Karte auf – am Gedenktag eines Heiligen genau ihn. Einige Karten warten auf Erfolge.",
            "fr": "Chaque jour de prière révèle une nouvelle carte – le jour de sa fête, ce saint-là. Quelques cartes attendent des réussites.",
            "it": "Ogni giorno di preghiera svela una nuova carta – nel giorno della sua memoria, proprio quel santo. Alcune carte aspettano i traguardi.",
            "es": "Cada día de oración descubre una carta nueva – en el día de un santo, ese mismo santo. Algunas cartas esperan logros.",
            "pt": "Cada dia de oração revela uma nova carta – no dia de um santo, esse mesmo santo. Algumas cartas esperam conquistas.",
            "nl": "Elke gebedsdag onthult een nieuwe kaart – op de feestdag van een heilige precies die heilige. Een paar kaarten wachten op prestaties.",
            "sv": "Varje bönedag avslöjar ett nytt kort – på ett helgons dag just det helgonet. Några kort väntar på utmärkelser.",
            "hr": "Svaki dan molitve otkriva novu kartu – na blagdan sveca baš njega. Nekoliko karata čeka na postignuća.",
            "tr": "Her dua günü yeni bir kart açar – bir azizin gününde tam da o azizi. Birkaç kart başarıları bekler."
        ]
        t["ui_saint_locked"] = [
            "pl": "Jeszcze nieodkryta",
            "en": "Not yet revealed",
            "la": "Nondum aperta",
            "de": "Noch nicht aufgedeckt",
            "fr": "Pas encore révélée",
            "it": "Non ancora svelata",
            "es": "Aún sin descubrir",
            "pt": "Ainda não revelada",
            "nl": "Nog niet onthuld",
            "sv": "Ännu inte avslöjat",
            "hr": "Još neotkrivena",
            "tr": "Henüz açılmadı"
        ]
        t["ui_saint_feast"] = [
            "pl": "Wspomnienie",
            "en": "Feast day",
            "la": "Dies festus",
            "de": "Gedenktag",
            "fr": "Fête",
            "it": "Memoria",
            "es": "Fiesta",
            "pt": "Festa",
            "nl": "Feestdag",
            "sv": "Minnesdag",
            "hr": "Spomendan",
            "tr": "Bayram günü"
        ]
        t["ui_saint_patron"] = [
            "pl": "Patronat",
            "en": "Patron of",
            "la": "Patronus",
            "de": "Patron",
            "fr": "Patron",
            "it": "Patrono",
            "es": "Patrono",
            "pt": "Padroeiro",
            "nl": "Patroon",
            "sv": "Skyddshelgon för",
            "hr": "Zaštitnik",
            "tr": "Koruyucusu"
        ]
        t["ui_saint_collected"] = [
            "pl": "Karta odkryta",
            "en": "Card revealed",
            "la": "Charta aperta",
            "de": "Karte aufgedeckt",
            "fr": "Carte révélée",
            "it": "Carta svelata",
            "es": "Carta descubierta",
            "pt": "Carta revelada",
            "nl": "Kaart onthuld",
            "sv": "Kortet avslöjat",
            "hr": "Karta otkrivena",
            "tr": "Kart açıldı"
        ]
        t["ui_saint_new"] = [
            "pl": "Nowa karta świętego",
            "en": "New saint card",
            "la": "Nova charta sancti",
            "de": "Neue Heiligenkarte",
            "fr": "Nouvelle carte de saint",
            "it": "Nuova carta di un santo",
            "es": "Nueva carta de santo",
            "pt": "Nova carta de santo",
            "nl": "Nieuwe heiligenkaart",
            "sv": "Nytt helgonkort",
            "hr": "Nova karta sveca",
            "tr": "Yeni aziz kartı"
        ]
        t["guide_saints_t"] = [
            "pl": "Kolekcja",
            "en": "Collection",
            "la": "Collectio",
            "de": "Sammlung",
            "fr": "Collection",
            "it": "Collezione",
            "es": "Colección",
            "pt": "Coleção",
            "nl": "Collectie",
            "sv": "Samling",
            "hr": "Zbirka",
            "tr": "Koleksiyon"
        ]
        t["guide_saints_b"] = [
            "pl": "Każdy dzień modlitwy odkrywa nowe karty w kolekcji: świętych, postaci i wydarzeń biblijnych oraz wszystkich papieży od świętego Piotra. W dniu wspomnienia świętego dostajesz właśnie jego kartę, a pozostałe są losowane. Każde osiągnięcie daje trzy karty więcej, a kilka kart odkrywa tylko konkretne osiągnięcie, np. cała nowenna pompejańska. Po roku dni modlitwy masz całą kolekcję. Na karcie jest rysunek, krótki opis i rok lub miejsce w Biblii; możesz ją udostępnić.",
            "en": "Every day of prayer reveals new cards in the collection: saints, people and events of the Bible, and all the popes from Saint Peter. On a saint’s day you get that very saint’s card, and the others are drawn at random. Every achievement brings three more cards, and a few cards are revealed only by a particular achievement, such as the whole Pompeian Novena. After a year of prayer days you have the whole collection. Each card has a picture, a short description and the years or the place in the Bible; you can share it.",
            "la": "Quisque dies orationis novas chartas in collectione aperit: sanctorum, personarum et eventuum Bibliorum atque omnium paparum a sancto Petro. In die festo sancti ipsius chartam accipis, ceterae sorte trahuntur. Quodque praemium tres chartas addit, et paucas chartas certum praemium tantum aperit, ut tota novena Pompeiana. Post annum dierum orationis totam collectionem habes. In charta sunt imago, brevis descriptio et anni vel locus in Bibliis; eam communicare potes.",
            "de": "Jeder Gebetstag deckt neue Karten der Sammlung auf: Heilige, Gestalten und Ereignisse der Bibel und alle Päpste seit Petrus. Am Gedenktag eines Heiligen bekommst du genau seine Karte, die anderen werden ausgelost. Jeder Erfolg bringt drei Karten mehr, und einige Karten deckt nur ein bestimmter Erfolg auf, etwa die ganze Pompejanische Novene. Nach einem Jahr an Gebetstagen hast du die ganze Sammlung. Jede Karte zeigt ein Bild, eine kurze Beschreibung und die Jahre oder die Stelle in der Bibel; du kannst sie teilen.",
            "fr": "Chaque jour de prière révèle de nouvelles cartes de la collection : saints, personnages et événements de la Bible, et tous les papes depuis saint Pierre. Le jour de la fête d’un saint, tu reçois sa carte ; les autres sont tirées au sort. Chaque réussite apporte trois cartes de plus, et quelques cartes ne sont révélées que par une réussite précise, comme toute la neuvaine de Pompéi. Après un an de jours de prière, tu as toute la collection. Chaque carte montre une image, une courte description et les années ou le passage de la Bible ; tu peux la partager.",
            "it": "Ogni giorno di preghiera svela nuove carte della collezione: santi, personaggi ed eventi della Bibbia e tutti i papi da san Pietro. Nel giorno della memoria di un santo ricevi proprio la sua carta, le altre sono estratte a sorte. Ogni traguardo porta tre carte in più e alcune carte si svelano solo con un traguardo preciso, come l’intera novena di Pompei. Dopo un anno di giorni di preghiera hai tutta la collezione. Ogni carta ha un’immagine, una breve descrizione e gli anni o il passo della Bibbia; puoi condividerla.",
            "es": "Cada día de oración descubre cartas nuevas de la colección: santos, personajes y acontecimientos de la Biblia y todos los papas desde san Pedro. En la fiesta de un santo recibes precisamente su carta; las demás se sortean. Cada logro da tres cartas más, y algunas cartas solo las descubre un logro concreto, como la novena de Pompeya completa. Tras un año de días de oración tienes toda la colección. Cada carta tiene un dibujo, una breve descripción y los años o el pasaje de la Biblia; puedes compartirla.",
            "pt": "Cada dia de oração revela novas cartas da coleção: santos, personagens e acontecimentos da Bíblia e todos os papas desde São Pedro. No dia da festa de um santo recebe precisamente a sua carta; as outras são sorteadas. Cada conquista dá mais três cartas, e algumas cartas só são reveladas por uma conquista concreta, como a novena de Pompeia completa. Ao fim de um ano de dias de oração tem toda a coleção. Cada carta tem um desenho, uma breve descrição e os anos ou a passagem da Bíblia; pode partilhá-la.",
            "nl": "Elke gebedsdag onthult nieuwe kaarten van de collectie: heiligen, figuren en gebeurtenissen uit de Bijbel en alle pausen sinds Petrus. Op de feestdag van een heilige krijg je precies diens kaart, de andere worden geloot. Elke prestatie geeft drie kaarten extra, en een paar kaarten onthult alleen een bepaalde prestatie, zoals de hele Pompejaanse noveen. Na een jaar aan gebedsdagen heb je de hele collectie. Elke kaart heeft een afbeelding, een korte beschrijving en de jaren of de plaats in de Bijbel; je kunt hem delen.",
            "sv": "Varje bönedag avslöjar nya kort i samlingen: helgon, personer och händelser i Bibeln och alla påvar sedan Petrus. På ett helgons dag får du just det helgonets kort, de andra lottas fram. Varje utmärkelse ger tre kort till, och några kort avslöjas bara av en viss utmärkelse, som hela den pompejanska novenan. Efter ett år av bönedagar har du hela samlingen. Varje kort har en bild, en kort beskrivning och åren eller stället i Bibeln; du kan dela det.",
            "hr": "Svaki dan molitve otkriva nove karte u zbirci: svece, biblijske likove i događaje te sve pape od svetoga Petra. Na blagdan sveca dobivaš baš njegovu kartu, a ostale se izvlače nasumce. Svako postignuće donosi tri karte više, a neke karte otkriva samo određeno postignuće, npr. cijela pompejska devetnica. Nakon godine dana molitve imaš cijelu zbirku. Na karti su slika, kratak opis i godine ili mjesto u Bibliji; možeš je podijeliti.",
            "tr": "Her dua günü koleksiyonda yeni kartlar açar: azizler, Kutsal Kitap kişileri ve olayları ve Aziz Petrus’tan bu yana bütün papalar. Bir azizin gününde tam onun kartını alırsın, diğerleri rastgele çekilir. Her başarı üç kart daha getirir; bazı kartları ise yalnızca belirli bir başarı açar, örneğin Pompey novenasının tamamı. Bir yıllık dua gününden sonra bütün koleksiyon senindir. Her kartta bir resim, kısa bir açıklama ve yıllar ya da Kutsal Kitap’taki yeri vardır; paylaşabilirsin."
        ]
        t["ui_collection"] = [
            "pl": "Kolekcja",
            "en": "Collection",
            "la": "Collectio",
            "de": "Sammlung",
            "fr": "Collection",
            "it": "Collezione",
            "es": "Colección",
            "pt": "Coleção",
            "nl": "Collectie",
            "sv": "Samling",
            "hr": "Zbirka",
            "tr": "Koleksiyon"
        ]
        t["ui_collection_hint"] = [
            "pl": "Każdy dzień modlitwy odkrywa nowe karty – w dniu wspomnienia świętego właśnie jego. Osiągnięcia dają dodatkowe karty, a po roku modlitwy zbierzesz wszystkie.",
            "en": "Every day of prayer reveals new cards – on a saint’s day, that very saint. Achievements bring extra cards, and after a year of prayer you will have them all.",
            "la": "Quisque dies orationis novas chartas aperit – in die festo sancti ipsum. Praemia chartas addunt, et post annum orationis omnes habebis.",
            "de": "Jeder Gebetstag deckt neue Karten auf – am Gedenktag eines Heiligen genau ihn. Erfolge bringen zusätzliche Karten, und nach einem Jahr Gebet hast du alle.",
            "fr": "Chaque jour de prière révèle de nouvelles cartes – le jour de sa fête, ce saint-là. Les réussites apportent des cartes en plus, et après un an de prière tu les auras toutes.",
            "it": "Ogni giorno di preghiera svela nuove carte – nel giorno della sua memoria proprio quel santo. I traguardi portano carte in più e dopo un anno di preghiera le avrai tutte.",
            "es": "Cada día de oración descubre cartas nuevas – en el día de un santo, ese mismo santo. Los logros dan cartas extra y tras un año de oración las tendrás todas.",
            "pt": "Cada dia de oração revela novas cartas – no dia de um santo, esse mesmo santo. As conquistas dão cartas extra e ao fim de um ano de oração terá todas.",
            "nl": "Elke gebedsdag onthult nieuwe kaarten – op de feestdag van een heilige precies die heilige. Prestaties geven extra kaarten, en na een jaar gebed heb je ze allemaal.",
            "sv": "Varje bönedag avslöjar nya kort – på ett helgons dag just det helgonet. Utmärkelser ger extra kort, och efter ett år av bön har du alla.",
            "hr": "Svaki dan molitve otkriva nove karte – na blagdan sveca baš njega. Postignuća donose dodatne karte, a nakon godine molitve imat ćeš sve.",
            "tr": "Her dua günü yeni kartlar açar – bir azizin gününde tam da o azizi. Başarılar ek kartlar getirir; bir yıllık duadan sonra hepsine sahip olursun."
        ]
        t["ui_bible_people"] = [
            "pl": "Postacie biblijne",
            "en": "People of the Bible",
            "la": "Personae Bibliorum",
            "de": "Gestalten der Bibel",
            "fr": "Personnages de la Bible",
            "it": "Personaggi della Bibbia",
            "es": "Personajes de la Biblia",
            "pt": "Personagens da Bíblia",
            "nl": "Figuren uit de Bijbel",
            "sv": "Personer i Bibeln",
            "hr": "Biblijski likovi",
            "tr": "Kutsal Kitap kişileri"
        ]
        t["ui_bible_events"] = [
            "pl": "Wydarzenia biblijne",
            "en": "Events of the Bible",
            "la": "Eventus Bibliorum",
            "de": "Ereignisse der Bibel",
            "fr": "Événements de la Bible",
            "it": "Eventi della Bibbia",
            "es": "Acontecimientos de la Biblia",
            "pt": "Acontecimentos da Bíblia",
            "nl": "Gebeurtenissen uit de Bijbel",
            "sv": "Händelser i Bibeln",
            "hr": "Biblijski događaji",
            "tr": "Kutsal Kitap olayları"
        ]
        t["ui_popes"] = [
            "pl": "Papieże",
            "en": "Popes",
            "la": "Summi Pontifices",
            "de": "Päpste",
            "fr": "Papes",
            "it": "Papi",
            "es": "Papas",
            "pt": "Papas",
            "nl": "Pausen",
            "sv": "Påvar",
            "hr": "Pape",
            "tr": "Papalar"
        ]
        t["ui_card_new"] = [
            "pl": "Nowa karta",
            "en": "New card",
            "la": "Nova charta",
            "de": "Neue Karte",
            "fr": "Nouvelle carte",
            "it": "Nuova carta",
            "es": "Nueva carta",
            "pt": "Nova carta",
            "nl": "Nieuwe kaart",
            "sv": "Nytt kort",
            "hr": "Nova karta",
            "tr": "Yeni kart"
        ]
        t["ui_pontificate"] = [
            "pl": "Pontyfikat",
            "en": "Pontificate",
            "la": "Pontificatus",
            "de": "Pontifikat",
            "fr": "Pontificat",
            "it": "Pontificato",
            "es": "Pontificado",
            "pt": "Pontificado",
            "nl": "Pontificaat",
            "sv": "Pontifikat",
            "hr": "Pontifikat",
            "tr": "Papalık"
        ]
        t["ui_card_open"] = [
            "pl": "Zobacz kartę",
            "en": "See the card",
            "la": "Chartam vide",
            "de": "Karte ansehen",
            "fr": "Voir la carte",
            "it": "Vedi la carta",
            "es": "Ver la carta",
            "pt": "Ver a carta",
            "nl": "Bekijk de kaart",
            "sv": "Visa kortet",
            "hr": "Pogledaj kartu",
            "tr": "Kartı gör"
        ]
        return t
    }()
}
