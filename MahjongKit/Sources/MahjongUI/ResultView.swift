import SwiftUI
import MahjongCore

/// Shown when a hand ends: who won, with what, and how the points moved.
struct ResultView: View {
    @Environment(\.look) private var look
    @Environment(AppModel.self) private var app
    var session: GameSession
    /// A short, wide screen (a phone on its side): lay the card out in two columns.
    var wide = false

    var body: some View {
        let result = session.game.result
        Group {
            if wide {
                HStack(alignment: .center, spacing: 18) {
                    VStack(spacing: 10) {
                        header(result)
                        details(result)
                        sidePayments(result)
                        handScores(result)
                        australianNotes(result)
                    }
                    .frame(maxWidth: .infinity)
                    VStack(spacing: 12) {
                        payments(result)
                        penaltyNote
                        jaiAlaiNote
                        matchOutcome
                        footer
                    }
                    .frame(width: 290)
                }
                .frame(maxWidth: 780)
            } else {
                VStack(spacing: 14) {
                    header(result)
                    details(result)
                    sidePayments(result)
                    handScores(result)
                    australianNotes(result)
                    payments(result)
                    penaltyNote
                    jaiAlaiNote
                    matchOutcome
                    footer
                }
                .frame(maxWidth: 560)
            }
        }
        .padding(wide ? 16 : 20)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.4), radius: 24, y: 10)
    }

    /// Room at each side of the scrolling part for its scroll bar: less than the card's own
    /// margin, and less than the gap between the two columns of the wide layout.
    private static let gutter: CGFloat = 12

    /// The winning tiles and what they scored. Scrolls only when it cannot all be shown.
    @ViewBuilder private func details(_ result: HandResult?) -> some View {
        if let result, let winner = result.winner {
            let content = VStack(spacing: 12) {
                winningHand(session.game.players[winner], result: result)
                if let id = result.cardHandID, session.rules == .australian {
                    // What the sheet asks for, under the tiles that made it. Of a hand written in
                    // several ways, only the way that was made: the rest is on the sheet.
                    Text(session.game.sheetHand(id)?.text(way: result.cardWay) ?? "")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let id = result.cardHandID {
                    CardPatternText(hand: session.game.card.hand(id), size: 16)
                }
                scoreLines(result)
                // Riichi: anyone else who won on the same discard, with what their hand scored.
                ForEach(result.otherWinners ?? []) { other in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(other.seat == session.seat ? "You" : session.name(other.seat)) also won: \(other.headline)")
                            .font(.system(size: 15, weight: .bold))
                        Text(other.lines.map { "\($0.name) \(session.rules.lineValue($0.points))" }.joined(separator: " · "))
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            ViewThatFits(in: .vertical) {
                content
                // Out into the card's margin, so that the scroll bar runs beside the scores
                // and not over them. The tiles and text stay where they are.
                ScrollView { content.padding(.horizontal, Self.gutter) }
                    .padding(.horizontal, -Self.gutter)
            }
        }
    }

    @ViewBuilder private func header(_ result: HandResult?) -> some View {
        VStack(spacing: 4) {
            // Where the match stands: which hand this was, of how many.
            Text("Hand \(session.match.handNumber) of \(session.config.hands)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("result-hand-number")
            if let winner = result?.winner {
                let others = result?.otherWinners ?? []
                let names = ([winner] + others.map(\.seat)).map { $0 == session.seat ? "You" : session.name($0) }
                Text(others.isEmpty ? (winner == session.seat ? "You win!" : "\(session.name(winner)) wins")
                     : "\(names.dropLast().joined(separator: ", ")) and \(names.last ?? "") win")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .multilineTextAlignment(.center)
                Text(subtitle(result!))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let note = Self.beaten(result!, seat: session.seat, name: session.name) {
                    // The player called for the winning tile too, and lost it.
                    Text(note)
                        .font(.footnote.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                        .accessibilityIdentifier("result-beaten")
                }
            } else if let title = result?.title {
                // Sichuan: the wall ran out before anyone won, and the hand was settled.
                Text(title)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                Text("The wall ran out before anyone went out. " + (result?.note.map { "\(session.naming($0))." } ?? "Nothing was owed."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else if session.rules == .australian {
                Text("Wall game")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                Text("The wall ran out before anyone went out. Fishing, flowers and bouquets still score.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else if let note = result?.note, result?.readySeats == nil {
                Text("Abortive draw")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                Text("\(session.naming(note)). The hand is called off: no points change hands, and the dealer keeps the deal.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else if let ready = result?.readySeats {
                // Riichi: a drawn hand is settled between those who were ready and those who were not.
                Text("Exhaustive draw")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                let names = ready.map { $0 == session.seat ? "You" : session.name($0) }
                Text(result?.note.map { "The wall ran out. \(session.naming($0))." }
                     ?? (ready.isEmpty ? "The wall ran out and nobody was ready, so no points change hands."
                         : ready.count == 4 ? "The wall ran out with everyone ready, so no points change hands."
                         : "The wall ran out. Ready: \(names.joined(separator: ", ")). The others pay 3,000 between them."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if result?.sticksLeft ?? 0 > 0 {
                    Text("Riichi stakes stay on the table for the next winner.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            } else {
                Text("Wall game")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                Text("The wall ran out before anyone went out. No points change hands.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    /// What became of the player's own call for the tile that won the hand, if they made one:
    /// another player's Mahjong came before theirs, or beat the set they asked for.
    nonisolated static func beaten(_ r: HandResult, seat: Seat, name: (Seat) -> String) -> String? {
        guard let winner = r.winner, let mine = r.beaten?.first(where: { $0.seat == seat }) else { return nil }
        if mine.claim == .win {
            let thrower = r.loser.map { " after \(name($0))" } ?? ""
            return "You called Mahjong on the same tile. \(name(winner)) is nearer in turn\(thrower), so the hand is \(name(winner))'s."
        }
        return "You called a \(GameSession.word(for: mine.claim)) on that tile. Mahjong comes first."
    }

    private func subtitle(_ r: HandResult) -> String {
        // Sichuan: several players may have won in different ways; each is listed below.
        if session.rules == .sichuan { return "\(session.name(r.winner ?? 0) == "You" ? "Your" : session.name(r.winner ?? 0) + "'s") hand: \(r.headline)" }
        let how = r.loser.map { "on \($0 == session.seat ? "your" : session.name($0) + "'s") discard" } ?? "by self-draw"
        return "\(r.headline) \(how)"
    }

    private func winningHand(_ p: PlayerState, result: HandResult) -> some View {
        let groups = Self.winningGroups(p, result: result)
        return VStack(spacing: 6) {
            ViewThatFits(in: .horizontal) {
                handRow(groups, result, width: 30)
                handRow(groups, result, width: 22)
                handRow(groups, result, width: 16)
            }
            if !p.flowers.isEmpty {
                HStack(spacing: 1) {
                    ForEach(p.flowers) { TileView(face: $0.face, width: 20, style: look.tiles, showIndex: look.showIndex, american: look.american, frame: $0.frame) }
                }
            }
        }
    }

    /// The winner's tiles in the order of the hand that was made: the sets on the table,
    /// then the tiles in the hand set by set or part by part, as the hand was read when it
    /// was scored. Where no reading was kept, the tiles in the hand follow in order.
    nonisolated static func winningGroups(_ p: PlayerState, result: HandResult) -> [[Tile]] {
        let all = Set(p.melds.flatMap { $0.tiles.map(\.id) } + p.hand.map(\.id))
        if let sheet = result.sheets?.first(where: { $0.seat == result.winner && $0.won }) {
            let read = sheet.groups.map(\.tiles).filter { !$0.isEmpty }
            // Only a reading that accounts for every tile, each once.
            let ids = read.flatMap { $0.map(\.id) }
            if ids.count == all.count, Set(ids) == all { return read }
        }
        let tiles = p.hand.sorted { ($0.face, $0.id) < ($1.face, $1.id) }
        let byID = Dictionary(uniqueKeysWithValues: tiles.map { ($0.id, $0) })
        // Indian: the concealed tiles set by set, so that a mixed chow or a crochet shows.
        let inHand = result.arrangement.map { $0.map { $0.compactMap { byID[$0] } } } ?? [tiles]
        return p.melds.map(\.tiles) + inHand
    }

    private func handRow(_ groups: [[Tile]], _ result: HandResult, width: CGFloat) -> some View {
        HStack(spacing: width * 0.3) {
            ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                HStack(spacing: 1) {
                    ForEach(group) { t in
                        TileView(face: t.face, width: width, style: look.tiles, showIndex: look.showIndex, american: look.american, red: t.isRed, frame: t.frame)
                            .overlay {
                                if t.id == result.winningTile?.id {
                                    RoundedRectangle(cornerRadius: width * 0.16).strokeBorder(Color.orange, lineWidth: 2.5)
                                }
                            }
                    }
                }
            }
        }
        .accessibilityIdentifier("winning-hand")
    }

    private func scoreLines(_ result: HandResult) -> some View {
        VStack(spacing: 0) {
            ForEach(result.lines) { line in
                HStack(alignment: .firstTextBaseline) {
                    Text(session.naming(line.name)).font(.system(size: 15, weight: .semibold))
                    Text(line.detail).font(.system(size: 13)).foregroundStyle(.secondary)
                    Spacer()
                    // Indian: the lines after the first only say what the hand was made of.
                    if !(session.rules == .indian && line.points == 0) {
                        Text(line.doubles.map { "×\(1 << $0)" } ?? session.rules.lineValue(line.points)).font(.system(size: 15, weight: .semibold).monospacedDigit())
                    }
                }
                .padding(.vertical, 4)
                Divider()
            }
            HStack {
                Text(session.rules == .indian ? "Hand won" : session.rules == .australian ? "Points" : "Hand value").font(.system(size: 15, weight: .bold))
                Spacer()
                Text(session.rules == .vietnamese ? session.rules.amount(result.points) : "\(result.points)").font(.system(size: 17, weight: .heavy).monospacedDigit())
            }
            .padding(.top, 6)
        }
    }

    /// Singaporean: what was paid on the spot during the hand, which the totals include.
    @ViewBuilder private func sidePayments(_ result: HandResult?) -> some View {
        if let paid = result?.sidePayments, !paid.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text("Paid during the hand").font(.system(size: 13, weight: .bold))
                Text(paid.map { "\($0.seat == session.seat ? "You" : session.name($0.seat)): \($0.reason.prefix(1).lowercased() + $0.reason.dropFirst()), \($0.each) from each player" }.joined(separator: " · "))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    /// Australian: what the players who did not go out scored, and why.
    @ViewBuilder private func australianNotes(_ result: HandResult?) -> some View {
        if session.rules == .australian, let result {
            let notes: [String] = (0..<4).compactMap { s in
                guard s != result.winner else { return nil }
                let fishing = result.readySeats?.contains(s) == true && session.game.australianFishingScores(drawn: result.winner == nil)
                var parts = fishing ? ["fishing \(session.game.australianFishingLine(for: s).points)"] : []
                parts += session.game.australianLines(for: s).map { "\($0.name.prefix(1).lowercased() + $0.name.dropFirst()) \($0.points)" }
                return parts.isEmpty ? nil : "\(s == session.seat ? "You" : session.name(s)): \(parts.joined(separator: ", "))"
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(result.winner == nil ? "What was scored" : "The other players").font(.system(size: 13, weight: .bold))
                Text(notes.isEmpty ? "Nobody was fishing, and nobody had a flower of their own seat." : notes.joined(separator: " · "))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let winner = result.winner, !session.config.activeHouseRules.contains(.australianRepeats) {
                    Text("\(result.headline) is crossed off \(winner == session.seat ? "your" : session.name(winner) + "'s") sheet for the rest of the \(session.config.activeHouseRules.contains(.australianRoundSheets) ? "round" : "match").")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    /// British: what each hand scored, which is what the players settle on.
    @ViewBuilder private func handScores(_ result: HandResult?) -> some View {
        if let scores = result?.handScores {
            VStack(alignment: .leading, spacing: 2) {
                Text("What each hand scored").font(.system(size: 13, weight: .bold))
                Text((0..<4).map { "\($0 == session.seat ? "You" : session.name($0)) \(scores[$0])" }.joined(separator: " · ")
                     + ". \(session.game.dealer == session.seat ? "You are" : session.name(session.game.dealer) + " is") East, and pays and is paid double.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    private func payments(_ result: HandResult?) -> some View {
        Grid(horizontalSpacing: 14, verticalSpacing: 4) {
            GridRow {
                ForEach(0..<4, id: \.self) { s in
                    Text(session.name(s)).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                }
            }
            GridRow {
                ForEach(0..<4, id: \.self) { s in
                    let pay = result?.payments[s] ?? 0
                    Text(pay > 0 ? "+\(pay)" : "\(pay)")
                        .font(.system(size: 15, weight: .bold).monospacedDigit())
                        .foregroundStyle(pay > 0 ? Color.green : pay < 0 ? Color.red : Color.secondary)
                }
            }
            GridRow {
                ForEach(0..<4, id: \.self) { s in
                    Text("\(session.match.scores[s])").font(.system(size: 13).monospacedDigit()).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .contain)
    }

    /// The totals under the payments include any false calls made during the hand.
    @ViewBuilder private var penaltyNote: some View {
        let paid = -session.match.penaltyTotals(hand: session.match.handNumber)[session.seat]
        if paid > 0 {
            Text("The totals include the \(paid) points you paid for false calls this hand.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    /// Filipino: the markers toward the jai alai pot, and the pot if this hand won it.
    @ViewBuilder private var jaiAlaiNote: some View {
        if let markers = session.match.markers {
            let pot = session.match.pots?.last { $0.hand == session.match.handNumber }
            VStack(spacing: 2) {
                if let pot {
                    Text("\(pot.seat == session.seat ? "You win" : session.name(pot.seat) + " wins") the jai alai pot: \(pot.each) from each player")
                        .font(.footnote.bold())
                }
                Text("Markers: " + (0..<4).map { "\($0 == session.seat ? "You" : session.name($0)) \(markers[$0])" }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private var matchOutcome: some View {
        if session.match.isOver {
            let first = session.match.standings[0]
            Text(first == session.seat ? "You won the match!" : "\(session.name(first)) won the match")
                .font(.system(size: 15, weight: .bold))
        }
    }

    private func nextButton(fills: Bool) -> some View {
        Group {
            if session.match.isOver {
                Button { app.leaveTable() } label: { Text("Finish").lineLimit(1).frame(maxWidth: fills ? .infinity : nil) }
            } else {
                Button { session.nextHand() } label: { Text("Next Hand").lineLimit(1).frame(maxWidth: fills ? .infinity : nil) }
            }
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .keyboardShortcut(.defaultAction)
    }

    @ViewBuilder private var footer: some View {
        let next = nextButton(fills: wide)
        let nextWide = nextButton(fills: true)
        let others = Group {
            Button { withAnimation(.snappy) { session.showResult = false } } label: { Text("View Table").lineLimit(1).fixedSize() }
            Button { app.sheet = .breakdown } label: { Text("Breakdown").lineLimit(1).fixedSize() }
                .accessibilityHint("Every player's tiles and how each hand was scored")
            Button { app.sheet = .hands } label: { Text("Hands").lineLimit(1).fixedSize() }
                .accessibilityHint("The match so far, hand by hand")
        }
        .buttonStyle(.bordered)
        // One row where there is room for it; otherwise the way on gets a row of its own, so
        // that none of the buttons is ever squeezed.
        if wide {
            VStack(spacing: 8) {
                next
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { others }
                    HStack(spacing: 6) { others }.controlSize(.small)
                }
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    others
                    Spacer(minLength: 4)
                    next.fixedSize()
                }
                VStack(spacing: 8) {
                    HStack(spacing: 8) { others }
                    nextWide
                }
                VStack(spacing: 8) {
                    HStack(spacing: 6) { others }.controlSize(.small)
                    nextWide
                }
            }
        }
    }
}
