import SwiftUI

extension ConsumableItem {
    var tint: Color {
        switch kind {
        case .food: return GameTheme.warning
        case .cleaner: return GameTheme.sky
        case .toy: return GameTheme.leaf
        case .medicine: return GameTheme.danger
        }
    }
}

extension DecorationItem {
    var tint: Color { GameTheme.lilac }
}
