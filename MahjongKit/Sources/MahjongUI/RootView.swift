import SwiftUI
import MahjongCore

/// The top of the app: the home screen, or the table when a match is in progress.
public struct RootView: View {
    @Environment(AppModel.self) private var app

    @Environment(\.horizontalSizeClass) private var sizeClass
    /// How much room the window has, which decides how large a sheet may grow.
    @State private var room = CGSize.zero

    public init() {}

    public var body: some View {
        @Bindable var app = app
        ZStack {
            if let session = app.session {
                GameView(session: session)
                    .id(ObjectIdentifier(session))
                    .transition(.opacity)
            } else {
                HomeView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: app.session == nil)
        .themeTint()
        .onGeometryChange(for: CGSize.self) { $0.size } action: { room = $0 }
        .sheet(item: $app.sheet) { sheet in
            // On an iPhone a sheet already takes the whole width, so there is nothing to grow.
            SheetContainer(cancels: sheet == .newGame, room: sizeClass == .compact ? .zero : room) {
                switch sheet {
                case .newGame: NewGameView()
                case .help: HelpView()
                case .reference: ReferenceView(rules: app.session?.config.rules ?? app.settings.config.rules)
                case .tiles: TileGuideView()
                case .hands: HandsView()
                case .breakdown: LatestBreakdown()
                case .statistics: StatisticsView()
                case .settings: SettingsView()
                case .handSets: HandSetsView()
                }
            }
            .themeTint()
            .environment(app)
        }
    }
}

/// Wraps sheet content in a navigation stack with a Done button, sized sensibly on the Mac,
/// and on the Mac and the iPad given more room when a page asks for it.
private struct SheetContainer<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var app
    var cancels = false
    var room = CGSize.zero
    @ViewBuilder var content: Content

    var body: some View {
        NavigationStack {
            content
                .toolbar {
                    ToolbarItem(placement: cancels ? .cancellationAction : .confirmationAction) {
                        Button(cancels ? "Cancel" : "Done") { dismiss() }
                    }
                }
        }
        #if os(macOS)
        .frame(minWidth: roomy?.width ?? 560, idealWidth: roomy?.width ?? 640, maxWidth: roomy?.width,
               minHeight: roomy?.height ?? 520, idealHeight: roomy?.height ?? 640, maxHeight: roomy?.height)
        #else
        .modifier(SheetSized(size: roomy, usual: SheetRoom.here.usual(in: room)))
        #endif
    }

    /// The size for a page that has asked for room, or nil for the usual size.
    private var roomy: CGSize? {
        guard let wish = app.sheetWish, let most = SheetRoom.most(in: room) else { return nil }
        return SheetRoom.here.size(for: wish, most: most)
    }
}

#if !os(macOS)
/// On an iPad, gives a sheet the size a page has asked for. A sheet there keeps the size it
/// opened with unless it is told to fit its contents, so it is told that, and its contents
/// are given the usual size of a sheet until a page asks for more. Before iPadOS 18 a sheet's
/// size cannot be chosen, and on an iPhone a sheet is as wide as the screen, so there this
/// changes nothing.
private struct SheetSized: ViewModifier {
    var size: CGSize?
    var usual: CGSize?

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content
                .frame(minWidth: size?.width, idealWidth: size?.width ?? usual?.width, maxWidth: size?.width,
                       minHeight: size?.height, idealHeight: size?.height ?? usual?.height, maxHeight: size?.height)
                .presentationSizing(.form.fitted(horizontal: true, vertical: true))
        } else {
            content
        }
    }
}
#endif

/// How large a sheet on the Mac or an iPad may grow for a page that asks for room.
struct SheetRoom: Equatable {
    /// The usual size of a sheet.
    var width: CGFloat
    var height: CGFloat
    /// All four players of a hand being gone over fit one above the other in about this height.
    var stacked: CGFloat
    /// The widest a sheet showing the players two by two need be.
    var widest: CGFloat

