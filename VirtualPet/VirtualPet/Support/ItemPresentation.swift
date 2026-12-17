import SwiftUI

extension ConsumableItem {
    /// 商店 / 选择面板用图标（道具模型无 symbolName 字段，按类别映射）
    var symbolName: String {
        switch kind {
        case .food:
            switch categoryName {
            case "零食": return "carrot.fill"
            case "食物": return "takeoutbag.and.cup.and.straw.fill"
            default: return "fork.knife"
            }
        case .cleaner:
            return "sparkles"
        case .toy:
            switch categoryName {
            case "运动玩具": return "soccerball"
            case "益智玩具": return "puzzlepiece.extension.fill"
            default: return "sailboat.fill"
            }
        case .medicine:
            return "pills.fill"
        }
    }

    var tint: Color {
        switch kind {
        case .food: return GameTheme.warning
        case .cleaner: return GameTheme.sky
        case .toy: return GameTheme.leaf
        case .medicine: return GameTheme.danger
        }
    }
}
