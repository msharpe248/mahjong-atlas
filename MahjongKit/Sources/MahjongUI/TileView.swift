import SwiftUI
import MahjongCore

/// A single tile, drawn entirely in code so it stays sharp at any size and can be re-coloured by
/// a tile style. Pass `face: nil` for a face-down tile. (Another player's
/// concealed tiles are not face-down but standing: see `TileEdge`.)
public struct TileView: View {
    public var face: TileFace?
    public var width: CGFloat
    public var style: TileStyle
    public var showIndex: Bool
    public var american: Bool
    /// A red five: the same tile drawn entirely in red.
    public var red: Bool
    /// Vietnamese: which copy of a joker this is, shown by the shape of the frame round it
    /// (0 rectangle, 1 circle, 2 diamond, 3 hexagon).
    public var frame: Int

    public init(face: TileFace?, width: CGFloat, style: TileStyle, showIndex: Bool = false, american: Bool = false, red: Bool = false,
                frame: Int? = nil) {
        self.face = face
        self.width = width
        self.style = style
        self.showIndex = showIndex
        self.american = american
        self.red = red
        self.frame = frame ?? 0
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
            TileArt.draw(&ctx, size: size, face: face, style: inks, showIndex: showIndex, american: american, frame: frame)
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

/// A tile standing on its end, seen from above. This is how another player's concealed tiles
/// look from your seat: only the top edge shows, the pale body of the tile and, behind it, the
/// thinner coloured back. It takes far less room than a tile lying face-down.
public struct TileEdge: View {
    /// The tile's width: how far it runs along its row or column.
    public var length: CGFloat
    /// The side the coloured back is on. The face looks the other way, at the tile's owner.
    public var back: Edge
    public var style: TileStyle
    /// Front to back. Left out, it is in proportion to the length; a very small tile is drawn
    /// thicker than life so that it still reads as a tile and not as a dash.
    public var thickness: CGFloat?

    public init(length: CGFloat, back: Edge, style: TileStyle, thickness: CGFloat? = nil) {
        self.length = length
        self.back = back
        self.style = style
        self.thickness = thickness
    }

    /// How thick the tile is, front to back.
    public static func depth(for length: CGFloat) -> CGFloat { max(4, (length * 0.6).rounded()) }

    public var body: some View {
        let depth = thickness ?? Self.depth(for: length)
        let across = back == .top || back == .bottom
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let body = Path(roundedRect: CGRect(x: 0, y: 0, width: w, height: h), cornerRadius: min(w, h) * 0.24)
            // The back is the thinner layer: a little over a third of the tile's thickness.
            let band = (depth * 0.36).rounded(.up)
            let rect: CGRect, from: CGPoint, to: CGPoint
            switch back {
            case .top: rect = CGRect(x: 0, y: 0, width: w, height: band); from = CGPoint(x: 0, y: h); to = .zero
            case .bottom: rect = CGRect(x: 0, y: h - band, width: w, height: band); from = .zero; to = CGPoint(x: 0, y: h)
            case .leading: rect = CGRect(x: 0, y: 0, width: band, height: h); from = CGPoint(x: w, y: 0); to = .zero
            case .trailing: rect = CGRect(x: w - band, y: 0, width: band, height: h); from = .zero; to = CGPoint(x: w, y: 0)
            }
            ctx.fill(body, with: .linearGradient(Gradient(colors: [style.face.color, style.faceShade.color]), startPoint: from, endPoint: to))
            var clipped = ctx
            clipped.clip(to: body)
            clipped.fill(Path(rect), with: .linearGradient(Gradient(colors: [style.backAccent.color, style.back.color]), startPoint: from, endPoint: to))
            ctx.stroke(body, with: .color(.black.opacity(0.32)), lineWidth: max(0.5, length * 0.016))
        }
        .frame(width: across ? length : depth, height: across ? depth : length)
        .accessibilityElement()
        .accessibilityLabel("Concealed tile")
    }
}

enum TileArt {
    static func draw(_ ctx: inout GraphicsContext, size: CGSize, face: TileFace?, style: TileStyle,
                     showIndex: Bool, american: Bool, frame: Int = 0) {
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
        case .traditional: art.traditional(face, in: area, american: american, frame: frame)
        case .simple: art.simple(face, in: area, american: american, frame: frame)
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

    func traditional(_ face: TileFace, in r: CGRect, american: Bool, frame: Int = 0) {
        if face.index >= 47 {
            vietnamese(face, in: r, frame: frame, plain: false)
        } else if let suit = face.suit, let rank = face.rank {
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
        } else if face.isAnimal {
            animal(face, in: CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height * 0.68))
            let glyph = ["貓", "鼠", "雞", "蜈"][face.index - 43]
            text(glyph, size: min(r.width * 0.42, r.height * 0.3), color: style.ink.color, at: point(0.5, 0.84, in: r))
        } else {
            flower(face, in: r)
        }
    }

