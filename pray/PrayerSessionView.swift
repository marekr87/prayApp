import SwiftUI

/// Prayer screen – works for the rosary, the chaplet and Pompeian novena parts.
/// Cards can be swiped or moved with the buttons.
struct PrayerSessionView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    @AppStorage("haptics") private var haptics = true
    @AppStorage("sounds") private var sounds = true
    @AppStorage(AccessibilityKeys.tapToAdvance) private var tapToAdvance = false
    @AppStorage(AccessibilityKeys.autoRead) private var autoRead = false
    @Environment(\.scenePhase) private var scenePhase

    let session: PrayerSession
    /// Called when the prayer is finished; `true` when it was only marked as prayed outside the app
    let onFinish: (_ outsideApp: Bool) -> Void

    @State private var index: Int
    @State private var showStepPicker = false
    @State private var confirmOutsideApp = false
    /// The current praying – changes when the prayer is started again, so cards with additions start afresh
    @State private var runSeed: UInt64 = 0
    /// The own addition being written in the small window (nil when it is closed)
    @State private var editing: AdditionEdit?
    /// Bumped after writing an addition, so the cards show the new text
    @State private var additionsVersion = 0

    init(session: PrayerSession, onFinish: @escaping (_ outsideApp: Bool) -> Void) {
        self.session = session
        self.onFinish = onFinish
        let saved = SessionProgress.index(session.id)
        _index = State(initialValue: min(max(saved, 0), session.steps.count - 1))
        _intentionId = State(initialValue: IntentionChoice.chosen(for: session.id))
    }

    /// The intention this prayer is offered for (kept until the prayer is finished)
    @State private var intentionId: UUID?
    /// Reading aloud: each step is read and the prayer moves on by itself
    @State private var readingAloud = false
    @State private var showNoVoice = false
    /// Counting with a rosary in hand: a dark screen, a tap anywhere is the next bead
    @State private var counting = false

    private var language: AppLanguage { loc.language(for: session.domain) }

    /// What is read for a step: for the announcement of a mystery its name and the meditation,
    /// otherwise the prayer itself (with the addition in the rosary with additions)
    private var spokenText: String {
        let body = loc.stepBody(step, in: session)
        return step.isAnnouncement ? "\(content(step.titleKey)). \(body)" : body
    }

    private func toggleReading() {
        guard PrayerReader.voice(for: language) != nil else {
            showNoVoice = true
            return
        }
        readingAloud.toggle()
        if readingAloud { readCurrentStep() } else { stopReading() }
    }

    private func stopReading() {
        readingAloud = false
        PrayerReader.shared.stop()
        PrayerReader.shared.clearNowPlaying()
    }

    /// The buttons of the Lock Screen and headphones: pause, go on, the next or the previous step
    private func handle(_ command: PrayerReader.Command) {
        switch command {
        case .pause:
            if readingAloud {
                readingAloud = false
                PrayerReader.shared.stop()
            } else {
                readingAloud = true
                readCurrentStep()
            }
        case .resume:
            if !readingAloud {
                readingAloud = true
                readCurrentStep()
            }
        case .next:
            if !isLast { withAnimation(.smooth) { index += 1 } }
        case .previous:
            if !isFirst { withAnimation(.smooth) { index -= 1 } }
        }
    }

    private func readCurrentStep() {
        let readStep = index
        PrayerReader.shared.showNowPlaying(prayer: loc.title(session.titleKey), step: content(step.titleKey),
                                          index: index, count: session.steps.count) { handle($0) }
        PrayerReader.shared.read(spokenText, in: language) {
            // Moves on only from the step that was read – not when the user has already moved on
            guard readingAloud, index == readStep else { return }
            if isLast {
                // The prayer is finished by the user, as always
                stopReading()
            } else {
                withAnimation(.smooth) { index += 1 }
            }
        }
    }

    private var intentionText: String? {
        intentionId.flatMap { id in app.intentions.first { $0.id == id }?.text }
    }

    private var step: PrayerStep { session.steps[index] }
    private var isFirst: Bool { index == 0 }
    private var isLast: Bool { index == session.steps.count - 1 }

    /// Prayer text – in the language chosen for this prayer
    private func content(_ key: String) -> String { loc.string(key, for: session.domain) }

    var body: some View {
        ZStack {
            PrayerBackground(tint: session.tint)

            VStack(spacing: 16) {
                header
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .padding(.horizontal, 20)

                if let intentionText {
                    ChosenIntentionLabel(text: intentionText)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .padding(.horizontal, 20)
                        .transition(.blurReplace)
                }

                if let total = step.beadTotal {
                    BeadTracker(count: total, filled: step.beadFilled, tint: session.tint)
                        .transition(.blurReplace)
                }

                pages
                    // A tap on the text goes on – easier than aiming at the button or swiping
                    .simultaneousGesture(TapGesture().onEnded { if tapToAdvance, editing == nil { advance() } })

                controls
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .padding(.horizontal, 20)
            }
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .foregroundStyle(.primary)
        // The small window for an own addition, in the middle of the screen above the cards
        .overlay {
            if let edit = editing {
                AdditionEditor(edit: edit, tint: session.tint) {
                    withAnimation(.snappy(duration: 0.25)) { editing = nil }
                    additionsVersion += 1
                    PrayerLiveActivity.update(session: session, index: index, loc: loc)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        .environment(\.editAddition, EditAdditionAction(sessionId: session.id) { edit in
            withAnimation(.snappy(duration: 0.25)) { editing = edit }
        })
        .navigationBarTitleDisplayMode(.inline)
        .animation(.smooth, value: intentionId)
        .toolbar {
            // The intention to offer the prayer for
            ToolbarItem(placement: .topBarTrailing) {
                IntentionMenu(sessionId: session.id, chosen: $intentionId)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: toggleReading) {
                    Image(systemName: readingAloud ? "speaker.wave.2.fill" : "speaker.wave.2")
                        .symbolEffect(.variableColor.iterative, isActive: readingAloud)
                }
                .accessibilityLabel(loc.string(readingAloud ? "ui_stop_reading" : "ui_read_aloud"))
            }
            // The rest in one menu of our own – with too many buttons iOS hides them in an overflow
            // menu that did not open on smaller iPhones
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        counting = true
                    } label: {
                        Label(loc.string("ui_counter_mode"), systemImage: "hand.tap")
                    }
                    Button {
                        withAnimation(.smooth) { index = 0 }
                    } label: {
                        Label(loc.string("ui_reset"), systemImage: "arrow.counterclockwise")
                    }
                    // Prayed elsewhere (e.g. in church) – mark it without going through the steps
                    Button {
                        confirmOutsideApp = true
                    } label: {
                        Label(loc.string("ui_mark_prayed"), systemImage: "checkmark.seal")
                    }
                    // The language of the app and of all prayers
                    LanguageMenu()
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel(loc.string("ui_more"))
            }
        }
        // An alert in the middle with Cancel – a dialog from a menu item became a popover without it
        .alert(loc.string("ui_mark_prayed_title"), isPresented: $confirmOutsideApp) {
            Button(loc.string("ui_cancel"), role: .cancel) {}
            Button(loc.string("ui_mark_prayed_confirm")) { finish(outsideApp: true) }
        } message: {
            Text(loc.string("ui_mark_prayed_message"))
        }
        .animation(.smooth, value: step.beadTotal)
        .sensoryFeedback(trigger: index) { old, new in
            guard haptics else { return nil }
            // A stronger tap at the start of a new decade – counting without looking
            let newDecade = session.steps.indices.contains(new) && session.steps.indices.contains(old)
                && session.steps[new].decade != nil && session.steps[new].decade != session.steps[old].decade
            return .impact(weight: newDecade ? .heavy : .light)
        }
        // VoiceOver: a two-finger double tap goes to the next step
        .accessibilityAction(.magicTap) { advance() }
        .onChange(of: index) { oldValue, newValue in
            // A change that is already saved came from the Lock Screen – no sound for it
            let fromLockScreen = SessionProgress.index(session.id) == newValue
            if sounds, !fromLockScreen,
               session.steps.indices.contains(oldValue), session.steps.indices.contains(newValue) {
                SoundPlayer.shared.play(PrayerSound.forTransition(from: session.steps[oldValue],
                                                                  to: session.steps[newValue]))
            }
            SessionProgress.saveInBackground(session.id, newValue)
            // Going back to the start (e.g. the reset button) counts as a new start
            SessionProgress.markStarted(session.id, at: newValue)
            let seed = RosaryAdditions.seed(for: session.id)
            if runSeed != seed { runSeed = seed }
            PrayerLiveActivity.update(session: session, index: newValue, loc: loc)
            // Reading aloud follows the card – also when the user moves on by hand
            if readingAloud { readCurrentStep() }
        }
        // Latin has no voice in iOS at all – its own message; other languages can get a voice in Settings
        .alert(loc.string(language == .latin ? "ui_no_voice_latin_title" : "ui_no_voice_title"), isPresented: $showNoVoice) {
            Button(loc.string("ui_done"), role: .cancel) {}
        } message: {
            Text(loc.string(language == .latin ? "ui_no_voice_latin_message" : "ui_no_voice_message"))
        }
        // Steps changed with the Lock Screen buttons
        .task {
            for await note in NotificationCenter.default.notifications(named: .prayerLiveActivityMoved) {
                guard (note.object as? String) == session.id else { continue }
                syncWithSavedProgress()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { syncWithSavedProgress() }
            // Reading aloud goes on with the screen locked – the Lock Screen shows the prayer
            // with its buttons (background audio)
            // The reminder about an unfinished prayer matters only once the prayer is left,
            // so it is scheduled then – not on every step while moving between cards
            if phase == .background { Reminders.refreshUnfinished(loc) }
        }
        .fullScreenCover(isPresented: $counting) {
            BeadCounterView(session: session, index: $index) {
                if isLast {
                    // The summary comes after the counting screen has closed
                    counting = false
                    Task {
                        try? await Task.sleep(for: .milliseconds(400))
                        advance()
                    }
                } else {
                    advance()
                }
            }
            .appStyle()
        }
        .sheet(isPresented: $showStepPicker) {
            StepPickerView(session: session, current: index) { newIndex in
                withAnimation(.smooth) { index = newIndex }
            }
            .appStyle()
        }
        // The audio gets ready after the screen has slid in, so the first click does not
        // start it in the middle of moving to the next card
        .task {
            guard sounds else { return }
            try? await Task.sleep(for: .milliseconds(500))
            SoundPlayer.shared.prepare()
        }
        .onAppear {
            SessionProgress.markStarted(session.id, at: index)
            runSeed = RosaryAdditions.seed(for: session.id)
            UIApplication.shared.isIdleTimerDisabled = true
            PrayerLiveActivity.start(session: session, index: index, loc: loc)
            // Reading aloud at once, when chosen in the accessibility settings
            if autoRead, !readingAloud, PrayerReader.voice(for: language) != nil {
                readingAloud = true
                readCurrentStep()
            }
        }
        .onDisappear {
            stopReading()
            UIApplication.shared.isIdleTimerDisabled = false
            PrayerLiveActivity.prayerClosed(sessionId: session.id)
            Reminders.refreshUnfinished(loc)
        }
    }

    /// Picks up progress saved outside this screen (Lock Screen buttons)
    private func syncWithSavedProgress() {
        let saved = min(max(SessionProgress.index(session.id), 0), session.steps.count - 1)
        if saved != index { withAnimation(.smooth) { index = saved } }
    }

    // MARK: Header

    private var subheading: String? {
        guard let decade = step.decade else { return nil }
        if let set = session.mysterySet {
            return "\(decade). \(content(set.mysteryKey(decade)))"
        }
        return "\(decade) / 5"
    }

    /// "Fruit: Humility" – only for rosary decades
    private func fruit(for step: PrayerStep) -> String? {
        guard let decade = step.decade, let set = session.mysterySet else { return nil }
        return "\(content("ui_fruit")): \(content(set.fruitKey(decade)))"
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(loc.title(session.titleKey), systemImage: session.symbol)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                // Tapping the counter opens the step list
                Button { showStepPicker = true } label: {
                    HStack(spacing: 4) {
                        Text("\(index + 1) / \(session.steps.count)")
                            .contentTransition(.numericText())
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.bold))
                    }
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Color.primary.opacity(0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .capsule)
                .accessibilityLabel("\(loc.string("ui_go_to_step")): \(index + 1) / \(session.steps.count)")
            }

            if let set = session.mysterySet {
                Text(content(set.titleKey))
                    .font(.caption.weight(.semibold))
                    .tracking(1)
                    .foregroundStyle(Color.primary.opacity(0.7))
            }

            if let subheading {
                Text(subheading)
                    .font(.system(.callout, weight: .semibold))
                    .lineLimit(2)
                    .transition(.blurReplace)
            }

            if let fruit = fruit(for: step) {
                Label(fruit, systemImage: "leaf.fill")
                    .font(.footnote)
                    .foregroundStyle(Color.primary.opacity(0.8))
                    .lineLimit(2)
                    .transition(.blurReplace)
            }

            ProgressView(value: Double(index + 1), total: Double(session.steps.count))
                .tint(.primary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(session.tint.opacity(0.25)), in: .rect(cornerRadius: 28))
        .animation(.smooth, value: subheading)
    }

    // MARK: Cards (swipeable)

    /// The cards, one page each. Every card is a view of its own that compares equal while its step
    /// does not change – moving to the next step then redraws two cards, not all 81 of the rosary.
    private var pages: some View {
        TabView(selection: $index) {
            ForEach(session.steps) { step in
                PrayerCard(step: step, session: session, runSeed: runSeed, additionsVersion: additionsVersion)
                    .equatable()
                    .padding(.horizontal, 20)
                    .tag(step.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .accessibilityIdentifier("session.pages")
    }

    // MARK: Buttons

    private var controls: some View {
        // Two equal arrow buttons: back (glass) and next (highlighted in the prayer color).
        // On the last step the right button shows a label so that finishing is unambiguous.
        GlassEffectContainer(spacing: 16) {
            HStack(spacing: 14) {
                Button {
                    withAnimation(.smooth) { index -= 1 }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .controlSize(.extraLarge)
                .disabled(isFirst)
                .accessibilityLabel(loc.string("ui_back"))

                Button(action: advance) {
                    Group {
                        if isLast {
                            Label(loc.string("ui_finish"), systemImage: "checkmark")
                                .font(.headline)
                        } else {
                            Image(systemName: "chevron.right")
                                .font(.title3.weight(.semibold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 30)
                    .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.extraLarge)
                .tint(session.tint)
                .accessibilityLabel(isLast ? loc.string("ui_finish") : loc.string("ui_next"))
            }
            .animation(.smooth, value: isLast)
        }
    }

    private func advance() {
        if isLast {
            finish(outsideApp: false)
        } else {
            withAnimation(.smooth) { index += 1 }
        }
    }

    private func finish(outsideApp: Bool) {
        if sounds { SoundPlayer.shared.play(.finish) }
        // First write to the log (it needs the start date), then clear the progress
        onFinish(outsideApp)
        SessionProgress.clear(session.id)
        // Own additions belong to this praying only – the next one starts with empty fields
        AppDefaults.store.removeObject(forKey: RosaryAdditions.Run(sessionId: session.id, seed: 0).storageKey)
        Reminders.refreshUnfinished(loc)
    }
}

// MARK: - One card

/// One step of the prayer. A view of its own, so only cards whose content really changed are redrawn.
private struct PrayerCard: View, Equatable {
    @Environment(Localizer.self) private var loc

    let step: PrayerStep
    let session: PrayerSession
    /// The current praying and the version of own additions – the additions are drawn again when they change
    let runSeed: UInt64
    let additionsVersion: Int

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.step == rhs.step && lhs.session.id == rhs.session.id
            && lhs.session.additionsMode == rhs.session.additionsMode
            && lhs.session.additionsForm == rhs.session.additionsForm
            && lhs.runSeed == rhs.runSeed && lhs.additionsVersion == rhs.additionsVersion
    }

    private func content(_ key: String) -> String { loc.string(key, for: session.domain) }

    /// "Fruit: Humility" – on the announcement of a rosary decade
    private var fruit: String? {
        guard let decade = step.decade, let set = session.mysterySet else { return nil }
        return "\(content("ui_fruit")): \(content(set.fruitKey(decade)))"
    }

    var body: some View {
        let announcement = step.isAnnouncement

        ScrollView {
            VStack(spacing: 16) {
                if step.isOptional {
                    Text(loc.string("ui_optional"))
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .glassEffect(.regular, in: .capsule)
                }

                if announcement, let decade = step.decade {
                    Text("\(decade) / 5")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .glassEffect(.regular, in: .capsule)
                }

                Text(content(step.titleKey))
                    .prayerFont(announcement ? .title1 : .title2, weight: .bold)
                    .multilineTextAlignment(.center)

                if announcement, let fruit {
                    Label(fruit, systemImage: "leaf.fill")
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .glassEffect(.regular.tint(session.tint.opacity(0.45)), in: .capsule)
                }

                if let parts = loc.hailMaryParts(for: step, in: session) {
                    // Rosary with additions: the addition on its own card between the parts of the Hail Mary
                    HailMaryWithAddition(step: step, session: session, first: parts.first,
                                         rest: loc.includesRest(step, in: session) ? parts.rest : nil)
                        .id("\(runSeed).\(additionsVersion)")
                } else {
                    Text(loc.stepBody(step, in: session))
                        .prayerFont(announcement ? .body : .title3)
                        .lineSpacing(6)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(PrayerCardBackground(cornerRadius: 36))
    }
}

// MARK: - Step list

/// All prayer steps in sections; tapping one jumps to that step.
struct StepPickerView: View {
    @Environment(Localizer.self) private var loc
    @Environment(\.dismiss) private var dismiss

    let session: PrayerSession
    let current: Int
    let onSelect: (Int) -> Void

    private func content(_ key: String) -> String { loc.string(key, for: session.domain) }

    private func title(for section: StepSection) -> String {
        loc.sectionTitle(section.kind, in: session)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    ForEach(session.sections) { section in
                        Section(title(for: section)) {
                            ForEach(section.steps) { step in
                                row(step)
                                    .id(step.id)
                            }
                        }
                    }
                }
                .onAppear { proxy.scrollTo(current, anchor: .center) }
            }
            .navigationTitle(loc.string("ui_go_to_step"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .tint(session.tint)
    }

    private func row(_ step: PrayerStep) -> some View {
        let isCurrent = step.id == current
        let isDone = step.id < current

        return Button {
            onSelect(step.id)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isCurrent ? "arrow.right.circle.fill" : (isDone ? "checkmark.circle.fill" : "circle"))
                    .foregroundStyle(isCurrent || isDone ? session.tint : .secondary)
                    .imageScale(.large)

                VStack(alignment: .leading, spacing: 2) {
                    Text(content(step.titleKey))
                        .font(isCurrent ? .body.weight(.semibold) : .body)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    if let beads = session.beadLabel(for: step) {
                        Text(beads)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 0)

                Text("\(step.id + 1)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .listRowBackground(isCurrent ? session.tint.opacity(0.25) : nil)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

// MARK: - Beads

struct BeadTracker: View {
    let count: Int
    let filled: Int
    let tint: Color
    /// "4 / 10" under the beads (the counting mode shows its own large number)
    var showsCount = true

    var body: some View {
        VStack(spacing: 4) {
            beads
            if showsCount {
                Text("\(filled) / \(count)")
                    .font(.footnote.monospacedDigit().weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.7))
                    .contentTransition(.numericText())
                    .animation(.snappy, value: filled)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(filled) / \(count)")
    }

    private var beads: some View {
        GlassEffectContainer(spacing: 5) {
            HStack(spacing: 5) {
                ForEach(1...count, id: \.self) { number in
                    let isDone = number <= filled
                    let isCurrent = number == filled

                    Circle()
                        .fill(.clear)
                        .frame(width: 24, height: 24)
                        .glassEffect(
                            isDone ? .regular.tint(tint) : .clear,
                            in: .circle
                        )
                        .scaleEffect(isCurrent ? 1.25 : 1)
                        .animation(.bouncy, value: filled)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