    static let mac = SheetRoom(width: 560, height: 640, stacked: 860, widest: 1080)
    /// A sheet of the usual width on an iPad shows smaller tiles than the Mac's, so the four
    /// players need less height one above the other. The sheet itself comes out 20 points
    /// taller than its contents are asked to be, which makes the 660 a sheet there usually is.
    static let pad = SheetRoom(width: 580, height: 640, stacked: 760, widest: 1080)

    static var here: SheetRoom {
        #if os(macOS)
        mac
        #else
        pad
        #endif
    }

    /// No sheet is made shorter than this.
    static let least: CGFloat = 520

    /// The largest sheet that stays inside the window. Nil until the window has been measured,
    /// and where sheets cannot be resized.
    static func most(in room: CGSize) -> CGSize? {
        guard room.width > 100, room.height > 100 else { return nil }
        return CGSize(width: max(room.width - 40, 560), height: max(room.height - 40, least))
    }

    /// The usual size, as far as the window allows.
    func usual(in room: CGSize) -> CGSize? {
        guard let most = SheetRoom.most(in: room) else { return nil }
        return CGSize(width: min(width, most.width), height: min(height, most.height))
    }

    /// One column of players if the window is tall enough to show all four, else two columns
    /// if it is wide enough, else the usual width, scrolling.
    func width(most: CGSize) -> CGFloat {
        if most.height >= stacked || most.width < ReviewView.sideBySide { return min(width, most.width) }
        return min(most.width, widest)
    }

    /// The sheet goes to its new width first, at the usual height. What the page then says
    /// it needs at that width is what it gets, as far as the window allows.
    func size(for wish: SheetWish, most: CGSize) -> CGSize {
        let width = width(most: most)
        let wanted = abs(wish.width - width) < 1 ? wish.height : height
        return CGSize(width: width, height: min(max(wanted, SheetRoom.least), most.height))
    }
}

/// The breakdown of the hand that has just finished, opened from the result card.
private struct LatestBreakdown: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if let session = app.session, let record = session.match.history.last {
            BreakdownView(record: record, rules: session.rules, seats: Seats(names: session.match.config.names, seat: session.seat))
        } else {
            HandsView()
        }
    }
}

// MARK: - Home

struct HomeView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let theme = app.theme
        ZStack {
            FeltBackground(theme: theme)
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 10) {
                        TileRow("ESWN CFP", width: 34, style: app.tileStyle)
                            .shadow(color: .black.opacity(0.3), radius: 4, y: 3)
                        Text(AppInfo.name)
                            .font(.system(size: 54, weight: .heavy, design: .rounded))
                            .foregroundStyle(theme.text.color)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text("The four-player game, \(RuleSet.allCases.count) ways")
                            .font(.headline)
                            .foregroundStyle(theme.secondaryText.color)
                    }
                    .padding(.top, 36)

                    VStack(spacing: 10) {
                        if app.hasSavedMatch {
                            HomeButton(title: "Continue Match", subtitle: "Pick up where you left off", icon: "play.fill", prominent: true) {
                                app.resumeMatch()
                            }
                        }
                        HomeButton(title: "New Game", subtitle: "Choose the rules and your opponents", icon: "plus", prominent: !app.hasSavedMatch) {
                            app.sheet = .newGame
                        }
                        HomeButton(title: "Winning Hands", subtitle: "Every scoring pattern and the American card", icon: "list.star") {
                            app.sheet = .reference
                        }
                        HomeButton(title: "Hand Lists", subtitle: "Add hands to a game, or make your own", icon: "square.stack.3d.up.fill") {
                            app.sheet = .handSets
                        }
                        HomeButton(title: "Tile Guide", subtitle: "What every tile is called", icon: "character.book.closed.fill") {
                            app.sheet = .tiles
                        }
                        HomeButton(title: "How to Play", subtitle: "Rules, scoring and controls", icon: "book.fill") {
                            app.sheet = .help
                        }
                        HomeButton(title: "Statistics", subtitle: "Your results and your best hands", icon: "chart.bar.fill") {
                            app.sheet = .statistics
                        }
                        HomeButton(title: "Settings", subtitle: "Themes, tile sets and play options", icon: "gearshape.fill") {
                            app.sheet = .settings
                        }
                    }
                    .frame(maxWidth: 420)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 30)
                .frame(maxWidth: .infinity)
            }
        }
        .environment(\.look, TableLook(theme: theme, tiles: app.tileStyle))
    }
}

