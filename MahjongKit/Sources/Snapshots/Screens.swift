#if os(macOS)
import SwiftUI
import MahjongCore
import MahjongUI

@MainActor enum Screens {
    /// A match advanced by the bots until it is the human's turn with some action on the table.
    static func midGame(_ rules: RuleSet, seed: UInt64, minDiscards: Int, stopIn phase: Phase = .turn) -> Match {
        var match = Match(config: MatchConfig(rules: rules, hands: 4), seed: seed)
        var rng = SeededRNG(seed: seed)
        var game = match.game
        var steps = 0
        while game.phase != .finished && steps < 2000 {
            steps += 1
            let discards = game.players.reduce(0) { $0 + $1.discards.count }
            if game.phase == phase && game.seatsToAct.contains(0) && (discards >= minDiscards || phase == .charleston) { break }
            guard let seat = game.seatsToAct.first else { break }
            let action = Bot(level: .expert).decide(game, seat: seat, rng: &rng)
            _ = try? game.apply(action, by: seat)
        }
        match.game = game
        return match
    }

    static func table(_ app: AppModel, _ match: Match, size: CGSize, result: Bool = false) -> some View {
        let session = GameSession(match: match, settings: app.settings, persists: false)
        session.showResult = result
        return GameView(session: session)
            .environment(app)
            .frame(width: size.width, height: size.height)
    }

