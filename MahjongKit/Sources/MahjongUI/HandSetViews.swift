import SwiftUI
import MahjongCore

// MARK: - New Game

/// The hand lists for a new game: which are added, in what order, and whether the game's own
/// hands are played. Shown as rows of the New Game form.
struct NewGameHands: View {
    @Environment(AppModel.self) private var app
    @Binding var pick: HandPick
    var rules: RuleSet

    /// The lists that have hands for these rules.
    private var available: [HandSet] { app.handSets.all.filter { $0.count(for: rules) > 0 } }

    /// The rows switched on, highest first. The game's own hands are a row only where they
    /// can be ordered against the others or left out.
    private var chosen: [String] {
        let sets = pick.order.filter { id in available.contains { $0.id == id } }
        // With no set switched on there is nothing to order the game's own hands against.
        guard !sets.isEmpty, rules.playsFromASheet else { return sets }
        return pick.order.filter { id in id == HandPick.own || sets.contains(id) }
    }

    private var ownTitle: String {
        switch rules {
        case .australian: "The sheet's own hands"
        case .american: "The card's own lines"
        default: "The game's own hands"
        }
    }

    private func move(_ id: String, by step: Int) {
        let shown = chosen
        guard let from = shown.firstIndex(of: id), shown.indices.contains(from + step) else { return }
        let other = shown[from + step]
        guard let a = pick.order.firstIndex(of: id), let b = pick.order.firstIndex(of: other) else { return }
        pick.order.swapAt(a, b)
    }

    var body: some View {
        let shown = chosen
        let off = available.filter { !pick.order.contains($0.id) }
        if available.isEmpty {
            Text("No hand list has hands for \(rules.title) yet.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        ForEach(Array(shown.enumerated()), id: \.element) { index, id in
            let set = available.first { $0.id == id }
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(set?.name ?? ownTitle)
                    Text(set.map { $0.handsSaid(for: rules) } ?? (pick.ownOn ? "Played" : "Left out"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                if shown.count > 1 {
                    Button { move(id, by: -1) } label: { Image(systemName: "chevron.up") }
                        .disabled(index == 0)
                        .accessibilityLabel("Move \(set?.name ?? ownTitle) up")
                    Button { move(id, by: 1) } label: { Image(systemName: "chevron.down") }
                        .disabled(index == shown.count - 1)
                        .accessibilityLabel("Move \(set?.name ?? ownTitle) down")
                }
                if let set {
                    Toggle(set.name, isOn: Binding(get: { true }, set: { _ in pick.order.removeAll { $0 == id } }))
                        .labelsHidden()
                        .accessibilityIdentifier("hand-set-\(set.id)")
                } else {
                    Toggle(ownTitle, isOn: $pick.ownOn)
                        .labelsHidden()
                        .accessibilityIdentifier("hand-set-own")
                }
            }
            .buttonStyle(.borderless)
        }
        ForEach(off) { set in
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(set.name)
                    Text(set.handsSaid(for: rules)).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle(set.name, isOn: Binding(get: { false }, set: { _ in
                    // A list just added goes to the top, where its names and scores are the ones used.
                    if !pick.order.contains(HandPick.own) { pick.order.append(HandPick.own) }
                    pick.order.insert(set.id, at: 0)
                }))
                .labelsHidden()
                .accessibilityIdentifier("hand-set-\(set.id)")
            }
        }
        NavigationLink("Hand Lists") { HandSetsView() }
            .accessibilityIdentifier("manage-hand-sets")
    }
}

extension HandSet {
    /// How many hands the list brings to a game, and of how many where some are switched off.
    func handsSaid(for rules: RuleSet) -> String { HandSet.said(count(for: rules), of: whole(for: rules)) }

    /// How many hands the list has, and how many are on where some are not.
    var handsSaid: String { HandSet.said(countOn, of: hands.count) }

    private static func said(_ on: Int, of all: Int) -> String {
        on == all ? "\(all) hand\(all == 1 ? "" : "s")" : "\(on) of \(all) hands on"
    }
}

// MARK: - The library

/// Every hand list: the ones the game comes with, the hands two of the games are played from,
/// and the player's own to make, paste in, change and pass on.
struct HandSetsView: View {
    @Environment(AppModel.self) private var app
    @State private var pasting = false
    @State private var opened: String?

