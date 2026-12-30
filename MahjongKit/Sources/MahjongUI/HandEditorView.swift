import SwiftUI
import MahjongCore

/// One hand of a list. In one of the player's own lists it can be changed: its name, its tiles
/// built part by part or typed as text, how it may be played, and what it is worth in each
/// game it is for. In a list the game comes with it is shown to be read.
struct HandEditorView: View {
    @Environment(AppModel.self) private var app
    var setID: String
    /// The hand the screen was opened on.
    var opened: UUID
    /// The copy just made of it, which the screen then shows.
    @State private var copy: UUID?
    private var handID: UUID { copy ?? opened }
    /// A suit just chosen to be kept to some numbers, before any number has been taken away:
    /// which way of making the hand, and which suit (nil for every suit).
    @State private var limiting: (way: Int, suit: HandPattern.SuitRef?)?
    /// Which example of the hand is showing, for each way of making it.
    @State private var seed: UInt64 = 1
    @State private var editing: PartTarget?
    @State private var deleting = false
    @Environment(\.dismiss) private var dismiss

    /// Which ways of making the hand have their text showing.
    @State private var textShown: Set<Int> = []
    /// Which ways of making the hand have their limits showing. One that has a limit always does.
    @State private var limitsShown: Set<Int> = []
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// A part being added to, or changed in, one way of making the hand.
    struct PartTarget: Identifiable {
        var way: Int
        var index: Int?
        /// What a new part starts as.
        var start: PartDraft?
        var id: String { "\(way)-\(index ?? -1)-\(start?.shape.rawValue ?? "")" }
    }

    private var hand: SetHand? { app.handSets.set(setID)?.hands.first { $0.id == handID } }

    private func change(_ body: (inout SetHand) -> Void) {
        guard var set = app.handSets.set(setID), let at = set.hands.firstIndex(where: { $0.id == handID }) else { return }
        body(&set.hands[at])
        app.handSets.save(set)
    }

