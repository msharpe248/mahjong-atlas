import SwiftUI
import MahjongCore

/// A single tile, drawn entirely in code so it stays sharp at any size and can be re-coloured by
/// a tile style. Pass `face: nil` for a face-down tile.
public struct TileView: View {
    public var face: TileFace?
    public var width: CGFloat
    public var style: TileStyle
    public var showIndex: Bool
    public var american: Bool
    /// A red five: the same tile drawn entirely in red.
    public var red: Bool

    public init(face: TileFace?, width: CGFloat, style: TileStyle, showIndex: Bool = false, american: Bool = false, red: Bool = false) {
        self.face = face
        self.width = width
        self.style = style
        self.showIndex = showIndex
        self.american = american
        self.red = red
    }

    /// The style a red tile is drawn in: every ink replaced by the red.
    private var inks: TileStyle {
        guard red, face != nil else { return style }
        var s = style
        s.ink = s.red
        s.green = s.red
        s.blue = s.red
        return s
    }

    public static func height(for width: CGFloat) -> CGFloat { (width * 1.38).rounded() }

    public var body: some View {
        Canvas { ctx, size in
            TileArt.draw(&ctx, size: size, face: face, style: inks, showIndex: showIndex, american: american)
            // In a tile set whose fives are already drawn in one colour, mark the red one.
            if red, face != nil, style.glyphs == .simple {
                let d = size.width * 0.2
                ctx.fill(Path(ellipseIn: CGRect(x: size.width - d * 1.45, y: d * 0.45, width: d, height: d)), with: .color(style.red.color))
            }
        }
        .frame(width: width, height: TileView.height(for: width))
        .accessibilityElement()
        .accessibilityLabel(face.map { (red ? "Red " : "") + $0.name(american: american) } ?? "Face-down tile")
    }
}

enum TileArt {
    static func draw(_ ctx: inout GraphicsContext, size: CGSize, face: TileFace?, style: TileStyle,
                     showIndex: Bool, american: Bool) {
        let w = size.width, h = size.height
        let depth = w * 0.09
        let radius = w * 0.14
        let body = Path(roundedRect: CGRect(x: 0, y: 0, width: w, height: h), cornerRadius: radius)
        let top = CGRect(x: 0, y: 0, width: w, height: h - depth)
        let topPath = Path(roundedRect: top, cornerRadius: radius)
        let outline = max(0.5, w * 0.014)

        guard let face else {
            // Face down: the coloured back on top, a sliver of the ivory layer below.
            ctx.fill(body, with: .color(style.faceShade.color))
            ctx.fill(topPath, with: .linearGradient(Gradient(colors: [style.backAccent.color, style.back.color]),
                                                    startPoint: .zero, endPoint: CGPoint(x: 0, y: top.maxY)))
            let inner = top.insetBy(dx: w * 0.13, dy: w * 0.13)
            ctx.stroke(Path(roundedRect: inner, cornerRadius: radius * 0.5), with: .color(style.backAccent.opacity(0.9)), lineWidth: outline * 1.4)
            var lattice = Path()
            let step = inner.width / 3
            var x = inner.minX - inner.height
            while x < inner.maxX {
                lattice.move(to: CGPoint(x: x, y: inner.minY)); lattice.addLine(to: CGPoint(x: x + inner.height, y: inner.maxY))
                lattice.move(to: CGPoint(x: x + inner.height, y: inner.minY)); lattice.addLine(to: CGPoint(x: x, y: inner.maxY))
                x += step
            }
            var clipped = ctx
            clipped.clip(to: Path(roundedRect: inner, cornerRadius: radius * 0.5))
            clipped.stroke(lattice, with: .color(style.backAccent.opacity(0.55)), lineWidth: outline)
            ctx.stroke(body, with: .color(.black.opacity(0.3)), lineWidth: outline)
            return
        }

        ctx.fill(body, with: .color(style.back.color))
        ctx.fill(topPath, with: .linearGradient(Gradient(colors: [style.face.color, style.faceShade.color]),
                                                startPoint: .zero, endPoint: CGPoint(x: 0, y: top.maxY)))
        ctx.stroke(body, with: .color(.black.opacity(0.28)), lineWidth: outline)

        let area = top.insetBy(dx: w * 0.11, dy: w * 0.11)
        let art = Painter(ctx: ctx, style: style, w: w)
        switch style.glyphs {
        case .traditional: art.traditional(face, in: area, american: american)
        case .simple: art.simple(face, in: area, american: american)
        }
        // The corner label sits on top of the artwork, which keeps its full size. A small disc
        // in the tile's own colour keeps the label readable where it crosses the picture.
        if showIndex && style.glyphs == .traditional, let label = indexLabel(face, american: american) {
            let at = CGPoint(x: w * 0.2, y: w * 0.2), radius = w * 0.155
            let disc = Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2))
            ctx.fill(disc, with: .color(style.face.opacity(0.94)))
            art.text(label.text, size: w * 0.27, color: label.ink.color(style), at: at, design: .rounded)
        }
    }

    enum Ink { case ink, red, green, blue
        func color(_ s: TileStyle) -> Color {
            switch self {
            case .ink: s.ink.color
            case .red: s.red.color
            case .green: s.green.color
            case .blue: s.blue.color
            }
        }
    }

    static func suitInk(_ suit: Suit) -> Ink { [.red, .blue, .green][suit.rawValue] }

    /// The corner label: the number on a suit tile, the compass letter on a wind. Dragons,
    /// flowers and jokers are recognisable without one.
    static func indexLabel(_ face: TileFace, american: Bool) -> (text: String, ink: Ink)? {
        if let s = face.suit, let r = face.rank { return ("\(r)", suitInk(s)) }
        if let w = face.wind { return (w.letter, .ink) }
        return nil
    }
}

