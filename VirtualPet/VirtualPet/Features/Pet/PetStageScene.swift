import SpriteKit

enum StageLoop: Equatable {
    case idle, sleep, busy(animationTheme: String)
}

enum StageAction: Equatable {
    case hello
    case eat(itemID: String)
    case bath
    case play(itemID: String)

    static let eatFallbackPrefix = "turtle_eat"
    static let playFallbackPrefix = "turtle_play"

    /// 主前缀 4 帧 imageset 齐全时用专属序列，否则回退通用 `turtle_eat` / `turtle_play`；`hello` / `bath` 固定不查资源
    func animationPrefix(hasFrames: (String) -> Bool) -> String {
        switch self {
        case .hello:
            return "turtle_hello"
        case .bath:
            return "turtle_bath"
        case .eat(let itemID):
            let primary = "turtle_eat_\(itemID)"
            return hasFrames(primary) ? primary : Self.eatFallbackPrefix
        case .play(let itemID):
            let primary = itemID == "ball" ? Self.playFallbackPrefix : "turtle_play_\(itemID)"
            return hasFrames(primary) ? primary : Self.playFallbackPrefix
        }
    }

    var timePerFrame: TimeInterval {
        switch self {
        case .hello: return 0.35
        default: return 0.30
        }
    }
}

final class PetStageScene: SKScene {
    private let petNode = SKSpriteNode()
    private let frameCounts: [String: Int] = [
        "turtle_idle": 4,
        "turtle_hello": 4,
        "turtle_eat": 4,
        "turtle_bath": 4,
        "turtle_play": 4,
        "turtle_sleep": 4
    ]
    private var loop: StageLoop = .idle
    private var actionToken = UUID()
    private var stageScale: CGFloat = 1

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = .clear
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMove(to view: SKView) {
        if petNode.parent == nil {
            addChild(petNode)
        }
        layoutPet()
        if petNode.action(forKey: "action") == nil, petNode.action(forKey: "loop") == nil {
            playLoop(loop)
        }
    }

    func resize(to newSize: CGSize) {
        guard newSize.width > 0, newSize.height > 0 else { return }
        size = newSize
        layoutPet()
    }

    /// 按成长阶段调整宠物显示比例（0.8 / 0.9 / 1.0）
    func setStageScale(_ scale: CGFloat) {
        guard scale > 0 else { return }
        stageScale = scale
        layoutPet()
    }

    func setLoop(_ newLoop: StageLoop) {
        if loop == newLoop, petNode.action(forKey: "loop") != nil { return }
        loop = newLoop
        guard petNode.action(forKey: "action") == nil else { return }
        playLoop(newLoop)
    }

    /// 阶段提升时的短弹跳反馈（独立 action key，不打断循环 / 单次动作）
    func bounce() {
        guard petNode.action(forKey: "bounce") == nil else { return }
        let up = SKAction.group([
            .scale(to: 1.12, duration: 0.14),
            .moveBy(x: 0, y: 14, duration: 0.14)
        ])
        let down = SKAction.group([
            .scale(to: 1.0, duration: 0.22),
            .moveBy(x: 0, y: -14, duration: 0.22)
        ])
        up.timingMode = .easeOut
        down.timingMode = .easeInEaseOut
        petNode.run(.sequence([up, down]), withKey: "bounce")
    }

    func playOnce(_ action: StageAction, prefix: String, completion: (() -> Void)? = nil) {
        actionToken = UUID()
        let token = actionToken
        petNode.removeAction(forKey: "loop")
        petNode.removeAction(forKey: "action")
        let animate = SKAction.animate(
            with: frames(prefix: prefix),
            timePerFrame: action.timePerFrame,
            resize: false,
            restore: true
        )
        let finish = SKAction.run { [weak self] in
            guard let self, self.actionToken == token else { return }
            self.playLoop(self.loop)
            completion?()
        }
        petNode.run(.sequence([animate, finish]), withKey: "action")
    }

    private func layoutPet() {
        let side = min(size.width, size.height) * 0.55 * stageScale
        petNode.size = CGSize(width: side, height: side)
        // 垂直位置取 0.32：小龟站在家园窝体前方偏下，避免遮挡窝体主体
        petNode.position = CGPoint(x: size.width / 2, y: size.height * 0.32)
    }

    private func playLoop(_ target: StageLoop) {
        let prefix: String
        let timePerFrame: TimeInterval
        switch target {
        case .idle:
            prefix = "turtle_idle"
            timePerFrame = 0.4
        case .sleep:
            prefix = "turtle_sleep"
            timePerFrame = 0.6
        case .busy(let animationTheme):
            prefix = "turtle_\(animationTheme)"
            timePerFrame = 0.4
        }
        let animate = SKAction.animate(
            with: frames(prefix: prefix),
            timePerFrame: timePerFrame,
            resize: false,
            restore: false
        )
        petNode.removeAction(forKey: "loop")
        petNode.run(.repeatForever(animate), withKey: "loop")
    }

    private func frames(prefix: String) -> [SKTexture] {
        let count = frameCounts[prefix] ?? 4
        return (1...count).map { index in
            SKTexture(imageNamed: String(format: "%@_%02d", prefix, index))
        }
    }
}
