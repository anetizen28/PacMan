import SwiftUI

@main
struct PacArcadeApp: App {
    @StateObject private var store = GameStore()

    init() {
        RetroAudio.shared.prepare()
        Haptics.shared.prepare()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }
}
