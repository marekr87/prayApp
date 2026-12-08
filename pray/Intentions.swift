import SwiftUI

// MARK: - Prayer intention

/// An intention the user prays for, in their own words. Answered intentions are kept with the date.
struct PrayerIntention: Codable, Identifiable, Hashable {
    var id = UUID()
    var text: String
    var created: Date = .now
    /// When the user marked it as answered; nil – still being prayed for
    var answered: Date?
    /// The last change – with iCloud the newer version of an intention wins
    var modified: Date?

    var lastChange: Date { modified ?? created }

    static let storageKey = "intentions"

    static func loadAll(from defaults: UserDefaults) -> [PrayerIntention] {
        guard let data = defaults.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([PrayerIntention].self, from: data) else { return [] }
        return saved
    }

    static func saveAll(_ intentions: [PrayerIntention], to defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(intentions) { defaults.set(data, forKey: storageKey) }
    }
}

/// The intention chosen for the prayer that is open, kept like its progress until the prayer is finished
enum IntentionChoice {
    private static func key(_ sessionId: String) -> String { "intention.\(sessionId)" }

    static func chosen(for sessionId: String) -> UUID? {
        AppDefaults.store.string(forKey: key(sessionId)).flatMap(UUID.init(uuidString:))
    }

    static func choose(_ id: UUID?, for sessionId: String) {
        if let id {
            AppDefaults.store.set(id.uuidString, forKey: key(sessionId))
        } else {
            clear(sessionId)
        }
    }

    static func clear(_ sessionId: String) {
        AppDefaults.store.removeObject(forKey: key(sessionId))
    }

    /// A deleted intention is no longer chosen in any prayer
    static func forgetEverywhere(_ id: UUID) {
        let defaults = AppDefaults.store
        for (key, value) in defaults.dictionaryRepresentation()
        where key.hasPrefix("intention.") && value as? String == id.uuidString {
            defaults.removeObject(forKey: key)
        }
    }
}

// MARK: - Choosing the intention while praying

/// A toolbar menu in the prayer: the intentions being prayed for, none, or a new one
struct IntentionMenu: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    let sessionId: String
    @Binding var chosen: UUID?
    @State private var adding = false
    @State private var newText = ""

    private var active: [PrayerIntention] { app.intentions.filter { $0.answered == nil } }

    var body: some View {
        Menu {
            Picker(loc.string("ui_intention"), selection: Binding(
                get: { chosen },
                set: { choose($0) }
            )) {
                Text(loc.string("ui_intention_none")).tag(UUID?.none)
                ForEach(active) { intention in
                    Text(intention.text).tag(Optional(intention.id))
                }
            }
            Divider()
            Button {
                newText = ""
                adding = true
            } label: {
                Label(loc.string("ui_intention_add"), systemImage: "plus")
            }
        } label: {
            Image(systemName: chosen == nil ? "heart" : "heart.fill")
        }
        .accessibilityLabel(loc.string("ui_intention"))
        .alert(loc.string("ui_intention_new"), isPresented: $adding) {
            TextField(loc.string("ui_intention_placeholder"), text: $newText)
            Button(loc.string("ui_cancel"), role: .cancel) {}
            Button(loc.string("ui_done")) {
                app.addIntention(newText)
                // The new intention is the one this prayer is offered for
                if let first = app.intentions.first, first.text == newText.trimmingCharacters(in: .whitespacesAndNewlines) {
                    choose(first.id)
                }
            }
        }
    }

    private func choose(_ id: UUID?) {
        chosen = id
        IntentionChoice.choose(id, for: sessionId)
    }
}

/// The chosen intention under the prayer's title
struct ChosenIntentionLabel: View {
    @Environment(Localizer.self) private var loc
    let text: String

    var body: some View {
        // Only the heart before the words – the intention often starts with "for" itself
        Label {
            Text(text)
                .lineLimit(2)
        } icon: {
            Image(systemName: "heart.fill")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(loc.string("ui_in_intention")): \(text)")
        .font(.footnote)
        .foregroundStyle(Color.primary.opacity(0.8))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .glassEffect(.regular, in: .capsule)
    }
}

// MARK: - The list of intentions

// MARK: - Asking others to pray

/// An intention sent to family or friends: a link that adds it to their list in the app
enum SharedIntention {
    /// pray://intention/add?text=…
    static func url(_ text: String) -> URL {
        var components = URLComponents()
        components.scheme = DeepLink.scheme
        components.host = "intention"
        components.path = "/add"
        components.queryItems = [URLQueryItem(name: "text", value: text)]
        return components.url ?? URL(string: "\(DeepLink.scheme)://intention")!
    }

