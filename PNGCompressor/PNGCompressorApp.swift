import SwiftUI
import Sparkle

@main
struct PNGCompressorApp: App {
    private let updaterController = SPUStandardUpdaterController(
        startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil
    )

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .defaultSize(width: 1060, height: 680)

        Settings {
            SettingsView(controller: updaterController)
        }
    }
}