    private func remove() {
        guard var set = app.handSets.set(setID), !set.isBuiltIn else { return }
        set.hands.removeAll { $0.id == handID }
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
                Toggle("Play this hand", isOn: Binding(get: { hand.isOn }, set: { on in change { $0.isOn = on } }))
                    .accessibilityIdentifier("hand-on")
                if !hand.isOn {
                    Text("Switched off: it stays in the list, and new games are played without it.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                LabeledField("Name") {
                    TextField("Name", text: Binding(get: { hand.name }, set: { name in change { $0.name = name } }))
                        .accessibilityIdentifier("hand-name")
                }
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
                    .textFieldStyle(.roundedBorder)
            }
            Section {
                Button {
                    guard var set = app.handSets.set(setID), let made = set.duplicate(handID) else { return }
                    app.handSets.save(set)
                    limiting = nil
                    textShown = []
                    limitsShown = []
                    copy = made
                } label: {
                    Label("Duplicate This Hand", systemImage: "plus.square.on.square")
                }
                .disabled(hand.isUntouched)
                .accessibilityIdentifier("duplicate-hand")
                Button(role: .destructive) { deleting = true } label: { Label("Delete This Hand", systemImage: "trash") }
                    .accessibilityIdentifier("delete-hand")
            } footer: {
                Text("Duplicate makes a copy just below this hand in the list and opens it, ready to be changed: the quick way to make a hand that differs from this one by a part.")
            }
        }
        .formStyle(.grouped)
        // Scrolling puts the keyboard away, so that the rest of the hand can be seen.
        .scrollDismissesKeyboard(.immediately)
        .confirmationDialog(hand.name.isEmpty ? "Delete this hand?" : "Delete “\(hand.name)”?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                remove()
                dismiss()
            }
        } message: {
            Text("It will be taken out of the list. A game already started with it keeps it.")
        }
        .onDisappear {
            // A hand that was added and left with nothing in it is not kept.
            if let left = self.hand, left.isUntouched { remove() }
        }
        .navigationTitle(hand.name.isEmpty ? "New Hand" : hand.name)
        .onAppear {
            // A launch option can open the screen on one of the hand's parts, or on a new one.
            guard let part = app.demoOpenPart else { return }
            app.demoOpenPart = nil
            if let index = Int(part) {
                editing = PartTarget(way: 0, index: index)
            } else if let start = (PartStart.usual + PartStart.more).first(where: { $0.id == part }) {
                editing = PartTarget(way: 0, index: nil, start: start.draft)
            }
        }
        .sheet(item: $editing) { target in
            PartEditorView(item: item(hand, target), start: target.start) { made in
                change { h in
                    guard h.tiles.indices.contains(target.way) else { return }
                    var pattern = (try? HandPattern(h.tiles[target.way])) ?? HandPattern()
                    if let made {
                        if let i = target.index, pattern.items.indices.contains(i) { pattern.items[i] = made } else { pattern.items.append(made) }
                    } else if let i = target.index, pattern.items.indices.contains(i) {
                        pattern.items.remove(at: i)
                    }
                    h.tiles[target.way] = pattern.items.isEmpty ? "" : pattern.text
                }
            }
            .themeTint()
            .environment(app)
        }
    }

    private func item(_ hand: SetHand, _ target: PartTarget) -> HandPattern.Item? {
        guard let i = target.index, hand.tiles.indices.contains(target.way),
              let pattern = try? HandPattern(hand.tiles[target.way]), pattern.items.indices.contains(i) else { return nil }
        return pattern.items[i]
    }

    /// One way of making the hand: its parts drawn as tiles, the parts there are to add, an
    /// example of the whole hand, and its text for those who would sooner type.
    @ViewBuilder private func tiles(_ hand: SetHand, way: Int, text: String) -> some View {
        let empty = text.trimmingCharacters(in: .whitespaces).isEmpty
        let read: Result<HandPattern, HandPattern.Problem> = {
            if empty { return .success(HandPattern()) }
            do {
                let p = try HandPattern(text)
                _ = try p.size()
                return .success(p)
            } catch let p as HandPattern.Problem { return .failure(p) } catch { return .failure(HandPattern.Problem("The tiles cannot be read.")) }
        }()
        let pattern: HandPattern? = { if case .success(let p) = read { p } else { nil } }()
        let count = pattern.flatMap { $0.items.isEmpty ? 0 : try? $0.size() } ?? 0
        let tile: CGFloat = sizeClass == .compact ? 22 : 27
        Section {
            if let pattern {
                let said = pattern.partWords
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        // Tiles that no hand can hold are not a hand, however many they come to.
                        let one = SetHand(name: hand.name, tiles: [text])
                        let impossible = !pattern.items.isEmpty && one.cannotBeMade != nil
                        Text(impossible ? "\(count) tiles, which no hand can hold" : count == 14 || count == 17 ? "\(count) tiles: a whole hand" : count == 0 ? "No tiles yet" : "\(count) of 14 tiles")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(impossible || count > 14 && count != 17 ? Color.orange : count == 14 || count == 17 ? Color.green : Color.secondary)
                            .accessibilityIdentifier("tile-count-\(way)")
                        Spacer()
                    }
                    if pattern.items.isEmpty {
                        Text("Build the hand out of parts. Press a part below to add it, then say which tiles it may be.")
                            .font(.footnote).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    FlowRow(spacing: 8) {
                        ForEach(Array(pattern.items.enumerated()), id: \.offset) { index, item in
                            Button {
                                editing = PartTarget(way: way, index: index)
                            } label: {
                                PartBlock(item: item, width: tile)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Change…") { editing = PartTarget(way: way, index: index) }
                                Button("Move Earlier") { move(way, index, by: -1) }.disabled(index == 0)
                                Button("Move Later") { move(way, index, by: 1) }.disabled(index == pattern.items.count - 1)
                                Button("Take Out", role: .destructive) { move(way, index, by: 0) }
                            }
                            .accessibilityLabel(said.indices.contains(index) ? said[index] : PatternGlyphs.name(item))
                            .accessibilityHint("Press to change this part")
                            .accessibilityIdentifier("part-\(way)-\(index)")
                        }
                    }
                    if !pattern.items.isEmpty {
                        Text("Press a part to change it or take it out.").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Add a part").font(.footnote).foregroundStyle(.secondary)
                    FlowRow(spacing: 6) {
                        ForEach(PartStart.usual) { start in
                            Button {
                                editing = PartTarget(way: way, index: nil, start: start.draft)
                            } label: {
                                VStack(spacing: 3) {
                                    PartGlyphs(item: start.sample, width: 13)
                                    Text(start.title).font(.caption2)
                                }
                                .frame(minWidth: 40)
                            }
                            .buttonStyle(.bordered)
                            .accessibilityLabel("Add \(start.spoken)")
                            .accessibilityIdentifier("add-\(way)-\(start.id)")
                        }
                        Menu {
                            ForEach(PartStart.more) { start in
                                Button(start.spoken.prefix(1).uppercased() + start.spoken.dropFirst()) { editing = PartTarget(way: way, index: nil, start: start.draft) }
                            }
                        } label: {
                            Label("More", systemImage: "ellipsis.circle").font(.caption)
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        .accessibilityIdentifier("add-\(way)-more")
                    }
                }
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                if !pattern.items.isEmpty { limits(pattern, way: way, tile: tile) }
                if !pattern.items.isEmpty {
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
                        // An example with jokers in it is of a hand the tiles alone cannot make.
                        if let jokers = SetHand(name: hand.name, tiles: [text]).needsJokers {
                            Label(jokers, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("hand-needs-jokers")
                        }
                    }
                }
            }
            // The same hand as a line of text. It opens by itself when the text cannot be
            // read, since that is where it is put right.
            let unread: Bool = { if case .failure = read { true } else { false } }()
            DisclosureGroup(isExpanded: Binding(get: { unread || textShown.contains(way) },
                                                set: { on in if on { textShown.insert(way) } else { textShown.remove(way) } })) {
                TextField("Tiles as text", text: Binding(get: { text }, set: { new in change { $0.tiles[way] = new } }),
                          prompt: Text("pung 1 A, pair wind …"), axis: .vertical)
                    .labelsHidden()
                    .font(.system(.callout, design: .monospaced))
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                    .accessibilityIdentifier("tiles-text-\(way)")
                if case .failure(let problem) = read {
                    Text(problem.message).font(.footnote).foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } label: {
                Text("As text").font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("as-text-\(way)")
            }
            if hand.tiles.count > 1 {
                Button("Remove This Way", role: .destructive) { change { $0.tiles.remove(at: way) } }
            }
        } header: {
            Text(hand.tiles.count > 1 ? "Tiles, way \(way + 1)" : "Tiles")
        }
    }

    // MARK: Keeping the hand to some tiles

    /// What a suit is called where the hand is kept to some of its numbers.
    private static func scope(_ suit: HandPattern.SuitRef?) -> String {
        switch suit {
        case nil: "Every suit"
        case .named(let n)?: ["Characters", "Dots", "Bamboo"][min(max(n, 0), 2)]
        case .letter(let v)?: ["Suit A", "Suit B", "Suit C"][min(max(v, 0), 2)]
        }
    }

    private static func key(_ suit: HandPattern.SuitRef?) -> String {
        switch suit {
        case nil: "every"
        case .named(let n)?: ["characters", "dots", "bamboo"][min(max(n, 0), 2)]
        case .letter(let v)?: ["a", "b", "c"][min(max(v, 0), 2)]
        }
    }

    /// Changes one way of making the hand, as the hand language reads it.
    private func rewrite(_ way: Int, _ body: (inout HandPattern) -> Void) {
        change { h in
            guard h.tiles.indices.contains(way), var p = try? HandPattern(h.tiles[way]) else { return }
            body(&p)
            h.tiles[way] = p.items.isEmpty ? "" : p.text
        }
    }

    /// A row of the nine numbers to press on and off. All nine on is no limit at all.
    private func numberRow(_ title: String, id: String, suit: HandPattern.SuitRef?, allowed: Set<Int>, tile: CGFloat,
                           set: @escaping (Set<Int>) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote)
            FlowRow(spacing: 2) {
                ForEach(1...9, id: \.self) { n in
                    PickTile(glyph: PatternGlyphs.tile(.number(n), suit), width: tile, style: app.tileStyle, on: allowed.contains(n)) {
                        var next = allowed
                        if next.contains(n) { next.remove(n) } else { next.insert(n) }
                        // Something has to be left for the hand to be made of.
                        if !next.isEmpty { set(next) }
                    }
                    .accessibilityLabel("\(n)")
                    .accessibilityIdentifier("\(id)-\(n)")
                }
            }
            FlowRow(spacing: 6) {
                ForEach([("All", Set(1...9)), ("2 to 8", Set(2...8)), ("Odd", Set([1, 3, 5, 7, 9])), ("Even", Set([2, 4, 6, 8]))], id: \.0) { name, numbers in
                    Chip(title: name, selected: allowed == numbers) { set(numbers) }
                        .accessibilityIdentifier("\(id)-\(name.lowercased().replacingOccurrences(of: " ", with: "-"))")
                }
            }
        }
    }

    /// The limits on one way of making the hand, set by pressing: which numbers of a suit the
    /// hand may hold anywhere in it, and, where parts share a number or a suit of the
    /// player's choosing, which numbers and suits those may be.
    @ViewBuilder private func limits(_ pattern: HandPattern, way: Int, tile: CGFloat) -> some View {
        let used = pattern.lettersUsed
        let isPending = limiting?.way == way
        let pending: HandPattern.SuitRef? = isPending ? limiting.flatMap { $0.suit } : nil
        // The suits already kept to some numbers, and the one just chosen to be.
        let kept: [HandPattern.SuitRef?] = pattern.tileLimits.map(\.suit)
            + (isPending && !pattern.tileLimits.contains { $0.suit == pending } ? [pending] : [])
        let open: [HandPattern.SuitRef?] = ([nil, .named(0), .named(1), .named(2)] + used.suits.map { HandPattern.SuitRef.letter($0) })
            .filter { !kept.contains($0) }
        let limited = !pattern.tileLimits.isEmpty || !pattern.numberLimits.isEmpty || !pattern.suitLimits.isEmpty || isPending
        DisclosureGroup(isExpanded: Binding(get: { limited || limitsShown.contains(way) },
                                            set: { on in if on { limitsShown.insert(way) } else { limitsShown.remove(way) } })) {
          VStack(alignment: .leading, spacing: 10) {
            ForEach(used.numbers, id: \.self) { v in
                numberRow("\(["The shared number", "The second shared number", "The third shared number"][min(v, 2)]) may be",
                          id: "limit-\(way)-number-\(v)", suit: nil, allowed: Set(pattern.numberLimits[v] ?? Array(1...9)), tile: tile) { numbers in
                    rewrite(way) { $0.numberLimits[v] = numbers.count == 9 ? nil : numbers.sorted() }
                }
            }
            ForEach(used.suits, id: \.self) { v in
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(["Suit A", "Suit B", "Suit C"][min(v, 2)]) may be").font(.footnote)
                    FlowRow(spacing: 6) {
                        let allowed = Set(pattern.suitLimits[v] ?? [0, 1, 2])
                        ForEach(0..<3, id: \.self) { s in
                            Chip(title: ["Characters", "Dots", "Bamboo"][s], selected: allowed.contains(s),
                                 dot: TileGlyph.Tint(HandPattern.SuitRef.named(s)).color(app.tileStyle)) {
                                var next = allowed
                                if next.contains(s) { next.remove(s) } else { next.insert(s) }
                                guard !next.isEmpty else { return }
                                rewrite(way) { $0.suitLimits[v] = next.count == 3 ? nil : next.sorted() }
                            }
                            .accessibilityIdentifier("limit-\(way)-suit-\(v)-\(s)")
                        }
                    }
                }
            }
            ForEach(Array(kept.enumerated()), id: \.offset) { _, suit in
                let allowed = Set(pattern.tileLimits.first { $0.suit == suit }?.numbers ?? Array(1...9))
                numberRow("\(Self.scope(suit)): the hand may hold only", id: "limit-\(way)-\(Self.key(suit))", suit: suit, allowed: allowed, tile: tile) { numbers in
                    // Once it is written into the hand, or given up, it is no longer waiting.
                    if isPending, pending == suit { limiting = nil }
                    rewrite(way) { p in
                        p.tileLimits.removeAll { $0.suit == suit }
                        if numbers.count < 9 { p.tileLimits.append(HandPattern.TileLimit(suit: suit, numbers: numbers.sorted())) }
                    }
                }
            }
            if !open.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Keep a suit to some of its numbers").font(.footnote)
                    FlowRow(spacing: 6) {
                        ForEach(Array(open.enumerated()), id: \.offset) { _, suit in
                            Chip(title: Self.scope(suit), selected: false, dot: suit.map { TileGlyph.Tint($0).color(app.tileStyle) }) {
                                limiting = (way, suit)
                            }
                            .accessibilityIdentifier("limit-\(way)-add-\(Self.key(suit))")
                        }
                    }
                }
            }
            Text(kept.isEmpty && used.numbers.isEmpty && used.suits.isEmpty
                 ? "For a hand that may hold only some numbers of a suit wherever they fall: only the green Bamboos, say, or nothing above a 4."
                 : "Press a number or a suit to take it away or put it back. With all of them on there is no limit.")
                .font(.caption).foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Text(limited ? "Only some tiles: limited" : "Only some tiles").font(.footnote).foregroundStyle(.secondary)
                .accessibilityIdentifier("limits-\(way)")
        }
    }

    /// Moves a part of one way of making the hand one place earlier or later, or with no step
    /// takes it out.
    private func move(_ way: Int, _ index: Int, by step: Int) {
        change { h in
            guard h.tiles.indices.contains(way), var p = try? HandPattern(h.tiles[way]), p.items.indices.contains(index) else { return }
            if step == 0 {
                p.items.remove(at: index)
            } else if p.items.indices.contains(index + step) {
                p.items.swapAt(index, index + step)
            }
            h.tiles[way] = p.items.isEmpty ? "" : p.text
        }
    }
}