    // MARK: Animals (Singaporean bonus tiles)

    func disc(_ c: CGPoint, _ radius: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
    }

    func oval(_ c: CGPoint, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h)), with: .color(color))
    }

    /// Cat, mouse, rooster or centipede, drawn to fill `r`.
    func animal(_ face: TileFace, in r: CGRect) {
        let u = min(r.width, r.height) * 0.95
        let c = CGPoint(x: r.midX, y: r.midY)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: c.x + x * u, y: c.y + y * u) }
        func line(_ points: [CGPoint], _ color: Color, _ width: CGFloat) {
            var path = Path()
            path.addLines(points)
            ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: u * width, lineCap: .round, lineJoin: .round))
        }
        let ink = style.ink.color, red = style.red.color, green = style.green.color, blue = style.blue.color, paper = style.face.color
        switch face.index {
        case 43:
            // A cat sitting, seen from the front, tail curled to one side.
            var tail = Path()
            tail.move(to: p(0.2, 0.36))
            tail.addQuadCurve(to: p(0.4, 0.02), control: p(0.5, 0.36))
            ctx.stroke(tail, with: .color(ink), style: StrokeStyle(lineWidth: u * 0.09, lineCap: .round))
            oval(p(0, 0.24), u * 0.5, u * 0.46, ink)
            for side: CGFloat in [-1, 1] {
                var ear = Path()
                ear.move(to: p(side * 0.26, -0.44)); ear.addLine(to: p(side * 0.07, -0.3)); ear.addLine(to: p(side * 0.25, -0.14)); ear.closeSubpath()
                ctx.fill(ear, with: .color(ink))
            }
            disc(p(0, -0.14), u * 0.25, ink)
            for side: CGFloat in [-1, 1] {
                oval(p(side * 0.1, -0.18), u * 0.1, u * 0.085, green)
                oval(p(side * 0.1, -0.18), u * 0.03, u * 0.08, ink)
                line([p(side * 0.07, -0.06), p(side * 0.3, -0.1)], paper, 0.018)
                line([p(side * 0.07, -0.04), p(side * 0.3, 0.0)], paper, 0.018)
            }
            disc(p(0, -0.07), u * 0.03, red)
            oval(p(0, 0.3), u * 0.2, u * 0.28, paper)
        case 44:
            // A mouse in profile, nose to the right.
            var tail = Path()
            tail.move(to: p(-0.3, 0.16))
            tail.addCurve(to: p(-0.34, -0.36), control1: p(-0.56, 0.16), control2: p(-0.52, -0.2))
            ctx.stroke(tail, with: .color(red), style: StrokeStyle(lineWidth: u * 0.045, lineCap: .round))
            oval(p(-0.06, 0.1), u * 0.58, u * 0.4, blue)
            var head = Path()
            head.move(to: p(0.08, -0.1))
            head.addQuadCurve(to: p(0.46, 0.14), control: p(0.34, -0.1))
            head.addQuadCurve(to: p(0.08, 0.28), control: p(0.3, 0.3))
            head.closeSubpath()
            ctx.fill(head, with: .color(blue))
            disc(p(0.1, -0.16), u * 0.15, blue)
            disc(p(0.1, -0.16), u * 0.085, red)
            disc(p(0.27, 0.04), u * 0.035, paper)
            disc(p(0.46, 0.14), u * 0.04, ink)
            line([p(0.4, 0.17), p(0.5, 0.28)], ink, 0.015)
            line([p(0.38, 0.19), p(0.42, 0.32)], ink, 0.015)
            for x: CGFloat in [-0.2, 0.08] { line([p(x, 0.28), p(x + 0.05, 0.36)], ink, 0.05) }
        case 45:
            // A rooster: dark body, red comb and wattle, a fan of tail feathers.
            let plumes: [(end: CGPoint, bend: CGPoint, color: Color)] = [
                (p(-0.5, 0.2), p(-0.34, 0.3), blue), (p(-0.54, -0.06), p(-0.42, 0.14), green), (p(-0.42, -0.3), p(-0.48, -0.02), blue),
            ]
            for plume in plumes {
                var feather = Path()
                feather.move(to: p(-0.12, 0.08))
                feather.addQuadCurve(to: plume.end, control: plume.bend)
                ctx.stroke(feather, with: .color(plume.color), style: StrokeStyle(lineWidth: u * 0.1, lineCap: .round))
            }
            var body = Path()
            body.move(to: p(0.22, -0.2))
            body.addQuadCurve(to: p(-0.2, 0.22), control: p(0.36, 0.3))
            body.addQuadCurve(to: p(0.22, -0.2), control: p(-0.3, -0.12))
            ctx.fill(body, with: .color(ink))
            var wing = Path()
            wing.move(to: p(0.1, -0.02))
            wing.addQuadCurve(to: p(-0.14, 0.18), control: p(0.14, 0.2))
            wing.addQuadCurve(to: p(0.1, -0.02), control: p(-0.12, 0.0))
            ctx.fill(wing, with: .color(red))
            for (x, y) in [(0.14, -0.42), (0.23, -0.46), (0.32, -0.42)] { disc(p(x, y), u * 0.065, red) }
            disc(p(0.24, -0.28), u * 0.14, ink)
            oval(p(0.33, -0.14), u * 0.08, u * 0.13, red)
            disc(p(0.27, -0.31), u * 0.03, paper)
            var beak = Path()
            beak.move(to: p(0.36, -0.33)); beak.addLine(to: p(0.5, -0.26)); beak.addLine(to: p(0.35, -0.22)); beak.closeSubpath()
            ctx.fill(beak, with: .color(red))
            line([p(-0.02, 0.22), p(-0.02, 0.42), p(0.07, 0.44)], ink, 0.04)
            line([p(0.1, 0.2), p(0.12, 0.4), p(0.21, 0.42)], ink, 0.04)
        default:
            // A centipede: a curving line of segments, each with a pair of legs.
            let n = 12
            var spine: [CGPoint] = []
            for i in 0..<n {
                let t = CGFloat(i) / CGFloat(n - 1)
                spine.append(p(sin(t * .pi * 1.7) * 0.15, -0.38 + t * 0.8))
            }
            for i in 1..<n {
                let a = spine[max(i - 1, 0)], b = spine[min(i + 1, n - 1)]
                let dx = b.x - a.x, dy = b.y - a.y
                let len = max(sqrt(dx * dx + dy * dy), 0.001)
                let nx = -dy / len * u * 0.15, ny = dx / len * u * 0.15
                line([CGPoint(x: spine[i].x - nx, y: spine[i].y - ny), CGPoint(x: spine[i].x + nx, y: spine[i].y + ny)], ink, 0.028)
            }
            for i in stride(from: n - 1, through: 1, by: -1) { disc(spine[i], u * (i == n - 1 ? 0.05 : 0.065), i % 2 == 0 ? green : blue) }
            line([spine[0], p(-0.14, -0.52)], ink, 0.022)
            line([spine[0], p(0.14, -0.52)], ink, 0.022)
            disc(spine[0], u * 0.09, red)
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

    // MARK: Vietnamese kings, queens and jokers

    /// The outline round a Vietnamese joker. Each copy of a joker has its own shape.
    func jokerFrame(_ frame: Int, in r: CGRect) -> Path {
        switch frame % 4 {
        case 1:
            return Path(ellipseIn: r)
        case 2:
            var p = Path()
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.midY))
            p.closeSubpath()
            return p
        case 3:
            var p = Path()
            let inset = r.height * 0.24
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY + inset))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - inset))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY - inset))
            p.addLine(to: CGPoint(x: r.minX, y: r.minY + inset))
            p.closeSubpath()
            return p
        default:
            return Path(roundedRect: r, cornerRadius: r.width * 0.08)
        }
    }

    /// A small crown: three points on a band.
    func crown(at c: CGPoint, width cw: CGFloat, _ color: Color) {
        let h = cw * 0.62
        var p = Path()
        p.move(to: CGPoint(x: c.x - cw / 2, y: c.y + h / 2))
        p.addLine(to: CGPoint(x: c.x - cw / 2, y: c.y - h / 2))
        p.addLine(to: CGPoint(x: c.x - cw / 4, y: c.y))
        p.addLine(to: CGPoint(x: c.x, y: c.y - h / 2))
        p.addLine(to: CGPoint(x: c.x + cw / 4, y: c.y))
        p.addLine(to: CGPoint(x: c.x + cw / 2, y: c.y - h / 2))
        p.addLine(to: CGPoint(x: c.x + cw / 2, y: c.y + h / 2))
        p.closeSubpath()
        ctx.fill(p, with: .color(color))
    }

    /// What a joker stands for, in a word short enough for the foot of a tile.
    static func jokerWord(_ joker: LimitedJoker) -> String {
        switch joker {
        case .anything: "ANY"
        case .dot: "DOT"
        case .bamboo: "BAM"
        case .character: "CHAR"
        case .wind: "WIND"
        case .dragon: "DRAG"
        case .number: "1–9"
        case .honor: "HON"
        }
    }

    /// The kings and queens (flowers of two more kinds), the Big Flower and the jokers.
    /// - Parameter plain: The easy-read tile set, which says in letters what the tile is.
    func vietnamese(_ face: TileFace, in r: CGRect, frame: Int, plain: Bool) {
        let line = max(0.8, r.width * 0.045)
        if face.isFlower {
            // A king or a queen: its number, a crown, and the character.
            let king = face.index <= 50
            let n = face.flowerNumber ?? 1
            let main = king ? style.ink.color : style.green.color
            let gold = king ? style.red.color : style.blue.color
            if plain {
                crown(at: point(0.5, 0.36, in: r), width: r.width * 0.78, gold)
                text("\(king ? "K" : "Q")\(n)", size: r.width * 0.34, color: main, at: point(0.5, 0.83, in: r), design: .rounded)
            } else {
                text("\(n)", size: r.width * 0.3, color: main, at: point(0.14, 0.1, in: r), design: .rounded)
                crown(at: point(0.62, 0.2, in: r), width: r.width * 0.44, gold)
                text(king ? "皇" : "后", size: min(r.width * 0.78, r.height * 0.5), color: main, at: point(0.5, 0.7, in: r))
            }
            return
        }
        // The blue jokers and the red ones, each in a frame; the Big Flower is among the red.
        let joker = face.limitedJoker
        let color = joker?.isBlue == true ? style.blue.color : style.red.color
        let box = CGRect(x: r.minX + r.width * 0.04, y: r.minY + r.height * 0.02, width: r.width * 0.92, height: r.height * (plain ? 0.68 : 0.96))
        ctx.stroke(jokerFrame(frame, in: box), with: .color(color), lineWidth: line)
        let inner = jokerFrame(frame, in: box.insetBy(dx: line * 1.7, dy: line * 1.7))
        ctx.stroke(inner, with: .color(color.opacity(0.55)), lineWidth: line * 0.5)
        let centre = CGPoint(x: box.midX, y: box.midY)
        // A diamond leaves less room inside it than the other frames.
        let room = min(box.width, box.height) * (frame % 4 == 2 ? 0.5 : frame % 4 == 1 ? 0.66 : 0.74)
        guard let joker else {
            // The Big Flower.
            if plain {
                blossom(at: centre, radius: room * 0.42, petals: style.red.color, center: style.face.color)
                text("BIG", size: r.width * 0.3, color: style.ink.color, at: point(0.5, 0.86, in: r), weight: .black, design: .rounded)
            } else {
                text("花", size: room, color: color, at: centre)
            }
            return
        }
        if joker == .honor {
            // Both characters, one above the other: it stands for winds and dragons alike.
            text("元", size: room * 0.58, color: color, at: CGPoint(x: centre.x - room * 0.17, y: centre.y - room * 0.27))
            text("喜", size: room * 0.58, color: color, at: CGPoint(x: centre.x + room * 0.17, y: centre.y + room * 0.27))
        } else {
            text(joker.glyph, size: room, color: color, at: centre)
        }
        if plain {
            text(Painter.jokerWord(joker), size: r.width * 0.27, color: style.ink.color, at: point(0.5, 0.86, in: r), weight: .black, design: .rounded)
        }
    }

    // MARK: Easy-read faces

    func simple(_ face: TileFace, in r: CGRect, american: Bool, frame: Int = 0) {
        let big = min(r.width * 1.05, r.height * 0.62)
        let small = r.width * 0.34
        let top = point(0.5, 0.36, in: r), bottom = point(0.5, 0.83, in: r)
        if face.index >= 47 {
            vietnamese(face, in: r, frame: frame, plain: true)
        } else if let suit = face.suit, let rank = face.rank {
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
        } else if face.isAnimal {
            // The picture says it all, so it gets the whole tile.
            animal(face, in: r.insetBy(dx: 0, dy: r.height * 0.08))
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

    /// Tiles in groups, with a gap between one group and the next.
    public init(faces: [[TileFace]], width: CGFloat, style: TileStyle, showIndex: Bool = false, american: Bool = false) {
        self.faces = faces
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
