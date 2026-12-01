#if os(macOS)
import AppKit
import SwiftUI
import MahjongCore
import MahjongUI

@MainActor func render<V: View>(_ view: V, to path: String, scale: CGFloat = 2) {
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) else {
        print("failed to render \(path)")
        return
    }
    try? png.write(to: URL(fileURLWithPath: path))
    print("wrote \(path)")
}

struct TileSheet: View {
    var style: TileStyle
    var showIndex: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(0..<5, id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(faces(row), id: \.self) { i in
                        TileView(face: i < 0 ? nil : TileFace(index: i), width: 64, style: style, showIndex: showIndex, american: showIndex)
                    }
                }
            }
        }
        .padding(16)
        .background(TableTheme.jade.feltCenter.color)
    }
    func faces(_ row: Int) -> [Int] {
        switch row {
        case 0: Array(0..<9)
        case 1: Array(9..<18)
        case 2: Array(18..<27)
        case 3: Array(27..<34) + [42, -1]
        default: Array(34..<42)
        }
    }
}

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let which = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "all"
MainActor.assumeIsolated {
    if which == "all" || which == "tiles" {
        render(TileSheet(style: .ivory, showIndex: false), to: out + "/tiles-ivory.png")
        render(TileSheet(style: .ivory, showIndex: true), to: out + "/tiles-ivory-index.png")
        render(TileSheet(style: .lacquer, showIndex: true), to: out + "/tiles-lacquer-index.png")
        render(TileSheet(style: .simple, showIndex: false), to: out + "/tiles-simple.png")
    }
    if which == "red" {
        // Red fives beside ordinary ones, in each tile set.
        let row = { (style: TileStyle) in
            HStack(spacing: 4) {
                ForEach([4, 13, 22], id: \.self) { i in
                    TileView(face: TileFace(index: i), width: 64, style: style)
                    TileView(face: TileFace(index: i), width: 64, style: style, red: true)
                }
            }
        }
        render(VStack(spacing: 8) { row(.ivory); row(.lacquer); row(.simple) }.padding(16).background(TableTheme.jade.feltCenter.color),
               to: out + "/red-fives.png")
    }
    if which == "icons" { Screens.renderIcons(to: out) }
    if which == "play" {
        Screens.playThrough(.chinese, to: out)
        Screens.playThrough(.american, to: out)
    }
    Screens.renderAll(to: out, which: which)
}
#endif
