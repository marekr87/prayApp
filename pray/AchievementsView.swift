import SwiftUI

// MARK: - Achievement list

struct AchievementsView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selected: AchievementStatus?

    private let tint = Color(red: 0.95, green: 0.74, blue: 0.30)

    private var columns: [GridItem] {
        // One column at very large text sizes, otherwise as many as fit
        typeSize.isAccessibilitySize
            ? [GridItem(.flexible())]
            : [GridItem(.adaptive(minimum: 150), spacing: 14)]
    }

    var body: some View {
        let statuses = Achievements.all.compactMap { app.achievements[$0.id] }
        let unlocked = statuses.filter(\.isUnlocked).count

        ZStack {
            AuroraBackground(tint: tint)

            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 6) {
                        Text(loc.string("ui_achievements"))
                            .font(.system(.largeTitle, weight: .bold))
                        Text("\(loc.string("ui_unlocked")): \(unlocked) / \(statuses.count)")
                            .font(.subheadline)
                            .foregroundStyle(Color.primary.opacity(0.75))
                        ProgressView(value: Double(unlocked), total: Double(max(statuses.count, 1)))
                            .tint(.primary)
                            .frame(maxWidth: 240)
                    }

                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(statuses, id: \.achievement.id) { status in
                            Button { selected = status } label: {
                                AchievementTile(status: status)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .foregroundStyle(.primary)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selected) { status in
            AchievementDetailView(status: status).appStyle()
        }
    }
}

extension AchievementStatus: Identifiable {
    var id: String { achievement.id }
}

// MARK: - Badge

struct AchievementBadge: View {
    let achievement: Achievement
    let unlocked: Bool
    var size: CGFloat = 64

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Image(systemName: unlocked ? achievement.symbol : "lock.fill")
                .font(.system(size: size * 0.42, weight: .semibold))
                // White on the tinted glass; a locked badge uses the regular text color
                .foregroundStyle(unlocked ? Color.white : Color.primary.opacity(0.55))
                .frame(width: size, height: size)
                .glassEffect(unlocked ? .regular.tint(achievement.tint.opacity(0.75)) : .clear, in: .circle)

            if achievement.showsTarget {
                Text("\(achievement.target)")
                    .font(.system(size: size * 0.2, weight: .bold).monospacedDigit())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .glassEffect(.regular.tint(achievement.tint.opacity(unlocked ? 0.9 : 0.3)), in: .capsule)
                    .offset(x: 4, y: 4)
            }
        }
    }
}

struct AchievementTile: View {
    @Environment(Localizer.self) private var loc
    let status: AchievementStatus

