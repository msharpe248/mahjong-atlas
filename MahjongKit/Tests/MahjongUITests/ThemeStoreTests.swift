import Foundation
import Testing
@testable import MahjongUI

@Suite struct ThemeStoreTests {
    /// The sample pack shipped in the repository must install and add its theme and tile set.
    @Test @MainActor func installsTheSamplePack() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mahjong-packs-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ThemeStore(folder: folder)
        #expect(store.themes.count == TableTheme.builtIn.count)

        let pack = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../Packs/Sunset.json").standardizedFileURL
        let name = try store.install(Data(contentsOf: pack))
        #expect(name == "Sunset")
        #expect(store.theme("sunset").name == "Sunset")
        #expect(store.tileStyle("coral").glyphs == .traditional)

        // A fresh store reading the same folder sees the pack, as it would after relaunch.
        let reloaded = ThemeStore(folder: folder)
        #expect(reloaded.themes.contains { $0.id == "sunset" })
        #expect(reloaded.packNames == ["Sunset"])

        store.removeAllPacks()
        #expect(store.themes.count == TableTheme.builtIn.count)
        #expect(store.theme("sunset").id == "jade", "unknown ids fall back to the default theme")
    }

    @Test @MainActor func rejectsFilesThatAreNotPacks() {
        let store = ThemeStore(folder: FileManager.default.temporaryDirectory.appendingPathComponent("mahjong-packs-\(UUID().uuidString)"))
        #expect(throws: (any Error).self) { try store.install(Data("{\"hello\": 1}".utf8)) }
        #expect(store.packNames.isEmpty)
    }
}
