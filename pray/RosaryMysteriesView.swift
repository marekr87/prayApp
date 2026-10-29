import SwiftUI

/// Choice of rosary part – the one suggested for today is at the top.
/// The same screen opens the rosary with additions, with a choice of ready or own additions.
struct RosaryMysteriesView: View {
    @Environment(Localizer.self) private var loc
    var withAdditions = false
    @AppStorage(RosaryAdditions.modeKey, store: AppDefaults.store) private var additionsMode = RosaryAdditions.Mode.ready
    @AppStorage(RosaryAdditions.formKey, store: AppDefaults.store) private var additionsForm = RosaryAdditions.Form.full

    private var today: MysterySet { .forToday() }

    private var ordered: [MysterySet] {
        [today] + MysterySet.allCases.filter { $0 != today }
    }

    var body: some View {
        ZStack {
            AuroraBackground(tint: today.tint)

            ScrollView {
                VStack(spacing: 18) {
                    Text(loc.title(withAdditions ? "text_rosary_additions" : "text_rosary"))
                        .font(.system(.largeTitle, weight: .bold))
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)

                    if withAdditions { modePicker }

                    GlassEffectContainer(spacing: 16) {
                        VStack(spacing: 16) {
                            ForEach(ordered) { set in
                                card(for: set)
                                    .accessibilityIdentifier("mysteries.\(set.rawValue)")
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .foregroundStyle(.primary)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Ready additions or own ones, with a short explanation of the chosen mode
    private var modePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(loc.string("ui_additions_mode"), selection: $additionsMode) {
                ForEach(RosaryAdditions.Mode.allCases) { mode in
                    Text(loc.string(mode.titleKey)).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("additions.mode")

            Text(loc.string("\(additionsMode.titleKey)_hint"))
                .font(.footnote)
                .foregroundStyle(Color.primary.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)

            Divider().padding(.vertical, 2)

            // Full: “Holy Mary” on every bead; short: only on the 10th bead
            Picker(loc.string("ui_additions_form"), selection: $additionsForm) {
                ForEach(RosaryAdditions.Form.allCases) { form in
                    Text(loc.string(form.titleKey)).tag(form)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("additions.form")

            Text(loc.string("\(additionsForm.titleKey)_hint"))
                .font(.footnote)
                .foregroundStyle(Color.primary.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(RosaryAdditions.tint.opacity(0.2)), in: .rect(cornerRadius: 24))
        .animation(.smooth, value: additionsMode)
        .animation(.smooth, value: additionsForm)
    }

    private func days(for set: MysterySet) -> String {
        let names = loc.list("days_of_the_week")
        return set.weekdayIndexes
            .compactMap { names.indices.contains($0) ? names[$0].capitalizedFirst : nil }
            .joined(separator: ", ")
    }

    private func badge(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .glassEffect(.regular.tint(tint.opacity(0.6)), in: .capsule)
    }

    private func card(for set: MysterySet) -> some View {
        let isToday = set == today
        let prefix = withAdditions ? RosaryAdditions.idPrefix : "rosary."
        let inProgress = SessionProgress.index("\(prefix)\(set.rawValue)") > 0

        return NavigationLink(value: withAdditions ? Route.additions(set) : Route.rosary(set)) {
            VStack(alignment: .leading, spacing: 12) {
                if isToday || inProgress {
                    HStack(spacing: 8) {
                        if isToday { badge(loc.string("ui_suggested_today"), tint: set.tint) }
                        if inProgress { badge(loc.string("ui_resume"), tint: .white) }
                    }
                }

                HStack(spacing: 12) {
                    Image(systemName: set.symbol)
                        .font(.title2)
                        .frame(width: 44, height: 44)
                        .glassEffect(.regular.tint(set.tint.opacity(0.5)), in: .circle)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(loc.string(set.titleKey, for: .rosary))
                            .font(.system(.title3, weight: .bold))
                            .multilineTextAlignment(.leading)
                        Text(days(for: set))
                            .font(.caption)
                            .foregroundStyle(Color.primary.opacity(0.7))
                    }

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.primary.opacity(0.6))
                }

                VStack(alignment: .leading, spacing: 5) {
                    ForEach(1...5, id: \.self) { number in
                        Text("\(number). \(loc.string(set.mysteryKey(number), for: .rosary))")
                            .font(.footnote)
                            .foregroundStyle(Color.primary.opacity(isToday ? 0.92 : 0.8))
                            .multilineTextAlignment(.leading)
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 28))
        }
        .buttonStyle(.plain)
        .glassEffect(
            .regular.tint(set.tint.opacity(isToday ? 0.5 : 0.2)).interactive(),
            in: .rect(cornerRadius: 28)
        )
    }
}
