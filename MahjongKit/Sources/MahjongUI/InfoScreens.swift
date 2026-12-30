import SwiftUI
import MahjongCore

// MARK: - How to Play

struct HelpView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        List {
            Section {
                ForEach(HelpTopic.all) { topic in
                    NavigationLink(value: topic) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(topic.title).font(.headline)
                                Text(topic.summary).font(.subheadline).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: topic.icon)
                        }
                        .padding(.vertical, 2)
                    }
                }
            } footer: {
                Text("Every scoring pattern and the full American card are under Winning Hands.")
            }
        }
        .navigationTitle("How to Play")
        .navigationDestination(for: HelpTopic.self) { HelpTopicView(topic: $0) }
    }
}

struct HelpTopicView: View {
    @Environment(AppModel.self) private var app
    var topic: HelpTopic

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ForEach(topic.sections, id: \.heading) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(section.heading).font(.title3.bold())
                        ForEach(section.body, id: \.self) { Text($0) }
                        ForEach(section.bullets, id: \.self) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("•").foregroundStyle(.secondary)
                                Text(line)
                            }
                        }
                        ForEach(section.tiles, id: \.self) { example in
                            VStack(alignment: .leading, spacing: 4) {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    TileRow(example.notation, width: 28, style: app.tileStyle,
                                            showIndex: app.settings.showIndices, american: topic.american)
                                        .padding(.vertical, 2)
                                }
                                Text(example.caption).font(.footnote).foregroundStyle(.secondary)
                            }
                            .padding(.top, 2)
                        }
                    }
                }
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(topic.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

// MARK: - Winning hands

struct ReferenceView: View {
    @Environment(AppModel.self) private var app
    @State private var rules: RuleSet
    @State private var search = ""

    init(rules: RuleSet) { _rules = State(initialValue: rules) }

    /// Australian: the hands you have gone out with in the match being played.
    private var crossedOff: Set<Int> {
        guard let session = app.session, session.rules == .australian else { return [] }
        return Set(session.match.crossedOff?[session.seat] ?? [])
    }

    /// The game at the table, when it is played under the rules showing: its sheet, its card
    /// and its added hands are the ones to show.
    private var game: Game? {
        guard let session = app.session, session.rules == rules else { return nil }
        return session.game
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Rules", selection: $rules) {
                ForEach(RuleSet.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)
            .padding(.horizontal)
            .padding(.vertical, 4)
            Group {
            switch rules {
            case .chinese: FanList(search: search)
            case .hongKong: ScoringTable(rows: HongKongFaan.allCases.map(ScoringRow.init), search: search, intro: "Add up the faan for everything that applies. A hand needs \(HongKongScorer.minimumFaan) faan to go out, unless the match uses relaxed scoring, and none counts for more than \(HongKongScorer.limit). A limit hand scores its own faan and those for how it was won, but nothing for winds, dragons or flowers.") {
                Section("What a hand pays") {
                    ForEach(0...HongKongScorer.limit, id: \.self) { faan in
                        LabeledContent("\(faan) faan", value: "\(HongKongScorer.basePoints(faan: faan))")
                    }
                    Text("Drawn yourself, every player pays you this. Claimed from a discard, the player who threw the tile pays twice this and nobody else pays.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            case .taiwanese: ScoringTable(rows: TaiwaneseTai.allCases.map(ScoringRow.init), search: search, intro: "A hand is five sets and a pair, from sixteen tiles. Add up the tai for everything that applies. There is no minimum to go out and no limit. Seven or eight flowers win on their own, without a finished hand.") {
                Section("What a hand pays") {
                    Text("Each player who pays owes \(TaiwaneseScorer.base) plus the hand's tai. Drawn yourself, all three pay. Claimed from a discard, only the player who threw the tile pays.")
                    Text("The dealer's tai count when the dealer wins. When someone else wins, the dealer alone pays them on top.")
                }
                .font(.subheadline)
            }
            case .riichi: ScoringTable(rows: RiichiYaku.allCases.map(ScoringRow.init), search: search, intro: "A hand needs at least one yaku to win. Add the han of every yaku in the hand, then one for each dora. The figure in brackets is what a yaku is worth once the hand has been opened by calling; a dash means it needs a concealed hand.") {
                Section("From han to points") {
                    Text("Han and fu together set the points: thirty fu is 1,000 at one han, 2,000 at two, 3,900 at three and 7,700 at four, from the player who discarded. Five han is a mangan (8,000), six a haneman (12,000), eight a baiman (16,000), eleven a sanbaiman (24,000) and a yakuman is 32,000. The dealer wins and pays half as much again.")
                    Text("Drawn yourself, the same total is split: the dealer pays half and the other two a quarter each.")
                }
                .font(.subheadline)
            }
            case .sichuan: ScoringTable(rows: SichuanFan.allCases.map(ScoringRow.init), search: search, intro: "A hand is four sets and a pair, or seven pairs, in at most two suits. Add up the fan for everything that applies. Each fan doubles what the hand is paid, up to \(SichuanScorer.cap) fan. There is no minimum: a plain hand wins.") {
                Section("What is paid") {
                    Text("A hand pays 1, doubled for each fan: 2 at one fan, 4 at two, 8 at three or more. A win on a discard is paid by the player who threw the tile. A self-drawn hand is paid by everyone still playing.")
                    Text("A kong is paid for at once: 2 from every player still in for a concealed kong, 2 from the discarder for a kong made on a discard, 1 from every player still in for adding to a pung.")
                    Text("If the wall runs out, a player still holding the suit they gave up pays every ready player 8. A player who is not ready pays each ready player what that hand could have won, and gives back anything they were paid for kongs.")
                }
                .font(.subheadline)
            }
            case .singaporean: ScoringTable(rows: SingaporeTai.allCases.map(ScoringRow.init), search: search, intro: "Add up the tai for everything that applies. A hand needs \(SingaporeScorer.minimumTai) tai to go out, unless the match uses relaxed scoring, and none counts for more than \(SingaporeScorer.limit). Flowers and animals count toward the tai you need.") {
                Section("What a hand pays") {
                    ForEach(0...SingaporeScorer.limit, id: \.self) { tai in
                        LabeledContent("\(tai) tai", value: "\(SingaporeScorer.base(tai: tai))")
                    }
                    Text("Claimed from a discard, the player who threw the tile pays twice this and the other two pay it once. Drawn yourself, all three pay twice this.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Paid on the spot") {
                    LabeledContent("A kong", value: "2 from everyone")
                    LabeledContent("Cat and mouse", value: "2 from everyone")
                    LabeledContent("Rooster and centipede", value: "2 from everyone")
                    LabeledContent("Your own flower and season", value: "2 from everyone")
                    LabeledContent("All four animals, flowers or seasons", value: "4 from everyone")
                    Text("A pair that arrives in the deal is paid 4 instead of 2. These payments are kept even if the hand is drawn.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Paying for everyone") {
                    Text("A player whose discard hands an opponent a big hand pays that hand for all three: the pung that completes all three dragons or all four winds; a dragon or scoring wind that takes what the opponent has on show to \(SingaporeScorer.limit) tai; a tile of the suit to a player showing three sets of it, who wins a Full Colour hand on it; or, with fewer than four tiles left to draw, a winning tile nobody has discarded before.")
                }
                .font(.subheadline)
            }
            case .british: ScoringTable(rows: ScoringRow.british, search: search, intro: "Add up the points for your sets, pairs and flowers, then double the total once for each double. No hand scores more than \(BritishScorer.limit). \((game?.tableMinimum ?? 0) > 0 ? "In this game a hand's whole score must come to \((game?.tableMinimum ?? 0).formatted()) before it can go out, and nobody scores for fishing for a special hand worth less." : "There is no minimum to go out.") A hand may hold only one chow. A special hand scores its fixed amount, plus flowers.") {
                Section("Settling up") {
                    Text("Everyone's hand is scored, not only the winner's. Each loser pays the winner the winner's score. Then the losers settle with each other: the lower score pays the higher the difference.")
                    Text("East pays double and is paid double, whoever went out.")
                    Text("A loser who was one tile from a special hand scores two fifths of it: 400 for a limit hand, 200 for a half-limit hand.")
                    Text("Letting off a cannon: throw the winning tile to a player showing three sets of one suit, of winds, of ones and nines, or of green tiles, when the tile is one of those, and you pay the winner for all three players.")
                }
                .font(.subheadline)
            }
            case .filipino: ScoringTable(rows: FilipinoBonus.allCases.map(ScoringRow.init), search: search, intro: "A hand is five sets and a pair from seventeen tiles, or seven pairs and a set. Only the three suits are played: winds and dragons are flowers. There is no minimum. Going out is worth \(FilipinoScorer.stake), and each extra adds 1 or 2: a quarter or a half of that.") {
                Section("Who pays") {
                    Text("Add up the hand. If you went out on a discard, the player who threw it pays double and the other two pay once. If you drew the tile yourself (bunot), all three pay double.")
                    Text("Kangs, a hand dealt no flowers and a thirteenth flower are paid by all three players the moment they happen, and are kept even if the hand is drawn.")
                }
                .font(.subheadline)
            }
            case .indian: ScoringTable(rows: IndianGroup.allCases.map(ScoringRow.init), search: search, intro: "A hand is four sets and a pair. Beside pungs, chows and kongs, a set may run across the suits: a mixed chow or a crochet. There is no scoring and no minimum: the first player to complete a hand wins it, and the match counts hands won.") {
                Section("Jokers") {
                    Text("The four flowers and four seasons are jokers, unless the match is played without them. They stay in your hand, marked with a star.")
                    Text("A joker stands for one missing tile in a pung, a chow, a mixed chow or a crochet: one joker to a set. A kong and a pair take none.")
                    Text("A discarded joker is dead. On your turn you may take a joker back from a pung or chow on the table by giving the tile it stands for, if you put it straight down again with two of your own tiles as a new pung or chow.")
                }
                .font(.subheadline)
                Section("Fishing") {
                    Text("A player one tile from a complete hand is fishing. The game marks it beside the player's name.")
                }
                .font(.subheadline)
            }
            case .australian: ScoringTable(rows: ScoringRow.australian(crossed: crossedOff, sheet: game?.sheet ?? AustralianScorer.hands, plain: game?.plainHandValue,
                                                                                  minimum: game?.tableMinimum ?? 0,
                                                                                  leftOut: game.map { $0.wholeSheet.count - $0.sheet.count } ?? 0), search: search, intro: "The game is played from a sheet. You go out with the Basic Hand or with one of the special hands, and nothing else counts. Points go on your own score: nobody pays anybody. Each hand is marked Concealed (every tile from the wall, though the last may be a discard), Pungs open (pungs and kongs may be claimed) or Open (pungs, kongs and one chow may be claimed).") {
                Section("Crossing off") {
                    Text("Once you have gone out with a hand it is crossed off your sheet for the rest of the \(game?.houseRules?.contains(.australianRoundSheets) == true ? "round" : "match"), and you need a different one next time. The option \"Hands can be won again\" turns this off.")
                    Text("A mixed chow is three numbers in a row with one tile from each suit. A knitted triple is the same number in all three suits, and a knitted pair the same number in two.")
                }
                .font(.subheadline)
            }
            case .vietnamese: ScoringTable(rows: VietnamesePattern.allCases.map(ScoringRow.init), search: search, intro: "A hand is four sets and a pair. Add up the phán for everything that applies: the hand, how it was won, and the flowers and jokers set aside. Six phán make a mủn. There is no minimum to go out and no limit. Only the winner is paid.") {
                Section("What a hand pays") {
                    ForEach(0...5, id: \.self) { phan in
                        let pay = VietnameseScorer.payment(phan)
                        LabeledContent("\(phan) phán", value: pay.single == pay.double ? "\(pay.single)" : "\(pay.single), or \(pay.double) doubled")
                    }
                    ForEach(1...4, id: \.self) { mun in
                        let pay = VietnameseScorer.payment(mun * 6)
                        LabeledContent("\(mun) mủn", value: "\(pay.single), or \(pay.double) doubled")
                    }
                    Text("The player who threw the winning tile pays the doubled amount and the other two the single one. Drawn yourself, all three pay double. Each phán left over above a mủn adds 6 to every payment, unless the match was set up with a different figure.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Progressive Counting") {
                    Text("Beside a pattern worth a mủn or more, each three-phán pattern (All Called, Half Flush, All Sets) counts as a mủn. Single Wait, All Runs and Fully Closed together count as one such pattern.")
                    Text("Without one, two three-phán patterns make a mủn between them and each further one is a mủn. Little Three Dragons does not raise the others. Big Three Dragons raises them from the second.")
                }
                .font(.subheadline)
            }
            case .american: CardList(search: search)
            }
            }
            // The hands added to the game at the table, where it has no sheet of its own.
            .environment(\.addedRows, game.map { ScoringRow.added($0.addedHands, rules: rules) } ?? [])
        }
        .searchable(text: $search, prompt: rules == .american ? "Search the card" : "Search patterns")
        .navigationTitle("Winning Hands")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

/// One line of a rule set's scoring table.
struct ScoringRow: Identifiable {
    var id: String
    var name: String
    var localName: String
    var value: Int
    var group: String
    var summary: String
    /// Shown in place of `value` where the worth is not a plain number.
    var valueText: String?

    init(_ name: String, _ worth: String, group: String, _ summary: String) {
        (id, self.name, localName, value, self.group, self.summary, valueText) = (group + name, name, "", 0, group, summary, worth)
    }

    /// The hands added to a game that has no sheet of its own, each with what it is worth.
    static func added(_ hands: [AustralianHand], rules: RuleSet) -> [ScoringRow] {
        hands.map { hand in
            var text = hand.text + " " + hand.exposure.note
            if hand.selfDrawnOnly { text += " The last tile must be your own draw." }
            if hand.keptConcealed { text += " " + ScoringRow.keptConcealedNote }
            if !hand.alsoCalled.isEmpty { text += " Also called \(hand.alsoCalled.joined(separator: ", "))." }
            return ScoringRow(hand.name, hand.value.map { rules.amount($0.value) } ?? "", group: "Added: \(hand.section)", text)
        }
    }

    /// Said of a hand that may be played with sets claimed, but not in this game.
    static let keptConcealedNote = "In this game it is played concealed: with a set claimed it would be worth less than a hand needs to go out."

    /// The Australian sheet: what scores, and then every hand. With `plain`, hands score
    /// their own values and a hand with none scores that. `minimum` is what a hand must be
    /// worth to go out, where the table set an amount, and `leftOut` how many hands that
    /// takes off the sheet.
    static func australian(crossed: Set<Int>, sheet: [AustralianHand] = AustralianScorer.hands, plain: Int? = nil,
                           minimum: Int = 0, leftOut: Int = 0) -> [ScoringRow] {
        let points = "Points"
        if let plain {
            var rows: [ScoringRow] = []
            if minimum > 0 {
                let gone = leftOut == 0 ? "Every hand in the lists chosen is worth that."
                    : "\(leftOut) hand\(leftOut == 1 ? "" : "s") worth less \(leftOut == 1 ? "is" : "are") not on the sheet for this game, and nobody scores for fishing for one."
                rows.append(ScoringRow("To go out", "\(minimum.formatted())", group: points, "A hand must be worth \(minimum.formatted()) to go out. \(gone) A hand worth that only while no set has been claimed is played concealed."))
            }
            rows += [
                ScoringRow("Mahjong", "its value", group: points, "Going out scores what the hand is worth: the amount its list gives, shown beside each hand below. A hand no list gives a value to, the Basic Hand among them, scores \(plain)."),
                ScoringRow("Fishing", "its value", group: points, "For being one tile from a hand on the sheet when the hand ends: what that hand gives for fishing, or two fifths of its value if its list does not say. One tile from several, you score for the dearest."),
                ScoringRow("With sets claimed", "less", group: points, "Some hands are worth less when a set was taken from a discard on the way: the smaller amount is shown after the larger."),
            ]
            for hand in sheet {
                let done = crossed.contains(hand.id)
                var worth = hand.value.map { v in v.exposed.map { "\(v.value) / \($0)" } ?? "\(v.value)" } ?? "\(plain)"
                // Played concealed, there is no smaller amount to show.
                if hand.keptConcealed, let value = hand.value { worth = "\(value.value)" }
                if done { worth = "Crossed off" }
                var text = hand.text + " " + hand.exposure.note
                if hand.selfDrawnOnly { text += " The last tile must be your own draw." }
                if hand.keptConcealed { text += " " + keptConcealedNote }
                if !hand.alsoCalled.isEmpty { text += " Also called \(hand.alsoCalled.joined(separator: ", "))." }
                if done { text += " You have gone out with this hand, so it is crossed off." }
                rows.append(ScoringRow(hand.name, worth, group: hand.section, text))
            }
            return rows
        }
        var rows = [
            ScoringRow("Mahjong", "\(AustralianScorer.mahjong)", group: points, "Going out with any hand on the sheet. Every hand is worth the same."),
            ScoringRow("Picked from the wall", "\(AustralianScorer.selfPicked)", group: points, "Added when you drew the last tile yourself."),
            ScoringRow("Fishing", "\(AustralianScorer.fishing)", group: points, "For being one tile from a hand on the sheet when the hand ends, whether somebody else went out or the wall ran out. You score for Mahjong or for fishing, never both."),
            ScoringRow("Kong", "\(AustralianScorer.kong)", group: points, "For each kong, but only if you went out or were fishing."),
            ScoringRow("Own flower", "\(AustralianScorer.ownFlower)", group: points, "For each flower or season with your seat's number: 1 East, 2 South, 3 West, 4 North. Scored whatever else happens."),
            ScoringRow("Bouquet", "\(AustralianScorer.bouquet)", group: points, "All four flowers, or all four seasons. Scored whatever else happens, on top of the point for your own."),
        ]
        for hand in sheet {
            let worth = switch hand.exposure {
            case .concealed: "Concealed"
            case .pungs: "Pungs open"
            case .basic, .open: "Open"
            }
            let done = crossed.contains(hand.id)
            var text = hand.text
            if hand.selfDrawnOnly { text += " The last tile must be your own draw." }
            if !hand.alsoCalled.isEmpty { text += " Also called \(hand.alsoCalled.joined(separator: ", "))." }
            rows.append(ScoringRow(hand.name, done ? "Crossed off" : worth, group: hand.section,
                                   done ? text + " You have gone out with this hand, so it is crossed off." : text))
        }
        return rows
    }

    /// The British scoring table: points, doubles and the special hands.
    static let british: [ScoringRow] = {
        let points = "Points", all = "Doubles for every player", out = "Doubles for going out", special = "Special hands"
        var rows = [
            ScoringRow("Going Mah-Jong", "20", group: points, "For the player who goes out with an ordinary hand."),
            ScoringRow("Winning tile from the wall", "2", group: points, "Drawing the tile that completes the hand yourself."),
            ScoringRow("Pung", "2 or 4", group: points, "2 exposed, 4 concealed. Twice that for ones, nines, winds and dragons: 4 and 8."),
            ScoringRow("Kong", "8 or 16", group: points, "8 exposed, 16 concealed. Twice that for ones, nines, winds and dragons: 16 and 32."),
            ScoringRow("Chow", "0", group: points, "A chow scores nothing, and a hand may hold only one."),
            ScoringRow("Scoring pair", "2", group: points, "A pair of dragons, of your own wind, or of the wind of the round."),
            ScoringRow("Flower or season", "4", group: points, "Each one you have set aside."),
            ScoringRow("A set of dragons", "1 double", group: all, "Each pung or kong of dragons."),
            ScoringRow("Own wind", "1 double", group: all, "A pung or kong of your own wind."),
            ScoringRow("Wind of the round", "1 double", group: all, "A pung or kong of the round's wind. If it is also your own, that is two doubles."),
            ScoringRow("Own flower, own season", "1 double", group: all, "The flower, or the season, with your seat's number: 1 East, 2 South, 3 West, 4 North. One double each."),
            ScoringRow("All four flowers, all four seasons", "2 doubles", group: all, "A whole set of four. This takes the place of the double for your own."),
            ScoringRow("Clean hand", "1 double", group: out, "One suit only, with or without winds and dragons."),
            ScoringRow("No chows", "1 double", group: out, "Four pungs or kongs and a pair."),
            ScoringRow("All concealed", "1 double", group: out, "No set claimed from a discard. The winning tile may be one."),
            ScoringRow("All majors", "1 double", group: out, "Nothing but ones, nines, winds and dragons."),
            ScoringRow("Last tile of the wall", "1 double", group: out, "Going out with the last tile drawn, or with the discard that follows it."),
            ScoringRow("Tile from the kong box", "1 double", group: out, "Going out with the tile drawn to replace a flower or a kong."),
            ScoringRow("Robbing a kong", "1 double", group: out, "Going out with the tile another player adds to a pung."),
            ScoringRow("Original call", "1 double", group: out, "The hand was ready after your first discard, and you have not changed it since."),
        ]
        rows += BritishHand.allCases.map { ScoringRow($0.name, $0.worthText, group: special, $0.summary) }
        return rows
    }()

    init(_ p: VietnamesePattern) {
        (id, name, localName, value, group, summary, valueText) = (p.rawValue, p.name, p.nativeName, p.phan, p.group.rawValue, p.summary, VietnameseScorer.amount(p.phan))
    }

    init(_ g: IndianGroup) {
        (id, name, localName, value, group, summary, valueText) = (g.rawValue, g.name, "", 0, g.section.rawValue, g.summary, g.size)
    }

    init(_ f: FilipinoBonus) {
        (id, name, localName, value, group, summary) = (f.rawValue, f.name, f.localName, f.value, f.group.rawValue, f.summary)
    }

    init(_ f: SingaporeTai) {
        (id, name, localName, value, group, summary) = (f.rawValue, f.name, f.chineseName, f.tai, f.group.rawValue, f.summary)
    }

    init(_ f: HongKongFaan) {
        (id, name, localName, value, group, summary) = (f.rawValue, f.name, f.chineseName, f.faan, f.group.rawValue, f.summary)
    }

    init(_ y: RiichiYaku) {
        let open = y.isYakuman ? "" : y.openHan == 0 ? " (–)" : y.openHan == y.closedHan ? "" : " (\(y.openHan))"
        (id, name, localName, value, group, summary) = (y.rawValue, y.name, y.japaneseName + open, y.isYakuman ? 13 : y.closedHan, y.group.rawValue, y.summary)
    }

    init(_ f: SichuanFan) {
        (id, name, localName, value, group, summary) = (f.rawValue, f.name, f.chineseName, f.fan, f.group.rawValue, f.summary)
    }

    init(_ t: TaiwaneseTai) {
        (id, name, localName, value, group, summary) = (t.rawValue, t.name, t.chineseName, t.tai, t.group.rawValue, t.summary)
    }
}

/// A scoring table in groups, with an introduction above and whatever the rule set wants to
/// add (how hands are paid) below.
private struct ScoringTable<Footer: View>: View {
    @Environment(\.addedRows) private var addedRows
    var rows: [ScoringRow]
    var search: String
    var intro: String
    @ViewBuilder var footer: Footer

    var body: some View {
        let rows = rows + addedRows
        let shown = rows.filter {
            search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.summary.localizedCaseInsensitiveContains(search)
                || $0.localName.contains(search)
        }
        var groups: [String] = []
        for row in rows where !groups.contains(row.group) { groups.append(row.group) }
        return List {
            Section {
                Text(intro).font(.subheadline).foregroundStyle(.secondary)
                // Rules vary between tables; Help says which reading the game uses.
                Text("Tables differ on some of these rules. Help sets out how this game reads them, at the end of the topic for these rules.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(groups, id: \.self) { group in
                let members = shown.filter { $0.group == group }
                if !members.isEmpty {
                    Section(group) {
                        ForEach(members) { row in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(row.name).font(.headline)
                                    Text(row.localName).font(.subheadline).foregroundStyle(.secondary)
                                    Spacer()
                                    Text(row.valueText ?? "\(row.value)")
                                        .font(.subheadline.bold().monospacedDigit())
                                        .padding(.horizontal, 8).padding(.vertical, 2)
                                        .background(.tint.opacity(0.18), in: Capsule())
                                }
                                Text(row.summary).font(.subheadline).foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 3)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            footer
        }
    }
}

private struct FanList: View {
    @Environment(AppModel.self) private var app
    @Environment(\.addedRows) private var addedRows
    var search: String

    var body: some View {
        let fans = Fan.allCases.filter {
            search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.summary.localizedCaseInsensitiveContains(search)
                || $0.chineseName.contains(search)
        }
        let values = [88, 64, 48, 32, 24, 16, 12, 8, 6, 4, 2, 1]
        List {
            Section {
                Text("A winning hand needs 8 points, unless the match uses relaxed scoring. Add up every pattern the hand contains; patterns that are part of a bigger one are not counted twice.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if !addedRows.isEmpty {
                Section("Added hands") {
                    ForEach(addedRows.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.summary.localizedCaseInsensitiveContains(search) }) { row in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(row.name).font(.headline)
                                Spacer()
                                Text(row.valueText ?? "\(row.value)")
                                    .font(.subheadline.bold().monospacedDigit())
                                    .padding(.horizontal, 8).padding(.vertical, 2)
                                    .background(.tint.opacity(0.18), in: Capsule())
                            }
                            Text(row.summary).font(.subheadline).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 3)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            ForEach(values, id: \.self) { value in
                let group = fans.filter { $0.points == value }
                if !group.isEmpty {
                    Section("\(value) point\(value == 1 ? "" : "s")") {
                        ForEach(group) { fan in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(fan.name).font(.headline)
                                    Text(fan.chineseName).font(.subheadline).foregroundStyle(.secondary)
                                    Spacer()
                                    Text("\(fan.points)")
                                        .font(.subheadline.bold().monospacedDigit())
                                        .padding(.horizontal, 8).padding(.vertical, 2)
                                        .background(.tint.opacity(0.18), in: Capsule())
                                }
                                Text(fan.summary).font(.subheadline).foregroundStyle(.secondary)
                                if let example = fan.example {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        TileRow(example, width: 21, style: app.tileStyle, showIndex: false)
                                    }
                                }
                            }
                            .padding(.vertical, 3)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }
}

private struct CardList: View {
    @Environment(AppModel.self) private var app
    var search: String

    var body: some View {
        // The card of the game at the table, with any hands added to it; otherwise the card
        // the game comes with.
        let card = app.session.flatMap { $0.rules == .american ? $0.game.card : nil } ?? .standard
        let hands = card.listed.filter {
            search.isEmpty || $0.category.localizedCaseInsensitiveContains(search) || $0.pattern.localizedCaseInsensitiveContains(search)
                || $0.note.localizedCaseInsensitiveContains(search) || ($0.name ?? "").localizedCaseInsensitiveContains(search)
        }
        var categories: [String] = []
        for h in hands where !categories.contains(h.category) { categories.append(h.category) }
        return List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(card.definition.name).font(.headline)
                    Text("Colours stand for different suits, not particular ones. F flower · N E W S winds · D dragon · 0 white dragon (Soap). X may be exposed, C must stay concealed.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let least = app.session?.game.tableMinimum, least > 0, !card.underMinimum.isEmpty {
                        Text("A line must be worth \(least) to go out in this game. The \(card.underMinimum.count) line\(card.underMinimum.count == 1 ? "" : "s") worth less \(card.underMinimum.count == 1 ? "is" : "are") left off.")
                            .font(.subheadline)
                            .accessibilityIdentifier("card-minimum-note")
                    }
                    HStack(spacing: 12) {
                        ForEach(0..<3, id: \.self) { i in
                            Label("Suit \(["A", "B", "C"][i])", systemImage: "circle.fill")
                                .font(.caption)
                                .foregroundStyle(CardPatternText.color(i, dark: false))
                        }
                        Label("Any", systemImage: "circle.fill").font(.caption).foregroundStyle(CardPatternText.color(3, dark: false))
                    }
                }
            }
            ForEach(categories, id: \.self) { category in
                Section(category) {
                    ForEach(hands.filter { $0.category == category }) { hand in
                        VStack(alignment: .leading, spacing: 3) {
                            if let name = hand.name, !hand.pattern.isEmpty { Text(name).font(.subheadline.weight(.semibold)) }
                            HStack(alignment: .firstTextBaseline) {
                                CardPatternText(hand: hand, size: 16)
                                Spacer()
                                Text(hand.concealed ? "C" : "X").font(.subheadline.bold()).foregroundStyle(.secondary)
                                Text("\(hand.value)").font(.subheadline.bold().monospacedDigit())
                                    .frame(minWidth: 26, alignment: .trailing)
                            }
                            if !hand.note.isEmpty { Text(hand.note).font(.footnote).foregroundStyle(.secondary) }
                        }
                        .padding(.vertical, 2)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

// MARK: - Settings

/// What the app says about itself.
public enum AppInfo {
    /// The app's name, as on the App Store.
    public static let name = "Mahjong Atlas"

    /// Also shown in the Mac's About window, from the same wording in the project settings.
    public static let copyright = "Copyright © 2026 Michael Sharpe"

    /// The app's own pages. The site lives under one address so that everything else can sit below it.
    public static let website = URL(string: "https://irendi.com/mahjong/")!
    public static let privacyPolicy = URL(string: "https://irendi.com/mahjong/privacy.html")!
    /// Where the source is published, and where problems are reported.
    public static let source = URL(string: "https://github.com/msharpe248/mahjong-atlas")!
    public static let issues = URL(string: "https://github.com/msharpe248/mahjong-atlas/issues")!
    /// For anyone who would rather write than open an issue.
    public static let supportEmail = "mahjong-atlas-support@irendi.com"

    /// "Version 1.0 (1)", from the app's own bundle.
    public static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String
        return "Version \(short)" + (build.map { " (\($0))" } ?? "")
    }
}

public struct SettingsView: View {
    @Environment(AppModel.self) private var app

    public init() {}

    public var body: some View {
        @Bindable var settings = app.settings
        Form {
            Section {
                Picker("Theme", selection: $settings.themeID) {
                    ForEach(app.themes.themes) { Text($0.name).tag($0.id) }
                }
                HStack(spacing: 10) {
                    ForEach(app.themes.themes) { theme in
                        Button {
                            settings.themeID = theme.id
                        } label: {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(RadialGradient(colors: [theme.feltCenter.color, theme.feltEdge.color], center: .center, startRadius: 0, endRadius: 40))
                                .frame(width: 52, height: 36)
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.tint, lineWidth: theme.id == settings.themeID ? 3 : 0))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(theme.name)
                    }
                }
                Picker("Discards", selection: $settings.discardStyle) {
                    ForEach(DiscardStyle.allCases) { Text($0.title).tag($0) }
                }
            } header: {
                Text("Table")
            } footer: {
                Text("Tidy keeps the latest discards loose in the order thrown (ten of them, or seven on a narrow screen) and sorts the earlier ones, one of each tile with a count. Loose pile keeps every discard in the order thrown. By player shows who threw what.")
            }
            Section("Tiles") {
                Picker("Tile set", selection: $settings.tileStyleID) {
                    ForEach(app.themes.tileStyles) { Text($0.name).tag($0.id) }
                }
                Toggle("Numbers and wind letters on tiles", isOn: $settings.showIndices)
                ScrollView(.horizontal, showsIndicators: false) {
                    TileRow("1m 5p 1s 8s E C P H J", width: 34, style: app.tileStyle, showIndex: settings.showIndices, american: true)
                        .padding(.vertical, 4)
                }
            }
            Section {
                Picker("Computer players' pace", selection: $settings.speed) {
                    ForEach(GameSpeed.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Sort my hand automatically", isOn: $settings.autoSort)
                Toggle("Double-tap a raised tile to discard", isOn: $settings.doubleTapToDiscard)
                Toggle("Show closest hands and hand value above my tiles", isOn: $settings.showHelper)
            } header: {
                Text("Play")
            } footer: {
                Text("Dragging a tile sideways rearranges your hand and switches automatic sorting off.")
            }
            Section {
                Toggle("Call tiles yourself", isOn: $settings.advancedCalls)
                Toggle("False calls cost points", isOn: $settings.falseCallPenalty)
                    .disabled(!settings.advancedCalls)
            } header: {
                Text("Advanced play")
            } footer: {
                Text("The game stops pointing out when you can chow, pung, kong or go out. The call buttons are always there, you get a few seconds after every discard, and a call you cannot make is refused. For the full effect, also switch off the closest hands above your tiles. With false calls costing points, a wrong Mahjong pays \(GameSession.falseMahjongPenalty) points to each of the other players and any other wrong call pays \(GameSession.falseCallPenalty) to each.")
            }
            Section("Sound") {
                Toggle("Sound effects", isOn: $settings.sound)
                #if os(iOS)
                Toggle("Haptics", isOn: $settings.haptics)
                #endif
            }
            Section {
                Toggle("Spoken calls", isOn: $settings.spokenCalls)
                if settings.spokenCalls {
                    ForEach(0..<4, id: \.self) { player in
                        Picker(player == 0 ? "You" : settings.config.names.indices.contains(player) ? settings.config.names[player] : "Player \(player + 1)",
                               selection: Binding(get: { settings.voice(player) }, set: { settings.setVoice($0, for: player) })) {
                            ForEach(CallVoice.allCases) { Text($0.title).tag($0) }
                        }
                        .accessibilityIdentifier("voice-\(player)")
                    }
                }
            } header: {
                Text("Voices")
            } footer: {
                Text("A player says Chow, Pung, Kong, Flower or Mahjong aloud as they call it. Your own calls are silent until you choose a voice for yourself. Needs sound effects switched on.")
            }
            .disabled(!settings.sound)
            Section {
                Button("Reset statistics and best hands", role: .destructive) { app.settings.resetStats() }
            } header: {
                Text("Statistics")
            } footer: {
                Text("Clears everything on the Statistics page: the counts for every set of rules and the best hands kept with them.")
            }
            Section {
                LabeledContent(AppInfo.name, value: AppInfo.version)
                Link("Report a problem or a rules mistake", destination: AppInfo.issues)
                Link("Email support", destination: URL(string: "mailto:\(AppInfo.supportEmail)")!)
                Link("Website", destination: AppInfo.website)
                Link("Privacy policy", destination: AppInfo.privacyPolicy)
                Link("Source code and licence", destination: AppInfo.source)
                Text(AppInfo.copyright).font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("copyright")
            } header: {
                Text("About")
            } footer: {
                Text("This app collects nothing about you. Problems reported on GitHub are public; email is private.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
        // Here as well as on the sheet, for the Mac's Settings window.
        .themeTint()
    }
}


/// The hands added to the game at the table, as rows for whichever table of scores is showing.
private struct AddedRowsKey: EnvironmentKey {
    static let defaultValue: [ScoringRow] = []
}

extension EnvironmentValues {
    var addedRows: [ScoringRow] {
        get { self[AddedRowsKey.self] }
        set { self[AddedRowsKey.self] = newValue }
    }
}