    static func renderAll(to out: String, which: String) {
        let app = AppModel()
        let mac = CGSize(width: 1200, height: 780)
        let phoneWide = CGSize(width: 852, height: 393)
        let phoneTall = CGSize(width: 393, height: 780)
        if which == "all" || which == "table" {
            let chinese = midGame(.chinese, seed: 21, minDiscards: 40)
            render(table(app, chinese, size: mac), to: out + "/table-chinese-mac.png", scale: 1)
            render(table(app, chinese, size: phoneWide), to: out + "/table-chinese-phone-wide.png")
            render(table(app, chinese, size: phoneTall), to: out + "/table-chinese-phone-tall.png")
            let american = midGame(.american, seed: 5, minDiscards: 30)
            render(table(app, american, size: mac), to: out + "/table-american-mac.png", scale: 1)
            render(table(app, midGame(.american, seed: 5, minDiscards: 0, stopIn: .charleston), size: phoneTall), to: out + "/table-charleston-phone-tall.png")
        }
        if which == "all" || which == "layout" {
            // The table at a range of window and screen sizes, early and late in a hand.
            let sizes: [(String, CGSize)] = [
                ("mac-min", CGSize(width: 900, height: 620)), ("mac", CGSize(width: 1240, height: 820)),
                ("mac-large", CGSize(width: 1920, height: 1080)), ("ipad-wide", CGSize(width: 1180, height: 820)),
                ("ipad-tall", CGSize(width: 820, height: 1180)), ("ipad13-tall", CGSize(width: 1032, height: 1376)),
                ("ipad-mini-tall", CGSize(width: 744, height: 1133)),
            ]
            let stages: [(String, Match)] = [
                ("early", midGame(.chinese, seed: 21, minDiscards: 7)),
                ("late", midGame(.chinese, seed: 33, minDiscards: 70)),
                ("american", midGame(.american, seed: 5, minDiscards: 45)),
                // Sixteen-tile hands, with plenty of flowers set aside: the most there is to fit.
                ("filipino", midGame(.filipino, seed: 3, minDiscards: 30)),
            ]
            for (name, size) in sizes {
                for (stage, match) in stages {
                    render(table(app, match, size: size), to: out + "/layout-\(name)-\(stage).png", scale: 1)
                }
            }
        }
        if which == "all" || which == "landscape" {
            // A phone on its side and an iPad on its side, inside their safe areas.
            let sizes: [(String, CGSize)] = [
                ("phone", CGSize(width: 750, height: 381)), ("phone-small", CGSize(width: 667, height: 375)),
                ("phone-max", CGSize(width: 832, height: 419)),
                ("ipad11", CGSize(width: 1210, height: 790)), ("ipad13", CGSize(width: 1376, height: 988)),
                ("ipad-mini", CGSize(width: 1133, height: 700)),
            ]
            let stages: [(String, Match)] = [
                ("early", midGame(.chinese, seed: 21, minDiscards: 7)),
                ("late", midGame(.chinese, seed: 33, minDiscards: 70)),
                ("american", midGame(.american, seed: 5, minDiscards: 45)),
                ("filipino", midGame(.filipino, seed: 3, minDiscards: 30)),
            ]
            for (name, size) in sizes {
                for (stage, match) in stages {
                    render(table(app, match, size: size), to: out + "/landscape-\(name)-\(stage).png", scale: name.hasPrefix("phone") ? 2 : 1)
                }
            }
        }
        if which == "all" || which == "duo" {
            // The inner screen of a folding phone on its side: 951 by 669 points, with a column
            // 84 points wide down one side that the system keeps for the clock. The table is
            // laid over the column, so the picture is of the whole screen. The margins at the
            // top and bottom are not known for certain, so two likely pairs are drawn.
            let side = CGSize(width: 951, height: 669)
            let margins: [(String, CGSize, EdgeInsets)] = [
                ("duo", side, EdgeInsets(top: 0, leading: 0, bottom: 21, trailing: 84)),
                ("duo-short", side, EdgeInsets(top: 20, leading: 0, bottom: 34, trailing: 84)),
                ("duo-left", side, EdgeInsets(top: 0, leading: 84, bottom: 21, trailing: 0)),
                // Held upright the inner screen is a tall table, inside its margins as before.
                ("duo-upright", CGSize(width: 669, height: 951), EdgeInsets(top: 0, leading: 0, bottom: 34, trailing: 84)),
            ]
            // The fullest table that turns up in a run of deals: the most sets in front of the
            // player and the one opposite, which is what has to fit.
            func busiest(_ rules: RuleSet) -> Match {
                var best = midGame(rules, seed: 1, minDiscards: 55)
                var most = -1
                for seed in UInt64(1)...60 {
                    let match = midGame(rules, seed: seed, minDiscards: 55)
                    let players = match.game.players
                    let count = players[0].melds.count * 3 + players[2].melds.count * 2 + players[0].flowers.count
                    if count > most { (best, most) = (match, count) }
                }
                return best
            }
            let stages: [(String, Match)] = [
                ("early", midGame(.chinese, seed: 21, minDiscards: 7)),
                ("late", midGame(.chinese, seed: 33, minDiscards: 70)),
                ("busy", busiest(.hongKong)),
                ("american", midGame(.american, seed: 5, minDiscards: 45)),
                ("filipino", busiest(.filipino)),
            ]
            for (name, screen, edge) in margins {
                for (stage, match) in stages {
                    let session = GameSession(match: match, settings: app.settings, persists: false)
                    let inside = CGSize(width: screen.width - edge.leading - edge.trailing, height: screen.height - edge.top - edge.bottom)
                    let view = GameView(session: session, margins: edge)
                        .environment(app)
                        .frame(width: inside.width, height: inside.height)
                        .padding(edge)
                        .frame(width: screen.width, height: screen.height)
                        .background(Color(red: 0.11, green: 0.33, blue: 0.24))
                    render(view, to: out + "/\(name)-\(stage).png", scale: 1)
                }
            }
        }
        if which == "all" || which == "styles" {
            // The other ways of laying out the discards.
            let match = midGame(.chinese, seed: 33, minDiscards: 70)
            let size = CGSize(width: 1240, height: 820)
            let style = app.settings.discardStyle
            for other in DiscardStyle.allCases {
                app.settings.discardStyle = other
                render(table(app, match, size: size), to: out + "/style-\(other.rawValue).png", scale: 1)
            }
            app.settings.discardStyle = style
        }
        if which == "all" || which == "value" {
            // The hand-value readout: asked about a tile that would complete the hand for too
            // few points, and then holding the complete hand after taking it for a chow.
            let filler = TileFace.parse("147m 258p 369s ESWN")
            var game = Game(rules: .chinese,
                            hands: [TileFace.parse("11m 24p 456p 456s 789s"), filler, filler, TileFace.parse("3p 147m 258p 369s ESW")],
                            wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 1p"), dealer: 3)
            if let three = game.players[3].hand.first(where: { $0.face == TileFace.parse("3p")[0] }) {
                _ = try? game.apply(.discard(three.id), by: 3)
            }
            var match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
            match.game = game
            render(table(app, match, size: CGSize(width: 1240, height: 820)), to: out + "/value-offered-mac.png", scale: 1)
            render(table(app, match, size: CGSize(width: 393, height: 780)), to: out + "/value-offered-phone-tall.png")
            render(table(app, match, size: CGSize(width: 852, height: 393)), to: out + "/value-offered-phone-wide.png")
            if let chow = game.claimOptions(for: 0).first(where: { if case .chow = $0 { true } else { false } }) {
                _ = try? game.apply(.claim(chow), by: 0)
            }
            match.game = game
            render(table(app, match, size: CGSize(width: 1240, height: 820)), to: out + "/value-complete-mac.png", scale: 1)
            // And once that tile is thrown, waiting for the next player.
            if let tile = game.players[0].hand.first { _ = try? game.apply(.discard(tile.id), by: 0) }
            match.game = game
            render(table(app, match, size: CGSize(width: 1240, height: 820)), to: out + "/value-waiting-mac.png", scale: 1)
            render(table(app, match, size: CGSize(width: 852, height: 393)), to: out + "/value-waiting-phone-wide.png")
            render(table(app, match, size: CGSize(width: 393, height: 780)), to: out + "/value-waiting-phone-tall.png")
        }
        if which == "all" || which == "hongkong" {
            let match = midGame(.hongKong, seed: 14, minDiscards: 30)
            render(table(app, match, size: CGSize(width: 1240, height: 820)), to: out + "/hongkong-mac.png", scale: 1)
            render(table(app, match, size: CGSize(width: 393, height: 780)), to: out + "/hongkong-phone-tall.png")
            var done = midGame(.hongKong, seed: 14, minDiscards: 10_000)
            done.recordResult()
            render(table(app, done, size: CGSize(width: 1240, height: 820), result: true), to: out + "/hongkong-result-mac.png", scale: 1)
        }
        if which == "all" || which == "taiwanese" {
            let match = midGame(.taiwanese, seed: 14, minDiscards: 30)
            render(table(app, match, size: CGSize(width: 1240, height: 820)), to: out + "/taiwanese-mac.png", scale: 1)
            render(table(app, match, size: CGSize(width: 900, height: 620)), to: out + "/taiwanese-mac-min.png", scale: 1)
            render(table(app, match, size: CGSize(width: 393, height: 780)), to: out + "/taiwanese-phone-tall.png")
            render(table(app, match, size: CGSize(width: 852, height: 393)), to: out + "/taiwanese-phone-wide.png")
        }
        if which == "all" || which == "riichi" {
            let match = midGame(.riichi, seed: 23, minDiscards: 28)
            render(table(app, match, size: CGSize(width: 1240, height: 820)), to: out + "/riichi-mac.png", scale: 1)
            render(table(app, match, size: CGSize(width: 393, height: 780)), to: out + "/riichi-phone-tall.png")
            render(table(app, match, size: CGSize(width: 852, height: 393)), to: out + "/riichi-phone-wide.png")
            var done = midGame(.riichi, seed: 23, minDiscards: 10_000)
            done.recordResult()
            render(table(app, done, size: CGSize(width: 1240, height: 820), result: true), to: out + "/riichi-result-mac.png", scale: 1)
        }
        if which == "all" || which == "sichuan" {
            let match = midGame(.sichuan, seed: 31, minDiscards: 30)
            render(table(app, match, size: CGSize(width: 1240, height: 820)), to: out + "/sichuan-mac.png", scale: 1)
            render(table(app, match, size: CGSize(width: 393, height: 780)), to: out + "/sichuan-phone-tall.png")
            var done = midGame(.sichuan, seed: 31, minDiscards: 10_000)
            done.recordResult()
            render(table(app, done, size: CGSize(width: 1240, height: 820), result: true), to: out + "/sichuan-result-mac.png", scale: 1)
            // The choice of suit at the start of a hand.
            render(table(app, Match(config: MatchConfig(rules: .sichuan, hands: 4), seed: 31), size: CGSize(width: 1240, height: 820)),
                   to: out + "/sichuan-choose-mac.png", scale: 1)
        }
        if which == "all" || which == "singapore" {
            // The four animal tiles, large and at table size, in every tile style.
            let faces = (1...4).map(TileFace.animal) + [TileFace(index: 18), TileFace(index: 34)]
            let sheet = VStack(alignment: .leading, spacing: 16) {
                ForEach(app.themes.tileStyles) { style in
                    HStack(spacing: 10) {
                        ForEach(faces, id: \.index) { TileView(face: $0, width: 120, style: style) }
                        ForEach(faces, id: \.index) { TileView(face: $0, width: 44, style: style) }
                        ForEach(faces, id: \.index) { TileView(face: $0, width: 22, style: style) }
                    }
                }
            }
            .padding(24)
            .background(Color(red: 0.1, green: 0.35, blue: 0.25))
            render(sheet, to: out + "/singapore-animals.png", scale: 1)
            let match = midGame(.singaporean, seed: 12, minDiscards: 40)
            render(table(app, match, size: CGSize(width: 1240, height: 820)), to: out + "/singapore-mac.png", scale: 1)
            render(table(app, match, size: CGSize(width: 393, height: 780)), to: out + "/singapore-phone-tall.png")
            var done = midGame(.singaporean, seed: 12, minDiscards: 10_000)
            done.recordResult()
            render(table(app, done, size: CGSize(width: 1240, height: 820), result: true), to: out + "/singapore-result-mac.png", scale: 1)
        }
        if which == "all" || which == "british" {
            let match = midGame(.british, seed: 4, minDiscards: 44)
            render(table(app, match, size: CGSize(width: 1240, height: 820)), to: out + "/british-mac.png", scale: 1)
            // A goulash: the exchange before play, and a hand under way with jokers in it.
            var goulash = Match(config: MatchConfig(rules: .british, hands: 4), seed: 4)
            goulash.game = Game(rules: .british, dealer: goulash.game.dealer, seed: 6, goulash: true)
            render(table(app, goulash, size: CGSize(width: 1240, height: 820)), to: out + "/goulash-exchange-mac.png", scale: 1)
            var rng = SeededRNG(seed: 6)
            var steps = 0
            while goulash.game.phase != .finished && steps < 400 {
                steps += 1
                let discards = goulash.game.players.reduce(0) { $0 + $1.discards.count }
                if goulash.game.phase == .turn && goulash.game.seatsToAct == [0] && discards >= 24 { break }
                guard let seat = goulash.game.seatsToAct.first else { break }
                _ = try? goulash.game.apply(Bot(level: .expert).decide(goulash.game, seat: seat, rng: &rng), by: seat)
            }
            render(table(app, goulash, size: CGSize(width: 1240, height: 820)), to: out + "/goulash-mac.png", scale: 1)
            var done = midGame(.british, seed: 4, minDiscards: 10_000)
            done.recordResult()
            render(table(app, done, size: CGSize(width: 1240, height: 820), result: true), to: out + "/british-result-mac.png", scale: 1)
            render(table(app, done, size: CGSize(width: 393, height: 780), result: true), to: out + "/british-result-phone.png")
        }
        if which == "all" || which == "filipino" {
            let match = midGame(.filipino, seed: 8, minDiscards: 36)
            render(table(app, match, size: CGSize(width: 1240, height: 820)), to: out + "/filipino-mac.png", scale: 1)
            render(table(app, match, size: CGSize(width: 393, height: 780)), to: out + "/filipino-phone-tall.png")
            render(table(app, match, size: CGSize(width: 852, height: 393)), to: out + "/filipino-phone-wide.png")
            // With the joker: the tile turned up is shown, and its copies in the hand are starred.
            var wild = Match(config: MatchConfig(rules: .filipino, hands: 4, houseRules: [.filipinoJoker]), seed: 8)
            for seed in 1...200 {
                let g = Game(rules: .filipino, dealer: 0, seed: UInt64(seed), houseRules: [.filipinoJoker])
                if g.phase == .turn, g.players[0].hand.contains(where: g.isWild) { wild.game = g; break }
            }
            render(table(app, wild, size: CGSize(width: 1240, height: 820)), to: out + "/filipino-joker-mac.png", scale: 1)
            render(table(app, wild, size: CGSize(width: 393, height: 780)), to: out + "/filipino-joker-phone.png")
            var done = midGame(.filipino, seed: 8, minDiscards: 10_000)
            done.recordResult()
            render(table(app, done, size: CGSize(width: 1240, height: 820), result: true), to: out + "/filipino-result-mac.png", scale: 1)
        }
        if which == "all" || which == "australian" {
            // Hands are short here: a dozen discards is well into one.
            var match = midGame(.australian, seed: 8, minDiscards: 12)
            for seed in 8...40 where match.game.phase == .finished { match = midGame(.australian, seed: UInt64(seed), minDiscards: 12) }
            render(table(app, match, size: CGSize(width: 1240, height: 820)), to: out + "/australian-mac.png", scale: 1)
            render(table(app, match, size: CGSize(width: 393, height: 780)), to: out + "/australian-phone-tall.png")
            render(table(app, match, size: CGSize(width: 852, height: 393)), to: out + "/australian-phone-wide.png")
            // A finished hand, preferably a special hand with somebody fishing.
            var done = midGame(.australian, seed: 8, minDiscards: 10_000)
            for seed in 8...80 {
                done = midGame(.australian, seed: UInt64(seed), minDiscards: 10_000)
                if let r = done.game.result, r.winner != nil, r.cardHandID != 0, r.readySeats?.isEmpty == false { break }
            }
            done.recordResult()
            render(table(app, done, size: CGSize(width: 1240, height: 820), result: true), to: out + "/australian-result-mac.png", scale: 1)
            render(table(app, done, size: CGSize(width: 393, height: 780), result: true), to: out + "/australian-result-phone.png")
            // A hand from the strip laid out with the player's tiles, as the popover shows it.
            let tiles = TileFace.parse("468m 347p 5567s EE CF")
            for name in ["Teachers", "Anything", "Windy Seas", "Scrambled Eggs", "Five Odd Honours", "Unique Wonder", "Royal Ruby"] {
                guard let hand = AustralianScorer.hands.first(where: { $0.name == name }) else { continue }
                let layout = AustralianScorer.layout(hand, counts: tiles.counts34, melds: []).map {
                    HandLayout(name: hand.name, text: hand.text + " " + hand.exposure.note, away: $0.away, groups: $0.groups, spare: $0.spare)
                }
                for scheme in [ColorScheme.light, .dark] {
                    let file = name.lowercased().replacingOccurrences(of: " ", with: "-") + (scheme == .dark ? "-dark" : "")
                    render(SheetHandView(name: hand.name, layout: layout) {}
                        .background(scheme == .dark ? Color(white: 0.16) : Color(white: 0.96))
                        .environment(\.colorScheme, scheme), to: out + "/australian-hand-\(file).png")
                }
            }
        }
        if which == "all" || which == "hands" {
            // The hands in the closest-hands strip laid out, in the other rule sets.
            let games: [(RuleSet, UInt64, Int)] = [(.chinese, 21, 24), (.riichi, 5, 20), (.hongKong, 14, 30), (.british, 4, 30),
                                                   (.indian, 8, 24), (.sichuan, 31, 20), (.taiwanese, 9, 30), (.american, 5, 20)]
            for (rules, seed, discards) in games {
                let game = midGame(rules, seed: seed, minDiscards: discards).game
                var layouts = Coach.chinesePlans(game, seat: 0).compactMap { game.handLayout(named: $0.name, for: 0) }
                layouts += Coach.cardProgress(game, seat: 0).compactMap { game.cardLayout($0.hand.id, for: 0) }
                for (n, layout) in layouts.enumerated() {
                    render(SheetHandView(name: layout.name, layout: layout) {}
                        .background(Color(white: 0.96))
                        .environment(\.colorScheme, .light), to: out + "/hand-\(rules.rawValue)-\(n).png")
                }
            }
        }
        if which == "all" || which == "indian" {
            let match = midGame(.indian, seed: 8, minDiscards: 30)
            render(table(app, match, size: CGSize(width: 1240, height: 820)), to: out + "/indian-mac.png", scale: 1)
            render(table(app, match, size: CGSize(width: 393, height: 780)), to: out + "/indian-phone-tall.png")
            render(table(app, match, size: CGSize(width: 852, height: 393)), to: out + "/indian-phone-wide.png")
            // A finished hand, preferably one with a set across the suits to show.
            var done = midGame(.indian, seed: 8, minDiscards: 10_000)
            for seed in 8...60 {
                done = midGame(.indian, seed: UInt64(seed), minDiscards: 10_000)
                if done.game.result?.lines.contains(where: { $0.name.hasPrefix("Crochet") }) == true { break }
            }
            done.recordResult()
            render(table(app, done, size: CGSize(width: 1240, height: 820), result: true), to: out + "/indian-result-mac.png", scale: 1)
            render(table(app, done, size: CGSize(width: 393, height: 780), result: true), to: out + "/indian-result-phone.png")
            // The player's turn with a joker on the table that can be taken back.
            if let scene = DemoScenes.indianJoker() {
                var m = Match(config: MatchConfig(rules: .indian, hands: 4), seed: 8)
                m.game = scene
                render(table(app, m, size: CGSize(width: 1240, height: 820)), to: out + "/indian-joker-mac.png", scale: 1)
                render(table(app, m, size: CGSize(width: 393, height: 780)), to: out + "/indian-joker-phone.png")
                // And once Take Joker has been pressed, with the ways to do it on offer.
                for size in [CGSize(width: 1240, height: 820), CGSize(width: 393, height: 780)] {
                    let session = GameSession(match: m, settings: app.settings, persists: false)
                    session.takeJoker()
                    render(GameView(session: session).environment(app).frame(width: size.width, height: size.height),
                           to: out + "/indian-joker-choice-\(Int(size.width)).png", scale: size.width > 500 ? 1 : 2)
                }
            } else {
                print("the Indian joker scene could not be set up")
            }
        }
        if which == "store" {
            // The Mac pictures for the App Store: the table as a Mac window of 1440 by 900
            // points shows it, at twice the size so that they are sharp (2880 by 1800 pixels).
            let size = CGSize(width: 1440, height: 900)
            let scenes: [(String, RuleSet, UInt64, Int)] = [
                ("01-chinese", .chinese, 33, 70), ("02-riichi", .riichi, 5, 36), ("03-british", .british, 4, 44),
                ("04-singaporean", .singaporean, 12, 40), ("05-taiwanese", .taiwanese, 9, 40), ("06-american", .american, 5, 30),
            ]
            let discards = app.settings.discardStyle
            for (name, rules, first, count) in scenes {
                // A hand that ended before that many discards is no use: try the next deal.
                var seed = first
                var match = midGame(rules, seed: seed, minDiscards: count)
                while match.game.phase == .finished && seed < first + 50 {
                    seed += 1
                    match = midGame(rules, seed: seed, minDiscards: count)
                }
                render(table(app, match, size: size), to: out + "/\(name).png", scale: 2)
            }
            app.settings.discardStyle = discards
        }
        if which == "store-duo" {
            // The App Store pictures for an iPhone Duo opened and held on its side: its inner
            // screen is 951 by 669 points, drawn at three times the size (2853 by 2007 pixels,
            // one of the sizes the App Store takes for that phone). These are drawn off screen,
            // like the Mac ones: the simulator cannot be opened from the command line, so its
            // inner screen cannot be photographed by a script. The column down the right is
            // where the phone shows the clock, which a drawing does not have, and the margins
            // at the top and bottom are estimates.
            let screen = CGSize(width: 951, height: 669)
            let edge = EdgeInsets(top: 20, leading: 0, bottom: 34, trailing: 84)
            let inside = CGSize(width: screen.width - edge.leading - edge.trailing, height: screen.height - edge.top - edge.bottom)
            let scenes: [(String, RuleSet, UInt64, Int)] = [
                ("01-chinese", .chinese, 33, 70), ("02-riichi", .riichi, 5, 36), ("03-british", .british, 4, 44),
                ("04-singaporean", .singaporean, 12, 40), ("05-taiwanese", .taiwanese, 9, 40), ("06-american", .american, 5, 30),
            ]
            for (name, rules, first, count) in scenes {
                var seed = first
                var match = midGame(rules, seed: seed, minDiscards: count)
                while match.game.phase == .finished && seed < first + 50 {
                    seed += 1
                    match = midGame(rules, seed: seed, minDiscards: count)
                }
                let session = GameSession(match: match, settings: app.settings, persists: false)
                let view = GameView(session: session, margins: edge)
                    .environment(app)
                    .frame(width: inside.width, height: inside.height)
                    .padding(edge)
                    .frame(width: screen.width, height: screen.height)
                render(view, to: out + "/\(name).png", scale: 3)
            }
        }
        if which == "all" || which == "result" {
            var done = midGame(.chinese, seed: 21, minDiscards: 10_000)
            done.recordResult()
            render(table(app, done, size: mac, result: true), to: out + "/result-chinese-mac.png", scale: 1)
        }
    }
}
#endif

#if os(macOS)
/// The app icon: three tiles fanned on felt. `inset` leaves the margin macOS icons need.
struct IconArt: View {
    var mac: Bool

