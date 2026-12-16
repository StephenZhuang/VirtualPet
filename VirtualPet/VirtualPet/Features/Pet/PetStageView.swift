import SwiftUI
import SpriteKit

struct PetStageView: View {
    let loop: StageLoop
    let action: StageAction?
    @State private var scene = PetStageScene(size: .zero)

    var body: some View {
        GeometryReader { proxy in
            SpriteView(scene: scene, options: [.allowsTransparency])
                .onAppear {
                    scene.resize(to: proxy.size)
                    scene.setLoop(loop)
                }
                .onChange(of: proxy.size) { _, newSize in
                    scene.resize(to: newSize)
                }
                .onChange(of: loop) { _, newLoop in
                    scene.setLoop(newLoop)
                }
                .onChange(of: action) { _, newAction in
                    if let newAction {
                        scene.playOnce(newAction)
                    }
                }
        }
    }
}

#Preview {
    PetStageView(loop: .idle, action: nil)
        .frame(height: 260)
}
