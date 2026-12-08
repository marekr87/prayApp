import SwiftUI

// MARK: - Entry: one rose, the list of roses, or joining

/// Opened from the home screen. With no rose it shows joining, with one rose that rose
/// directly, with several roses the list to choose from.
struct RoseHubView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app

    var body: some View {
        switch app.roses.count {
        case 0:
            RoseJoinView()
        case 1:
            RoseView(roseId: app.roses[0].id)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        NavigationLink(value: Route.roseJoin) {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel(loc.string("ui_rose_add"))
                    }
                }
        default:
            RoseListView()
        }
    }
}

/// All roses with their mystery of the month; choose one to pray with or add a new one
struct RoseListView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app

    var body: some View {
        ZStack {
            AuroraBackground(tint: Sessions.roseTint)

            Form {
                Section {
                    ForEach(app.roses) { rose in
                        NavigationLink(value: Route.roseDetail(rose.id)) {
                            HStack(spacing: 12) {
                                Image(systemName: Sessions.roseSymbol)
                                    .font(.title3)
                                    .foregroundStyle(Sessions.roseTint)
                                    .frame(width: 32)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(loc.roseName(rose, in: app.roses))
                                        .font(.headline)
                                    Text(loc.roseMysteryFullTitle(rose.mystery()))
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                if app.roseSummary(rose.id).prayedToday() {
                                    Image(systemName: "checkmark.seal.fill")
                                        .foregroundStyle(Sessions.roseTint)
                                        .accessibilityLabel(loc.string("ui_rose_prayed_today"))
                                }
                            }
                        }
                    }
                }

                Section {
                    NavigationLink(value: Route.roseJoin) {
                        Label(loc.string("ui_rose_add"), systemImage: "plus.circle.fill")
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .foregroundStyle(.primary)
        .navigationTitle(loc.title("text_rose"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Joining a rose

struct RoseJoinView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    @State private var mystery = RoseMystery.all[0]
    @State private var changeDay: RoseChangeDay = .firstSunday
    @State private var name = ""
    @State private var intention = ""
    @State private var includesIntroduction = false
    /// Opened from an invitation link – it closes after joining
    private var invited = false

    init(invite: RoseInvite? = nil) {
        guard let invite else { return }
        invited = true
        _mystery = State(initialValue: invite.mystery ?? RoseMystery.all[0])
        _changeDay = State(initialValue: invite.changeDay)
        _name = State(initialValue: invite.name)
        _intention = State(initialValue: invite.intention)
        _includesIntroduction = State(initialValue: invite.includesIntroduction)
    }

    var body: some View {
        // Shown by itself when there is no rose yet, or pushed to add another one
        let addsAnother = !app.roses.isEmpty

        ZStack {
            AuroraBackground(tint: Sessions.roseTint)

            Form {
                Section {
                    Label {
                        Text(loc.string("ui_rose_about"))
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: Sessions.roseSymbol)
                            .foregroundStyle(Sessions.roseTint)
                    }
                }

                Section {
                    RoseMysteryPicker(title: loc.string("ui_rose_my_mystery"), selection: $mystery)
                    RoseChangeDayPicker(selection: $changeDay)
                    TextField(loc.string("ui_rose_name"), text: $name)
                    TextField(loc.string("ui_rose_intention_placeholder"), text: $intention, axis: .vertical)
                        .lineLimit(1...4)
                }

                Section {
                    Button {
                        withAnimation(.smooth) {
                            var rose = RoseMembership(
                                mystery: mystery, changeDay: changeDay,
                                name: name.trimmingCharacters(in: .whitespaces),
                                intention: intention.trimmingCharacters(in: .whitespacesAndNewlines))
                            rose.includesIntroduction = includesIntroduction
                            app.addRose(rose)
                        }
                        Reminders.scheduleRose(loc)
                        if addsAnother || invited { dismiss() }
                    } label: {
                        Label(loc.string("ui_rose_join"), systemImage: "person.badge.plus")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .accessibilityIdentifier("rose.join")
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .foregroundStyle(.primary)
        .navigationTitle(loc.title("text_rose"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - One rose

/// A rose: the mystery of the month, the counter, the intention, its achievements and settings.
struct RoseView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @AppStorage(ReminderKeys.roseOn) private var reminderOn = false
    @AppStorage(ReminderKeys.roseTime) private var reminderTime = ReminderKeys.defaultRoseTime

    let roseId: String

    @State private var confirmLeave = false
    @State private var permissionDenied = false
    @State private var selectedAchievement: AchievementStatus?

    /// Texts are edited here and saved when editing ends – saving on every keystroke made
    /// the whole app redraw while typing
    @State private var intentionDraft = ""
    @State private var nameDraft = ""
    @FocusState private var focusedField: Field?

    private enum Field { case intention, name }

    var body: some View {
        ZStack {
            AuroraBackground(tint: Sessions.roseTint)

            if let rose = app.rose(roseId) {
                Form {
                    sections(rose)
                }
                .scrollContentBackground(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .foregroundStyle(.primary)
        .navigationTitle(app.rose(roseId).map { loc.roseName($0, in: app.roses) } ?? loc.title("text_rose"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            intentionDraft = app.rose(roseId)?.intention ?? ""
            nameDraft = app.rose(roseId)?.name ?? ""
        }
        .onChange(of: focusedField) { old, _ in save(old) }
        .onDisappear { save(.intention); save(.name) }
        .onChange(of: reminderOn) { _, isOn in updateReminders(enabling: isOn) }
        .onChange(of: reminderTime) { Reminders.scheduleRose(loc) }
        .sheet(item: $selectedAchievement) { status in
            AchievementDetailView(status: status, context: app.rose(roseId).map { loc.roseName($0, in: app.roses) })
                .appStyle()
        }
    }

    private func save(_ field: Field?) {
        switch field {
        case .intention:
            let text = intentionDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            if app.rose(roseId)?.intention != text { app.updateRose(roseId) { $0.intention = text } }
        case .name:
            let text = nameDraft.trimmingCharacters(in: .whitespaces)
            if app.rose(roseId)?.name != text { app.updateRose(roseId) { $0.name = text } }
        case nil:
            break
        }
    }

    @ViewBuilder
    private func sections(_ rose: RoseMembership) -> some View {
        let mystery = rose.mystery()
        let start = rose.periodStart()
        let next = rose.nextChange()
        let inProgress = SessionProgress.index(rose.sessionId) > 0
        let summary = app.roseSummary(rose.id)

        // The mystery of the month and the decade
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text(loc.string(mystery.set.titleKey, for: .rosary))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(loc.roseMysteryTitle(mystery))
                    .font(.title3.weight(.bold))
                Label("\(loc.string("ui_fruit", for: .rosary)): \(loc.string(mystery.set.fruitKey(mystery.number), for: .rosary))",
                      systemImage: "leaf.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)

            NavigationLink(value: Route.roseDecade(rose.id)) {
                Label(loc.string(inProgress ? "ui_resume" : "ui_rose_pray"), systemImage: "play.fill")
                    .font(.headline)
                    .foregroundStyle(Sessions.roseTint)
            }
            .accessibilityIdentifier("rose.pray")

            if summary.prayedToday() {
                Label(loc.string("ui_rose_prayed_today"), systemImage: "checkmark.seal.fill")
                    .foregroundStyle(Sessions.roseTint)
            }
        }

        // The counter – only here, inside the rose
        Section(loc.string("ui_rose_progress")) {
            LabeledContent(loc.string("ui_rose_this_month"), value:
                "\(summary.daysPrayed(from: start, to: next)) / \(RoseStats.periodLength(from: start, to: next))")
            LabeledContent(loc.string("ui_streak"), value: "\(summary.streak())")
            LabeledContent(loc.string("ui_rose_total"), value: "\(summary.total)")
            LabeledContent(loc.string("ui_rose_cycle"), value: "\(rose.monthInCycle()) / \(RoseMystery.all.count)")
        }

        // Achievements of this rose – tap to see and share
        Section(loc.string("ui_rose_achievements")) {
            ForEach(summary.achievements, id: \.achievement.id) { status in
                Button {
                    selectedAchievement = status
                } label: {
                    HStack(spacing: 12) {
                        AchievementBadge(achievement: status.achievement, unlocked: status.isUnlocked, size: 40)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(loc.achievementTitle(status.achievement))
                                .font(.subheadline.weight(.semibold))
                            Text(loc.achievementDescription(status.achievement))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Text(status.isUnlocked ? "✓" : "\(status.value) / \(status.achievement.target)")
                            .font(.footnote.monospacedDigit().weight(.semibold))
                            .foregroundStyle(status.isUnlocked ? Sessions.roseTint : .secondary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }

        Section {
            TextField(loc.string("ui_rose_intention_placeholder"), text: $intentionDraft, axis: .vertical)
                .lineLimit(1...6)
                .focused($focusedField, equals: .intention)
        } header: {
            Text(loc.string("ui_rose_intention"))
        }

        Section(loc.string("ui_rose_next_change")) {
            LabeledContent(loc.string("ui_rose_next_change"),
                           value: loc.format(next, Date.FormatStyle().weekday(.wide).day().month(.wide)))
            LabeledContent(loc.string("ui_rose_next_mystery"), value: loc.roseMysteryTitle(rose.mystery(at: next)))
        }

        Section {
            TextField(loc.string("ui_rose_name"), text: $nameDraft)
                .focused($focusedField, equals: .name)
                .submitLabel(.done)
            RoseMysteryPicker(title: loc.string("ui_rose_my_mystery"), selection: Binding(
                get: { app.rose(roseId)?.mystery() ?? mystery },
                set: { new in app.updateRose(roseId) { $0.setMystery(new) }; Reminders.scheduleRose(loc) }
            ))
            RoseChangeDayPicker(selection: Binding(
                get: { app.rose(roseId)?.changeDay ?? .firstSunday },
                set: { new in app.updateRose(roseId) { $0.setChangeDay(new) }; Reminders.scheduleRose(loc) }
            ))
            Toggle(loc.string("ui_rose_introduction"), isOn: Binding(
                get: { app.rose(roseId)?.includesIntroduction ?? false },
                set: { new in app.updateRose(roseId) { $0.includesIntroduction = new } }
            ))
        } header: {
            Text(loc.string("ui_rose_settings"))
        } footer: {
            Text(loc.string("ui_rose_introduction_hint"))
        }

        Section {
            Toggle(loc.string("ui_rose_reminder"), isOn: $reminderOn)
            if reminderOn {
                DatePicker(loc.string("ui_time"), selection: timeBinding, displayedComponents: .hourAndMinute)
            }
        } footer: {
            Text(loc.string(permissionDenied ? "ui_notifications_denied" : "ui_rose_reminder_hint"))
        }

        Section {
            // An invitation with the settings of the rose; the invited person chooses the mystery
            ShareLink(item: loc.roseInviteText(RoseInvite(rose: rose))) {
                Label(loc.string("ui_rose_invite"), systemImage: "person.badge.plus")
            }
            NavigationLink(value: Route.roseMembers(rose.id)) {
                Label(loc.string("ui_rose_zelator"), systemImage: "person.3.fill")
            }
        } footer: {
            Text(loc.string("ui_rose_zelator_hint"))
        }

        Section {
            Button(loc.string("ui_rose_leave"), role: .destructive) {
                confirmLeave = true
            }
            .confirmationDialog(loc.string("ui_rose_leave_title"), isPresented: $confirmLeave, titleVisibility: .visible) {
                Button(loc.string("ui_rose_leave"), role: .destructive) {
                    // With several roses go back to the list; with one the joining screen appears in place
                    let hadSeveral = app.roses.count > 1
                    withAnimation(.smooth) { app.removeRose(roseId) }
                    Reminders.scheduleRose(loc)
                    if hadSeveral { dismiss() }
                }
            } message: {
                Text(loc.string("ui_rose_leave_message"))
            }
        }
    }

    private var timeBinding: Binding<Date> {
        Binding(
            get: {
                let total = Int(reminderTime)
                return Calendar.current.date(bySettingHour: total / 3600, minute: (total % 3600) / 60,
                                             second: 0, of: .now) ?? .now
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                reminderTime = Double((parts.hour ?? 0) * 3600 + (parts.minute ?? 0) * 60)
            }
        )
    }

    /// Asks for permission when turning on; without permission the toggle is reverted
    private func updateReminders(enabling: Bool) {
        Task {
            if enabling {
                let granted = await Reminders.requestPermission()
                permissionDenied = !granted
                if !granted {
                    reminderOn = false
                    return
                }
            }
            Reminders.scheduleRose(loc)
        }
    }
}

// MARK: - Pickers

/// The 20 mysteries grouped by their part
struct RoseMysteryPicker: View {
    @Environment(Localizer.self) private var loc
    let title: String
    @Binding var selection: RoseMystery

    var body: some View {
        Picker(title, selection: $selection) {
            ForEach(MysterySet.allCases) { set in
                Section(loc.string(set.titleKey, for: .rosary)) {
                    ForEach(1...5, id: \.self) { number in
                        let mystery = RoseMystery(set: set, number: number)
                        Text(loc.roseMysteryTitle(mystery)).tag(mystery)
                    }
                }
            }
        }
        .pickerStyle(.navigationLink)
    }
}

struct RoseChangeDayPicker: View {
    @Environment(Localizer.self) private var loc
    @Binding var selection: RoseChangeDay

    var body: some View {
        Picker(loc.string("ui_rose_change_day"), selection: $selection) {
            ForEach(RoseChangeDay.allCases) { day in
                Text(loc.string(day.titleKey)).tag(day)
            }
        }
    }
}

// MARK: - Members (for the zelator)

/// The person who leads the rose writes down the members; the app hands out the mysteries
/// every month and prepares the list to send to the group.
struct RoseMembersView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app

    let roseId: String

    private static let maxMembers = 20

    var body: some View {
        ZStack {
            AuroraBackground(tint: Sessions.roseTint)

            if let rose = app.rose(roseId) {
                Form {
                    Section {
                        Text(loc.string("ui_rose_zelator_hint"))
                            .font(.subheadline)
                    }

                    Section(loc.string("ui_rose_members")) {
                        ForEach(rose.roster.indices, id: \.self) { position in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text("\(position + 1).")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: 3) {
                                    TextField(loc.string("ui_rose_member_placeholder"), text: memberBinding(position))
                                    Text(loc.roseMysteryFullTitle(rose.rosterMystery(at: position)))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                // An invitation with this member's mystery
                                ShareLink(item: loc.roseInviteText(RoseInvite(rose: rose, mystery: rose.rosterMystery(at: position)))) {
                                    Image(systemName: "paperplane")
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel(loc.string("ui_rose_invite"))
                            }
                        }
                        .onDelete { offsets in
                            app.updateRose(roseId) { $0.roster.remove(atOffsets: offsets) }
                        }

                        if rose.roster.count < Self.maxMembers {
                            Button {
                                app.updateRose(roseId) { $0.roster.append("") }
                            } label: {
                                Label(loc.string("ui_rose_add_member"), systemImage: "plus.circle.fill")
                            }
                        }
                    }

                    if !rose.roster.isEmpty {
                        Section {
                            Picker(loc.string("ui_rose_first_member_mystery"), selection: Binding(
                                get: { app.rose(roseId)?.rosterMystery(at: 0) ?? RoseMystery.all[0] },
                                set: { new in app.updateRose(roseId) { $0.setRosterFirstMystery(new) } }
                            )) {
                                ForEach(RoseMystery.all) { mystery in
                                    Text(loc.roseMysteryFullTitle(mystery)).tag(mystery)
                                }
                            }
                            .pickerStyle(.navigationLink)

                            ShareLink(item: loc.roseRosterText(rose)) {
                                Label(loc.string("ui_rose_share_list"), systemImage: "square.and.arrow.up")
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .navigationTitle(loc.string("ui_rose_members"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Safe even while a row is being deleted
    private func memberBinding(_ position: Int) -> Binding<String> {
        Binding(
            get: {
                guard let roster = app.rose(roseId)?.roster, roster.indices.contains(position) else { return "" }
                return roster[position]
            },
            set: { name in
                app.updateRose(roseId) { rose in
                    if rose.roster.indices.contains(position) { rose.roster[position] = name }
                }
            }
        )
    }
}