    var body: some View {
        VStack(spacing: 10) {
            AchievementBadge(achievement: status.achievement, unlocked: status.isUnlocked)

            Text(loc.achievementTitle(status.achievement))
                .font(.system(.headline))
                .multilineTextAlignment(.center)

            Text(loc.achievementDescription(status.achievement))
                .font(.caption)
                .foregroundStyle(Color.primary.opacity(0.75))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if status.isUnlocked, let date = status.unlockedAt {
                Text(loc.format(date, Date.FormatStyle().day().month(.abbreviated).year()))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.8))
            } else if status.achievement.target > 1 {
                VStack(spacing: 4) {
                    ProgressView(value: status.fraction).tint(.primary)
                    Text("\(status.value) / \(status.achievement.target)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(Color.primary.opacity(0.7))
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassEffect(
            .regular.tint(status.achievement.tint.opacity(status.isUnlocked ? 0.28 : 0.06)).interactive(),
            in: .rect(cornerRadius: 26)
        )
        .opacity(status.isUnlocked ? 1 : 0.8)
    }
}

// MARK: - Details and sharing

struct AchievementDetailView: View {
    @Environment(Localizer.self) private var loc
    @Environment(\.dismiss) private var dismiss
    let status: AchievementStatus
    /// Where the achievement was earned, e.g. the name of a rose (shown and shared with it)
    var context: String? = nil

    @State private var shareImage: Image?

    private var title: String { loc.achievementTitle(status.achievement) }
    private var description: String {
        let text = loc.achievementDescription(status.achievement)
        return context.map { "\(text)\n\($0)" } ?? text
    }
    private var shareText: String {
        let text = "🏅 \(title) – \(loc.achievementDescription(status.achievement))"
        return context.map { "\(text) · \($0) · Pray" } ?? "\(text) · Pray"
    }

    var body: some View {
        ZStack {
            AuroraBackground(tint: status.achievement.tint)

            VStack(spacing: 18) {
                Spacer(minLength: 0)

                AchievementBadge(achievement: status.achievement, unlocked: status.isUnlocked, size: 120)

                Text(title)
                    .font(.system(.title, weight: .bold))
                    .multilineTextAlignment(.center)

                Text(description)
                    .font(.body)
                    .foregroundStyle(Color.primary.opacity(0.85))
                    .multilineTextAlignment(.center)

                if let date = status.unlockedAt {
                    Text(loc.format(date, Date.FormatStyle().day().month(.wide).year()))
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .glassEffect(.regular, in: .capsule)
                } else {
                    VStack(spacing: 6) {
                        ProgressView(value: status.fraction).tint(.primary)
                        Text("\(status.value) / \(status.achievement.target)")
                            .font(.footnote.monospacedDigit())
                    }
                    .frame(maxWidth: 220)
                }

                Spacer(minLength: 0)

                if status.isUnlocked, let shareImage {
                    ShareLink(
                        item: shareImage,
                        subject: Text(title),
                        message: Text(shareText),
                        preview: SharePreview(title, image: shareImage)
                    ) {
                        Label(loc.string("ui_share"), systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 30)
                    }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.extraLarge)
                    .tint(status.achievement.tint)
                }
            }
            .padding(24)
        }
        .foregroundStyle(.primary)
        .presentationDetents([.medium, .large])
        .task(id: loc.language) { renderShareImage() }
    }

    /// Image for sharing (without the glass effect – ImageRenderer does not draw it).
    private func renderShareImage() {
        guard status.isUnlocked else { return }
        let card = ShareCard(
            symbol: status.achievement.symbol,
            tint: status.achievement.tint,
            title: title,
            subtitle: description,
            caption: status.unlockedAt.map { loc.format($0, Date.FormatStyle().day().month(.wide).year()) }
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let uiImage = renderer.uiImage {
            shareImage = Image(uiImage: uiImage)
        }
    }
}

/// 1080×1080 px image for sharing.
struct ShareCard: View {
    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String
    let caption: String?

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [tint.mix(with: .black, by: 0.35), tint.mix(with: .black, by: 0.8)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            Circle()
                .fill(.white.opacity(0.08))
                .frame(width: 300, height: 300)
                .offset(x: 120, y: -130)

            VStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 54, weight: .semibold))
                    .frame(width: 112, height: 112)
                    .background(Circle().fill(tint.opacity(0.55)))
                    .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 1.5))

                Text(title)
                    .font(.system(size: 30, weight: .bold))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)

                Text(subtitle)
                    .font(.system(size: 17))
                    .multilineTextAlignment(.center)
                    // Wrap instead of truncating (without this ImageRenderer renders a single line)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(0.85)

                if let caption {
                    Text(caption)
                        .font(.system(size: 14, weight: .semibold))
                        .opacity(0.7)
                }

                Spacer().frame(height: 6)

                // App mark: the same Latin cross as on the title screen and the home screen
                HStack(spacing: 7) {
                    LatinCross()
                        .fill(LinearGradient(colors: [.white, .white.opacity(0.82)],
                                             startPoint: .top, endPoint: .bottom))
                        .frame(width: 12, height: 21)
                        .shadow(color: tint.opacity(0.9), radius: 4)
                    Text("Pray")
                        .font(.system(size: 15, weight: .semibold))
                }
                .opacity(0.85)
            }
            .padding(30)
        }
        .foregroundStyle(.white)
        .frame(width: 360, height: 360)
    }
}

// MARK: - New achievement toast

struct AchievementToast: View {
    @Environment(Localizer.self) private var loc
    let achievement: Achievement

    var body: some View {
        HStack(spacing: 12) {
            AchievementBadge(achievement: achievement, unlocked: true, size: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(loc.string("ui_new_achievement"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.75))
                Text(loc.achievementTitle(achievement))
                    .font(.system(.headline))
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
        .foregroundStyle(.primary)
        .padding(12)
        .glassEffect(.regular.tint(achievement.tint.opacity(0.4)).interactive(), in: .capsule)
        .padding(.horizontal, 16)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}
