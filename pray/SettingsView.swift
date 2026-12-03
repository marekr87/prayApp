import SwiftUI

struct SettingsView: View {
    @Environment(Localizer.self) private var loc
    @Environment(\.dismiss) private var dismiss

    @AppStorage("haptics") private var haptics = true
    @AppStorage("sounds") private var sounds = true
    @AppStorage(PrayerLiveActivity.enabledKey) private var lockScreen = false
    @State private var liveActivitiesDenied = false
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @AppStorage(AppPalette.storageKey) private var palette: AppPalette = .color
    @AppStorage(AppFont.storageKey) private var font: AppFont = .system
    @State private var showFonts = false
    @State private var confirmFactoryReset = false
    @AppStorage(ReminderKeys.dailyOn) private var dailyOn = false
    @AppStorage(ReminderKeys.dailyTime) private var dailyTime = ReminderKeys.defaultDailyTime
    @AppStorage(ReminderKeys.unfinishedOn) private var unfinishedOn = false
    @AppStorage(ReminderKeys.unfinishedTime) private var unfinishedTime = ReminderKeys.defaultUnfinishedTime

    @State private var permissionDenied = false
    @State private var confirmDefaults = false

    /// The language choice is saved immediately and kept after relaunching.
    private func languageBinding(for domain: LanguageDomain) -> Binding<AppLanguage> {
        Binding(
            get: { loc.language(for: domain) },
            set: { loc.select($0, for: domain) }
        )
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(LanguageDomain.allCases) { domain in
                        Picker(selection: languageBinding(for: domain)) {
                            // The system language first, in its own section titled "System"
                            Section(loc.string("ui_appearance_system")) {
                                Text(Localizer.defaultLanguage.nativeName).tag(Localizer.defaultLanguage)
                            }
                            Section {
                                ForEach(AppLanguage.ordered.dropFirst().filter(domain.availableLanguages.contains)) { language in
                                    Text(language.nativeName).tag(language)
                                }
                            }
                        } label: {
                            Label(loc.title(domain.titleKey), systemImage: domain.symbol)
                        }
                        .pickerStyle(.menu)
                    }

                    Button(loc.string("ui_default_language"), role: .destructive) {
                        confirmDefaults = true
                    }
                    .disabled(LanguageDomain.allCases.allSatisfy { loc.language(for: $0) == Localizer.defaultLanguage })
                    // Attached to the button itself, so the question comes out of this row
                    // (the same kind of question as for the factory settings)
                    .confirmationDialog(loc.string("ui_default_language_question"), isPresented: $confirmDefaults,
                                        titleVisibility: .visible) {
                        Button(loc.string("ui_default_language"), role: .destructive) {
                            loc.resetLanguages()
                        }
                    }
                } header: {
                    Text(loc.title("text_language"))
                } footer: {
                    Text(loc.string("ui_defaults_hint"))
                }

                Section {
                    Toggle(loc.string("ui_daily_reminder"), isOn: $dailyOn)
                    if dailyOn {
                        DatePicker(loc.string("ui_time"), selection: timeBinding($dailyTime),
                                   displayedComponents: .hourAndMinute)
                    }

                    Toggle(loc.string("ui_unfinished_reminder"), isOn: $unfinishedOn)
                    if unfinishedOn {
                        DatePicker(loc.string("ui_time"), selection: timeBinding($unfinishedTime),
                                   displayedComponents: .hourAndMinute)
                    }
                } header: {
                    Text(loc.string("ui_notifications"))
                } footer: {
                    Text(permissionDenied ? loc.string("ui_notifications_denied") : loc.string("ui_unfinished_hint"))
                }

                Section(loc.title("text_theme")) {
                    Picker(selection: $appearance) {
                        ForEach(AppAppearance.allCases) { option in
                            Label(loc.string(option.titleKey), systemImage: option.symbol).tag(option)
                        }
                    } label: {
                        Label(loc.title("text_theme"), systemImage: "circle.lefthalf.filled")
                    }
                    .pickerStyle(.menu)

                    Picker(selection: $palette) {
                        ForEach(AppPalette.allCases) { option in
                            Label(loc.string(option.titleKey), systemImage: option.symbol).tag(option)
                        }
                    } label: {
                        Label(loc.string("ui_palette"), systemImage: "paintpalette")
                    }
                    .pickerStyle(.menu)
                }

                Section {
                    // A list that opens in place, with every font shown on a line of a prayer
                    DisclosureGroup(isExpanded: $showFonts) {
                        ForEach(AppFont.allCases) { option in
                            fontRow(option)
                        }
                    } label: {
                        LabeledContent {
                            Text(loc.string(font.titleKey))
                                .appFont(font)
                        } label: {
                            Label(loc.string("ui_font"), systemImage: "textformat")
                        }
                    }
                } footer: {
                    Text(loc.string("ui_font_hint"))
                }

