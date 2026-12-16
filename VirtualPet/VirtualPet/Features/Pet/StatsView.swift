import SwiftUI

struct StatsView: View {
    let stats: PetStats
    let isSick: Bool

    var body: some View {
        VStack(spacing: 8) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                statRow("饱食", "fork.knife", stats.satiety)
                statRow("清洁", "drop.fill", stats.cleanliness)
                statRow("心情", "face.smiling", stats.mood)
                statRow("精力", "bolt.fill", stats.energy)
            }
            healthRow
        }
    }

    private func statRow(_ title: String, _ symbol: String, _ value: Double) -> some View {
        let color = tint(for: value)
        return HStack(spacing: 6) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .frame(width: 18)
            Text(title)
                .font(.caption)
            ProgressView(value: value, total: 100)
                .tint(color)
            Text("\(Int(value.rounded()))")
                .font(.caption.monospacedDigit())
                .frame(minWidth: 26, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) \(Int(value.rounded()))")
    }

    private var healthRow: some View {
        HStack(spacing: 6) {
            Image(systemName: "heart.fill")
                .foregroundStyle(isSick ? Color.red : Color.pink)
                .frame(width: 18)
            Text("健康")
                .font(.caption)
            ProgressView(value: stats.health, total: 100)
                .tint(isSick ? Color.red : Color.pink)
            Text("\(Int(stats.health.rounded()))")
                .font(.caption.monospacedDigit())
                .frame(minWidth: 26, alignment: .trailing)
            if isSick {
                Text("生病")
                    .font(.caption2.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(.red))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isSick ? "健康 \(Int(stats.health.rounded()))，生病" : "健康 \(Int(stats.health.rounded()))")
    }

    private func tint(for value: Double) -> Color {
        if value >= 50 { return .green }
        if value >= 20 { return .orange }
        return .red
    }
}

#Preview {
    VStack(spacing: 20) {
        StatsView(stats: PetStats(), isSick: false)
        StatsView(
            stats: PetStats(satiety: 15, cleanliness: 40, mood: 60, energy: 90, health: 28),
            isSick: true
        )
    }
    .padding()
}
