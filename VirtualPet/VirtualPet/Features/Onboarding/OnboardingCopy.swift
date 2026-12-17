import Foundation

enum OnboardingCopy {
    static func fill(_ template: String, name: String) -> String {
        template.replacingOccurrences(of: "{名字}", with: name)
    }

    // 幕 1 · 相遇
    static let actMeetNarration = "午后的窗台，有一颗蛋，正在等它的主人。"
    static let actMeetButton = "轻轻靠近"

    // 幕 2 · 取名
    static let actNameNarration = "给它取个名字吧，这样它就知道是在叫自己啦。"
    static let actNamePlaceholder = "给小龟取个名字"
    static let actNameHint = "取好名字，它才会醒来哦"
    static let actNameButton = "就叫这个名字"

    // 幕 3 · 破壳
    static let hatchWobble = "蛋壳轻轻晃了一下…"
    static let hatchCrack = "咔嚓——裂开了一条缝！"
    static let hatchBorn = "{名字}，破壳啦！"

    // 幕 4 · 初见
    static let actFirstMeetBubble = "你好呀，我是{名字}！"
    static let actFirstMeetNarration = "欢迎来到这个世界，{名字}。"
    static let actFirstMeetButton = "带{名字}回家"
}