    static func text(from url: URL) -> String? {
        guard url.scheme == DeepLink.scheme, url.host() == "intention", url.path() == "/add" else { return nil }
        let text = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
            .first { $0.name == "text" }?.value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return text?.isEmpty == false ? text : nil
    }
}

extension Localizer {
    /// "Please pray for my intention: …", with the App Store link and the link that adds it to the list
    func intentionShareText(_ text: String) -> String {
        [
            "\(string("ui_intention_share_message")): „\(text)”",
            "",
            "\(string("ui_intention_share_add")): \(SharedIntention.url(text).absoluteString)",
            "\(string("ui_rose_invite_install")): \(RoseInvite.appStoreURL.absoluteString)",
        ].joined(separator: "\n")
    }
}

struct IntentionsView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    /// An intention someone asked to pray for (from a link) – offered to be added
    var incoming: String? = nil
    @State private var editing: PrayerIntention?
    @State private var adding = false
    @State private var text = ""
    @State private var pendingRemoval: PrayerIntention?

    private let tint = Color(red: 0.90, green: 0.42, blue: 0.52)

    private var active: [PrayerIntention] { app.intentions.filter { $0.answered == nil } }
    private var answered: [PrayerIntention] {
        app.intentions.filter { $0.answered != nil }.sorted { ($0.answered ?? .distantPast) > ($1.answered ?? .distantPast) }
    }

    var body: some View {
        List {
            Section {
                if active.isEmpty {
                    Text(loc.string("ui_intentions_empty"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                ForEach(active) { row($0) }
            } header: {
                Text(loc.string("ui_intentions_active"))
            } footer: {
                Text(loc.string("ui_intentions_hint"))
            }

            if !answered.isEmpty {
                Section(loc.string("ui_intentions_answered")) {
                    ForEach(answered) { row($0) }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background { AuroraBackground(tint: tint) }
        .navigationTitle(loc.string("ui_intentions"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    text = ""
                    adding = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel(loc.string("ui_intention_add"))
            }
        }
        .alert(loc.string("ui_intention_new"), isPresented: $adding) {
            TextField(loc.string("ui_intention_placeholder"), text: $text)
            Button(loc.string("ui_cancel"), role: .cancel) {}
            Button(loc.string("ui_done")) { app.addIntention(text) }
        }
        .onAppear {
            guard let incoming, !app.intentions.contains(where: { $0.text == incoming }) else { return }
            text = incoming
            adding = true
        }
        .alert(loc.string("ui_intention_edit"), isPresented: Binding(
            get: { editing != nil }, set: { if !$0 { editing = nil } }
        )) {
            TextField(loc.string("ui_intention_placeholder"), text: $text)
            Button(loc.string("ui_cancel"), role: .cancel) {}
            Button(loc.string("ui_done")) {
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if let id = editing?.id, !trimmed.isEmpty { app.updateIntention(id) { $0.text = trimmed } }
            }
        }
        .confirmationDialog(loc.string("ui_intention_delete_title"), isPresented: Binding(
            get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } }
        ), titleVisibility: .visible) {
            Button(loc.string("ui_intention_delete"), role: .destructive) {
                if let id = pendingRemoval?.id { withAnimation { app.removeIntention(id) } }
            }
        } message: {
            Text(loc.string("ui_intention_delete_message"))
        }
    }

    private func row(_ intention: PrayerIntention) -> some View {
        let count = app.prayerCount(for: intention.id)
        return Button {
            text = intention.text
            editing = intention
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(intention.text)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 10) {
                    Label("\(count)", systemImage: "hands.and.sparkles")
                        .accessibilityLabel("\(loc.string("ui_intention_prayers")): \(count)")
                    if let date = intention.answered {
                        let answeredOn = loc.format(date, .dateTime.day().month().year())
                        Label(answeredOn, systemImage: "checkmark.seal.fill")
                            .accessibilityLabel("\(loc.string("ui_intention_mark_answered")): \(answeredOn)")
                    } else {
                        Text(loc.format(intention.created, .dateTime.day().month().year()))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                pendingRemoval = intention
            } label: {
                Label(loc.string("ui_intention_delete"), systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading) {
            if intention.answered == nil {
                Button {
                    withAnimation { app.updateIntention(intention.id) { $0.answered = .now } }
                } label: {
                    Label(loc.string("ui_intention_mark_answered"), systemImage: "checkmark.seal.fill")
                }
                .tint(.green)
            } else {
                Button {
                    withAnimation { app.updateIntention(intention.id) { $0.answered = nil } }
                } label: {
                    Label(loc.string("ui_intention_mark_active"), systemImage: "arrow.uturn.backward")
                }
                .tint(.orange)
            }
        }
        .contextMenu {
            ShareLink(item: loc.intentionShareText(intention.text)) {
                Label(loc.string("ui_intention_share"), systemImage: "square.and.arrow.up")
            }
            if intention.answered == nil {
                Button {
                    withAnimation { app.updateIntention(intention.id) { $0.answered = .now } }
                } label: {
                    Label(loc.string("ui_intention_mark_answered"), systemImage: "checkmark.seal.fill")
                }
            } else {
                Button {
                    withAnimation { app.updateIntention(intention.id) { $0.answered = nil } }
                } label: {
                    Label(loc.string("ui_intention_mark_active"), systemImage: "arrow.uturn.backward")
                }
            }
            Button(role: .destructive) {
                pendingRemoval = intention
            } label: {
                Label(loc.string("ui_intention_delete"), systemImage: "trash")
            }
        }
    }
}
