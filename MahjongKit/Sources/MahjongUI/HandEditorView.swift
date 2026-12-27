import SwiftUI
import MahjongCore

/// One hand of a list. In one of the player's own lists it can be changed: its name, its tiles
/// built part by part or typed as text, how it may be played, and what it is worth in each
/// game it is for. In a list the game comes with it is shown to be read.
struct HandEditorView: View {
    @Environment(AppModel.self) private var app
    var setID: String
    var handID: UUID
    /// Which example of the hand is showing, for each way of making it.
    @State private var seed: UInt64 = 1
    @State private var editing: PartTarget?

    /// A part being added to, or changed in, one way of making the hand.
    struct PartTarget: Identifiable {
        var way: Int
        var index: Int?
        var id: String { "\(way)-\(index ?? -1)" }
    }

    private var hand: SetHand? { app.handSets.set(setID)?.hands.first { $0.id == handID } }

    private func change(_ body: (inout SetHand) -> Void) {
        guard var set = app.handSets.set(setID), let at = set.hands.firstIndex(where: { $0.id == handID }) else { return }
        body(&set.hands[at])
        app.handSets.save(set)
    }

    var body: some View {
        if let hand, let list = app.handSets.set(setID), list.isBuiltIn {
            HandReadView(hand: hand, list: list.name)
        } else if let hand {
            form(hand)
        } else {
            Text("This hand is no longer here.").foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func form(_ hand: SetHand) -> some View {
        Form {
            Section {
                TextField("Name", text: Binding(get: { hand.name }, set: { name in change { $0.name = name } }))
                    .accessibilityIdentifier("hand-name")
                if let problem = hand.problem {
                    Label(problem, systemImage: "exclamationmark.triangle")
                        .font(.footnote).foregroundStyle(.orange)
                        .accessibilityIdentifier("hand-problem")
                } else {
                    Label("\((try? hand.size()) ?? 14) tiles. This hand can be played.", systemImage: "checkmark.circle")
                        .font(.footnote).foregroundStyle(.green)
                        .accessibilityIdentifier("hand-ready")
                }
            }
            ForEach(Array(hand.tiles.enumerated()), id: \.offset) { way, text in
                tiles(hand, way: way, text: text)
            }
            Section {
                Button("Add Another Way to Make It") { change { $0.tiles.append("") } }
                    .disabled(hand.tiles.count >= 12 || hand.tiles.contains { $0.trimmingCharacters(in: .whitespaces).isEmpty })
            } footer: {
                Text("A hand can have more than one way: a wind pung with a dragon pair, or the other way round.")
            }
            Section("Play") {
                Picker("Sets from discards", selection: Binding(get: { hand.play }, set: { play in change { $0.play = play } })) {
                    ForEach(SetHand.Play.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Toggle("The last tile must come from the wall", isOn: Binding(get: { hand.fromTheWall }, set: { on in change { $0.fromTheWall = on } }))
                Text("Concealed means every tile but the last comes from the wall. The last tile may be a discard unless the switch says otherwise.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section {
                ForEach(RuleSet.allCases) { rules in
                    HandWorthRow(hand: hand, rules: rules) { value in change { $0.scores[rules.rawValue] = value } }
                }
            } header: {
                Text("Games and worth")
            } footer: {
                Text("The hand is in a game only where it is switched on. Its worth is counted in that game's own way. Fishing is what a player left one tile away scores, where the game counts that; with sets claimed is the worth when any set was taken from a discard. Leave either empty if it makes no difference.")
            }
            Section("Note") {
                TextField("Note", text: Binding(get: { hand.note }, set: { note in change { $0.note = note } }),
                          prompt: Text("Shown on the sheet in place of the description"), axis: .vertical)
                    .labelsHidden()
            }
        }
        .formStyle(.grouped)
        // Scrolling puts the keyboard away, so that the rest of the hand can be seen.
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle(hand.name.isEmpty ? "New Hand" : hand.name)
        .sheet(item: $editing) { target in
            PartEditorView(item: item(hand, target)) { made in
                change { h in
                    guard h.tiles.indices.contains(target.way) else { return }
                    var pattern = (try? HandPattern(h.tiles[target.way])) ?? HandPattern()
                    if let made {
                        if let i = target.index, pattern.items.indices.contains(i) { pattern.items[i] = made } else { pattern.items.append(made) }
                    } else if let i = target.index, pattern.items.indices.contains(i) {
                        pattern.items.remove(at: i)
                    }
                    h.tiles[target.way] = pattern.text
                }
            }
        }
    }

    private func item(_ hand: SetHand, _ target: PartTarget) -> HandPattern.Item? {
        guard let i = target.index, hand.tiles.indices.contains(target.way),
              let pattern = try? HandPattern(hand.tiles[target.way]), pattern.items.indices.contains(i) else { return nil }
        return pattern.items[i]
    }

    /// One way of making the hand: its parts, its text, and an example in tiles.
    @ViewBuilder private func tiles(_ hand: SetHand, way: Int, text: String) -> some View {
        let empty = text.trimmingCharacters(in: .whitespaces).isEmpty
        let read: Result<HandPattern, HandPattern.Problem> = {
            if empty { return .failure(HandPattern.Problem("Add the parts of the hand, or type it as text.")) }
            do {
                let p = try HandPattern(text)
                _ = try p.size()
                return .success(p)
            } catch let p as HandPattern.Problem { return .failure(p) } catch { return .failure(HandPattern.Problem("The tiles cannot be read.")) }
        }()
        Section {
            if case .success(let pattern) = read {
                let said = pattern.partWords
                ForEach(Array(pattern.items.enumerated()), id: \.offset) { index, _ in
                    Button {
                        editing = PartTarget(way: way, index: index)
                    } label: {
                        HStack {
                            Text(said.indices.contains(index) ? said[index].prefix(1).uppercased() + said[index].dropFirst() : "")
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "pencil").foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("part-\(way)-\(index)")
                }
                .onDelete { offsets in
                    change { h in
                        guard var p = try? HandPattern(h.tiles[way]) else { return }
                        p.items.remove(atOffsets: offsets)
                        h.tiles[way] = p.items.isEmpty ? "" : p.text
                    }
                }
                .onMove { from, to in
                    change { h in
                        guard var p = try? HandPattern(h.tiles[way]) else { return }
                        p.items.move(fromOffsets: from, toOffset: to)
                        h.tiles[way] = p.text
                    }
                }
            }
            Button("Add a Part") { editing = PartTarget(way: way, index: nil) }
                .disabled({ if case .failure = read, !empty { true } else { false } }())
                .accessibilityIdentifier("add-part-\(way)")
            VStack(alignment: .leading, spacing: 4) {
                Text("As text").font(.footnote).foregroundStyle(.secondary)
                TextField("Tiles as text", text: Binding(get: { text }, set: { new in change { $0.tiles[way] = new } }),
                          prompt: Text("pung 1 A, pair wind …"), axis: .vertical)
                    .labelsHidden()
                    .font(.system(.callout, design: .monospaced))
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                    .accessibilityIdentifier("tiles-text-\(way)")
            }
            switch read {
            case .failure(let problem):
                if !empty { Text(problem.message).font(.footnote).foregroundStyle(.red) }
            case .success(let pattern):
                let count = (try? pattern.size()) ?? 0
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("\(count) tile\(count == 1 ? "" : "s"). For example:")
                            .font(.footnote).foregroundStyle(count == 14 || count == 17 ? Color.secondary : Color.orange)
                        Spacer()
                        Button("Another") { seed &+= 1 }
                            .font(.footnote)
                            .buttonStyle(.borderless)
                            .accessibilityIdentifier("another-example-\(way)")
                    }
                    HandExample(hand: SetHand(name: hand.name, tiles: [text]), seed: seed)
                }
            }
            if hand.tiles.count > 1 {
                Button("Remove This Way", role: .destructive) { change { $0.tiles.remove(at: way) } }
            }
        } header: {
            Text(hand.tiles.count > 1 ? "Tiles, way \(way + 1)" : "Tiles")
        }
    }
}

/// One hand of a list the game comes with, to read: examples in tiles, its parts in words and
/// as text, how it may be played and what it is worth.
struct HandReadView: View {
    var hand: SetHand
    var list: String
    @State private var seed: UInt64 = 1

    var body: some View {
        Form {
            Section {
                if !hand.note.isEmpty { Text(hand.note) }
                Text(hand.play.title + (hand.fromTheWall ? ". The last tile must come from the wall." : ". The last tile may be a discard."))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(Array(hand.tiles.enumerated()), id: \.offset) { way, text in
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("For example:").font(.footnote).foregroundStyle(.secondary)
                            Spacer()
                            Button("Another") { seed &+= 1 }
                                .font(.footnote)
                                .buttonStyle(.borderless)
                                .accessibilityIdentifier("another-example-\(way)")
                        }
                        HandExample(hand: SetHand(name: hand.name, tiles: [text]), seed: seed)
                    }
                    if let pattern = try? HandPattern(text) {
                        ForEach(Array(pattern.partWords.enumerated()), id: \.offset) { _, said in
                            Text(said.prefix(1).uppercased() + said.dropFirst())
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("As text").font(.footnote).foregroundStyle(.secondary)
                        Text(text).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                            .accessibilityIdentifier("tiles-read-\(way)")
                    }
                } header: {
                    Text(hand.tiles.count > 1 ? "Tiles, way \(way + 1)" : "Tiles")
                }
            }
            Section {
                ForEach(RuleSet.allCases.filter { hand.value(for: $0) != nil }) { rules in
                    LabeledContent(rules.title) {
                        Text(worth(hand.value(for: rules)!, rules)).multilineTextAlignment(.trailing)
                    }
                }
            } header: {
                Text("Games and worth")
            } footer: {
                Text("This hand is in \(list), which comes with the game and cannot be changed. Copy the list to make a version of your own.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle(hand.name)
        .accessibilityIdentifier("hand-read")
    }

    private func worth(_ value: HandValue, _ rules: RuleSet) -> String {
        if rules == .australian && value.value == 0 { return "No value of its own" }
        var lines = ["\(value.value) \(rules.unit)"]
        if let f = value.fishing { lines.append("fishing \(f)") }
        if let e = value.exposed { lines.append("with sets claimed \(e)") }
        if let ef = value.exposedFishing { lines.append("fishing, with sets claimed \(ef)") }
        return lines.joined(separator: "\n")
    }
}

/// The room a row of example tiles takes: as wide as it is given, and as tall as the tiles
/// that fit in that width turn out to be. The height follows from the width in one step, so a
/// list can size its rows around it.
private struct ExampleSpace: Layout {
    /// How many tiles there are, and how many tile widths the row is with its gaps.
    var count: CGFloat
    var units: CGFloat
    /// The widest a tile is drawn, where there is room to spare.
    var widest: CGFloat

    func tile(in width: CGFloat) -> CGFloat { min(widest, max(12, (width - count) / units)) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offered = proposal.width.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        let tile = offered.map(tile(in:)) ?? widest
        return CGSize(width: offered ?? tile * units + count, height: TileView.height(for: tile) + 1)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            view.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        }
    }
}

/// A hand's example laid out in tiles, as wide as there is room for.
struct HandExample: View {
    @Environment(AppModel.self) private var app
    var hand: SetHand
    var seed: UInt64
    /// The widest a tile is drawn, where there is room to spare.
    var widest: CGFloat = 34

    var body: some View {
        if let groups = hand.example(seed: seed) {
            let count = CGFloat(groups.reduce(0) { $0 + $1.count })
            // Tiles a point apart within a part, and three tenths of a tile between parts.
            let space = ExampleSpace(count: count, units: count + CGFloat(max(groups.count - 1, 0)) * 0.3, widest: widest)
            space {
                GeometryReader { geo in
                    TileRow(faces: groups, width: space.tile(in: geo.size.width), style: app.tileStyle)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Example: " + groups.map { $0.map { $0.name() }.joined(separator: ", ") }.joined(separator: "; "))
            .accessibilityIdentifier("hand-example")
        } else {
            Text("No example can be shown.").font(.footnote).foregroundStyle(.secondary)
        }
    }
}

/// Whether a hand is in one game, and what it is worth there.
private struct HandWorthRow: View {
    var hand: SetHand
    var rules: RuleSet
    var set: (HandValue?) -> Void

    private var size: Int? { try? hand.size() }
    /// The hand has the wrong number of tiles for this game.
    private var misfit: Bool { size.map { $0 != rules.handSize + 1 } ?? false }

    var body: some View {
        let value = hand.value(for: rules)
        VStack(alignment: .leading, spacing: 6) {
            Toggle(rules.title, isOn: Binding(get: { value != nil }, set: { on in set(on ? HandValue(value: usual) : nil) }))
                .disabled(misfit && value == nil)
                .accessibilityIdentifier("worth-\(rules.rawValue)")
            if misfit {
                Text("\(rules.title) is played with \(rules.handSize + 1) tiles, and this hand has \(size ?? 0).")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if let value {
                number("Worth, in \(rules.unit)", value.value) { n in set(with(value) { $0.value = n ?? 0 }) }
                    .accessibilityIdentifier("value-\(rules.rawValue)")
                if rules == .australian && value.value == 0 {
                    Text("At 0 the hand has no value of its own: it scores what every hand does, or the plain amount chosen in New Game.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if rules == .australian || rules == .british {
                    number("Fishing", value.fishing) { n in set(with(value) { $0.fishing = n }) }
                }
                if hand.play != .concealed {
                    number("With sets claimed", value.exposed) { n in set(with(value) { $0.exposed = n }) }
                    if rules == .australian || rules == .british, value.exposed != nil {
                        number("Fishing, with sets claimed", value.exposedFishing) { n in set(with(value) { $0.exposedFishing = n }) }
                    }
                }
            }
        }
    }

    /// A sensible worth to begin with: a limit hand where there are limits.
    private var usual: Int {
        switch rules {
        case .australian, .british: 1000
        case .american: 30
        case .riichi: 13
        case .chinese: 24
        default: 6
        }
    }

    private func with(_ v: HandValue, _ body: (inout HandValue) -> Void) -> HandValue {
        var out = v
        body(&out)
        return out
    }

    private func number(_ title: String, _ value: Int?, _ change: @escaping (Int?) -> Void) -> some View {
        HStack {
            Text(title).font(.callout)
            Spacer()
            TextField("none", value: Binding(get: { value }, set: { change($0.map { min(max($0, 0), 1_000_000) }) }), format: .number)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 110)
                #if os(iOS)
                .keyboardType(.numberPad)
                #endif
        }
    }
}

// MARK: - One part

/// A part of a hand as the form holds it, between the pattern it came from and the one it makes.
struct PartDraft: Equatable {
    enum Shape: String, CaseIterable, Identifiable {
        case listed, single, pair, pung, kong, quint, chow, run, mixedChow, knittedPair, knittedTriple, mixedRun

        var id: String { rawValue }
        var title: String {
            switch self {
            case .listed: "These tiles, one of each as listed"
            case .single: "One tile, chosen from…"
            case .pair: "A pair of…"
            case .pung: "A pung (or kong) of…"
            case .kong: "Four of…"
            case .quint: "Five of…"
            case .chow: "A chow"
            case .run: "Numbers in a row, as single tiles"
            case .mixedChow: "A mixed chow: three in a row, one from each suit"
            case .knittedPair: "A knitted pair: one number in two suits"
            case .knittedTriple: "A knitted triple: one number in all three suits"
            case .mixedRun: "A mixed run: numbers in order, neighbours in different suits"
            }
        }
        var kind: HandPattern.Kind? {
            switch self {
            case .single: .single
            case .pair: .pair
            case .pung: .pung
            case .kong: .kong
            case .quint: .quint
            default: nil
            }
        }
        /// Whether the part is chosen from a set of tiles, or lists them.
        var takesTiles: Bool { self == .listed || kind != nil }
        var repeats: Bool { self != .listed && self != .run && self != .mixedRun }
    }

    /// A suit to choose in a picker: any suit, a lettered one, or a named one.
    enum SuitChoice: String, CaseIterable, Identifiable {
        case any, a, b, c, characters, dots, bamboo

        var id: String { rawValue }
        var title: String {
            switch self {
            case .any: "Any suit"
            case .a: "A: one suit"
            case .b: "B: a second suit"
            case .c: "C: the third suit"
            case .characters: "Characters"
            case .dots: "Dots"
            case .bamboo: "Bamboo"
            }
        }
        var ref: HandPattern.SuitRef? {
            switch self {
            case .any: nil
            case .a: .letter(0)
            case .b: .letter(1)
            case .c: .letter(2)
            case .characters: .named(0)
            case .dots: .named(1)
            case .bamboo: .named(2)
            }
        }
        init(_ ref: HandPattern.SuitRef?) {
            switch ref {
            case nil: self = .any
            case .letter(let v)?: self = [.a, .b, .c][min(v, 2)]
            case .named(let n)?: self = [.characters, .dots, .bamboo][min(n, 2)]
            }
        }
    }

    var shape = Shape.pung
    var count = 1
    var different = false
    var terms: [HandPattern.Term] = []
    var suit = SuitChoice.a
    var secondSuit = SuitChoice.b
    /// A chow's three numbers, or nothing for any three.
    var chowNumbers = ""
    var length = 4
    var runNumbers = "1-7"

    init() {}

    init(_ item: HandPattern.Item) {
        switch item {
        case .tiles(let t):
            shape = .listed
            terms = t
        case .choice(let n, let d, let kind, let of):
            shape = Shape.allCases.first { $0.kind == kind } ?? .pung
            count = n
            different = d
            terms = of
        case .chow(let n, let ranks, let suits):
            shape = .chow
            count = n
            chowNumbers = ranks.isEmpty ? "" : HandPattern.text(of: ranks)
            suit = SuitChoice(suits.first)
        case .run(let n, let suits):
            shape = .run
            length = n
            suit = SuitChoice(suits.first)
        case .mixedChow(let n):
            shape = .mixedChow
            count = n
        case .knittedPair(let n, let suits):
            shape = .knittedPair
            count = n
            suit = SuitChoice(suits.first)
            secondSuit = suits.count == 2 ? SuitChoice(suits[1]) : .any
        case .knittedTriple(let n):
            shape = .knittedTriple
            count = n
        case .mixedRun(let ranks):
            shape = .mixedRun
            runNumbers = ranks.map(String.init).joined(separator: " ")
        }
    }

    /// The part as it stands, or what is missing.
    var item: Result<HandPattern.Item, HandPattern.Problem> {
        func fail(_ why: String) -> Result<HandPattern.Item, HandPattern.Problem> { .failure(HandPattern.Problem(why)) }
        switch shape {
        case .listed:
            return terms.isEmpty ? fail("Add the tiles.") : .success(.tiles(terms))
        case .single, .pair, .pung, .kong, .quint:
            guard !terms.isEmpty else { return fail("Add the tiles it may be.") }
            return .success(.choice(count: count, different: different && shape != .pung, kind: shape.kind ?? .pung, of: terms))
        case .chow:
            guard let ranks = HandPattern.ranks(from: chowNumbers) else { return fail("The chow's numbers are three in a row, such as 123, or nothing for any three.") }
            let three = HandPattern.meansEveryNumber(chowNumbers) ? [] : ranks
            guard three.isEmpty || three.count == 3 else { return fail("A chow is three numbers in a row.") }
            return .success(.chow(count: count, ranks: three, suits: suit.ref.map { [$0] } ?? []))
        case .run:
            return .success(.run(length: length, suits: suit.ref.map { [$0] } ?? []))
        case .mixedChow: return .success(.mixedChow(count: count))
        case .knittedTriple: return .success(.knittedTriple(count: count))
        case .knittedPair:
            if let a = suit.ref, let b = secondSuit.ref {
                guard a != b else { return fail("A knitted pair uses two different suits.") }
                return .success(.knittedPair(count: count, suits: [a, b]))
            }
            return .success(.knittedPair(count: count, suits: []))
        case .mixedRun:
            guard let ranks = HandPattern.ranks(from: runNumbers) else { return fail("Give the numbers of the run, such as 1-7.") }
            let numbers = ranks.compactMap { r -> Int? in if case .number(let n) = r { n } else { nil } }
            guard numbers.count == ranks.count, numbers.count >= 2 else { return fail("A mixed run is written with numbers, at least two.") }
            return .success(.mixedRun(numbers))
        }
    }
}

/// The form for one part of a hand. Calls back with the part made, or nil to take it out.
struct PartEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: PartDraft
    @State private var numbers = ""
    @State private var tileSuit = PartDraft.SuitChoice.a
    @State private var numbersProblem: String?
    var isNew: Bool
    var done: (HandPattern.Item?) -> Void

    init(item: HandPattern.Item?, done: @escaping (HandPattern.Item?) -> Void) {
        _draft = State(initialValue: item.map(PartDraft.init) ?? PartDraft())
        isNew = item == nil
        self.done = done
    }

    /// The kinds of tile that can be added with one press.
    private static let kinds: [(String, HandPattern.Term)] = [
        ("Any wind", .winds), ("Any dragon", .dragons), ("Any wind or dragon", .honours), ("Any 1 or 9", .terminals),
        ("Any numbered tile", .numbers), ("Any tile", .any), ("Your own wind", .ownWind), ("A flower (American)", .flowers),
    ]
    private static let single: [(String, HandPattern.Term)] = [
        ("East", .wind(0)), ("South", .wind(1)), ("West", .wind(2)), ("North", .wind(3)),
        ("Red Dragon", .dragon(0)), ("Green Dragon", .dragon(1)), ("White Dragon", .dragon(2)),
    ]

    var body: some View {
        let listed = draft.shape == .listed
        NavigationStack {
            Form {
                Section {
                    Picker("This part is", selection: $draft.shape) {
                        ForEach(PartDraft.Shape.allCases) { Text($0.title).tag($0) }
                    }
                    .accessibilityIdentifier("part-shape")
                    if draft.shape.repeats {
                        Stepper("How many: \(draft.count)", value: $draft.count, in: 1...7)
                        if draft.count > 1, draft.shape == .single || draft.shape == .pair || draft.shape == .kong || draft.shape == .quint {
                            Toggle("Each a different tile", isOn: $draft.different)
                        }
                    }
                }
                if draft.shape.takesTiles {
                    Section {
                        if draft.terms.isEmpty {
                            Text(listed ? "No tiles yet." : "Nothing to choose from yet.").foregroundStyle(.secondary)
                        }
                        ForEach(Array(draft.terms.enumerated()), id: \.offset) { _, term in
                            Text(HandPattern.text(of: [term], listed: listed)).font(.system(.body, design: .monospaced))
                        }
                        .onDelete { draft.terms.remove(atOffsets: $0) }
                    } header: {
                        Text(listed ? "The tiles" : "Chosen from")
                    } footer: {
                        Text(listed ? "Every tile listed is part of the hand, once for each time it is listed."
                             : "The part is \(draft.shape == .single ? "one" : draft.shape == .pair ? "two" : draft.shape == .pung ? "three" : draft.shape == .kong ? "four" : "five") of any one tile of these.")
                    }
                    Section {
                        HStack {
                            TextField("Numbers", text: $numbers, prompt: Text(listed ? "1-9, or 2 4 4 6" : "all, or 2-8, or 1 9"))
                                .autocorrectionDisabled()
                                #if os(iOS)
                                .textInputAutocapitalization(.never)
                                .keyboardType(.numbersAndPunctuation)
                                #endif
                                .accessibilityIdentifier("part-numbers")
                            Picker("Suit", selection: $tileSuit) {
                                ForEach(PartDraft.SuitChoice.allCases.filter { $0 != .any }) { Text($0.title).tag($0) }
                            }
                            .labelsHidden()
                            .accessibilityIdentifier("part-suit")
                        }
                        Button("Add These Numbers") {
                            guard let ranks = HandPattern.ranks(from: numbers), let suit = tileSuit.ref else {
                                numbersProblem = "Numbers are 1 to 9: all, 1-9, 2 4 6, odd, even, or x and x+1 for numbers that go together."
                                return
                            }
                            numbersProblem = nil
                            draft.terms.append(.suited(ranks, suit))
                            numbers = ""
                        }
                        .accessibilityIdentifier("part-add-numbers")
                        if let numbersProblem { Text(numbersProblem).font(.footnote).foregroundStyle(.red) }
                    } header: {
                        Text("Add numbers in a suit")
                    } footer: {
                        Text("A, B and C are suits of the player's choosing, different from each other and the same wherever the letter is used in the hand. x, y and z do the same for numbers.")
                    }
                    Section("Add winds and dragons") {
                        tileButtons(Self.single)
                        if !listed { tileButtons(Self.kinds) } else {
                            tileButtons([("Each wind", .winds), ("Each dragon", .dragons), ("Each wind and dragon", .honours), ("Each 1 and 9", .terminals)])
                        }
                        Menu("The dragon that goes with a suit") {
                            ForEach([PartDraft.SuitChoice.a, .b, .c, .characters, .dots, .bamboo]) { s in
                                Button(s.title) { if let ref = s.ref { draft.terms.append(.dragonOf(ref)) } }
                            }
                        }
                    }
                } else {
                    Section {
                        switch draft.shape {
                        case .chow:
                            Picker("Suit", selection: $draft.suit) { ForEach(PartDraft.SuitChoice.allCases) { Text($0.title).tag($0) } }
                            TextField("Numbers", text: $draft.chowNumbers, prompt: Text("any three, or 123"))
                                .autocorrectionDisabled()
                        case .run:
                            Stepper("How long: \(draft.length)", value: $draft.length, in: 2...9)
                            Picker("Suit", selection: $draft.suit) { ForEach(PartDraft.SuitChoice.allCases) { Text($0.title).tag($0) } }
                        case .knittedPair:
                            Picker("First suit", selection: $draft.suit) { ForEach(PartDraft.SuitChoice.allCases) { Text($0.title).tag($0) } }
                            Picker("Second suit", selection: $draft.secondSuit) { ForEach(PartDraft.SuitChoice.allCases) { Text($0.title).tag($0) } }
                        case .mixedRun:
                            TextField("Numbers", text: $draft.runNumbers, prompt: Text("such as 1-7"))
                                .autocorrectionDisabled()
                        default:
                            EmptyView()
                        }
                    } footer: {
                        switch draft.shape {
                        case .chow: Text("A chow is three in a row in one suit. It can be claimed where the hand allows any set to be.")
                        case .run: Text("Any numbers in a row of that length, held as single tiles. For particular numbers, list them instead: 1-9 A.")
                        case .knittedPair: Text("With any suit for both, each pair may use any two suits.")
                        default: EmptyView()
                        }
                    }
                }
                Section {
                    switch draft.item {
                    case .success(let item):
                        Text(HandPattern(items: [item]).words).accessibilityIdentifier("part-words")
                        Text(HandPattern(items: [item]).text).font(.system(.footnote, design: .monospaced)).foregroundStyle(.secondary)
                    case .failure(let problem):
                        Text(problem.message).foregroundStyle(.secondary)
                    }
                    // Here as well as in the bar at the top, which on some screens scrolls
                    // away with the form.
                    Button(isNew ? "Add This Part" : "Keep These Changes") {
                        if case .success(let item) = draft.item {
                            done(item)
                            dismiss()
                        }
                    }
                    .disabled({ if case .failure = draft.item { true } else { false } }())
                    .accessibilityIdentifier("part-save")
                } header: {
                    Text("This part")
                }
                if !isNew {
                    Section {
                        Button("Take This Part Out", role: .destructive) {
                            done(nil)
                            dismiss()
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle(isNew ? "Add a Part" : "Change a Part")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Add" : "Done") {
                        if case .success(let item) = draft.item {
                            done(item)
                            dismiss()
                        }
                    }
                    .disabled({ if case .failure = draft.item { true } else { false } }())
                    .accessibilityIdentifier("part-done")
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 560)
        #endif
    }

    private func tileButtons(_ list: [(String, HandPattern.Term)]) -> some View {
        // Wrapping rows of small buttons, one for each kind of tile.
        FlowRow(spacing: 6) {
            ForEach(Array(list.enumerated()), id: \.offset) { _, entry in
                Button(entry.0) { draft.terms.append(entry.1) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }
}

/// Lays its children out in rows, starting a new row when one is full.
struct FlowRow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += row + spacing; row = 0 }
            x += size.width + spacing
            row = max(row, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: min(widest, width), height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX { x = bounds.minX; y += row + spacing; row = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}