/// A part of a hand as a block: its tiles, and what it is called underneath.
struct PartBlock: View {
    var item: HandPattern.Item
    var width: CGFloat

    var body: some View {
        let block = PatternGlyphs.block(item)
        VStack(spacing: 3) {
            PartGlyphs(item: item, width: width)
            Text(PatternGlyphs.name(item) + (block.copies > 1 && block.different ? ", all different" : ""))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.12)))
        .contentShape(RoundedRectangle(cornerRadius: 8))
    }
}

/// What a new part starts as when it is added: one of the buttons under a hand.
struct PartStart: Identifiable {
    var id: String
    var title: String
    /// How it is said in a sentence: "a pung".
    var spoken: String
    var draft: PartDraft
    /// A part like it, for the picture on its button.
    var sample: HandPattern.Item

    private static func choice(_ id: String, _ title: String, _ spoken: String, _ shape: PartDraft.Shape, _ kind: HandPattern.Kind) -> PartStart {
        PartStart(id: id, title: title, spoken: spoken, draft: PartDraft(shape: shape, terms: TileChoice.anyNumbered.terms),
                  sample: .choice(count: 1, different: false, kind: kind, of: [.any]))
    }

    /// The parts most hands are made of.
    static let usual: [PartStart] = [
        choice("pung", "Pung", "a pung", .pung, .pung),
        choice("pair", "Pair", "a pair", .pair, .pair),
        PartStart(id: "chow", title: "Chow", spoken: "a chow", draft: PartDraft(shape: .chow, suit: .any), sample: .chow(count: 1, ranks: [], suits: [])),
        choice("kong", "Kong", "a kong", .kong, .kong),
        choice("single", "One tile", "one tile", .single, .single),
        PartStart(id: "nine", title: "1 to 9", spoken: "a run from 1 to 9 in one suit",
                  draft: PartDraft(shape: .listed, terms: [.suited((1...9).map(HandPattern.Rank.number), .letter(0))]),
                  sample: .tiles([.suited([.number(1), .number(2), .number(3)], .named(1))])),
        PartStart(id: "listed", title: "These tiles", spoken: "tiles you pick one by one",
                  draft: PartDraft(shape: .listed, terms: []), sample: .tiles([.wind(0), .wind(1), .dragon(0)])),
    ]