    var body: some View {
        let library = app.handSets
        Form {
            Section {
                ForEach(HandSet.builtIn) { set in
                    RowLink { opened = set.id } label: { HandSetRow(set: set) }
                }
            } header: {
                Text("With the game")
            } footer: {
                Text("These can be added to a game in New Game. They cannot be changed: copy one to make changes of your own.")
            }
            Section {
                ForEach(HandSet.gamesOwn) { set in
                    RowLink { opened = set.id } label: { HandSetRow(set: set) }
                }
            } header: {
                Text("The games' own hands")
            } footer: {
                Text("What the Australian and American games are played from, to read and to copy. Change a copy as you like; then in New Game switch it on and switch the game's own hands off.")
            }
            Section {
                if library.mine.isEmpty {
                    Text("None yet. Make a list, paste one in, or copy one of the game's.")
                        .foregroundStyle(.secondary)
                }
                ForEach(library.mine) { set in
                    RowLink { opened = set.id } label: { HandSetRow(set: set) }
                }
                .onDelete { offsets in
                    for id in offsets.map({ library.mine[$0].id }) { library.remove(id) }
                }
                Button("New List") { opened = library.new().id }
                    .accessibilityIdentifier("new-set")
                Button("Paste a List") { pasting = true }
                    .accessibilityIdentifier("paste-set")
            } header: {
                Text("My lists")
            } footer: {
                Text("A hand list adds hands to a game: choose it in New Game. Lists are kept on this device. To pass one on, open it and share its text; to take one in, paste the text here.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Hand Lists")
        // Every screen below this one is opened the same way, by naming it here. A row that
        // pushed a value of its own would be put beneath a screen opened like this, not on it.
        .navigationDestination(item: $opened) { HandSetDetailView(id: $0) }
        .sheet(isPresented: $pasting) {
            PasteSetView { opened = $0 }
                .themeTint()
                .environment(app)
        }
        .onAppear {
            // A launch option can open the screen on a list.
            if let id = app.demoOpenSet {
                app.demoOpenSet = nil
                opened = id
            }
        }
    }
}

/// A row that opens another screen when pressed, with the arrow such a row has.
private struct RowLink<Label: View>: View {
    var action: () -> Void
    @ViewBuilder var label: Label

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                label
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct HandSetRow: View {
    var set: HandSet

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(set.name)
            let games = set.rules.map(\.title).joined(separator: ", ")
            Text(set.handsSaid + (games.isEmpty ? "" : " · \(games)"))
                .font(.footnote).foregroundStyle(.secondary)
        }
    }
}

/// Text pasted or typed in, to be read as a hand list.
private struct PasteSetView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var problem: String?
    var added: (String) -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                Text("Paste the text of a hand list here. It starts with “Mahjong Atlas hand list”.")
                    .font(.footnote).foregroundStyle(.secondary)
                TextEditor(text: $text)
                    .font(.system(.footnote, design: .monospaced))
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                    .frame(minHeight: 200)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(.quaternary))
                    .accessibilityIdentifier("paste-text")
                if let problem {
                    Text(problem).font(.footnote).foregroundStyle(.red)
                        .accessibilityIdentifier("paste-problem")
                }
                HStack {
                    PasteButton(payloadType: String.self) { strings in
                        if let first = strings.first { text = first; problem = nil }
                    }
                    Spacer()
                }
            }
            .padding()
            .navigationTitle("Paste a List")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        do {
                            let set = try app.handSets.add(text: text)
                            dismiss()
                            added(set.id)
                        } catch let p as HandSet.TextProblem {
                            problem = p.description
                        } catch {
                            problem = "This could not be read as a hand list."
                        }
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("paste-add")
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 420)
        #endif
    }
}

// MARK: - One list

