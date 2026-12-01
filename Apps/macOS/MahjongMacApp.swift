import SwiftUI
import MahjongUI

/// Mahjong Atlas for the Mac. All screens and game logic live in the MahjongKit package; this target
/// supplies the window, the menu bar, the Settings window and platform settings.
@main
struct MahjongMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel()

    var body: some Scene {
        Window(AppInfo.name, id: "main") {
            RootView()
                .environment(model)
                .frame(minWidth: 900, minHeight: 620)
        }
        .defaultSize(width: 1240, height: 820)
        .commands { MahjongCommands(app: model) }

        Settings {
            NavigationStack { SettingsView() }
                .environment(model)
                .frame(width: 520, height: 640)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