/// Draws tile faces into a rectangle. All coordinates are fractions of that rectangle.
private struct Painter {
    var ctx: GraphicsContext
    var style: TileStyle
    var w: CGFloat

    typealias Ink = TileArt.Ink

    func text(_ s: String, size: CGFloat, color: Color, at p: CGPoint, weight: Font.Weight = .heavy,
              design: Font.Design = .default) {
        ctx.draw(Text(s).font(.system(size: size, weight: weight, design: design)).foregroundStyle(color), at: p, anchor: .center)
    }

    func point(_ x: CGFloat, _ y: CGFloat, in r: CGRect) -> CGPoint {
        CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height)
    }

    // MARK: Traditional faces

    func traditional(_ face: TileFace, in r: CGRect, american: Bool) {
        if let suit = face.suit, let rank = face.rank {
            switch suit {
            case .characters:
                let numerals = ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
                text(numerals[rank - 1], size: r.height * 0.42, color: style.ink.color, at: point(0.5, 0.25, in: r))
                text("萬", size: r.height * 0.46, color: style.red.color, at: point(0.5, 0.74, in: r))
            case .dots: dots(rank, in: r)
            case .bamboo: bamboo(rank, in: r)
            }
        } else if let wind = face.wind {
            text(wind.glyph, size: min(r.width, r.height) * 0.92, color: style.ink.color, at: point(0.5, 0.5, in: r))
        } else if let dragon = face.dragon {
            switch dragon {
            case .red: text("中", size: min(r.width, r.height) * 0.95, color: style.red.color, at: point(0.5, 0.5, in: r))
            case .green: text("發", size: min(r.width, r.height) * 0.92, color: style.green.color, at: point(0.5, 0.5, in: r))
            case .white: whiteDragon(in: r)
            }
        } else if face.isJoker {
            joker(in: r)
        } else {
            flower(face, in: r)
        }
    }

    func whiteDragon(in r: CGRect) {
        let height = min(r.height * 0.96, r.width * 1.24)
        let side = height / 1.24
        let frame = CGRect(x: r.midX - side / 2, y: r.midY - height / 2, width: side, height: height)
        ctx.stroke(Path(roundedRect: frame, cornerRadius: w * 0.06), with: .color(style.blue.color), lineWidth: w * 0.07)
        ctx.stroke(Path(roundedRect: frame.insetBy(dx: w * 0.1, dy: w * 0.1), cornerRadius: w * 0.03),
                   with: .color(style.blue.opacity(0.7)), lineWidth: w * 0.025)
    }

    func dot(_ c: CGPoint, _ radius: CGFloat, _ ink: Ink) {
        func circle(_ k: CGFloat) -> Path { Path(ellipseIn: CGRect(x: c.x - radius * k, y: c.y - radius * k, width: radius * 2 * k, height: radius * 2 * k)) }
        ctx.fill(circle(1), with: .color(ink.color(style)))
        ctx.stroke(circle(0.62), with: .color(style.face.color), lineWidth: radius * 0.2)
        ctx.fill(circle(0.2), with: .color(style.face.color))
    }

    func dots(_ rank: Int, in r: CGRect) {
        if rank == 1 {
            let c = point(0.5, 0.5, in: r)
            let radius = min(r.width, r.height) * 0.46
            func circle(_ k: CGFloat) -> Path { Path(ellipseIn: CGRect(x: c.x - radius * k, y: c.y - radius * k, width: radius * 2 * k, height: radius * 2 * k)) }
            ctx.fill(circle(1), with: .color(style.blue.color))
            ctx.fill(circle(0.84), with: .color(style.face.color))
            ctx.fill(circle(0.7), with: .color(style.green.color))
            for i in 0..<8 {
                let a = CGFloat(i) * .pi / 4
                let p = CGPoint(x: c.x + cos(a) * radius * 0.5, y: c.y + sin(a) * radius * 0.5)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - radius * 0.09, y: p.y - radius * 0.09, width: radius * 0.18, height: radius * 0.18)), with: .color(style.face.color))
            }
            ctx.fill(circle(0.3), with: .color(style.face.color))
            ctx.fill(circle(0.22), with: .color(style.red.color))
            return
        }
        let g = Ink.green, b = Ink.blue, d = Ink.red
        let layout: [(CGFloat, CGFloat, Ink)]
        switch rank {
        case 2: layout = [(0.5, 0.25, g), (0.5, 0.75, b)]
        case 3: layout = [(0.22, 0.18, b), (0.5, 0.5, d), (0.78, 0.82, g)]
        case 4: layout = [(0.27, 0.25, b), (0.73, 0.25, g), (0.27, 0.75, g), (0.73, 0.75, b)]
        case 5: layout = [(0.23, 0.2, b), (0.77, 0.2, g), (0.5, 0.5, d), (0.23, 0.8, g), (0.77, 0.8, b)]
        case 6: layout = [(0.27, 0.17, g), (0.73, 0.17, g), (0.27, 0.52, d), (0.73, 0.52, d), (0.27, 0.84, d), (0.73, 0.84, d)]
        case 7: layout = [(0.2, 0.1, g), (0.5, 0.21, g), (0.8, 0.32, g), (0.28, 0.6, d), (0.72, 0.6, d), (0.28, 0.87, d), (0.72, 0.87, d)]
        case 8: layout = [0.125, 0.375, 0.625, 0.875].flatMap { y in [(0.27, y, b), (0.73, y, b)] }
        default: layout = [(0.18, g), (0.5, d), (0.82, b)].flatMap { y, ink in [0.2, 0.5, 0.8].map { ($0, y, ink) } }
        }
        let radius: CGFloat
        switch rank {
        case 2: radius = r.width * 0.3
        case 3: radius = r.width * 0.2
        case 4, 5: radius = r.width * 0.22
        case 6: radius = r.width * 0.2
        case 7: radius = r.width * 0.155
        case 8: radius = min(r.width * 0.2, r.height * 0.115)
        default: radius = min(r.width * 0.145, r.height * 0.15)
        }
        for (x, y, ink) in layout { dot(point(x, y, in: r), radius, ink) }
    }

    func stick(_ c: CGPoint, width sw: CGFloat, height sh: CGFloat, _ ink: Ink) {
        let color = ink.color(style)
        let rect = CGRect(x: c.x - sw / 2, y: c.y - sh / 2, width: sw, height: sh)
        ctx.fill(Path(roundedRect: rect, cornerRadius: sw * 0.45), with: .color(color))
        for k in [-0.5, 0, 0.5] as [CGFloat] {
            let knot = CGRect(x: c.x - sw * 0.7, y: c.y + k * sh * 0.86 - sh * 0.055, width: sw * 1.4, height: sh * 0.11)
            ctx.fill(Path(roundedRect: knot, cornerRadius: sh * 0.05), with: .color(color))
        }
        var shine = Path()
        shine.move(to: CGPoint(x: c.x, y: rect.minY + sh * 0.14)); shine.addLine(to: CGPoint(x: c.x, y: c.y - sh * 0.12))
        shine.move(to: CGPoint(x: c.x, y: c.y + sh * 0.12)); shine.addLine(to: CGPoint(x: c.x, y: rect.maxY - sh * 0.14))
        ctx.stroke(shine, with: .color(style.face.opacity(0.75)), style: StrokeStyle(lineWidth: sw * 0.22, lineCap: .round))
    }

    func bamboo(_ rank: Int, in r: CGRect) {
        if rank == 1 { bird(in: r); return }
        let g = Ink.green, b = Ink.blue, d = Ink.red
        let layout: [(CGFloat, CGFloat, Ink)]
        var rows: CGFloat = 2
        switch rank {
        case 2: layout = [(0.5, 0.26, b), (0.5, 0.74, g)]
        case 3: layout = [(0.5, 0.26, b), (0.25, 0.74, g), (0.75, 0.74, g)]
        case 4: layout = [(0.27, 0.26, g), (0.73, 0.26, b), (0.27, 0.74, b), (0.73, 0.74, g)]
        case 5: layout = [(0.2, 0.26, g), (0.8, 0.26, b), (0.5, 0.5, d), (0.2, 0.74, b), (0.8, 0.74, g)]
        case 6: layout = [0.26, 0.74].flatMap { y in [0.2, 0.5, 0.8].map { ($0, y, g) } }
        case 7:
            rows = 3
            layout = [(0.5, 0.17, d)] + [0.5, 0.83].flatMap { y in [0.2, 0.5, 0.8].map { ($0, y, g) } }
        case 8: layout = [(0.26, g), (0.74, b)].flatMap { y, ink in [0.14, 0.38, 0.62, 0.86].map { ($0, y, ink) } }
        default:
            rows = 3
            layout = [(0.2, d), (0.5, b), (0.8, g)].flatMap { x, ink in [0.17, 0.5, 0.83].map { (x, $0, ink) } }
        }
        let sh = r.height / rows * 0.8
        let sw = min(r.width * (rank == 8 ? 0.11 : 0.14), sh * 0.3)
        for (x, y, ink) in layout { stick(point(x, y, in: r), width: sw, height: sh, ink) }
    }

    /// The bird that traditionally stands in for the 1 of bamboo.
    func bird(in r: CGRect) {
        let u = min(r.width, r.height * 0.78)
        let c = point(0.5, 0.52, in: r)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: c.x + x * u, y: c.y + y * u) }
        // Tail feathers.
        for (i, ink) in [Ink.blue, .green, .red].enumerated() {
            var feather = Path()
            let spread = CGFloat(i - 1) * 0.2
            feather.move(to: p(-0.08, 0.1))
            feather.addQuadCurve(to: p(-0.42 + spread * 0.3, 0.6 + abs(spread) * -0.25), control: p(-0.38 + spread, 0.22))
            ctx.stroke(feather, with: .color(ink.color(style)), style: StrokeStyle(lineWidth: u * 0.11, lineCap: .round))
        }
        // Body and wing.
        var bodyShape = Path()
        bodyShape.move(to: p(0.3, -0.28))
        bodyShape.addQuadCurve(to: p(-0.2, 0.3), control: p(0.38, 0.3))
        bodyShape.addQuadCurve(to: p(0.3, -0.28), control: p(-0.32, -0.2))
        ctx.fill(bodyShape, with: .color(style.green.color))
        var wing = Path()
        wing.move(to: p(0.12, -0.1))
        wing.addQuadCurve(to: p(-0.14, 0.2), control: p(0.2, 0.2))
        wing.addQuadCurve(to: p(0.12, -0.1), control: p(-0.14, -0.04))
        ctx.fill(wing, with: .color(style.blue.color))
        // Head, eye, beak, crest.
        let head = CGRect(x: p(0.3, -0.36).x - u * 0.15, y: p(0.3, -0.36).y - u * 0.15, width: u * 0.3, height: u * 0.3)
        ctx.fill(Path(ellipseIn: head), with: .color(style.red.color))
        let eye = p(0.34, -0.39)
        ctx.fill(Path(ellipseIn: CGRect(x: eye.x - u * 0.04, y: eye.y - u * 0.04, width: u * 0.08, height: u * 0.08)), with: .color(style.face.color))
        var beak = Path()
        beak.move(to: p(0.43, -0.4)); beak.addLine(to: p(0.6, -0.33)); beak.addLine(to: p(0.42, -0.28)); beak.closeSubpath()
        ctx.fill(beak, with: .color(style.ink.color))
        var crest = Path()
        crest.move(to: p(0.24, -0.5)); crest.addLine(to: p(0.16, -0.66))
        crest.move(to: p(0.3, -0.51)); crest.addLine(to: p(0.3, -0.7))
        ctx.stroke(crest, with: .color(style.blue.color), style: StrokeStyle(lineWidth: u * 0.05, lineCap: .round))
        // Legs.
        var legs = Path()
        legs.move(to: p(0.0, 0.28)); legs.addLine(to: p(0.0, 0.5)); legs.addLine(to: p(0.1, 0.52))
        legs.move(to: p(0.14, 0.24)); legs.addLine(to: p(0.16, 0.48)); legs.addLine(to: p(0.26, 0.5))
        ctx.stroke(legs, with: .color(style.ink.color), style: StrokeStyle(lineWidth: u * 0.045, lineCap: .round, lineJoin: .round))
    }

    func blossom(at c: CGPoint, radius: CGFloat, petals: Color, center: Color) {
        for i in 0..<5 {
            let a = CGFloat(i) * 2 * .pi / 5 - .pi / 2
            let p = CGPoint(x: c.x + cos(a) * radius * 0.62, y: c.y + sin(a) * radius * 0.62)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - radius * 0.48, y: p.y - radius * 0.48, width: radius * 0.96, height: radius * 0.96)), with: .color(petals))
        }
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - radius * 0.3, y: c.y - radius * 0.3, width: radius * 0.6, height: radius * 0.6)), with: .color(center))
    }

    func flower(_ face: TileFace, in r: CGRect) {
        let isSeason = face.index >= 38
        let n = face.flowerNumber ?? 1
        let glyph = (isSeason ? ["春", "夏", "秋", "冬"] : ["梅", "蘭", "菊", "竹"])[n - 1]
        let main = isSeason ? style.red.color : style.blue.color
        text("\(n)", size: r.width * 0.3, color: main, at: point(0.14, 0.1, in: r), design: .rounded)
        blossom(at: point(0.62, 0.22, in: r), radius: r.width * 0.2,
                petals: isSeason ? style.green.color : style.red.color, center: style.face.color)
        text(glyph, size: min(r.width * 0.78, r.height * 0.5), color: main, at: point(0.5, 0.7, in: r))
    }

    func joker(in r: CGRect) {
        let c = point(0.5, 0.36, in: r)
        let outer = r.width * 0.42, inner = outer * 0.42
        var star = Path()
        for i in 0..<10 {
            let a = CGFloat(i) * .pi / 5 - .pi / 2
            let radius = i % 2 == 0 ? outer : inner
            let p = CGPoint(x: c.x + cos(a) * radius, y: c.y + sin(a) * radius)
            if i == 0 { star.move(to: p) } else { star.addLine(to: p) }
        }
        star.closeSubpath()
        ctx.fill(star, with: .color(style.red.color))
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - inner * 0.5, y: c.y - inner * 0.5, width: inner, height: inner)), with: .color(style.face.color))
        text("JOKER", size: r.width * 0.27, color: style.ink.color, at: point(0.5, 0.84, in: r), weight: .black, design: .rounded)
    }

    // MARK: Easy-read faces

    func simple(_ face: TileFace, in r: CGRect, american: Bool) {
        let big = min(r.width * 1.05, r.height * 0.62)
        let small = r.width * 0.34
        let top = point(0.5, 0.36, in: r), bottom = point(0.5, 0.83, in: r)
        if let suit = face.suit, let rank = face.rank {
            let ink = TileArt.suitInk(suit)
            text("\(rank)", size: big, color: ink.color(style), at: top, design: .rounded)
            switch suit {
            case .characters: text("萬", size: small, color: ink.color(style), at: bottom)
            case .dots: dot(bottom, small * 0.42, ink)
            case .bamboo: stick(bottom, width: small * 0.26, height: small * 0.9, ink)
            }
        } else if let wind = face.wind {
            text(wind.letter, size: big, color: style.ink.color, at: top, design: .rounded)
            text(wind.glyph, size: small, color: style.ink.color, at: bottom)
        } else if let dragon = face.dragon {
            switch dragon {
            case .red:
                text("R", size: big, color: style.red.color, at: top, design: .rounded)
                text("中", size: small, color: style.red.color, at: bottom)
            case .green:
                text("G", size: big, color: style.green.color, at: top, design: .rounded)
                text("發", size: small, color: style.green.color, at: bottom)
            case .white:
                if american {
                    whiteDragon(in: CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height * 0.7))
                    text("0", size: small, color: style.blue.color, at: bottom, design: .rounded)
                } else {
                    whiteDragon(in: r)
                }
            }
        } else if face.isJoker {
            joker(in: r)
        } else {
            let n = face.flowerNumber ?? 1
            blossom(at: top, radius: big * 0.34, petals: face.index >= 38 ? style.green.color : style.red.color, center: style.face.color)
            text(american ? "F" : "F\(n)", size: small, color: style.ink.color, at: bottom, design: .rounded)
        }
    }
}

/// A row of tiles from compact notation, for help screens and examples.
public struct TileRow: View {
    public var faces: [[TileFace]]
    public var width: CGFloat
    public var style: TileStyle
    public var showIndex: Bool
    public var american: Bool

    /// `notation` uses the same compact form as `TileFace.parse`; spaces separate groups.
    public init(_ notation: String, width: CGFloat, style: TileStyle, showIndex: Bool = false, american: Bool = false) {
        self.faces = notation.split(separator: " ").map { TileFace.parse(String($0)) }
        self.width = width
        self.style = style
        self.showIndex = showIndex
        self.american = american
    }

    public var body: some View {
        HStack(spacing: width * 0.3) {
            ForEach(Array(faces.enumerated()), id: \.offset) { _, group in
                HStack(spacing: 1) {
                    ForEach(Array(group.enumerated()), id: \.offset) { _, face in
                        TileView(face: face, width: width, style: style, showIndex: showIndex, american: american)
                    }
                }
            }
        }
    }
}
