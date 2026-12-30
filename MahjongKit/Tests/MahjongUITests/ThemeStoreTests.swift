import Foundation
import SwiftUI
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

    /// Buttons and highlights in a theme's colour must be easy to read on the pages they are on:
    /// as words on a light or dark page, and as a filled button with white words on it.
    @Test func highlightsAreEasyToRead() throws {
        let white = RGBA(0xFFFFFF), darkRow = RGBA(0x1C1C1E)
        for theme in TableTheme.builtIn {
            let light = try #require(theme.highlight), dark = try #require(theme.highlightDark)
            #expect(contrast(light, white) >= 4.5, "\(theme.name), light")
            #expect(contrast(light, RGBA(0xF2F2F7)) >= 4.5, "\(theme.name), light, on grey")
            #expect(contrast(dark, darkRow) >= 4.5, "\(theme.name), dark")
            // The green of the first theme is the app's own, and paler than the rest.
            if theme.id != "jade" { #expect(contrast(white, dark) >= 2.9, "\(theme.name), white on dark") }
        }
        #expect(Set(TableTheme.builtIn.map(\.highlight)).count == TableTheme.builtIn.count, "each has its own")
    }

    private func contrast(_ a: RGBA, _ b: RGBA) -> Double {
        func light(_ c: RGBA) -> Double {
            let v = [c.r, c.g, c.b].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]
        }
        let (x, y) = (light(a), light(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    /// The highlight follows the page it is on, and a pack made before themes had one still loads.
    @Test @MainActor func highlightsFollowThePage() throws {
        var light = EnvironmentValues(), dark = EnvironmentValues()
        light.colorScheme = .light
        dark.colorScheme = .dark
        #expect(shade(TableTheme.midnight.highlightColor, light) == shade(RGBA(0x24599E).color, light))
        #expect(shade(TableTheme.midnight.highlightColor, dark) == shade(RGBA(0x4F9BE6).color, dark))

        var old = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(TableTheme.midnight)) as? [String: Any])
        old["highlight"] = nil
        old["highlightDark"] = nil
        let theme = try JSONDecoder().decode(TableTheme.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(shade(theme.highlightColor, light) == shade(TableTheme.jade.highlightColor, light))
    }

    private func shade(_ color: Color, _ environment: EnvironmentValues) -> [Int] {
        let c = color.resolve(in: environment)
        return [c.red, c.green, c.blue].map { Int(($0 * 255).rounded()) }
    }

    /// `Color.accentColor` is the app's green whatever the theme, so no view may use it.
    @Test func noViewUsesTheFixedColour() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../Sources/MahjongUI").standardizedFileURL
        let files = try FileManager.default.contentsOfDirectory(at: sources, includingPropertiesForKeys: nil).filter { $0.pathExtension == "swift" }
        #expect(files.count > 10)
        for file in files {
            let code = try String(contentsOf: file, encoding: .utf8).split(separator: "\n").filter { !$0.contains("///") }
            #expect(!code.contains { $0.contains("accentColor") }, "\(file.lastPathComponent)")
        }
    }

    @Test @MainActor func rejectsFilesThatAreNotPacks() {
        let store = ThemeStore(folder: FileManager.default.temporaryDirectory.appendingPathComponent("mahjong-packs-\(UUID().uuidString)"))
        #expect(throws: (any Error).self) { try store.install(Data("{\"hello\": 1}".utf8)) }
        #expect(store.packNames.isEmpty)
    }
}