private struct HomeButton: View {
    @Environment(\.look) private var look
    var title: String
    var subtitle: String
    var icon: String
    var prominent = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 18, weight: .bold))
                    Text(subtitle).font(.system(size: 13)).opacity(0.8)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).opacity(0.6)
            }
            .foregroundStyle(prominent ? look.theme.onAccent.color : look.theme.text.color)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(prominent ? look.theme.accent.color : look.theme.panel.color, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - New game

struct NewGameView: View {
    @Environment(AppModel.self) private var app
    @State private var config = MatchConfig(rules: .chinese)
    @State private var loaded = false
    /// The rules the screen opened on, where they are not the ones it was made with: putting
    /// them in place is not the player choosing other rules.
    @State private var openedOn: RuleSet?
    /// The hand lists chosen for the rules showing. Each set of rules remembers its own.
    @State private var pick = HandPick()
    /// The amounts on offer as a minimum to go out, worked out when the rules or the lists change.
    @State private var minimumOffer: MatchConfig.MinimumOffer?

    /// The match as it would be dealt: the choices showing, with the hand lists picked.
    private var asChosen: MatchConfig {
        var dealt = config
        dealt.addedHands = pick.choice(from: app.handSets.all, rules: config.rules)
        if config.rules != .australian { dealt.plainHandValue = nil }
        return dealt
    }

    /// Everything the amounts on offer depend on.
    private struct MinimumKey: Equatable {
        var rules: RuleSet
        var plain: Int?
        var pick: HandPick
        var loaded: Bool
    }

    /// The choice the minimum showing comes to, among those on offer.
    private var minimumChosen: MatchConfig.MinimumChoice? {
        guard let offer = minimumOffer else {
            // Not worked out yet: the amount as it was left.
            return config.playedMinimum.map { MatchConfig.MinimumChoice(amount: $0, inPlay: 0, whole: 0, concealedOnly: 0) }
        }
        return offer.settled(config.playedMinimum)
    }

    /// The least a hand must be worth to go out, where the table may say: 0 is no minimum.
    private var minimum: Binding<Int> {
        Binding(get: { minimumChosen?.amount ?? 0 }, set: { config.minimumPoints = $0 == 0 ? nil : $0 })
    }

    private func minimumLabel(_ choice: MatchConfig.MinimumChoice) -> String {
        var text = "\(choice.amount.formatted()) points"
        if let fishing = choice.fishing { text += " · fishing \(fishing.formatted())" }
        if !choice.suggestedBy.isEmpty { text += " · suggested" }
        return text
    }

    /// British, Australian and American: the least a hand must be worth to go out.
    @ViewBuilder private var minimumPicker: some View {
        let offered = minimumOffer?.choices ?? []
        let chosen = minimumChosen
        // The amount showing is always one of the rows, even before the offer is worked out.
        let rows = offered + (chosen.map { c in offered.contains { $0.amount == c.amount } ? [] : [c] } ?? [])
        Picker("A hand needs at least", selection: minimum) {
            Text("No minimum").tag(0)
            ForEach(rows) { Text(minimumLabel($0)).tag($0.amount) }
        }
        .accessibilityIdentifier("table-minimum")
        .disabled(rows.isEmpty)
        Text(minimumNote).font(.footnote).foregroundStyle(.secondary)
            .accessibilityIdentifier("table-minimum-note")
    }

    private func listed(_ names: [String]) -> String {
        let lists = names.count == 1 ? "the \(names[0]) list" : "the lists " + names.joined(separator: " and ")
        return lists
    }

    private var minimumNote: String {
        let offer = minimumOffer
        guard let chosen = minimumChosen else {
            if let offer, offer.choices.isEmpty {
                return config.rules == .american
                    ? "Every line in play is worth the same, so there is no minimum to set."
                    : "Every hand in play is worth the same, so there is no minimum to set. Add a hand list whose hands have values of their own."
            }
            var text = switch config.rules {
            case .british: "Any complete hand may go out, as in the standard rules. A table that wants to be rid of cheap hands can set an amount."
            case .american: "Any line of the card may go out. A table that wants to be rid of the cheaper lines can set an amount."
            default: "Any hand in play may go out. A table that wants to be rid of the cheaper hands can set an amount."
            }
            for choice in offer?.choices ?? [] where !choice.suggestedBy.isEmpty {
                text += " \(listed(choice.suggestedBy).prefix(1).uppercased() + listed(choice.suggestedBy).dropFirst()) suggest\(choice.suggestedBy.count == 1 ? "s" : "") \(choice.amount.formatted())."
            }
            return text
        }
        let amount = chosen.amount.formatted()
        var text: String
        switch config.rules {
        case .british:
            text = "A hand's whole score, with its doubles and bonus tiles, must come to \(amount) before it can go out."
            if chosen.whole > 0 {
                text += " \(chosen.inPlay) of the \(chosen.whole) added hands are worth that; the rest are left out."
                if chosen.concealedOnly > 0 { text += " \(chosen.concealedOnly) of them only while no set has been claimed, so they are played concealed." }
            }
            text += " Nobody scores for fishing for a hand that could not go out."
        case .american:
            text = "A line must be worth \(amount) to go out. \(chosen.inPlay) of the \(chosen.whole) lines in play are; the rest are left out of the game."
        default:
            text = "A hand must be worth \(amount) to go out"
            text += chosen.fishing.map { ", which is \($0.formatted()) for fishing." } ?? "."
            if chosen.whole > 0 {
                text += " \(chosen.inPlay) of the \(chosen.whole) hands in play can be; the rest are left out of the game."
                if chosen.concealedOnly > 0 {
                    text += " \(chosen.concealedOnly) of them are worth it only while no set has been claimed, so they are played concealed."
                }
            }
            text += " Nobody scores for fishing for a hand that is left out."
        }
        if !chosen.suggestedBy.isEmpty { text += " Suggested by \(listed(chosen.suggestedBy))." }
        return text
    }

    /// Australian: whether hands score their own values, and what a hand with none scores.
    private var ownValues: Binding<Bool> {
        Binding(get: { config.plainHandValue != nil }, set: { config.plainHandValue = $0 ? 250 : nil })
    }

    /// The sets last chosen for these rules. A launch that keeps no sets of the player's own
    /// (a demo, a test) remembers no choice of them either.
    private func remembered(for rules: RuleSet) -> HandPick {
        app.handSets.saves ? app.settings.handPick(for: rules) : HandPick()
    }

    private func remember(_ pick: HandPick, for rules: RuleSet) {
        if app.handSets.saves { app.settings.setHandPick(pick, for: rules) }
    }

    @ViewBuilder private var australianScoring: some View {
        Picker("Scoring", selection: ownValues) {
            Text("Flat: every hand the same").tag(false)
            Text("By value: each hand its own").tag(true)
        }
        .accessibilityIdentifier("australian-scoring")
        if config.plainHandValue != nil {
            Picker("A hand with no value of its own", selection: Binding(get: { config.plainHandValue ?? 250 }, set: { config.plainHandValue = $0 })) {
                ForEach([100, 200, 250, 500], id: \.self) { Text("\($0) points").tag($0) }
            }
            Text("Going out scores what the hand is worth in its list, and a player left one tile from a hand scores what that hand gives for fishing. The Basic Hand, and any hand no list gives a value to, scores the amount chosen here. Nothing is added for kongs, flowers or picking the last tile from the wall.")
                .font(.footnote).foregroundStyle(.secondary)
            minimumPicker
        } else {
            Text("Going out is worth \(AustralianScorer.mahjong) whatever the hand, with points for fishing, kongs and your own flowers.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    /// The Vietnamese set-up as it stands, or the usual one. Setting it back to the usual
    /// one stores nothing.
    private var setup: Binding<VietnameseSetup> {
        Binding(get: { config.vietnamese ?? VietnameseSetup() },
                set: { config.vietnamese = $0 == VietnameseSetup() ? nil : $0 })
    }

    /// Vietnamese: the choices that are a number, or one of several.
    @ViewBuilder private var vietnameseSetup: some View {
        Picker("Jokers", selection: setup.jokerSets) {
            Text("One set: Classic, 160 tiles").tag(1)
            Text("Two sets: Modern, 168 tiles").tag(2)
            Text("Three sets: Modern, 176 tiles").tag(3)
            Text("Four sets: Modern, 184 tiles").tag(4)
        }
        .accessibilityIdentifier("vietnamese-joker-sets")
        Text("The Classic game has one of each joker. The Modern game has two, three or four of each, told apart by the shape of their frames, and scores a few things differently.")
            .font(.footnote).foregroundStyle(.secondary)
        if setup.wrappedValue.isModern {
            Picker("Honor Joker", selection: setup.honorFor) {
                Text("Not played").tag(LimitedJoker?.none)
                Text("In place of the Wind Joker").tag(LimitedJoker?.some(.wind))
                Text("In place of the Dragon Joker").tag(LimitedJoker?.some(.dragon))
            }
            Text("The Honor Joker stands for any wind or dragon. It takes the place of the Wind Jokers or of the Dragon Jokers.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        Picker("Each phán above a mủn", selection: setup.extraPhan) {
            Text("6 points").tag(6)
            Text("2 points").tag(2)
            Text("1 point").tag(1)
        }
        Picker("Bonus for each mủn", selection: setup.munBonus) {
            Text("None").tag(0)
            ForEach([6, 10, 20, 40], id: \.self) { Text("\($0) points").tag($0) }
        }
        Picker("Bonus for each kong", selection: setup.quadBonus) {
            Text("None").tag(0)
            Text("5 points").tag(5)
            Text("6 points").tag(6)
        }
        if setup.wrappedValue.quadBonus > 0 {
            Toggle("The kong bonus replaces the kong's phán", isOn: setup.quadBonusOnly)
        }
        Text("Six phán make a mủn. Every phán left over above that, and these bonuses where they are played, add the same number of points to what each player pays.")
            .font(.footnote).foregroundStyle(.secondary)
    }

    var body: some View {
        Form {
            Section("Rules") {
                Picker("Rules", selection: $config.rules) {
                    ForEach(RuleSet.allCases) { Text($0.title).tag($0) }
                }
                Text(config.rules.subtitle).font(.subheadline).foregroundStyle(.secondary)
                if config.rules == .american {
                    Toggle("Play the Charleston", isOn: $config.charleston)
                }
                if config.rules == .vietnamese { vietnameseSetup }
                if config.rules == .australian { australianScoring }
                // Rules that some tables play and others do not.
                ForEach(HouseRule.allCases.filter { $0.rules == config.rules }) { rule in
                    Toggle(rule.title, isOn: $config[rule])
                        // Seven pairs are a hand of the Classic game only.
                        .disabled(rule == .vietnameseSevenPairs && config.vietnamese?.isModern == true)
                    Text(rule.summary).font(.footnote).foregroundStyle(.secondary)
                }
                if config.rules == .british || config.rules == .american { minimumPicker }
                if config.rules.allowsRelaxed {
                    Toggle("Relaxed scoring", isOn: $config.relaxedScoring)
                    Text(config.relaxedScoring
                         ? "Any complete hand may go out, whatever it is worth. Hands are still scored in full."
                         : "A hand needs \(config.rules.amount(config.rules.standardMinimum)) to go out, as in the standard rules.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section {
                NewGameHands(pick: $pick, rules: config.rules)
            } header: {
                Text("Hand lists")
            } footer: {
                Text(config.rules.playsFromASheet
                     ? "A hand list adds hands to the game. Where two hands have the same name or the same tiles, the one higher up here is used."
                     : "A hand list adds hands to the game: each is a complete hand worth a fixed amount. Where two lists have the same hand, the higher one's is used.")
            }
            Section {
                Picker("Hands", selection: $config.hands) {
                    Text("1 hand").tag(1)
                    Text("4 hands (one round)").tag(4)
                    Text("8 hands").tag(8)
                    Text("16 hands (full game)").tag(16)
                }
            } header: {
                Text("Length")
            } footer: {
                Text("The deal passes to the next player after every hand.")
            }
            Section {
                ForEach(0..<3, id: \.self) { i in
                    HStack {
                        TextField("Name", text: $config.names[i + 1])
                            .labelsHidden()
                            .frame(maxWidth: 160)
                            .accessibilityLabel("Opponent \(i + 1) name")
                        Spacer()
                        Picker("Skill", selection: $config.botLevels[i]) {
                            ForEach(BotLevel.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                }
            } header: {
                Text("Computer opponents")
            } footer: {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(BotLevel.allCases) { level in
                        Text("\(level.title): \(level.summary)")
                    }
                }
            }
        }
        .formStyle(.grouped)
        // Kept outside the scrolling form so Deal is always in reach, however small the screen.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                remember(pick, for: config.rules)
                app.startMatch(asChosen.withMinimumSettled)
            } label: {
                Text("Deal").font(.headline).frame(maxWidth: 420)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(.bar)
        }
        .navigationTitle("New Game")
        .onAppear {
            if !loaded {
                config = app.settings.config
                // A launch option can open the screen on a given rule set, without saving it.
                if let rules = app.demoNewGameRules {
                    // The amount remembered belongs to the rules it was chosen under.
                    if rules != config.rules { config.minimumPoints = nil }
                    config.rules = rules
                    if rules == .vietnamese, let sets = app.demoJokerSets {
                        var setup = VietnameseSetup()
                        setup.jokerSets = sets
                        config.vietnamese = setup
                    }
                }
                pick = remembered(for: config.rules)
                openedOn = config.rules
                loaded = true
            }
        }
        .onChange(of: config.rules) { old, new in
            // Each set of rules keeps its own choice of hand lists.
            guard loaded else { return }
            // The screen being filled in as it opens: nothing was chosen, so nothing changes.
            if let opened = openedOn {
                openedOn = nil
                if new == opened { return }
            }
            remember(pick, for: old)
            pick = remembered(for: new)
            // A minimum is an amount in one game's own scoring, and means nothing in another's.
            // Relaxed scoring is the same choice wherever it is offered, so that carries over.
            if !(old.allowsRelaxed && new.allowsRelaxed) { config.minimumPoints = nil }
        }
        .task(id: MinimumKey(rules: config.rules, plain: config.plainHandValue, pick: pick, loaded: loaded)) {
            minimumOffer = loaded ? asChosen.minimumOffer : nil
        }
    }
}

// MARK: - Menus

/// Menu-bar commands for the Mac and for iPad with a keyboard.
public struct MahjongCommands: Commands {
    private let app: AppModel

    public init(app: AppModel) { self.app = app }

    public var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Game…") { app.sheet = .newGame }
                .keyboardShortcut("n")
        }
        CommandMenu("Game") {
            Button("Hint") { app.session?.requestHint() }
                .keyboardShortcut("h", modifiers: [.command, .shift])
                .disabled(app.session == nil)
            Button("Sort Hand") { app.session?.sortHand() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(app.session == nil || app.session?.aimed != nil)
            Divider()
            Button("Hands") { app.sheet = .hands }
                .keyboardShortcut("1")
                .disabled(app.session == nil)
            Button("Winning Hands") { app.sheet = .reference }
                .keyboardShortcut("2")
            Button("Tile Guide") { app.sheet = .tiles }
                .keyboardShortcut("3")
            Button("Statistics") { app.sheet = .statistics }
                .keyboardShortcut("4")
            Divider()
            Button("Leave Table") { app.leaveTable() }
                .disabled(app.session == nil)
        }
        CommandGroup(replacing: .help) {
            Button("How to Play") { app.sheet = .help }
                .keyboardShortcut("?")
        }
    }
}