/// One hand list: its hands, each with an example in tiles and what it is worth. One of the
/// player's own can be changed here; one of the game's can be read, shared and copied.
struct HandSetDetailView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    var id: String
    @State private var opened: UUID?
    @State private var deleting = false
    @State private var copied = false

    var body: some View {
        if let set = app.handSets.set(id) {
            content(set)
        } else {
            Text("This list is no longer here.").foregroundStyle(.secondary)
        }
    }

    private func change(_ set: HandSet, _ body: (inout HandSet) -> Void) {
        var changed = set
        body(&changed)
        app.handSets.save(changed)
    }

    /// What the list suggests a hand be worth before it may go out, for each of the games
    /// that take such a minimum and that the list has hands for.
    @ViewBuilder private func minimums(_ set: HandSet, mine: Bool) -> some View {
        let takers = RuleSet.allCases.filter { $0.takesTableMinimum && set.whole(for: $0) > 0 && (mine || set.minimum(for: $0) != nil) }
        if !takers.isEmpty {
            Section {
                ForEach(takers) { rules in
                    if mine {
                        LabeledContent(rules.title) {
                            TextField("Suggested minimum, \(rules.title)", text: Binding(get: { set.minimum(for: rules).map(String.init) ?? "" },
                                                                                             set: { text in change(set) { $0.setMinimum(Int(text.filter(\.isNumber).prefix(6)), for: rules) } }),
                                      prompt: Text("None"))
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 110)
                                #if os(iOS)
                                .keyboardType(.numberPad)
                                #endif
                                .accessibilityIdentifier("set-minimum-\(rules.rawValue)")
                        }
                    } else if let least = set.minimum(for: rules) {
                        LabeledContent(rules.title, value: "\(least.formatted()) points")
                            .accessibilityIdentifier("set-minimum-\(rules.rawValue)")
                    }
                }
            } header: {
                Text("Suggested minimum")
            } footer: {
                Text(mine
                     ? "What a hand should be worth before it may go out, for a table that wants to be rid of cheap hands: the amount for going out, not for fishing. New Game marks it among its choices, and whoever deals decides. Leave it empty to suggest none."
                     : "What this list suggests a hand be worth before it may go out. New Game marks the amount among its choices; it is not set for you.")
            }
        }
    }

    /// Makes a copy of the list and opens it.
    private func copyButton(_ set: HandSet, mine: Bool) -> some View {
        Button {
            let made = app.handSets.copy(set)
            opened = nil
            copiedTo = made.id
        } label: {
            Label(mine ? "Duplicate This List" : "Copy to My Lists", systemImage: "plus.square.on.square")
        }
        .accessibilityIdentifier("copy-set")
    }

    /// Switches one hand of the list off, or on again.
    private func switchButton(_ hand: SetHand, in set: HandSet) -> some View {
        Button(hand.isOn ? "Switch Off" : "Switch On") {
            change(set) { list in
                guard let at = list.hands.firstIndex(where: { $0.id == hand.id }) else { return }
                list.hands[at].isOn = !hand.isOn
            }
        }
        .accessibilityIdentifier("switch-hand")
    }

    @ViewBuilder private func content(_ set: HandSet) -> some View {
        let mine = !set.isBuiltIn
        Form {
            Section {
                if mine {
                    ListStanding(title: "Your list, to change as you like", icon: "pencil.circle.fill",
                                 text: "Type over its name here. Press a hand to change its name, its tiles or what it scores, or to switch it off. Changes are kept as you make them.")
                        .accessibilityIdentifier("list-is-mine")
                    LabeledField("Name") {
                        TextField("Name", text: Binding(get: { set.name }, set: { name in change(set) { $0.name = name } }))
                            .accessibilityIdentifier("set-name")
                    }
                    LabeledField("About this list") {
                        TextField("About this list", text: Binding(get: { set.about }, set: { about in change(set) { $0.about = about } }),
                                  prompt: Text("Whose hands they are, or what they are for"), axis: .vertical)
                            .accessibilityIdentifier("set-about")
                    }
                } else {
                    Text(set.about).font(.subheadline)
                    ListStanding(title: "This list comes with the game", icon: "lock.fill",
                                 text: "It is here to read and cannot be changed. A copy in My Lists is yours: rename it, change its hands and scores, or switch hands off.")
                        .accessibilityIdentifier("list-is-the-games")
                    copyButton(set, mine: false)
                }
            }
            minimums(set, mine: mine)
            Section {
                if mine && set.hands.count > 1 {
                    HStack {
                        Text("Switch every hand").foregroundStyle(.secondary)
                        Spacer()
                        Button("On") { change(set) { $0.switchAll(on: true) } }
                            .disabled(set.countOn == set.hands.count)
                            .accessibilityLabel("Switch every hand on")
                            .accessibilityIdentifier("all-hands-on")
                        Button("Off") { change(set) { $0.switchAll(on: false) } }
                            .disabled(set.countOn == 0)
                            .accessibilityLabel("Switch every hand off")
                            .accessibilityIdentifier("all-hands-off")
                    }
                    .buttonStyle(.bordered)
                }
                if mine && !set.hands.isEmpty && set.countOn == 0 {
                    Label("Every hand is off, so New Game does not offer this list.", systemImage: "exclamationmark.triangle")
                        .font(.footnote).foregroundStyle(.orange)
                        .accessibilityIdentifier("no-hands-on")
                }
                ForEach(set.hands) { hand in
                    RowLink { opened = hand.id } label: { SetHandRow(hand: hand) }
                        .accessibilityIdentifier("list-hand-\(hand.name)")
                        // The hand's own screen has the switch. These are the short way to it,
                        // for going down the list switching several.
                        // Not on a Mac: there a row with swipe actions, under a hand that has been
                        // opened, has SwiftUI lay the window out again without end.
                        #if os(iOS)
                        .swipeActions(edge: .leading) {
                            if mine { switchButton(hand, in: set).tint(hand.isOn ? .orange : .green) }
                        }
                        // With actions of its own a row no longer gets Delete from onDelete.
                        .swipeActions(edge: .trailing) {
                            if mine {
                                Button("Delete", role: .destructive) { change(set) { $0.hands.removeAll { $0.id == hand.id } } }
                            }
                        }
                        #endif
                        .contextMenu {
                            if mine {
                                switchButton(hand, in: set)
                                let at = set.hands.firstIndex { $0.id == hand.id } ?? 0
                                Button("Move Up") { change(set) { $0.hands.swapAt(at, at - 1) } }.disabled(at == 0)
                                Button("Move Down") { change(set) { $0.hands.swapAt(at, at + 1) } }.disabled(at >= set.hands.count - 1)
                                Button("Duplicate") {
                                    var made: UUID?
                                    change(set) { made = $0.duplicate(hand.id) }
                                    if let made { opened = made }
                                }
                                Button("Delete Hand", role: .destructive) { change(set) { $0.hands.removeAll { $0.id == hand.id } } }
                            }
                        }
                }
                .onDelete(perform: mine ? { offsets in change(set) { $0.hands.remove(atOffsets: offsets) } } : nil)
                .onMove(perform: mine ? { from, to in change(set) { $0.hands.move(fromOffsets: from, toOffset: to) } } : nil)
                if mine {
                    Button("Add a Hand") {
                        let hand = SetHand(name: "", tiles: [""])
                        change(set) { $0.hands.append(hand) }
                        opened = hand.id
                    }
                    .accessibilityIdentifier("add-hand")
                }
            } header: {
                Text(set.handsSaid)
                    .accessibilityIdentifier("hands-said")
            } footer: {
                if mine && set.hands.count > 1 {
                    Text("Each hand is shown with an example in tiles: one of the hands that would make it. Open a hand to change it, switch it off, duplicate it or delete it. A hand switched off is left out of new games and kept in the list, to be switched on again. Press and hold a hand, or right-click it on a Mac, to switch it, move it, duplicate it or delete it from here; on iPhone and iPad, swiping it to the right switches it too. The order here is the order on the sheet. It also settles which of two hands in this list a finished hand is counted as, when both are worth the same.")
                } else if !set.hands.isEmpty {
                    Text("Each hand is shown with an example in tiles: one of the hands that would make it. Press a hand for more examples and its parts.")
                }
            }
            Section {
                ShareLink(item: set.text, subject: Text(set.name)) { Label("Share as Text", systemImage: "square.and.arrow.up") }
                Button {
                    Clipboard.copy(set.text)
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy as Text", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .accessibilityIdentifier("copy-set-text")
                if mine {
                    copyButton(set, mine: true)
                    Button(role: .destructive) { deleting = true } label: { Label("Delete This List", systemImage: "trash") }
                }
            } footer: {
                Text("The text holds the whole list. Anyone with Mahjong Atlas can paste it into Hand Lists.")
            }
        }
        .formStyle(.grouped)
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle(set.name)
        #if os(iOS)
        // The large title has no room for the end of a long name, which is all that tells a
        // copy from the list it was made from.
        .navigationBarTitleDisplayMode(mine ? .inline : .automatic)
        #endif
        .navigationDestination(item: $opened) { HandEditorView(setID: id, opened: $0) }
        .navigationDestination(item: $copiedTo) { HandSetDetailView(id: $0) }
        .onAppear {
            if let n = app.demoOpenHand, set.hands.indices.contains(n) {
                app.demoOpenHand = nil
                opened = set.hands[n].id
            }
        }
        .confirmationDialog("Delete “\(set.name)”?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                app.handSets.remove(id)
                dismiss()
            }
        } message: {
            Text("Its \(set.hands.count) hand\(set.hands.count == 1 ? "" : "s") will be gone. A game already started with it keeps them.")
        }
    }

    @State private var copiedTo: String?
}

