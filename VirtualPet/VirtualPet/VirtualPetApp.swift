import SwiftUI

@main
struct VirtualPetApp: App {
    @State private var store = GameStore()
    @State private var settingsStore = SettingsStore()
    @State private var audio = AudioController()

    var body: some Scene {
        WindowGroup {
            RootView(store: store, settingsStore: settingsStore, audio: audio)
        }
    }
}
