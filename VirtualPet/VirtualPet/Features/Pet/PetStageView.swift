import SwiftUI
import SpriteKit

struct PetStageView: View {
    let loop: StageLoop
    let action: StageAction?
    var stageScale: Double = 1
    var bounceTrigger: Int = 0
    @State private var scene = PetStageScene(size: .zero)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            SpriteView(scene: scene, options: [.allowsTransparency])
                .onAppear {
                    scene.resize(to: proxy.size)
                    scene.setStageScale(stageScale)
                    scene.setLoop(loop)
                }
                .onChange(of: proxy.size) { _, newSize in
                    scene.resize(to: newSize)
                }
                .onChange(of: stageScale) { _, newScale in
                    scene.setStageScale(newScale)
                }
                .onChange(of: loop) { _, newLoop in
                    scene.setLoop(newLoop)
                }
                .onChange(of: action) { _, newAction in
                    if let newAction {
                        scene.playOnce(newAction)
                    }
                }
                .onChange(of: bounceTrigger) { _, _ in
                    if !reduceMotion {
                        scene.bounce()
                    }
                }
        }
    }
}

#Preview {
    PetStageView(loop: .idle, action: nil)
        .frame(height: 260)
}
