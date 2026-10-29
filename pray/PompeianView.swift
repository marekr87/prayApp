import SwiftUI

/// Pompeian novena: 54 days (27 of petition + 27 of thanksgiving), three rosary parts every day.
struct PompeianView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    @State private var confirmReset = false
    /// The large day number grows with the text size setting
    @ScaledMetric(relativeTo: .largeTitle) private var dayNumberSize: CGFloat = 64

    private let tint = Color(red: 0.88, green: 0.45, blue: 0.64)

    private var progress: PompeianProgress { app.pompeian }

    var body: some View {
        ZStack {
            AuroraBackground(tint: tint)

            ScrollView {
                VStack(spacing: 18) {
                    summary

                    if !progress.isFinished {
                        GlassEffectContainer(spacing: 14) {
                            VStack(spacing: 14) {
                                ForEach(MysterySet.pompeianParts) { set in
                                    partRow(set)
                                }
                            }
                        }
                    }

                    Button {
                        confirmReset = true
                    } label: {
                        Text(loc.string("ui_reset"))
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.glass)
                    .padding(.top, 6)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .foregroundStyle(.primary)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(loc.string("ui_reset"), isPresented: $confirmReset, titleVisibility: .visible) {
            Button(loc.string("ui_reset"), role: .destructive) {
                app.resetPompeian()
            }
        }
    }

    // MARK: Summary

    private var summary: some View {
        VStack(spacing: 12) {
            Text(loc.title("text_pompeian"))
                .font(.system(.title2, weight: .bold))
                .multilineTextAlignment(.center)

            if progress.isFinished {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 44))
                Text(loc.string("ui_completed"))
                    .font(.headline)
            } else {
                Text(loc.string("ui_day").uppercased())
                    .font(.caption.weight(.semibold))
                    .tracking(1.5)
                    .foregroundStyle(Color.primary.opacity(0.7))

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(progress.displayDay)")
                        .font(.system(size: dayNumberSize).weight(.bold))
                        .contentTransition(.numericText())
                    Text("/ \(PompeianProgress.totalDays)")
                        .font(.title3)
                        .foregroundStyle(Color.primary.opacity(0.7))
                }

                Text(loc.string(progress.isPetition ? "ui_petition" : "ui_thanksgiving"))
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .glassEffect(.regular.tint(tint.opacity(0.5)), in: .capsule)
            }

            ProgressView(value: progress.fraction)
                .tint(.primary)
                .padding(.top, 4)
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .glassEffect(.regular.tint(tint.opacity(0.25)), in: .rect(cornerRadius: 32))
        .animation(.smooth, value: progress)
    }

    // MARK: Parts of the day

    private func partRow(_ set: MysterySet) -> some View {
        let done = app.isPompeianPartDone(set)
        let inProgress = SessionProgress.index("pompeian.\(set.rawValue)") > 0

        return NavigationLink(value: Route.pompeianPart(set)) {
            HStack(spacing: 14) {
                Image(systemName: set.symbol)
                    .font(.title3)
                    .frame(width: 48, height: 48)
                    .glassEffect(.regular.tint(set.tint.opacity(0.5)), in: .circle)

                VStack(alignment: .leading, spacing: 2) {
                    Text(loc.string(set.titleKey, for: .pompeian))
                        .font(.system(.headline))
                        .multilineTextAlignment(.leading)
                    if inProgress && !done {
                        Text(loc.string("ui_resume"))
                            .font(.caption)
                            .foregroundStyle(Color.primary.opacity(0.7))
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: done ? "checkmark.circle.fill" : "chevron.right")
                    .font(done ? .title2 : .footnote.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(done ? 1 : 0.6))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 26))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(set.tint.opacity(done ? 0.5 : 0.2)).interactive(), in: .rect(cornerRadius: 26))
    }
}
