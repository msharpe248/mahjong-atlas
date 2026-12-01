import SwiftUI
import MahjongUI

/// Mahjong Atlas for iPhone and iPad. All screens and game logic live in the MahjongKit package;
/// this target only supplies the app entry point, icon and platform settings.
@main
struct MahjongApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
        }
        .commands { MahjongCommands(app: model) }
    }
}