    var body: some View {
        let size: CGFloat = 1024
        let plate: CGFloat = mac ? 824 : 1024
        ZStack {
            RoundedRectangle(cornerRadius: mac ? 185 : 0, style: .continuous)
                .fill(RadialGradient(colors: [Color(red: 0.22, green: 0.58, blue: 0.42), Color(red: 0.06, green: 0.25, blue: 0.18)],
                                     center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: plate * 0.75))
                .frame(width: plate, height: plate)
                .shadow(color: .black.opacity(mac ? 0.3 : 0), radius: 18, y: 10)
            ZStack {
                tile(.dragon(.green), angle: -16, x: -0.2, y: 0.02)
                tile(.dragon(.white), angle: 16, x: 0.2, y: 0.02)
                tile(.dragon(.red), angle: 0, x: 0, y: -0.03)
            }
            .frame(width: plate, height: plate)
        }
        .frame(width: size, height: size)
    }

    func tile(_ face: TileFace, angle: Double, x: CGFloat, y: CGFloat) -> some View {
        let plate: CGFloat = mac ? 824 : 1024
        return TileView(face: face, width: plate * 0.36, style: .ivory)
            .shadow(color: .black.opacity(0.35), radius: plate * 0.025, y: plate * 0.015)
            .rotationEffect(.degrees(angle), anchor: .bottom)
            .offset(x: x * plate, y: y * plate)
    }
}

extension Screens {
    static func renderIcons(to out: String) {
        render(IconArt(mac: false), to: out + "/icon-ios-1024.png", scale: 1)
        render(IconArt(mac: true), to: out + "/icon-mac-1024.png", scale: 1)
    }
}
#endif

#if os(macOS)
extension Screens {
    /// Plays a real session to the end of a hand, with the coach standing in for the human, and
    /// renders a few frames on the way. This exercises the same code path as the running app.
    static func playThrough(_ rules: RuleSet, to out: String) {
        let app = AppModel()
        app.settings.speed = .fast
        app.settings.sound = false
        app.startMatch(MatchConfig(rules: rules, hands: 2))
        guard let session = app.session else { print("no session"); return }
        session.start()
        var humanMoves = 0, frames = 0
        let deadline = Date().addingTimeInterval(240)
        var hands = 0
        while Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            if session.mode == .finished {
                if !session.showResult { continue }
                hands += 1
                let r = session.game.result
                print("hand \(hands) (\(rules)): winner \(r?.winner.map(String.init) ?? "none"), points \(r?.points ?? 0), scores \(session.match.scores), human moves \(humanMoves)")
                render(GameView(session: session).environment(app).frame(width: 1200, height: 780), to: out + "/play-\(rules)-result-\(hands).png", scale: 1)
                if session.match.isOver { break }
                session.nextHand()
                continue
            }
            guard session.mode != .waiting else { continue }
            session.requestHint()
            guard let hint = session.hint else { print("no hint in mode \(session.mode)"); break }
            humanMoves += 1
            if humanMoves % 12 == 3 && frames < 3 {
                frames += 1
                render(GameView(session: session).environment(app).frame(width: 1200, height: 780), to: out + "/play-\(rules)-\(frames).png", scale: 1)
            }
            switch hint {
            case .discard(let id): session.discard(id)
            case .riichi: session.declareRiichi()
            case .abortHand: session.abortHand()
            case .voidSuit(let suit): session.voidSuit(suit)
            case .declareWin: session.declareWin()
            case .concealedKong(let f): session.kong(f, concealed: true)
            case .addKong(let f): session.kong(f, concealed: false)
            case .exchangeJoker(let id, let owner, let index):
                if let x = session.turnOptions.jokerExchanges.first(where: { $0.handTileID == id && $0.owner == owner && $0.meldIndex == index }) { session.exchange(x) }
            case .recoverJoker(let id, let owner, let index, let with):
                if let x = session.turnOptions.jokerExchanges.first(where: { $0.handTileID == id && $0.owner == owner && $0.meldIndex == index && Set($0.with) == Set(with) }) { session.exchange(x) }
            case .claim(let c): session.claim(c)
            case .charlestonPass: session.passCharleston()
            case .charlestonVote(let yes): session.vote(yes)
            case .courtesyOffer(let n): session.offerCourtesy(n)
            case .setAside(let ids): session.setAside(ids: ids)
            case .bounce(let id, let index):
                if let b = session.turnOptions.bounces.first(where: { $0.handTileID == id && $0.meldIndex == index }) { session.bounce(b) }
            }
        }
        print("played \(hands) hand(s) of \(rules); match over: \(session.match.isOver)")
        app.leaveTable()
    }
}
#endif