                Section {
                    Toggle(loc.string("ui_lock_screen"), isOn: $lockScreen)
                } footer: {
                    Text(liveActivitiesDenied ? loc.string("ui_live_activities_denied") : loc.string("ui_lock_screen_hint"))
                }
                .onChange(of: lockScreen) { _, isOn in
                    if isOn {
                        // The system switch for Live Activities overrides the app setting
                        liveActivitiesDenied = !PrayerLiveActivity.isAllowedBySystem
                    } else {
                        liveActivitiesDenied = false
                        PrayerLiveActivity.endAll()
                    }
                }

                Section {
                    Toggle(loc.title("text_haptic"), isOn: $haptics)
                    Toggle(loc.string("ui_sounds"), isOn: $sounds)
                } footer: {
                    Text(loc.string("ui_sounds_hint"))
                }
                // When turned on, a sample of how the sounds sound: a click and the “Amen”
                .onChange(of: sounds) { _, isOn in
                    if isOn { SoundPlayer.shared.play([.click, .decadeEnd]) }
                }

                Section {
                    Button(loc.string("ui_factory_reset"), role: .destructive) {
                        confirmFactoryReset = true
                    }
                    .confirmationDialog(loc.string("ui_factory_reset_title"), isPresented: $confirmFactoryReset,
                                        titleVisibility: .visible) {
                        Button(loc.string("ui_factory_reset"), role: .destructive) {
                            FactorySettings.restore(loc)
                            showFonts = false
                        }
                    } message: {
                        Text(loc.string("ui_factory_reset_message"))
                    }
                }

                Section(loc.title("text_about")) {
                    NavigationLink {
                        GuideView()
                    } label: {
                        Label(loc.string("ui_guide"), systemImage: "questionmark.circle")
                    }
                    LabeledContent("Pray", value: version)
                }
            }
            .navigationTitle(loc.title("text_settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                    }
                }
            }
            .onChange(of: dailyOn) { _, isOn in
                updateReminders(enabling: isOn) { dailyOn = false }
            }
            .onChange(of: unfinishedOn) { _, isOn in
                updateReminders(enabling: isOn) { unfinishedOn = false }
            }
            .onChange(of: dailyTime) { Reminders.rescheduleAll(loc) }
            .onChange(of: unfinishedTime) { Reminders.rescheduleAll(loc) }
        }
        .presentationDetents([.medium, .large])
    }

    /// A font option: its name and the beginning of the Our Father, both in that font
    private func fontRow(_ option: AppFont) -> some View {
        Button {
            withAnimation(.smooth) { font = option }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(loc.string(option.titleKey))
                        .font(.body.weight(.semibold))
                    Text(loc.string("holy_father_prayer", for: .rosary))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .appFont(option)

                Spacer(minLength: 0)

                if option == font {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.tint)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(option == font ? .isSelected : [])
    }

    /// Asks for permission when turning on; without permission the toggle is reverted.
    private func updateReminders(enabling: Bool, revert: @escaping () -> Void) {
        Task {
            if enabling {
                let granted = await Reminders.requestPermission()
                permissionDenied = !granted
                if !granted {
                    revert()
                    return
                }
            }
            Reminders.rescheduleAll(loc)
        }
    }

    /// Seconds since midnight ⇄ Date for DatePicker.
    private func timeBinding(_ seconds: Binding<Double>) -> Binding<Date> {
        Binding(
            get: {
                let total = Int(seconds.wrappedValue)
                return Calendar.current.date(bySettingHour: total / 3600, minute: (total % 3600) / 60,
                                             second: 0, of: .now) ?? .now
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                seconds.wrappedValue = Double((parts.hour ?? 0) * 3600 + (parts.minute ?? 0) * 60)
            }
        )
    }
}

// MARK: - Factory settings

/// Puts every setting back as after installing the app. The prayer history, progress
/// and achievements are data, not settings – they stay.
@MainActor
enum FactorySettings {
    /// Every stored setting; removing a key brings back its default value
    static let keys = [
        AppAppearance.storageKey, AppPalette.storageKey, AppFont.storageKey,
        "haptics", "sounds",
        PrayerLiveActivity.enabledKey, PrayerLiveActivity.showsTextKey,
        ReminderKeys.dailyOn, ReminderKeys.dailyTime, ReminderKeys.unfinishedOn, ReminderKeys.unfinishedTime,
        ReminderKeys.roseOn, ReminderKeys.roseTime, RosaryAdditions.modeKey,
        RosaryAdditions.formKey,
    ]

    static func restore(_ loc: Localizer) {
        clearSettings(in: .standard)
        if AppDefaults.store !== UserDefaults.standard { clearSettings(in: AppDefaults.store) }
        // All languages back to the system one (this also reschedules the reminders – now off)
        loc.resetLanguages()
        PrayerLiveActivity.endAll()
        AppAppearance.system.apply()
        AppAppearance.system.applyIcon()
    }

    /// Removes the settings only – separate so the tests can check it on their own store
    static func clearSettings(in defaults: UserDefaults) {
        for key in keys { defaults.removeObject(forKey: key) }
    }
}
