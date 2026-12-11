import SwiftUI
import PawletCore

@main
struct PawletApp: App {
    @StateObject private var model = GameModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(model)
                .onChange(of: phase) { _, newPhase in
                    if newPhase != .active { model.game.save() }
                }
        }
    }
}
