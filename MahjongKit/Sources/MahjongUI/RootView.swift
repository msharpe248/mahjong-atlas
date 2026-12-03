import SwiftUI
import MahjongCore

/// The top of the app: the home screen, or the table when a match is in progress.
public struct RootView: View {
    @Environment(AppModel.self) private var app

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
        .sheet(item: $app.sheet) { sheet in
            SheetContainer(cancels: sheet == .newGame) {
                switch sheet {
                case .newGame: NewGameView()
                case .help: HelpView()
                case .reference: ReferenceView(rules: app.session?.config.rules ?? app.settings.config.rules)
                case .tiles: TileGuideView()
                case .hands: HandsView()
                case .breakdown: LatestBreakdown()
                case .statistics: StatisticsView()
                case .settings: SettingsView()
                }
            }
            .environment(app)
        }
    }
}

/// Wraps sheet content in a navigation stack with a Done button, sized sensibly on the Mac.
private struct SheetContainer<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    var cancels = false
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
        .frame(minWidth: 560, idealWidth: 640, minHeight: 520, idealHeight: 640)
        #endif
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
                // Rules that some tables play and others do not.
                ForEach(HouseRule.allCases.filter { $0.rules == config.rules }) { rule in
                    Toggle(rule.title, isOn: $config[rule])
                    Text(rule.summary).font(.footnote).foregroundStyle(.secondary)
                }
                if config.rules.allowsRelaxed {
                    Toggle("Relaxed scoring", isOn: $config.relaxedScoring)
                    Text(config.relaxedScoring
                         ? "Any complete hand may go out, whatever it is worth. Hands are still scored in full."
                         : "A hand needs \(config.rules.amount(config.rules.standardMinimum)) to go out, as in the standard rules.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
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
                app.startMatch(config)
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
                loaded = true
            }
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
