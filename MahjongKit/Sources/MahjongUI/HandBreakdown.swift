import SwiftUI
import MahjongCore

/// Who sits where, for putting names to the seats in a finished hand.
struct Seats {
    var names: [String]
    /// The player's own seat, which is written "You".
    var seat: Seat = 0

    func name(_ s: Seat) -> String { s == seat ? "You" : names.indices.contains(s) ? names[s] : "Player \(s + 1)" }
    func possessive(_ s: Seat) -> String { s == seat ? "your" : name(s) + "'s" }
    /// Puts names to the players in a note from the engine, which writes them as @0 to @3.
    func naming(_ text: String) -> String {
        (0..<4).reduce(text) { $0.replacingOccurrences(of: "@\($1)", with: $1 == seat ? "you" : name($1)) }
    }
}

// MARK: - Hands: the match so far

/// The match so far, hand by hand. Choosing a hand opens its breakdown.
struct HandsView: View {
    @Environment(AppModel.self) private var app
    @State private var shown: Int?

    var body: some View {
        List {
            if let session = app.session {
                let match = session.match
                Section {
                    ScoreRow(label: Text("Hand"), cells: (0..<4).map { Text(session.name($0)) })
                        .font(.subheadline.bold())
                    if match.history.isEmpty {
                        Text("No hands finished yet").foregroundStyle(.secondary)
                    }
                    ForEach(match.history) { record in
                        Button { shown = record.number } label: {
                            ScoreRow(label: Text("\(record.number) · \(record.prevalentWind.letter)").foregroundStyle(.secondary),
                                     cells: (0..<4).map { s in
                                         Self.amount(record.result.payments[s]).fontWeight(Self.winners(record.result).contains(s) ? .bold : .regular)
                                     }, chevron: true)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("hand-\(record.number)")
                        .accessibilityHint("Shows how the hand was scored")
                    }
                    if !(match.penalties ?? []).isEmpty {
                        ScoreRow(label: Text("False calls").foregroundStyle(.secondary), cells: match.penaltyTotals().map(Self.amount))
                    }
                    ScoreRow(label: Text("Total"), cells: (0..<4).map { Text("\(match.scores[$0])") })
                        .font(.body.bold())
                } header: {
                    Text("This match — \(session.config.rules.title)").heading()
                } footer: {
                    Text(match.history.isEmpty ? "Each hand is listed here as it finishes, with what every player won or lost."
                         : "Choose a hand to see every player's tiles and how each was scored. The letter is the wind of the round.").wrapped()
                }
            } else {
                Section {
                    Text("There is no match on the table. Deal one from New Game and each hand is listed here as it finishes.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .monospacedDigit()
        .navigationTitle("Hands")
        .navigationDestination(item: $shown) { number in
            if let session = app.session, let record = session.match.history.first(where: { $0.number == number }) {
                BreakdownView(record: record, rules: session.rules, seats: Seats(names: session.match.config.names, seat: session.seat))
            }
        }
    }

    static func winners(_ r: HandResult) -> [Seat] { [r.winner].compactMap { $0 } + (r.otherWinners ?? []).map(\.seat) }

    static func amount(_ n: Int) -> Text {
        Text(n > 0 ? "+\(n)" : "\(n)").foregroundStyle(n > 0 ? Color.green : n < 0 ? Color.red : Color.secondary)
    }
}

/// A row of the score sheet: a label, a figure for each player, and room for a chevron so
/// that the rows that open and the ones that do not line up.
private struct ScoreRow: View {
    var label: Text
    var cells: [Text]
    var chevron = false

    var body: some View {
        HStack(spacing: 6) {
            label.lineLimit(1).frame(width: 58, alignment: .leading)
            ForEach(0..<cells.count, id: \.self) { i in
                cells[i].lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, alignment: .trailing)
            }
            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(.tertiary)
                .opacity(chevron ? 1 : 0)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - The breakdown of one hand

/// One finished hand in full: every player's tiles set by set, what each hand scored line by
/// line, and every payment with what it was for.
struct BreakdownView: View {
    @Environment(AppModel.self) private var app
    var record: HandRecord
    var rules: RuleSet
    var seats: Seats
    /// A demo opens the play straight away (see `AppModel.demoReviewStep`).
    @State private var demoReview = false

    private var result: HandResult { record.result }

    var body: some View {
        List {
            Section {
                summary
                if record.replay != nil {
                    NavigationLink {
                        ReviewView(record: record, rules: rules, seats: seats)
                    } label: {
                        HStack {
                            Label("Review the play", systemImage: "backward.frame")
                            Spacer()
                            MacChevron()
                        }
                    }
                    .accessibilityIdentifier("review-play")
                    .accessibilityHint("Steps through the hand with every player's tiles face up")
                }
            } footer: {
                // British: a drawn hand is not scored at all.
                Text(rules == .british && result.winner == nil ? "Nobody went out, so nothing is scored and East deals again." : Self.method(rules)).wrapped()
            }
            if let sheets = result.sheets {
                ForEach(ordered(sheets)) { sheet in
                    Section {
                        SheetCard(sheet: sheet, rules: rules, status: status(sheet), name: seats.name(sheet.seat),
                                  seat: "\(sheet.wind.name)\(sheet.seat == record.dealer ? ", dealer" : "")")
                    }
                    .accessibilityIdentifier("sheet-\(sheet.seat)")
                }
            } else {
                Section {
                    Text("This hand was played before the app kept every player's tiles, so only the result is shown.")
                        .foregroundStyle(.secondary)
                    if !result.lines.isEmpty { ScoreLines(lines: result.lines, naming: seats.naming) }
                }
            }
            Section {
                payments
            }
        }
        .navigationTitle("Hand \(record.number)")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .navigationDestination(isPresented: $demoReview) {
            ReviewView(record: record, rules: rules, seats: seats, start: app.demoReviewStep ?? 0)
        }
        .onAppear {
            if app.demoReviewStep != nil && record.replay != nil { demoReview = true }
        }
    }

    /// The winners first, then everyone else in turn from the player.
    private func ordered(_ sheets: [HandSheet]) -> [HandSheet] {
        let turn = { (s: Seat) in (s - seats.seat + 4) % 4 }
        return sheets.filter(\.won).sorted { rank($0) < rank($1) } + sheets.filter { !$0.won }.sorted { turn($0.seat) < turn($1.seat) }
    }

    private func rank(_ sheet: HandSheet) -> Int {
        HandsView.winners(result).firstIndex(of: sheet.seat) ?? 4
    }

    @ViewBuilder private var summary: some View {
        let winners = HandsView.winners(result)
        VStack(alignment: .leading, spacing: 4) {
            if winners.isEmpty {
                Text(result.title ?? (result.headline.hasSuffix("draw") ? result.headline : "Wall game"))
                    .font(.title3.bold())
                Text(result.note.map { seats.naming($0) + "." } ?? "Nobody went out.")
                    .foregroundStyle(.secondary)
            } else {
                let names = winners.map(seats.name)
                Text(names.count == 1 ? "\(names[0]) won" : "\(names.dropLast().joined(separator: ", ")) and \(names.last ?? "") won")
                    .font(.title3.bold())
                Text(rules == .sichuan ? "\(result.headline), and the hand was played on" : "\(result.headline) \(how)")
                    .foregroundStyle(.secondary)
            }
            Text("Hand \(record.number) · \(record.prevalentWind.name) round · \(seats.name(record.dealer)) dealt")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var how: String {
        result.loser.map { "on \(seats.possessive($0)) discard" } ?? "by drawing the tile"
    }

    /// A few words on how a player's hand ended.
    private func status(_ sheet: HandSheet) -> String {
        if sheet.won {
            return rules == .sichuan || result.winningTile == nil && sheet.winningTileID == nil ? "Went out." : "Went out \(how)."
        }
        let note = sheet.note.map { seats.naming($0) + "." } ?? "Did not go out."
        if let held = sheet.held {
            // Counted as it stood: the lines under the tiles say the rest.
            return held.isEmpty ? note + " None of its \(Self.finishedParts(rules)) counts for anything by itself." : note
        }
        return sheet.value == nil && Self.scoresOnlyTheWinner(rules) ? note + " Only a hand that goes out is counted." : note
    }

    static func scoresOnlyTheWinner(_ rules: RuleSet) -> Bool {
        rules != .british && rules != .australian
    }

    /// What a partial count takes in under these rules: the finished sets, and the tiles set
    /// aside where they count for something at the end of a hand.
    static func finishedParts(_ rules: RuleSet) -> String {
        switch rules {
        // Vietnamese: the jokers set aside are bonus tiles too.
        case .singaporean, .vietnamese: "finished sets or bonus tiles"
        case .riichi, .sichuan, .filipino: "finished sets"
        default: "finished sets or flowers"
        }
    }

    /// How hands are counted under these rules, in a sentence or two.
    static func method(_ rules: RuleSet) -> String {
        switch rules {
        case .british:
            "Every hand is scored, not only the winner's. The points for each pung, kong and scoring pair are under it. They are added up, then doubled once for each double."
        case .riichi:
            "The fu for each pung, kong and scoring pair are under it. Basic points are the fu doubled twice, then once more for each han. The other hands show the han of their finished sets."
        case .indian:
            "Nothing is added up in Indian mahjong. The first complete hand wins, and counts one toward the match."
        case .australian:
            "Each player's points go on their own score: nobody pays anybody."
        case .american:
            "The hand is worth what the card gives for it. Nothing else in the tiles scores."
        case _ where RuleSet.countsHeld.contains(rules):
            "Only the hand that goes out is scored and paid, for the patterns listed under its tiles. The other hands show what their \(finishedParts(rules).replacingOccurrences(of: " or ", with: " and ")) would have counted for."
        default:
            "Under these rules a set scores nothing by itself. The hand that goes out is counted in \(rules.unit) for the patterns it holds, which are listed under its tiles."
        }
    }

    // MARK: Payments

    @ViewBuilder private var payments: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("How it was paid").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            if let transfers = result.transfers, !transfers.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(transfers.enumerated()), id: \.offset) { _, t in
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(who(t)).font(.system(size: 15, weight: .semibold))
                                Text(seats.naming(t.why)).font(.system(size: 13)).foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 8)
                            Text("\(t.amount)").font(.system(size: 15, weight: .semibold).monospacedDigit())
                        }
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .combine)
                        Hairline()
                    }
                }
            } else if result.payments.allSatisfy({ $0 == 0 }) {
                Text("No points changed hands.").foregroundStyle(.secondary)
            }
            Grid(horizontalSpacing: 14, verticalSpacing: 4) {
                GridRow {
                    ForEach(0..<4, id: \.self) { s in
                        Text(seats.name(s)).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    }
                }
                GridRow {
                    ForEach(0..<4, id: \.self) { s in
                        HandsView.amount(result.payments[s]).font(.system(size: 15, weight: .bold).monospacedDigit())
                    }
                }
                GridRow {
                    ForEach(0..<4, id: \.self) { s in
                        Text("\(record.scoresAfter[s])").font(.system(size: 13).monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .contain)
            Text("Each player's change for the hand, and their score after it.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    /// "Arthur pays you", "You collect", "Mei pays".
    private func who(_ t: Transfer) -> String {
        switch (t.from, t.to) {
        case let (from?, to?):
            return from == seats.seat ? "You pay \(seats.name(to))" : "\(seats.name(from)) pays \(to == seats.seat ? "you" : seats.name(to))"
        case let (from?, nil):
            return from == seats.seat ? "You pay" : "\(seats.name(from)) pays"
        case let (nil, to?):
            let own = rules == .indian || rules == .australian
            return to == seats.seat ? (own ? "You score" : "You collect") : "\(seats.name(to)) \(own ? "scores" : "collects")"
        default:
            return ""
        }
    }
}

// MARK: - One player's hand

/// One player's tiles set by set, and what the hand scored line by line.
struct SheetCard: View {
    var sheet: HandSheet
    var rules: RuleSet
    var status: String
    /// Whose hand it is and where they sat, as the heading of the card.
    var name: String?
    var seat: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let name {
                // The same size and weight as the page's own heading, so the players stand out
                // on every platform. A Mac list draws its section headings very small.
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(name).font(.title3.bold())
                    if let seat { Text(seat).font(.subheadline).foregroundStyle(.secondary) }
                    Spacer(minLength: 8)
                    if sheet.won {
                        Text("Won").font(.subheadline.bold())
                            .padding(.horizontal, 9).padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.18), in: Capsule())
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
            SheetTiles(sheet: sheet, american: rules == .american, shown: rules == .riichi ? "open" : "exposed")
            Text(status)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !sheet.waiting.isEmpty {
                WaitingRow(faces: sheet.waiting, american: rules == .american)
            }
            if !sheet.won, let away = sheet.away {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Self.distance(away, rules: rules)).font(.system(size: 13, weight: .semibold))
                    if let line = NearLine(sheet.nearest ?? [], rules: rules) {
                        line.font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("near-\(sheet.seat)")
            }
            if let fu = sheet.fu {
                ScoreLines(lines: fu, heading: "Fu", total: ("Fu", "\(fu.reduce(0) { $0 + $1.points })"))
            }
            if !sheet.lines.isEmpty || sheet.value != nil {
                ScoreLines(lines: sheet.lines, heading: sheet.fu == nil ? nil : "Han", hidesZero: rules == .indian, total: total, value: rules.lineValue)
            }
            if let held = sheet.held, !held.isEmpty, let value = sheet.heldValue {
                ScoreLines(lines: held, heading: "Finished parts, not scored", total: ("Partial count", rules.amount(value)), value: rules.lineValue)
                    .accessibilityIdentifier("held-\(sheet.seat)")
            }
            if let note = sheet.note, sheet.won {
                Text(note).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
    }

    /// How far a hand that did not go out was from one that could: "3 tiles from a complete hand."
    static func distance(_ away: Int, rules: RuleSet) -> String {
        let hand = rules == .american ? "a hand on the card" : rules == .australian ? "a hand on the sheet" : "a complete hand"
        switch away {
        case 0: return rules.isClassic && rules != .australian ? "A complete hand in shape." : "Complete."
        case 1: return "One tile from \(hand)."
        default: return "\(away) tiles from \(hand)."
        }
    }

    /// The hand's value, in the words the rules use for it.
    private var total: (String, String)? {
        guard let value = sheet.value, rules != .indian else { return nil }
        if rules == .riichi {
            // A limit hand goes by its name; anything else by its han and fu.
            let named = sheet.headline.map { !$0.contains(" fu") } ?? false
            return ("Han", named ? "\(value) · \(sheet.headline ?? "")" : "\(value)")
        }
        return (rules == .australian ? "Points" : sheet.won ? "Hand value" : "Hand scored", rules.amount(value))
    }
}

/// The tiles of a hand, each set with its name under it and, where sets score, its value.
private struct SheetTiles: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    var sheet: HandSheet
    var american: Bool
    /// The word for a set made with a discard: riichi players say open, the others exposed.
    var shown = "exposed"
    /// Narrower tiles and no captions, for a row in a list.
    var compact = false

    var body: some View {
        let width: CGFloat = compact ? (sizeClass == .compact ? 17 : 22) : sizeClass == .compact ? 22 : 26
        Flow(spacing: compact ? 5 : 9, lineSpacing: compact ? 4 : 8) {
            ForEach(Array(sheet.groups.enumerated()), id: \.offset) { _, group in
                VStack(spacing: 2) {
                    // Loose tiles may run to a second row; a set stays together.
                    if group.kind == .loose {
                        Flow(spacing: 1, lineSpacing: 2) { tiles(group.tiles, width) }
                    } else {
                        HStack(spacing: 1) { tiles(group.tiles, width) }
                    }
                    if !compact { caption(group) }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label(group))
            }
            if !sheet.flowers.isEmpty {
                VStack(spacing: 2) {
                    Flow(spacing: 1, lineSpacing: 2) { tiles(sheet.flowers, width * 0.85) }
                    if !compact {
                        Text(Self.bonusName(sheet.flowers)).font(.system(size: 11, weight: .semibold))
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(Self.bonusName(sheet.flowers)): \(sheet.flowers.map { $0.face.name(american: american) }.joined(separator: ", "))")
            }
        }
    }

    private func tiles(_ tiles: [Tile], _ width: CGFloat) -> some View {
        ForEach(tiles) { tile in
            TileView(face: tile.face, width: width, style: app.tileStyle, showIndex: app.settings.showIndices, american: american, red: tile.isRed, frame: tile.frame)
                .overlay {
                    if tile.id == sheet.winningTileID {
                        RoundedRectangle(cornerRadius: width * 0.16).strokeBorder(Color.orange, lineWidth: 2.5)
                    }
                }
        }
    }

    @ViewBuilder private func caption(_ group: SheetGroup) -> some View {
        VStack(spacing: 0) {
            if let title = group.title {
                Text(title).font(.system(size: 11, weight: .semibold))
            }
            if Self.saysHowMade(group) {
                Text(group.concealed ? "concealed" : shown).font(.system(size: 10)).foregroundStyle(.secondary)
            }
            if let value = group.value {
                Text("\(value)").font(.system(size: 13, weight: .bold).monospacedDigit())
            }
        }
        .lineLimit(1)
        .fixedSize()
    }

    /// Whether a set was made from the player's own draws matters for pungs and kongs.
    static func saysHowMade(_ group: SheetGroup) -> Bool {
        [.pung, .kong, .quint, .sextet].contains(group.kind) && group.name == nil
    }

    static func bonusName(_ tiles: [Tile]) -> String {
        let animals = tiles.contains { $0.face.isAnimal }
        return animals ? "Bonus tiles" : tiles.count == 1 ? "Flower" : "Flowers"
    }

    private func label(_ group: SheetGroup) -> String {
        var parts = [(group.title ?? "Tiles") + ": " + group.tiles.map { $0.face.name(american: american) }.joined(separator: ", ")]
        if Self.saysHowMade(group) { parts.append(group.concealed ? "concealed" : shown) }
        if let value = group.value { parts.append("scores \(value)") }
        if group.tiles.contains(where: { $0.id == sheet.winningTileID }) { parts.append("with the winning tile") }
        return parts.joined(separator: ", ")
    }
}

/// The tiles a hand was one short of.
private struct WaitingRow: View {
    @Environment(AppModel.self) private var app
    var faces: [TileFace]
    var american: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            Text("Waiting for").font(.system(size: 13, weight: .semibold))
            Flow(spacing: 1, lineSpacing: 2) {
                ForEach(faces, id: \.index) { face in
                    TileView(face: face, width: 18, style: app.tileStyle, showIndex: app.settings.showIndices, american: american)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Waiting for " + faces.map { $0.name(american: american) }.joined(separator: ", "))
    }
}

/// The mark that a row opens another page. An iPhone or iPad list draws its own; a Mac list does not.
private struct MacChevron: View {
    var body: some View {
        #if os(macOS)
        Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary).accessibilityHidden(true)
        #endif
    }
}

extension Text {
    /// For a section's heading: large enough to read on the Mac, where a list draws them very small.
    func heading() -> some View {
        font(.headline).foregroundStyle(.primary).textCase(nil)
    }

    /// For a section's footer: on the Mac a footer is cut to one line unless it is told otherwise.
    func wrapped() -> some View {
        lineLimit(nil).fixedSize(horizontal: false, vertical: true)
    }
}

/// A rule between lines. A full point thick: a hairline placed between pixels can vanish.
private struct Hairline: View {
    var body: some View {
        Rectangle().fill(Color.primary.opacity(0.12)).frame(height: 1)
    }
}

/// Score lines as on the result card: the name, a few words about it, and what it counts.
struct ScoreLines: View {
    var lines: [ScoreLine]
    var heading: String?
    /// Indian: the lines after the first only say what the hand was made of.
    var hidesZero = false
    /// Puts names to any players a line mentions.
    var naming: (String) -> String = { $0 }
    var total: (String, String)?
    /// How a line's value is written: a plain number, unless the rules count in two units.
    var value: (Int) -> String = { "\($0)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let heading {
                Text(heading).font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary).textCase(.uppercase)
                    .padding(.bottom, 2)
            }
            ForEach(lines) { line in
                HStack(alignment: .firstTextBaseline) {
                    Text(naming(line.name)).font(.system(size: 15, weight: .semibold))
                    Text(line.detail).font(.system(size: 13)).foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    if !(hidesZero && line.points == 0) {
                        Text(line.doubles.map { "×\(1 << $0)" } ?? value(line.points)).font(.system(size: 15, weight: .semibold).monospacedDigit())
                    }
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
                Hairline()
            }
            if let total {
                HStack {
                    Text(total.0).font(.system(size: 15, weight: .bold))
                    Spacer()
                    Text(total.1).font(.system(size: 16, weight: .heavy).monospacedDigit())
                }
                .padding(.top, 6)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// MARK: - Statistics

/// Everything the player has done so far, under each of the rule sets they have played.
struct StatisticsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        // Each set of rules as it comes, and then again for the games played with hand lists added.
        let played: [Played] = RuleSet.allCases.flatMap { rules in
            [false, true].compactMap { apart in
                app.settings.stats(for: rules, withSets: apart).handsPlayed > 0 || !app.settings.bestHands(for: rules, withSets: apart).isEmpty
                    ? Played(rules: rules, apart: apart) : nil
            }
        }
        List {
            if played.isEmpty {
                Section {
                    Text("Nothing yet. Every hand you finish is counted here, under the rules it was played by.")
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(played) { entry in
                let rules = entry.rules
                let s = app.settings.stats(for: rules, withSets: entry.apart)
                let best = app.settings.bestHands(for: rules, withSets: entry.apart)
                Section {
                    stat("Hands played", "\(s.handsPlayed)")
                    stat("Hands won", s.handsPlayed == 0 ? "0" : "\(s.handsWon) (\(s.handsWon * 100 / s.handsPlayed)%)")
                    stat("Wall games", "\(s.wallGames)")
                    stat("Matches won", "\(s.matchesWon) of \(s.matchesPlayed)")
                    // A best hand from before the tiles were kept can only be named.
                    if best.isEmpty || s.bestPoints > (best.first?.points ?? 0) {
                        stat("Best hand", s.bestPoints == 0 ? "—" : "\(rules.amount(s.bestPoints))\(s.bestHand.isEmpty ? "" : " · \(s.bestHand)")")
                    }
                    if let top = best.first {
                        // The best of them with its tiles; the rest are a tap away.
                        NavigationLink {
                            BestHandsView(rules: rules, apart: entry.apart)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(best.count == 1 ? "Your best hand" : "Your \(best.count) best hands")
                                    Spacer()
                                    Text(BestHandsView.worth(top)).foregroundStyle(.secondary)
                                    MacChevron()
                                }
                                SheetTiles(sheet: top.sheet, american: rules == .american, compact: true)
                            }
                            .padding(.vertical, 2)
                        }
                        .accessibilityIdentifier("best-\(rules.rawValue)\(entry.apart ? "-sets" : "")")
                    }
                } header: {
                    Text(entry.apart ? "\(rules.title), with hand lists" : rules.title).heading()
                }
            }
            if !played.isEmpty {
                Section {
                } footer: {
                    Text("Kept on this device only. The \(BestHand.kept) best hands you win under each set of rules are kept with their tiles. Reset everything in Settings.").wrapped()
                }
            }
        }
        .navigationTitle("Statistics")
    }

    /// One heading of the statistics: a set of rules, as it comes or with hand lists added.
    private struct Played: Identifiable {
        var rules: RuleSet
        var apart: Bool
        var id: String { rules.rawValue + (apart ? "+sets" : "") }
    }

    private func stat(_ name: String, _ value: String) -> some View {
        HStack {
            Text(name)
            Spacer()
            Text(value).foregroundStyle(.secondary).monospacedDigit().multilineTextAlignment(.trailing)
        }
    }
}

/// The player's best winning hands under one rule set, best first.
struct BestHandsView: View {
    @Environment(AppModel.self) private var app
    var rules: RuleSet
    /// The hands won in games with hand lists added, which are kept apart.
    var apart = false

    var body: some View {
        let hands = app.settings.bestHands(for: rules, withSets: apart)
        List {
            Section {
                ForEach(Array(hands.enumerated()), id: \.element.id) { i, hand in
                    NavigationLink {
                        BestHandView(hand: hand)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(alignment: .firstTextBaseline) {
                                Text("\(i + 1).").foregroundStyle(.secondary).monospacedDigit()
                                Text(Self.worth(hand)).font(.headline)
                                Spacer()
                                Text(hand.date, format: .dateTime.day().month(.abbreviated).year()).font(.footnote).foregroundStyle(.secondary)
                                MacChevron()
                            }
                            if let top = hand.sheet.lines.first?.name {
                                Text(top).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                            }
                            SheetTiles(sheet: hand.sheet, american: rules == .american, compact: true)
                        }
                        .padding(.vertical, 2)
                    }
                    .accessibilityIdentifier("best-hand-\(i + 1)")
                }
            } footer: {
                Text("Ranked by what the hand was worth, then by what it added to your score.").wrapped()
            }
        }
        .navigationTitle(rules.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    /// "64 points", "5 han · Mangan".
    static func worth(_ hand: BestHand) -> String {
        if hand.rules == .indian { return "Mahjong" }
        let amount = hand.rules.amount(hand.points)
        switch hand.rules {
        // Riichi: a limit hand goes by its name as well; anything else is its han and fu.
        case .riichi: return hand.headline.contains(" fu") ? hand.headline : "\(amount) · \(hand.headline)"
        // Australian: every hand on the sheet scores alike, so its name says more.
        case .australian: return hand.headline.isEmpty ? amount : "\(amount) · \(hand.headline)"
        default: return amount
        }
    }
}

/// One of the player's best hands, with its tiles and what each line scored.
struct BestHandView: View {
    var hand: BestHand

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(BestHandsView.worth(hand)).font(.title3.bold())
                    Text("\(hand.rules.title) · \(hand.date.formatted(date: .long, time: .omitted))")
                        .foregroundStyle(.secondary)
                    Text("Your score for the hand: \(hand.collected > 0 ? "+" : "")\(hand.collected)").font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            } footer: {
                Text(BreakdownView.method(hand.rules)).wrapped()
            }
            Section {
                SheetCard(sheet: hand.sheet, rules: hand.rules,
                          status: hand.rules == .sichuan ? "Went out." : "Went out \(hand.from.map { "on \($0)'s discard" } ?? "by drawing the tile").",
                          name: "Your hand", seat: hand.sheet.wind.name)
            }
        }
        .navigationTitle("Best Hand")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

extension RuleSet {
    /// How one line of a hand's score is written beside its name. Vietnamese hands count in
    /// phán and mủn: a whole number of mủn is written as that, and anything else in phán.
    func lineValue(_ points: Int) -> String {
        guard self == .vietnamese else { return "\(points)" }
        return points > 0 && points % VietnameseScorer.phanInMun == 0 ? "\(points / VietnameseScorer.phanInMun) mủn" : "\(points)"
    }
}
