import SwiftUI

/// 全屏奶油渐变背景（页面底层，延伸进安全区）
struct GameBackground: View {
    var body: some View {
        LinearGradient(
            colors: [GameTheme.backgroundTop, GameTheme.backgroundBottom],
            startPoint: .top,
            endPoint: .bottom
        )
        .overlay(alignment: .topLeading) {
            Circle()
                .fill(GameTheme.primary.opacity(0.12))
                .frame(width: 280, height: 280)
                .blur(radius: 50)
                .offset(x: -110, y: -120)
        }
        .overlay(alignment: .bottomTrailing) {
            Circle()
                .fill(GameTheme.leaf.opacity(0.14))
                .frame(width: 260, height: 260)
                .blur(radius: 50)
                .offset(x: 100, y: 130)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

#Preview {
    GameBackground()
}
