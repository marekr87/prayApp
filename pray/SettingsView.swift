import SwiftUI

struct SettingsView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    @AppStorage(SyncKeys.enabled) private var iCloudSync = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("haptics") private var haptics = true
    @AppStorage("sounds") private var sounds = true
    @AppStorage(AmbientSound.storageKey) private var ambient = AmbientSound.off.rawValue
    @AppStorage(AccessibilityKeys.textScale) private var textScale = 1.0
    @AppStorage(AccessibilityKeys.readingMode) private var readingMode = false
    @AppStorage(AccessibilityKeys.boldText) private var boldText = false
    @AppStorage(AccessibilityKeys.tapToAdvance) private var tapToAdvance = false
    @AppStorage(AccessibilityKeys.speechRate) private var speechRate = 1.0
    @AppStorage(AccessibilityKeys.autoRead) private var autoRead = false
    @AppStorage(PrayerLiveActivity.enabledKey) private var lockScreen = false
    @State private var liveActivitiesDenied = false
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @AppStorage(AppPalette.storageKey) private var palette: AppPalette = .color
    @AppStorage(AppFont.storageKey) private var font: AppFont = .system
    @State private var showFonts = false
    /// The Home Screen icon – read from the system when settings open
    @State private var icon = AppIconChoice.current
    @State private var confirmFactoryReset = false
    @AppStorage(ReminderKeys.dailyOn) private var dailyOn = false
    @AppStorage(ReminderKeys.dailyTime) private var dailyTime = ReminderKeys.defaultDailyTime
    @AppStorage(ReminderKeys.unfinishedOn) private var unfinishedOn = false
    @AppStorage(ReminderKeys.angelusOn) private var angelusOn = false
    @AppStorage(ReminderKeys.angelusTime) private var angelusTime = ReminderKeys.defaultAngelusTime
    @AppStorage(ReminderKeys.saintOn) private var saintOn = false
    @AppStorage(ReminderKeys.saintTime) private var saintTime = ReminderKeys.defaultSaintTime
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

                    Toggle(loc.string("ui_angelus_reminder"), isOn: $angelusOn)
                    if angelusOn {
                        DatePicker(loc.string("ui_time"), selection: timeBinding($angelusTime),
                                   displayedComponents: .hourAndMinute)
                    }

                    Toggle(loc.string("ui_saint_reminder"), isOn: $saintOn)
                    if saintOn {
                        DatePicker(loc.string("ui_time"), selection: timeBinding($saintTime),
                                   displayedComponents: .hourAndMinute)
                    }
                } header: {
                    Text(loc.string("ui_notifications"))
                } footer: {
                    Text(permissionDenied ? loc.string("ui_notifications_denied")
                         : "\(loc.string("ui_unfinished_hint"))\n\(loc.string("ui_angelus_hint"))\n\(loc.string("ui_saint_reminder_hint"))")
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

                    iconChooser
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

                accessibilitySection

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
                    Picker(selection: $ambient) {
                        ForEach(AmbientSound.allCases) { option in
                            Label(loc.string(option.titleKey), systemImage: option.symbol).tag(option.rawValue)
                        }
                    } label: {
                        Label(loc.string("ui_ambient"), systemImage: "waveform")
                    }
                    .pickerStyle(.menu)
                } footer: {
                    Text("\(loc.string("ui_sounds_hint"))\n\(loc.string("ui_ambient_hint"))")
                }
                // A few seconds of the chosen background
                .onChange(of: ambient) { _, value in
                    let sound = AmbientSound(rawValue: value) ?? .off
                    AmbientPlayer.shared.start(sound)
                    Task {
                        try? await Task.sleep(for: .seconds(3))
                        if AmbientPlayer.shared.playing == sound { AmbientPlayer.shared.stop() }
                    }
                }
                // When turned on, a sample of how the sounds sound: a click and the “Amen”
                .onChange(of: sounds) { _, isOn in
                    if isOn { SoundPlayer.shared.play([.click, .decadeEnd]) }
                }

                // The prayer data on all the user's devices, through their own iCloud
                Section {
                    Toggle(isOn: Binding(
                        get: { iCloudSync },
                        set: { iCloudSync = $0; CloudSync.shared.setEnabled($0, app: app) }
                    )) {
                        Label(loc.string("ui_icloud_sync"), systemImage: "icloud")
                    }
                } footer: {
                    Text(iCloudSync && !CloudSync.shared.isAvailable
                         ? loc.string("ui_icloud_unavailable") : loc.string("ui_icloud_hint"))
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
                            icon = .purple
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
            .onChange(of: angelusOn) { _, isOn in
                updateReminders(enabling: isOn) { angelusOn = false }
            }
            .onChange(of: angelusTime) { Reminders.scheduleAngelus(loc) }
            .onChange(of: saintOn) { _, isOn in
                updateReminders(enabling: isOn) { saintOn = false }
            }
            .onChange(of: saintTime) { Reminders.scheduleSaints(loc) }
            .onChange(of: dailyTime) { Reminders.rescheduleAll(loc) }
            .onChange(of: unfinishedTime) { Reminders.rescheduleAll(loc) }
            // The icon may have changed while the app was away (e.g. leaving during the iOS alert)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { icon = .current }
            }
        }
        .presentationDetents([.medium, .large])
    }

    /// The Home Screen icon: the four icons side by side, the chosen one marked
    private var iconChooser: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(loc.string("ui_icon"), systemImage: "app")
            HStack(alignment: .top, spacing: 8) {
                ForEach(AppIconChoice.allCases) { option in
                    iconButton(option)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func iconButton(_ option: AppIconChoice) -> some View {
        let selected = option == icon
        return Button {
            selectIcon(option)
        } label: {
            VStack(spacing: 6) {
                Image(option.previewName)
                    .resizable()
                    .frame(width: 56, height: 56)
                    .clipShape(.rect(cornerRadius: 13, style: .continuous))
                    .padding(3)
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 2.5)
                    }
                Text(loc.string(option.titleKey))
                    .font(.caption)
                    .foregroundStyle(selected ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(loc.string(option.titleKey))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// Marks the choice right away, then shows the icon the system actually has
    private func selectIcon(_ option: AppIconChoice) {
        icon = option
        option.apply { icon = .current }
    }

    /// A font option: its name and the beginning of the Our Father, both in that font
    // MARK: Accessibility

    /// For people who see or hear less, or find small buttons hard – on top of the system settings
    private var accessibilitySection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Label(loc.string("ui_prayer_text_size"), systemImage: "textformat.size")
                HStack {
                    Image(systemName: "textformat.size.smaller")
                        .accessibilityHidden(true)
                    Slider(value: $textScale, in: AccessibilityKeys.textScaleRange, step: 0.05)
                        .accessibilityLabel(loc.string("ui_prayer_text_size"))
                        .accessibilityValue("\(Int((textScale * 100).rounded())) %")
                    Image(systemName: "textformat.size.larger")
                        .accessibilityHidden(true)
                }
                // A sample: the beginning of the Hail Mary in the language of the rosary
                Text(sampleText)
                    .prayerFont(.title3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 4)

            Toggle(isOn: $readingMode) {
                Label(loc.string("ui_reading_mode"), systemImage: "circle.lefthalf.filled")
            }
            Toggle(isOn: $boldText) {
                Label(loc.string("ui_bold_prayers"), systemImage: "bold")
            }
            Toggle(isOn: $tapToAdvance) {
                Label(loc.string("ui_tap_to_advance"), systemImage: "hand.tap")
            }

            VStack(alignment: .leading, spacing: 10) {
                Label(loc.string("ui_speech_rate"), systemImage: "speaker.wave.2")
                HStack {
                    Image(systemName: "tortoise")
                        .accessibilityHidden(true)
                    Slider(value: $speechRate, in: AccessibilityKeys.speechRateRange, step: 0.1)
                        .accessibilityLabel(loc.string("ui_speech_rate"))
                        .accessibilityValue("\(Int((speechRate * 100).rounded())) %")
                    Image(systemName: "hare")
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 4)
            Toggle(isOn: $autoRead) {
                Label(loc.string("ui_auto_read"), systemImage: "play.circle")
            }
        } header: {
            Text(loc.string("ui_accessibility"))
        } footer: {
            Text(loc.string("ui_accessibility_hint"))
        }
    }

    private var sampleText: String {
        let hailMary = loc.string("hail_mary_prayer", for: .rosary)
        return hailMary.split(separator: ",").first.map(String.init) ?? hailMary
    }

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
        "haptics", "sounds", AmbientSound.storageKey,
        PrayerLiveActivity.enabledKey, PrayerLiveActivity.showsTextKey,
        ReminderKeys.dailyOn, ReminderKeys.dailyTime, ReminderKeys.unfinishedOn, ReminderKeys.unfinishedTime,
        ReminderKeys.roseOn, ReminderKeys.roseTime, ReminderKeys.angelusOn, ReminderKeys.angelusTime,
        ReminderKeys.saintOn, ReminderKeys.saintTime,
        SyncKeys.enabled,
        RosaryAdditions.modeKey,
        RosaryAdditions.formKey,
    ] + AccessibilityKeys.all

    static func restore(_ loc: Localizer) {
        clearSettings(in: .standard)
        if AppDefaults.store !== UserDefaults.standard { clearSettings(in: AppDefaults.store) }
        // All languages back to the system one (this also reschedules the reminders – now off)
        loc.resetLanguages()
        PrayerLiveActivity.endAll()
        AppAppearance.system.apply()
        AppIconChoice.purple.apply()
        CloudSync.shared.stop()
    }

    /// Removes the settings only – separate so the tests can check it on their own store
    static func clearSettings(in defaults: UserDefaults) {
        for key in keys { defaults.removeObject(forKey: key) }
    }
}
