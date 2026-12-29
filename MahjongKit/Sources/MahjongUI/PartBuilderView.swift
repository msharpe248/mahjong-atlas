import SwiftUI
import MahjongCore

/// One part of a hand, set by pressing pictures: what kind of part it is, and which tiles it
/// may be. Calls back with the part made, or nil to take it out.
struct PartEditorView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var draft: PartDraft
    /// Which tile a pair, pung or kong may be. Nil where the part was written, as text, in a
    /// way the pictures cannot show.
    @State private var choice: TileChoice?
    /// The suit numbered tiles are added in, for a part that lists its tiles.
    @State private var addSuit = TileChoice.Suit.a
    /// A tile of a number shared with other parts, about to be added to a part that lists
    /// its tiles: which shared number, and how far above it.
    @State private var sharedNumber = 0
    @State private var sharedPlus = 0
    @State private var sharedShown = false
    var isNew: Bool
    var done: (HandPattern.Item?) -> Void

    init(item: HandPattern.Item?, start: PartDraft? = nil, done: @escaping (HandPattern.Item?) -> Void) {
        let draft = item.map(PartDraft.init) ?? start ?? PartDraft(shape: .pung, terms: TileChoice.anyNumbered.terms)
        _draft = State(initialValue: draft)
        _choice = State(initialValue: draft.shape.kind == nil ? nil : TileChoice(terms: draft.terms))
        isNew = item == nil
        self.done = done
    }

    /// The part as it stands, with the tiles chosen in the pictures.
    private var current: PartDraft {
        var out = draft
        if draft.shape.kind != nil, let choice { out.terms = choice.terms }
        return out
    }

    private static let tile: CGFloat = 30

    var body: some View {
        NavigationStack {
            Form {
                kind
                switch draft.shape {
                case .single, .pair, .pung, .kong, .quint:
                    if choice != nil {
                        quick
                        numbered
                        honours
                    } else {
                        unshown
                    }
                case .listed: listed
                case .chow: chow
                case .run: run
                case .knittedPair: knittedPair
                case .mixedRun: mixedRun
                case .mixedChow, .knittedTriple: EmptyView()
                }
                #if os(macOS)
                if !isNew {
                    Section {
                        Button("Take This Part Out", role: .destructive) {
                            done(nil)
                            dismiss()
                        }
                    }
                }
                #endif
            }
            .formStyle(.grouped)
            .scrollDismissesKeyboard(.immediately)
            // The part as it stands stays in view above the choices, and the button that
            // keeps it below them, however far the choices are scrolled.
            .safeAreaInset(edge: .top, spacing: 0) { preview }
            #if os(iOS)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                HStack {
                    if !isNew {
                        Button("Take Out", role: .destructive) {
                            done(nil)
                            dismiss()
                        }
                        .accessibilityIdentifier("part-remove")
                    }
                    Spacer()
                    Button(isNew ? "Add This Part" : "Keep These Changes") { save() }
                        .buttonStyle(.borderedProminent)
                        .disabled(!ready)
                        .accessibilityIdentifier("part-save")
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(.bar)
            }
            #endif
            .navigationTitle(isNew ? "Add a Part" : "Change a Part")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Add" : "Done") { save() }
                        .disabled(!ready)
                        .accessibilityIdentifier("part-done")
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 620)
        #endif
    }

    private var ready: Bool { if case .success = current.item { true } else { false } }

    private func save() {
        if case .success(let item) = current.item {
            done(item)
            dismiss()
        }
    }

    // MARK: The part as it stands

    private var preview: some View {
        VStack(alignment: .leading, spacing: 6) {
            switch current.item {
            case .success(let item):
                ScrollView(.horizontal, showsIndicators: false) {
                    PartGlyphs(item: item, width: 32)
                        .padding(.vertical, 1)
                }
                .accessibilityHidden(true)
                let said = HandPattern(items: [item]).words
                Text(said.prefix(1).uppercased() + said.dropFirst())
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("part-words")
            case .failure(let problem):
                Text(problem.message).font(.callout).foregroundStyle(.secondary)
                    .accessibilityIdentifier("part-problem")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
    }

    // MARK: What kind of part

    private static let kinds: [(PartDraft.Shape, String)] = [
        (.pung, "Pung"), (.pair, "Pair"), (.chow, "Chow"), (.kong, "Kong"), (.single, "One tile"), (.listed, "These tiles"),
        (.quint, "Five"), (.run, "Run"), (.mixedChow, "Mixed chow"), (.knittedPair, "Knitted pair"), (.knittedTriple, "Knitted triple"),
        (.mixedRun, "Mixed run"),
    ]

    /// A small picture of each kind of part, for its button.
    private static let pictures: [PartDraft.Shape: HandPattern.Item] = {
        var out: [PartDraft.Shape: HandPattern.Item] = [:]
        for start in PartStart.usual + PartStart.more where out[start.draft.shape] == nil { out[start.draft.shape] = start.sample }
        out[.listed] = PartStart.usual.first { $0.id == "listed" }?.sample
        return out
    }()

    private var kind: some View {
        Section {
            FlowRow(spacing: 6) {
                ForEach(Self.kinds, id: \.0) { shape, title in
                    Chip(title: title, selected: draft.shape == shape, picture: Self.pictures[shape]) { setShape(shape) }
                        .accessibilityIdentifier("kind-\(shape.rawValue)")
                }
            }
            if draft.shape.repeats {
                Stepper("How many of them: \(draft.count)", value: $draft.count, in: 1...7)
                    .accessibilityIdentifier("part-count")
                if draft.count > 1, draft.shape == .single || draft.shape == .pair || draft.shape == .kong || draft.shape == .quint {
                    Toggle("Each a different tile", isOn: $draft.different)
                }
            }
        } header: {
            Text("What it is")
        } footer: {
            switch draft.shape {
            case .pung: Text("Three of a tile. Four will do as well, in the games where a kong draws another tile.")
            case .kong: Text("Four of a tile, held in the hand as four.")
            case .chow: Text("Three in a row in one suit. It can be claimed where the hand allows any set to be.")
            case .listed: Text("Tiles you pick one by one. Every one of them is part of the hand.")
            case .run: Text("Any numbers that follow one another, held as single tiles. For particular numbers choose These tiles.")
            case .mixedChow: Text("Three numbers in a row, one from each suit.")
            case .knittedPair: Text("The same number in two suits.")
            case .knittedTriple: Text("The same number in all three suits.")
            case .mixedRun: Text("Numbers in order, with no two neighbours in the same suit.")
            default: EmptyView()
            }
        }
    }

    private func setShape(_ shape: PartDraft.Shape) {
        guard shape != draft.shape else { return }
        let was = draft.shape
        draft.shape = shape
        if shape.kind != nil {
            // From another part chosen from tiles the choice is kept; from anything else it starts open.
            if was.kind == nil || choice == nil { choice = .anyNumbered }
        } else if shape == .listed, was != .listed {
            draft.terms = []
        }
        if shape == .knittedPair, was != .knittedPair {
            draft.suit = .any
            draft.secondSuit = .any
        }
    }

    // MARK: A part chosen from tiles

    private func change(_ body: (inout TileChoice) -> Void) {
        var next = choice ?? .anyNumbered
        body(&next)
        // The suit's dragon needs a suit to go with.
        if next.suit == .any { next.suitDragon = false }
        choice = next
    }

    private static let quickPicks: [(String, String, TileChoice)] = [
        ("any", "Any tile", .anyTile),
        ("numbered", "Any numbered tile", .anyNumbered),
        ("terminal", "Any 1 or 9", TileChoice(numbers: [1, 9])),
        ("wind", "Any wind", TileChoice(winds: TileChoice.everyWind)),
        ("dragon", "Any dragon", TileChoice(dragons: TileChoice.everyDragon)),
        ("honour", "Any wind or dragon", TileChoice(winds: TileChoice.everyWind, dragons: TileChoice.everyDragon)),
    ]

    private var quick: some View {
        Section {
            FlowRow(spacing: 6) {
                ForEach(Self.quickPicks, id: \.0) { id, title, pick in
                    Chip(title: title, selected: choice == pick) { choice = pick }
                        .accessibilityIdentifier("pick-\(id)")
                }
            }
        } header: {
            Text("Which tile it may be")
        } footer: {
            Text("One press for the usual choices. Or choose more closely below: a suit, some numbers, some winds and dragons. In the picture above, a tile with a broken line inside it is one still open: a question mark where any number will do, and the suit underneath.")
        }
    }

    @ViewBuilder private var numbered: some View {
        let c = choice ?? TileChoice()
        Section {
            suitChips(selected: c.hasNumbers ? c.suit : nil, none: true, any: true) { suit in
                change { c in
                    guard let suit else {
                        c.numbers = []
                        c.linked = nil
                        return
                    }
                    if !c.hasNumbers { c.numbers = TileChoice.everyNumber }
                    c.suit = suit
                }
            }
            if c.hasNumbers {
                FlowRow(spacing: 3) {
                    ForEach(1...9, id: \.self) { n in
                        PickTile(glyph: PatternGlyphs.tile(.number(n), c.suit.ref), width: Self.tile, style: app.tileStyle,
                                 on: c.linked == nil && c.numbers.contains(n)) {
                            change { c in
                                // From every number, a press means that one alone.
                                if c.linked != nil || c.numbers == TileChoice.everyNumber {
                                    c.linked = nil
                                    c.numbers = [n]
                                } else if c.numbers.contains(n) {
                                    c.numbers.remove(n)
                                } else {
                                    c.numbers.insert(n)
                                }
                            }
                        }
                        .accessibilityLabel("\(n)")
                        .accessibilityIdentifier("number-\(n)")
                    }
                }
                FlowRow(spacing: 6) {
                    numberChip("All", TileChoice.everyNumber, c)
                    numberChip("1 and 9", [1, 9], c)
                    numberChip("2 to 8", Set(2...8), c)
                    numberChip("Odd", [1, 3, 5, 7, 9], c)
                    numberChip("Even", [2, 4, 6, 8], c)
                }
                Picker("The same number as in other parts", selection: Binding(get: { c.linked ?? -1 }, set: { v in
                    change { c in
                        c.linked = v < 0 ? nil : v
                        if v < 0 { if c.numbers.isEmpty { c.numbers = TileChoice.everyNumber } } else { c.numbers = [] }
                    }
                })) {
                    Text("No").tag(-1)
                    Text("Yes: the shared number").tag(0)
                    Text("Yes: a second shared number").tag(1)
                    Text("Yes: a third shared number").tag(2)
                }
                .accessibilityIdentifier("part-linked")
                if c.linked != nil {
                    Stepper(c.plus == 0 ? "The shared number itself" : "\(c.plus) higher than the shared number",
                            value: Binding(get: { c.plus }, set: { p in change { $0.plus = p } }), in: 0...8)
                        .accessibilityIdentifier("part-linked-plus")
                }
            }
        } header: {
            Text("Numbered tiles")
        } footer: {
            if c.linked != nil {
                Text("A shared number is not fixed, but it is the same wherever the hand uses it: pungs of it in Suits A, B and C are the same number in all three. The pictures mark it x (a second one y, a third z). Under the hand's parts you can say which numbers it may be.")
            } else if c.suit == .a || c.suit == .b || c.suit == .c {
                Text("A, B and C are suits of the player's choosing. They differ from each other, and each is the same suit wherever its letter is used in the hand.")
            } else if c.hasNumbers && c.suit == .any {
                Text("Any suit: this part may be in any of the three, whatever the other parts are in.")
            }
        }
    }

    private func numberChip(_ title: String, _ numbers: Set<Int>, _ c: TileChoice) -> some View {
        Chip(title: title, selected: c.linked == nil && c.numbers == numbers) {
            change { c in
                c.linked = nil
                c.numbers = numbers
            }
        }
        .accessibilityIdentifier("numbers-\(title.lowercased().replacingOccurrences(of: " ", with: "-"))")
    }

    @ViewBuilder private var honours: some View {
        let c = choice ?? TileChoice()
        let all = c.winds == TileChoice.everyWind && c.dragons == TileChoice.everyDragon
        Section {
            FlowRow(spacing: 3) {
                ForEach(0..<7, id: \.self) { i in
                    let on = i < 4 ? c.winds.contains(i) : c.dragons.contains(i - 4)
                    PickTile(glyph: .face(TileFace(index: 27 + i)), width: Self.tile, style: app.tileStyle, on: on) {
                        change { c in
                            // From every wind and dragon, a press means that one alone.
                            if all {
                                c.winds = i < 4 ? [i] : []
                                c.dragons = i < 4 ? [] : [i - 4]
                            } else if i < 4 {
                                if on { c.winds.remove(i) } else { c.winds.insert(i) }
                            } else {
                                if on { c.dragons.remove(i - 4) } else { c.dragons.insert(i - 4) }
                            }
                        }
                    }
                    .accessibilityLabel(TileFace(index: 27 + i).name())
                    .accessibilityIdentifier("honour-\(i)")
                }
            }
            FlowRow(spacing: 6) {
                Chip(title: "None", selected: c.winds.isEmpty && c.dragons.isEmpty) { change { $0.winds = []; $0.dragons = [] } }
                    .accessibilityIdentifier("honours-none")
                Chip(title: "Every wind", selected: c.winds == TileChoice.everyWind) {
                    change { $0.winds = $0.winds == TileChoice.everyWind ? [] : TileChoice.everyWind }
                }
                .accessibilityIdentifier("honours-winds")
                Chip(title: "Every dragon", selected: c.dragons == TileChoice.everyDragon) {
                    change { $0.dragons = $0.dragons == TileChoice.everyDragon ? [] : TileChoice.everyDragon }
                }
                .accessibilityIdentifier("honours-dragons")
            }
            Toggle("Your own wind", isOn: Binding(get: { c.ownWind }, set: { on in change { $0.ownWind = on } }))
            if c.suit != .any {
                Toggle("The dragon that goes with \(c.suit.title)", isOn: Binding(get: { c.suitDragon }, set: { on in change { $0.suitDragon = on } }))
            }
            Toggle("A flower (American game)", isOn: Binding(get: { c.flowers }, set: { on in change { $0.flowers = on } }))
        } header: {
            Text("Winds and dragons")
        } footer: {
            if c.suit != .any {
                Text("The dragon that goes with a suit: Red with Characters, Green with Bamboo, White with Dots.")
            }
        }
    }

    /// A part written, as text, in a way the pictures cannot show.
    private var unshown: some View {
        Section {
            Text("This part was written as text in a way the pictures here cannot show, such as numbers in two different suits. Change it in the hand's text, or start it again here.")
                .font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Start Again From Any Numbered Tile") { choice = .anyNumbered }
        } header: {
            Text("Which tile it may be")
        }
    }

    // MARK: Suits

    /// A row of suits to choose one from. `none` adds a choice of no suit at all, and `any`
    /// one of whichever suit.
    private func suitChips(selected: TileChoice.Suit?, none: Bool, any: Bool, id: String = "suit", pick: @escaping (TileChoice.Suit?) -> Void) -> some View {
        FlowRow(spacing: 6) {
            if none {
                Chip(title: "None", selected: selected == nil) { pick(nil) }
                    .accessibilityIdentifier("\(id)-none")
            }
            ForEach(TileChoice.Suit.allCases.filter { any || $0 != .any }) { suit in
                Chip(title: suit.title, selected: selected == suit, dot: suit == .any ? nil : suit.tint.color(app.tileStyle)) { pick(suit) }
                    .accessibilityIdentifier("\(id)-\(suit.rawValue)")
            }
        }
    }

    private func draftSuit(_ choice: PartDraft.SuitChoice) -> TileChoice.Suit { TileChoice.Suit(choice.ref) }
    private func draftSuit(_ suit: TileChoice.Suit) -> PartDraft.SuitChoice { PartDraft.SuitChoice(suit.ref) }

    // MARK: Tiles picked one by one

    /// Every tile of the list with the word it came from, so that pressing one takes it away.
    private var listedTiles: [(glyph: TileGlyph, term: Int, rank: Int?)] {
        var out: [(TileGlyph, Int, Int?)] = []
        for (t, term) in draft.terms.enumerated() {
            if case .suited(let ranks, let suit) = term {
                for (r, rank) in ranks.enumerated() { out.append((PatternGlyphs.tile(rank, suit), t, r)) }
            } else {
                for glyph in PatternGlyphs.listed(term) { out.append((glyph, t, nil)) }
            }
        }
        return out
    }

    private func takeAway(term: Int, rank: Int?) {
        guard draft.terms.indices.contains(term) else { return }
        if let rank, case .suited(var ranks, let suit) = draft.terms[term], ranks.indices.contains(rank), ranks.count > 1 {
            ranks.remove(at: rank)
            draft.terms[term] = .suited(ranks, suit)
        } else {
            draft.terms.remove(at: term)
        }
    }

    /// Adds numbered tiles in the suit chosen, beside the last ones if they are in it too.
    private func add(numbers: [Int]) {
        guard let suit = addSuit.ref else { return }
        let ranks = numbers.map(HandPattern.Rank.number)
        if case .suited(let had, let s)? = draft.terms.last, s == suit {
            draft.terms[draft.terms.count - 1] = .suited(had + ranks, suit)
        } else {
            draft.terms.append(.suited(ranks, suit))
        }
    }

    /// Adds a tile of a number shared with other parts, in the suit chosen.
    private func addShared() {
        guard let suit = addSuit.ref else { return }
        let rank = HandPattern.Rank.letter(sharedNumber, plus: sharedPlus)
        if case .suited(let had, let s)? = draft.terms.last, s == suit {
            draft.terms[draft.terms.count - 1] = .suited(had + [rank], suit)
        } else {
            draft.terms.append(.suited([rank], suit))
        }
    }

    @ViewBuilder private var listed: some View {
        let tiles = listedTiles
        Section {
            if tiles.isEmpty {
                Text("No tiles yet. Press tiles below to add them.").foregroundStyle(.secondary)
            } else {
                FlowRow(spacing: 2) {
                    ForEach(Array(tiles.enumerated()), id: \.offset) { index, entry in
                        Button { takeAway(term: entry.term, rank: entry.rank) } label: {
                            GlyphTile(glyph: entry.glyph, width: Self.tile, style: app.tileStyle)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Take away \(entry.glyph.spoken)")
                        .accessibilityIdentifier("listed-\(index)")
                    }
                }
                Button("Take Them All Away", role: .destructive) { draft.terms = [] }
                    .font(.footnote)
                    .buttonStyle(.borderless)
            }
        } header: {
            Text("The tiles: \(tiles.count)")
        } footer: {
            Text("Every tile here is part of the hand, once for each time it is here. Press one to take it away.")
        }
        Section {
            suitChips(selected: addSuit, none: false, any: false, id: "add-suit") { suit in if let suit { addSuit = suit } }
            FlowRow(spacing: 3) {
                ForEach(1...9, id: \.self) { n in
                    Button { add(numbers: [n]) } label: {
                        GlyphTile(glyph: PatternGlyphs.tile(.number(n), addSuit.ref), width: Self.tile, style: app.tileStyle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add \(n)")
                    .accessibilityIdentifier("add-number-\(n)")
                }
            }
            Button("Add All Nine, 1 to 9") { add(numbers: Array(1...9)) }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("add-number-all")
        } header: {
            Text("Add numbered tiles")
        } footer: {
            if addSuit == .a || addSuit == .b || addSuit == .c {
                Text("A, B and C are suits of the player's choosing. They differ from each other, and each is the same suit wherever its letter is used in the hand.")
            }
        }
        Section {
            // Folded away: most hands have no use for it.
            DisclosureGroup(isExpanded: $sharedShown) {
                Picker("Which number", selection: $sharedNumber) {
                    Text("The shared number").tag(0)
                    Text("A second shared number").tag(1)
                    Text("A third shared number").tag(2)
                }
                .accessibilityIdentifier("shared-number")
                Stepper(sharedPlus == 0 ? "The number itself" : "\(sharedPlus) higher than it", value: $sharedPlus, in: 0...8)
                    .accessibilityIdentifier("shared-plus")
                Button { addShared() } label: {
                    HStack(spacing: 8) {
                        GlyphTile(glyph: PatternGlyphs.tile(.letter(sharedNumber, plus: sharedPlus), addSuit.ref), width: Self.tile, style: app.tileStyle)
                        Text("Add This Tile")
                    }
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("add-shared")
                Text("For a tile whose number is not fixed but has to match other tiles of the hand: the same number in each suit, say, or a number with the one two above it. It goes in the suit chosen above, and the pictures mark it x (a second shared number y, a third z).")
                    .font(.footnote).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } label: {
                Text("A tile of a shared number").accessibilityIdentifier("shared-show")
            }
        }
        Section {
            FlowRow(spacing: 3) {
                ForEach(0..<7, id: \.self) { i in
                    Button { draft.terms.append(i < 4 ? .wind(i) : .dragon(i - 4)) } label: {
                        TileView(face: TileFace(index: 27 + i), width: Self.tile, style: app.tileStyle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add \(TileFace(index: 27 + i).name())")
                    .accessibilityIdentifier("add-honour-\(i)")
                }
            }
            FlowRow(spacing: 6) {
                Chip(title: "One of each wind", selected: false) { draft.terms.append(.winds) }
                    .accessibilityIdentifier("add-winds")
                Chip(title: "One of each dragon", selected: false) { draft.terms.append(.dragons) }
                    .accessibilityIdentifier("add-dragons")
                Chip(title: "Each 1 and 9", selected: false) { draft.terms.append(.terminals) }
            }
        } header: {
            Text("Add winds and dragons")
        }
    }

    // MARK: The other kinds

    /// The first number of the chow, where it is three given numbers in a row.
    private var chowStart: Int? {
        guard !HandPattern.meansEveryNumber(draft.chowNumbers), let ranks = HandPattern.ranks(from: draft.chowNumbers), ranks.count == 3,
              case .number(let a) = ranks[0], ranks[1] == .number(a + 1), ranks[2] == .number(a + 2) else { return nil }
        return a
    }

    @ViewBuilder private var chow: some View {
        let open = HandPattern.meansEveryNumber(draft.chowNumbers)
        let start = chowStart
        Section("Suit") {
            suitChips(selected: draftSuit(draft.suit), none: false, any: true) { suit in if let suit { draft.suit = draftSuit(suit) } }
        }
        Section {
            Chip(title: "Any three in a row", selected: open) { draft.chowNumbers = "" }
                .accessibilityIdentifier("chow-any")
            FlowRow(spacing: 8) {
                ForEach(1...7, id: \.self) { n in
                    Button { draft.chowNumbers = "\(n) \(n + 1) \(n + 2)" } label: {
                        HStack(spacing: 1) {
                            ForEach(0..<3, id: \.self) { k in
                                GlyphTile(glyph: PatternGlyphs.tile(.number(n + k), draft.suit.ref), width: 22, style: app.tileStyle)
                            }
                        }
                        .padding(3)
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.accentColor, lineWidth: start == n ? 2.5 : 0))
                        .opacity(start == n || open ? 1 : 0.45)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(n), \(n + 1), \(n + 2)")
                    .accessibilityIdentifier("chow-\(n)")
                }
            }
            if !open && start == nil {
                Text("As written: \(draft.chowNumbers)").font(.footnote).foregroundStyle(.secondary)
            }
        } header: {
            Text("Numbers")
        }
    }

    private var run: some View {
        Section {
            Stepper("How many in a row: \(draft.length)", value: $draft.length, in: 2...9)
            suitChips(selected: draftSuit(draft.suit), none: false, any: true) { suit in if let suit { draft.suit = draftSuit(suit) } }
        } header: {
            Text("Length and suit")
        }
    }

    @ViewBuilder private var knittedPair: some View {
        Section("First suit") {
            suitChips(selected: draftSuit(draft.suit), none: false, any: true, id: "first-suit") { suit in if let suit { draft.suit = draftSuit(suit) } }
        }
        Section {
            suitChips(selected: draftSuit(draft.secondSuit), none: false, any: true, id: "second-suit") { suit in if let suit { draft.secondSuit = draftSuit(suit) } }
        } header: {
            Text("Second suit")
        } footer: {
            Text("With any suit for both, each pair may use any two suits.")
        }
    }

    private var mixedRun: some View {
        Section {
            TextField("Numbers", text: $draft.runNumbers, prompt: Text("such as 1-7"))
                .autocorrectionDisabled()
                .accessibilityIdentifier("mixed-run-numbers")
        } header: {
            Text("Numbers")
        } footer: {
            Text("The numbers of the run in order, such as 1-7, or 1 7 8 8.")
        }
    }
}

/// A choice to press, drawn as a rounded label that fills in when it is the one chosen.
struct Chip: View {
    var title: String
    var selected: Bool
    /// A spot of colour before the words, for a suit.
    var dot: Color?
    /// A part drawn small before the words, for a kind of part.
    var picture: HandPattern.Item?
    var action: () -> Void

    init(title: String, selected: Bool, dot: Color? = nil, picture: HandPattern.Item? = nil, action: @escaping () -> Void) {
        self.title = title
        self.selected = selected
        self.dot = dot
        self.picture = picture
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let dot { Circle().fill(dot).frame(width: 9, height: 9).overlay(Circle().strokeBorder(.white.opacity(selected ? 0.9 : 0), lineWidth: 1)) }
                if let picture { PartGlyphs(item: picture, width: 10) }
                Text(title).font(.callout)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(Capsule().fill(selected ? Color.accentColor : Color.secondary.opacity(0.16)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A tile to press on or off: bright with a ring round it when it is chosen, faint when not.
struct PickTile: View {
    var glyph: TileGlyph
    var width: CGFloat
    var style: TileStyle
    var on: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            GlyphTile(glyph: glyph, width: width, style: style)
                .opacity(on ? 1 : 0.38)
                .padding(2)
                .overlay(RoundedRectangle(cornerRadius: width * 0.2).strokeBorder(Color.accentColor, lineWidth: on ? 2.5 : 0))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
