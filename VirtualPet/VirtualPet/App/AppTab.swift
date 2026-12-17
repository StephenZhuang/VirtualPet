import Foundation

enum AppTab: Int, CaseIterable, Identifiable {
    case pet, growth, shop, tasks, archive

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .pet: return "宠物"
        case .growth: return "成长"
        case .shop: return "商店"
        case .tasks: return "任务"
        case .archive: return "档案"
        }
    }

    var symbolName: String {
        switch self {
        case .pet: return "pawprint.fill"
        case .growth: return "chart.line.uptrend.xyaxis"
        case .shop: return "cart.fill"
        case .tasks: return "checklist"
        case .archive: return "book.closed.fill"
        }
    }
}