/// Whether a list can be changed, said at the head of it.
private struct ListStanding: View {
    var title: String
    var icon: String
    var text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon).foregroundStyle(.tint).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(text).font(.footnote).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A field to type in, in a box of its own under what it is called, so that text already in
/// it is plainly text that can be changed.
struct LabeledField<Field: View>: View {
    var title: String
    @ViewBuilder var field: Field

    init(_ title: String, @ViewBuilder field: () -> Field) {
        self.title = title
        self.field = field()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote).foregroundStyle(.secondary).accessibilityHidden(true)
            field
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
        }
    }
}

private struct SetHandRow: View {
    var hand: SetHand

    /// How many of the ways of making the hand are shown in tiles.
    private static let mostShown = 3

    /// How faint a hand that is switched off is drawn. Its Off mark is not.
    private var strength: Double { hand.isOn ? 1 : 0.4 }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(hand.name.isEmpty ? "Unnamed hand" : hand.name).font(.body.weight(.medium)).opacity(strength)
                if !hand.isOn {
                    Text("Off").font(.caption.weight(.semibold))
                        .padding(.horizontal, 7).padding(.vertical, 1)
                        .background(.quaternary, in: Capsule())
                        .fixedSize()
                }
                Spacer()
                Text(worth).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.trailing).opacity(strength)
            }
            details.opacity(strength)
        }
        .padding(.vertical, 2)
    }

    /// The hand in tiles and in words, under its name.
    private var details: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let problem = hand.problem {
                Label(problem, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(.orange)
            } else {
                // One example for each way of making the hand.
                ForEach(Array(hand.tiles.prefix(SetHandRow.mostShown).enumerated()), id: \.offset) { way, text in
                    if way > 0 { Text("or").font(.caption).foregroundStyle(.tertiary) }
                    HandExample(hand: SetHand(name: hand.name, tiles: [text]), seed: 1, widest: 26)
                }
                if hand.tiles.count > SetHandRow.mostShown {
                    let more = hand.tiles.count - SetHandRow.mostShown
                    Text("and \(more) more way\(more == 1 ? "" : "s")").font(.caption).foregroundStyle(.tertiary)
                }
                Text(hand.note.isEmpty ? hand.words : hand.note).font(.footnote).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(hand.play.title + (hand.fromTheWall ? " · the last tile from the wall" : ""))
                    .font(.caption).foregroundStyle(.tertiary)
            }
        }
    }

    /// What the hand is worth in each game it is for, briefly.
    private var worth: String {
        let scored = RuleSet.allCases.compactMap { r in hand.value(for: r).map { (r, $0) } }
        if scored.isEmpty { return "In no game yet" }
        func amount(_ rules: RuleSet, _ value: HandValue) -> String {
            rules == .australian && value.value == 0 ? "no value of its own" : "\(value.value)"
        }
        let values = Set(scored.map(\.1.value))
        if values.count == 1, let v = values.first, scored.count > 1 { return "\(v) in \(scored.count) games" }
        if scored.count == 1, scored[0].0 == .australian, scored[0].1.value == 0 { return "No value of its own" }
        return scored.map { "\($0.0.title) \(amount($0.0, $0.1))" }.joined(separator: "\n")
    }
}

enum Clipboard {
    static func copy(_ text: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #else
        UIPasteboard.general.string = text
        #endif
    }
}
