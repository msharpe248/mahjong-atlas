import SwiftUI
import MahjongCore

// MARK: - New Game

/// The hand sets for a new game: which are added, in what order, and whether the game's own
/// hands are played. Shown as rows of the New Game form.
struct NewGameHands: View {
    @Environment(AppModel.self) private var app
    @Binding var pick: HandPick
    var rules: RuleSet

    /// The sets that have hands for these rules.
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
            Text("No hand set has hands for \(rules.title) yet.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        ForEach(Array(shown.enumerated()), id: \.element) { index, id in
            let set = available.first { $0.id == id }
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(set?.name ?? ownTitle)
                    Text(set.map { "\($0.count(for: rules)) hands" } ?? (pick.ownOn ? "Played" : "Left out"))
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
                    Text("\(set.count(for: rules)) hands").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle(set.name, isOn: Binding(get: { false }, set: { _ in
                    // A set just added goes to the top, where its names and scores are the ones used.
                    if !pick.order.contains(HandPick.own) { pick.order.append(HandPick.own) }
                    pick.order.insert(set.id, at: 0)
                }))
                .labelsHidden()
                .accessibilityIdentifier("hand-set-\(set.id)")
            }
        }
        NavigationLink("Hand Sets") { HandSetsView() }
            .accessibilityIdentifier("manage-hand-sets")
    }
}

// MARK: - The library

/// Every hand set: the ones the game comes with, and the player's own to make, paste in,
/// change and pass on.
struct HandSetsView: View {
    @Environment(AppModel.self) private var app
    @State private var pasting = false
    @State private var opened: String?

    var body: some View {
        let library = app.handSets
        Form {
            Section {
                ForEach(HandSet.builtIn) { set in
                    NavigationLink(value: set.id) { HandSetRow(set: set) }
                }
            } header: {
                Text("With the game")
            } footer: {
                Text("These cannot be changed. Copy one to make changes of your own.")
            }
            Section {
                if library.mine.isEmpty {
                    Text("None yet. Make a set, paste one in, or copy one of the game's.")
                        .foregroundStyle(.secondary)
                }
                ForEach(library.mine) { set in
                    NavigationLink(value: set.id) { HandSetRow(set: set) }
                }
                .onDelete { offsets in
                    for id in offsets.map({ library.mine[$0].id }) { library.remove(id) }
                }
                Button("New Set") { opened = library.new().id }
                    .accessibilityIdentifier("new-set")
                Button("Paste a Set") { pasting = true }
                    .accessibilityIdentifier("paste-set")
            } header: {
                Text("My sets")
            } footer: {
                Text("A hand set adds hands to a game: choose it in New Game. Sets are kept on this device. To pass one on, open it and share its text; to take one in, paste the text here.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Hand Sets")
        .navigationDestination(for: String.self) { HandSetDetailView(id: $0) }
        .navigationDestination(item: $opened) { HandSetDetailView(id: $0) }
        .sheet(isPresented: $pasting) {
            PasteSetView { opened = $0 }
                .environment(app)
        }
        .onAppear {
            // A launch option can open the screen on a set.
            if let id = app.demoOpenSet {
                app.demoOpenSet = nil
                opened = id
            }
        }
    }
}

private struct HandSetRow: View {
    var set: HandSet

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(set.name)
            let games = set.rules.map(\.title).joined(separator: ", ")
            Text("\(set.hands.count) hand\(set.hands.count == 1 ? "" : "s")" + (games.isEmpty ? "" : " · \(games)"))
                .font(.footnote).foregroundStyle(.secondary)
        }
    }
}

/// Text pasted or typed in, to be read as a hand set.
private struct PasteSetView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var problem: String?
    var added: (String) -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                Text("Paste the text of a hand set here. It starts with “Mahjong Atlas hand set”.")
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
            .navigationTitle("Paste a Set")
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
                            problem = "This could not be read as a hand set."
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

// MARK: - One set

/// One hand set: its hands, with their tiles and what each is worth. One of the player's own
/// can be changed here; one of the game's can be read, shared and copied.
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
            Text("This set is no longer here.").foregroundStyle(.secondary)
        }
    }

    private func change(_ set: HandSet, _ body: (inout HandSet) -> Void) {
        var changed = set
        body(&changed)
        app.handSets.save(changed)
    }

    @ViewBuilder private func content(_ set: HandSet) -> some View {
        let mine = !set.isBuiltIn
        Form {
            Section {
                if mine {
                    TextField("Name", text: Binding(get: { set.name }, set: { name in change(set) { $0.name = name } }))
                        .accessibilityIdentifier("set-name")
                    TextField("About this set", text: Binding(get: { set.about }, set: { about in change(set) { $0.about = about } }), axis: .vertical)
                } else {
                    Text(set.about).font(.subheadline)
                }
            }
            Section {
                ForEach(set.hands) { hand in
                    if mine {
                        NavigationLink(value: hand.id) { SetHandRow(hand: hand) }
                    } else {
                        SetHandRow(hand: hand)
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
                Text("\(set.hands.count) hand\(set.hands.count == 1 ? "" : "s")")
            } footer: {
                if mine && set.hands.count > 1 {
                    Text("The order here is the order on the sheet. It also settles which of two hands in this set a finished hand is counted as, when both are worth the same.")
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
                Button {
                    let made = app.handSets.copy(set)
                    opened = nil
                    copiedTo = made.id
                } label: {
                    Label(mine ? "Duplicate" : "Copy to My Sets", systemImage: "plus.square.on.square")
                }
                .accessibilityIdentifier("copy-set")
                if mine {
                    Button(role: .destructive) { deleting = true } label: { Label("Delete This Set", systemImage: "trash") }
                }
            } footer: {
                Text("The text holds the whole set. Anyone with Mahjong Atlas can paste it into Hand Sets.")
            }
        }
        .formStyle(.grouped)
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle(set.name)
        .navigationDestination(for: UUID.self) { HandEditorView(setID: id, handID: $0) }
        .navigationDestination(item: $opened) { HandEditorView(setID: id, handID: $0) }
        .navigationDestination(item: $copiedTo) { HandSetDetailView(id: $0) }
        .onAppear {
            if let n = app.demoOpenHand, set.hands.indices.contains(n), mine {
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

private struct SetHandRow: View {
    var hand: SetHand

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(hand.name.isEmpty ? "Unnamed hand" : hand.name).font(.body.weight(.medium))
                Spacer()
                Text(worth).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
            }
            if let problem = hand.problem {
                Label(problem, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(.orange)
            } else {
                Text(hand.note.isEmpty ? hand.words : hand.note).font(.footnote).foregroundStyle(.secondary)
                Text(hand.play.title + (hand.fromTheWall ? " · the last tile from the wall" : ""))
                    .font(.caption).foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 1)
    }

    /// What the hand is worth in each game it is for, briefly.
    private var worth: String {
        let scored = RuleSet.allCases.compactMap { r in hand.value(for: r).map { (r, $0) } }
        if scored.isEmpty { return "In no game yet" }
        let values = Set(scored.map(\.1.value))
        if values.count == 1, let v = values.first, scored.count > 1 { return "\(v) in \(scored.count) games" }
        return scored.map { "\($0.0.title) \($0.1.value)" }.joined(separator: "\n")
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
