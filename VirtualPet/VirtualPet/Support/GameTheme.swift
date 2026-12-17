import SwiftUI

/// 游戏化主题配色：暖色奶油绘本风（spec 8.6，锁定浅色主题）
enum GameTheme {
    // MARK: - 背景
    static let backgroundTop = Color(red: 0.996, green: 0.965, blue: 0.898)
    static let backgroundBottom = Color(red: 0.957, green: 0.886, blue: 0.741)

    // MARK: - 卡片与描边
    static let card = Color(red: 1.0, green: 0.992, blue: 0.961)
    static let cardStroke = Color(red: 0.882, green: 0.784, blue: 0.612)
    static let cardShadow = Color(red: 0.408, green: 0.294, blue: 0.153).opacity(0.18)
    static let track = Color(red: 0.910, green: 0.847, blue: 0.722)

    // MARK: - 文字
    static let textPrimary = Color(red: 0.298, green: 0.220, blue: 0.153)
    static let textSecondary = Color(red: 0.557, green: 0.463, blue: 0.365)

    // MARK: - 强调色
    static let primary = Color(red: 0.937, green: 0.529, blue: 0.322)
    static let primaryDeep = Color(red: 0.792, green: 0.396, blue: 0.204)
    static let leaf = Color(red: 0.459, green: 0.678, blue: 0.376)
    static let leafDeep = Color(red: 0.345, green: 0.545, blue: 0.275)
    static let gold = Color(red: 0.945, green: 0.702, blue: 0.216)
    static let goldDeep = Color(red: 0.784, green: 0.545, blue: 0.118)
    static let sky = Color(red: 0.396, green: 0.702, blue: 0.851)
    static let skyDeep = Color(red: 0.271, green: 0.545, blue: 0.706)
    static let lilac = Color(red: 0.553, green: 0.494, blue: 0.831)
    static let lilacDeep = Color(red: 0.412, green: 0.353, blue: 0.686)

    // MARK: - 语义色
    static let good = leaf
    static let warning = Color(red: 0.902, green: 0.584, blue: 0.153)
    static let danger = Color(red: 0.851, green: 0.345, blue: 0.290)
    static let dangerDeep = Color(red: 0.690, green: 0.239, blue: 0.196)

    /// 状态数值配色：≥50 绿 / ≥20 橙 / 其余红
    static func statTint(_ value: Double) -> Color {
        if value >= 50 { return good }
        if value >= 20 { return warning }
        return danger
    }
}

/// 内置中文字体字重（资源圆体子集，见 docs/art-assets.md）
enum GameFontWeight {
    case regular, bold, heavy

    fileprivate var postScriptName: String {
        switch self {
        case .regular: return "Resource-Han-Rounded-CN-Regular"
        case .bold: return "Resource-Han-Rounded-CN-Bold"
        case .heavy: return "Resource-Han-Rounded-CN-Heavy"
        }
    }
}

extension Font {
    static func game(
        _ size: CGFloat,
        weight: GameFontWeight = .regular,
        relativeTo style: Font.TextStyle = .body
    ) -> Font {
        .custom(weight.postScriptName, size: size, relativeTo: style)
    }

    // MARK: - 语义化字号
    static let gamePageTitle = Font.game(24, weight: .heavy, relativeTo: .title)
    static let gameCardTitle = Font.game(16, weight: .bold, relativeTo: .headline)
    static let gameBody = Font.game(14, weight: .regular, relativeTo: .body)
    static let gameBold = Font.game(14, weight: .bold, relativeTo: .body)
    static let gameCaption = Font.game(12, weight: .regular, relativeTo: .caption)
    static let gameCaptionBold = Font.game(12, weight: .bold, relativeTo: .caption)
    static let gameNumber = Font.game(16, weight: .heavy, relativeTo: .headline)
}
