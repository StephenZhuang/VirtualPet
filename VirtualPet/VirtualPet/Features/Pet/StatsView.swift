import SwiftUI

/// 状态 HUD：四维 + 健康圆形仪表（图标 + 环形进度 + 数值，spec 8.2 / 8.6）
struct StatsView: View {
    let stats: PetStats
    let isSick: Bool

    var body: some View {
        HStack(spacing: 6) {
            StatGauge(title: "饱食", symbol: "fork.knife", value: stats.satiety, tint: GameTheme.statTint(stats.satiety))
            StatGauge(title: "清洁", symbol: "drop.fill", value: stats.cleanliness, tint: GameTheme.statTint(stats.cleanliness))
            StatGauge(title: "心情", symbol: "face.smiling", value: stats.mood, tint: GameTheme.statTint(stats.mood))
            StatGauge(title: "精力", symbol: "bolt.fill", value: stats.energy, tint: GameTheme.statTint(stats.energy))
            StatGauge(
                title: "健康",
                symbol: "heart.fill",
                value: stats.health,
                tint: isSick ? GameTheme.danger : Color(red: 0.925, green: 0.435, blue: 0.545),
                badge: isSick ? "生病" : nil
            )
        }
        .padding(.horizontal, 4)
    }
}

private struct StatGauge: View {
    let title: String
    let symbol: String
    let value: Double
    let tint: Color
    var badge: String?

    private var clamped: Double { min(1, max(0, value / 100)) }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(GameTheme.card)
                    .shadow(color: GameTheme.cardShadow, radius: 0, x: 0, y: 2)
                Circle()
                    .stroke(GameTheme.track, lineWidth: 5)
                Circle()
                    .trim(from: 0, to: clamped)
                    .stroke(tint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Image(systemName: symbol)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(tint)
                    Text("\(Int(value.rounded()))")
                        .font(.game(12, weight: .heavy))
                        .foregroundStyle(GameTheme.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .padding(.horizontal, 4)
            }
            .frame(width: 52, height: 52)
            .overlay(alignment: .topTrailing) {
                if let badge {
                    Text(badge)
                        .font(.game(9, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(GameTheme.danger, in: Capsule())
                        .offset(x: 8, y: -4)
                }
            }
            Text(title)
                .font(.game(11, weight: .bold))
                .foregroundStyle(GameTheme.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .animation(.easeOut(duration: 0.35), value: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            badge == nil
                ? "\(title) \(Int(value.rounded()))"
                : "\(title) \(Int(value.rounded()))，\(badge ?? "")"
        )
    }
}

#Preview {
    ZStack {
        GameBackground()
        VStack(spacing: 20) {
            StatsView(stats: PetStats(), isSick: false)
            StatsView(
                stats: PetStats(satiety: 15, cleanliness: 40, mood: 60, energy: 90, health: 28),
                isSick: true
            )
        }
        .padding()
    }
}