    /// The rarer ones, under More.
    static let more: [PartStart] = [
        choice("quint", "Five", "five of a tile", .quint, .quint),
        PartStart(id: "run", title: "Run", spoken: "numbers in a row, any that follow one another", draft: PartDraft(shape: .run, suit: .a), sample: .run(length: 4, suits: [])),
        PartStart(id: "mixedChow", title: "Mixed chow", spoken: "a mixed chow: three in a row, one from each suit", draft: PartDraft(shape: .mixedChow), sample: .mixedChow(count: 1)),
        PartStart(id: "knittedPair", title: "Knitted pair", spoken: "a knitted pair: one number in two suits", draft: PartDraft(shape: .knittedPair, suit: .any), sample: .knittedPair(count: 1, suits: [])),
        PartStart(id: "knittedTriple", title: "Knitted triple", spoken: "a knitted triple: one number in all three suits", draft: PartDraft(shape: .knittedTriple), sample: .knittedTriple(count: 1)),
        PartStart(id: "mixedRun", title: "Mixed run", spoken: "a mixed run: numbers in order across the suits", draft: PartDraft(shape: .mixedRun), sample: .mixedRun([1, 2, 3])),
    ]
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
            // A hand with no example is nearly always one that cannot be made: say why.
            if let why = hand.cannotBeMade {
                Label(why, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("hand-impossible")
            } else {
                Text("No example can be shown.").font(.footnote).foregroundStyle(.secondary)
            }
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
    private var wrongSize: Bool { size.map { $0 != rules.handSize + 1 } ?? false }
    /// The hand can be made only with jokers, and this is not the game that has them.
    private var lacksJokers: Bool { rules != .american && hand.needsJokers != nil }
    private var misfit: Bool { wrongSize || lacksJokers }

    var body: some View {
        let value = hand.value(for: rules)
        VStack(alignment: .leading, spacing: 6) {
            Toggle(rules.title, isOn: Binding(get: { value != nil }, set: { on in set(on ? HandValue(value: usual) : nil) }))
                .disabled(misfit && value == nil)
                .accessibilityIdentifier("worth-\(rules.rawValue)")
            if wrongSize {
                Text("\(rules.title) is played with \(rules.handSize + 1) tiles, and this hand has \(size ?? 0).")
                    .font(.footnote).foregroundStyle(.secondary)
            } else if lacksJokers {
                Text("This hand can be made only with jokers, which \(rules.title) does not have.")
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
            TextField(title, value: Binding(get: { value }, set: { change($0.map { min(max($0, 0), 1_000_000) }) }), format: .number, prompt: Text("none"))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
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

    /// A new part of one kind, before anything is chosen for it.
    init(shape: Shape, terms: [HandPattern.Term] = [], suit: SuitChoice = .a) {
        self.shape = shape
        self.terms = terms
        self.suit = suit
        if shape == .knittedPair { secondSuit = .any }
    }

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

extension SetHand {
    /// A hand just added, with nothing yet said about it: no name, no tiles, no worth, no note.
    var isUntouched: Bool {
        name.trimmingCharacters(in: .whitespaces).isEmpty && tiles.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty }
            && scores.isEmpty && note.isEmpty
    }
}
