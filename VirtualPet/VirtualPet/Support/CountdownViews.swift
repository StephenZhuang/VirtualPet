import SwiftUI

nonisolated enum CountdownFormat {
    /// 倒计时文本：不足 1 小时显示 mm:ss，否则 h:mm:ss
    static func text(_ remaining: TimeInterval) -> String {
        let total = max(0, Int(remaining.rounded(.up)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

/// 每秒刷新的倒计时文本
struct CountdownText: View {
    let endAt: Date
    var font: Font = .caption.monospacedDigit()
    var color: Color = .secondary

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(CountdownFormat.text(endAt.timeIntervalSince(context.date)))
                .font(font)
                .foregroundStyle(color)
                .monospacedDigit()
        }
    }
}

/// 活动进行中：活动名 + 倒计时 + 进度条
struct ActivityProgressView: View {
    let occupation: ActiveOccupation
    var tint: Color = GameTheme.primary

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = max(0, occupation.endAt.timeIntervalSince(context.date))
            let progress = occupation.duration > 0
                ? min(1, max(0, 1 - remaining / occupation.duration))
                : 1
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: occupation.symbolName)
                        .foregroundStyle(tint)
                    Text(occupation.title)
                        .font(.game(15, weight: .bold))
                        .foregroundStyle(GameTheme.textPrimary)
                    Spacer(minLength: 8)
                    Text(CountdownFormat.text(remaining))
                        .font(.game(15, weight: .bold))
                        .foregroundStyle(GameTheme.textSecondary)
                        .monospacedDigit()
                }
                GameProgressBar(progress: progress, tint: tint, height: 10)
            }
        }
    }
}

#Preview {
    ZStack {
        GameBackground()
        VStack(spacing: 16) {
            CountdownText(endAt: Date().addingTimeInterval(3661), font: .game(22, weight: .heavy))
            GameCard {
                ActivityProgressView(
                    occupation: ActiveOccupation(
                        symbolName: "doc.text.fill", title: "发传单",
                        animationTheme: "flyer", sceneName: "scene_street",
                        endAt: Date().addingTimeInterval(900), duration: 1800
                    )
                )
            }
        }
        .padding()
    }
}
