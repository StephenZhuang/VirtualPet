import SwiftUI

@main
struct VirtualPetApp: App {
    @State private var store = GameStore()

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
        }
    }
}
