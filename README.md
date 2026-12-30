# Mahjong Atlas

The four-player game of mahjong for iPhone, iPad and Mac, with Chinese Official, Hong Kong, Taiwanese, Japanese Riichi, Sichuan, Singaporean, Vietnamese, British, Filipino, Indian, Australian and American rules, scoring,
and one human against three computer players. Swift and SwiftUI only; no third-party code.

## Layout

| Path | What it is |
| --- | --- |
| `Mahjong.xcodeproj` | Two app targets: **Mahjong iOS** (iPhone + iPad) and **Mahjong Mac**. |
| `Apps/iOS`, `Apps/macOS` | App entry points, icons and platform settings. Thin on purpose. |
| `Apps/iOSUITests` | UI tests that drive the iOS app on a simulator: touch controls, every screen, both orientations. |
| `MahjongKit/Sources/MahjongCore` | Rules, scoring, the game engine and the computer players. No UI. |
| `MahjongKit/Sources/MahjongUI` | Every screen, shared by both apps. |
| `MahjongKit/Sources/MahjongUI/Resources/Sounds` | The sound effects and the spoken calls (WAV). |
| `docs/sound-files.md` | The brief the sounds were made to, and when each one plays or is said. |
| `MahjongKit/Sources/Snapshots` | Developer tool that renders screens to PNG files. |
| `MahjongKit/Tests` | Unit tests for the rules, engine, computer players and theme packs. |
| `Packs/Sunset.json` | Example theme pack (see below; not offered in version 1.0). |
| `docs/` | Privacy policy, App Store release guide and listing text, sound brief. |
| `site/` | The website published at irendi.com/mahjong. |

## Build, run, test

Open `Mahjong.xcodeproj` and run either scheme, or from the command line:

```sh
cd MahjongKit && swift test                      # rules, engine, bots, theme packs
xcodebuild -project Mahjong.xcodeproj -scheme "Mahjong Mac" build
xcodebuild -project Mahjong.xcodeproj -scheme "Mahjong iOS" -destination "generic/platform=iOS" CODE_SIGNING_ALLOWED=NO build
cd MahjongKit && swift run Snapshots /some/folder all    # render tiles, tables and icons to PNG

# UI tests on a simulator (screenshots are attached to the result bundle)
xcodebuild -project Mahjong.xcodeproj -scheme "Mahjong iOS" \
  -destination "platform=iOS Simulator,name=iPhone 17" -collect-test-diagnostics never test
```

Both app targets use the bundle identifier `com.irendi.mahjong-atlas`, so the App Store treats them
as one purchase. Set your development team on both targets before archiving; the steps are in
`docs/app-store-release.md`.

Launch options, handy for demos and screenshots: `--demo chinese|hongKong|taiwanese|riichi|sichuan|singaporean|vietnamese|british|filipino|indian|australian|american` deals immediately,
`--autoplay` lets the coach play your seat, `--fast` speeds up the computer players,
`--advanced` turns on advanced calling for the demo, `--mute` plays the sound effects at zero volume,
`--sheet newGame|help|reference|tiles|hands|breakdown|statistics|settings|handSets` opens a screen (`breakdown`, with a demo, once its first hand is over), `--rule <option>` switches on
one of the rule set's options for the demo (for example `--rule filipinoJoker`; it can be repeated),
`--jokers <n>` plays a Vietnamese demo with that many sets of jokers, `--rules <name>` opens New Game on a rule set,
`--goulash` deals a British or Australian goulash, `--joker-on-table` opens an Indian hand at a turn where a joker
can be taken back from the table (`DemoScenes`), `--pause-at <n>` stops `--autoplay` at your turn once
that many tiles have been discarded, `--hand <name>|nearest` opens a hand in the
closest-hands strip laid out with your tiles, and `--aim <name>|nearest` aims for one once
`--pause-at` has stopped the coach. `--theme jade|midnight|rosewood|sandstone` shows a theme without changing the one chosen. A `--demo` match is never saved and does not count towards the statistics.
For hand lists (the options keep the code's word for one, a set): `--sets <id>,<id>` adds lists to a
demo, highest first, with `own` for the game's own hands (left out if it is not named; the built-in
list is `thompson-maloney`), `--values <n>` scores an Australian demo's hands at their own values
with `n` for a hand that has none, `--minimum <n>` sets what a hand must be worth to go out in a
British, Australian (with `--values`) or American demo, `--fresh-sets` starts with no lists of the player's own and saves
none (a `--demo` does the same), `--sample-set` adds a small one (`sample-set`) and saves none either, and with
`--sheet handSets`, `--open-set <id>|sample` opens a list (`australian-sheet` and `american-card`
are the games' own), `--open-hand <n>` its nth hand, and `--open-part <n>|<kind>` the nth part of
that hand or a new part of a kind (`pung`, `chow`, `listed`, …).

On the Mac, give each option that takes a value its value straight after it and put the options
that take none last (`--demo australian --seed 11 --hand nearest --mute`): AppKit reads a word left
over at the end as a file to open, and the app then starts without its window.

## A hand laid out with your tiles

Pressing a hand in the closest-hands strip opens it laid out with the player's tiles
(`SheetHandView`, drawn from a `HandLayout`): each part with the tiles in place, the ones still to
come, and the tiles the hand has no use for. `Game.handLayout(named:for:)` makes it for the named
hands of every rule set but the American, and `Game.cardLayout(_:for:)` for a line of the American
card. Each is built from the same reading that gave the strip its number of tiles away, so the two
cannot disagree: `Shanten.reading` for sets and a pair, `IndianScorer.nearest` for the Indian game,
`AustralianScorer.layout` for the sheet, and the card's own tally of naturals and jokers.
`HandLayoutTests` plays hands in every rule set and checks each one shown.

## How the table is laid out

`GameView` picks a tall layout (a phone held upright) or a wide one (everything else). A wide
table with room to spare, meaning a Mac window or an iPad but never a phone, scales the
opponents and the hand with the window and shows the wall (`WallView.swift`) round the discards.
`WallRing` draws the stacks of tiles wherever they can be a sensible size, and `WallLayout`
maps the engine's wall array onto the ring, so the wall wears away from the right place.
At a real table the four walls are the same length. On a table that is wider than it is tall
(an iPad or a Mac window on its side) the walls at the top and bottom are drawn longer and the
two at the sides shorter (`WallLayout.Sides`): the same stacks in the same order, in a
rectangle. The height that saves goes to the player at the top, who has two rows (the name in
a fixed place, the sets in a row of their own) on any table at least 600 points high. Where
the system keeps a column down one side of a large screen for the clock, as on the inner
screen of an iPhone Duo held on its side, the table is laid over the column (`SideStrip`) and
the two side players start below the clock. Discards have three styles
(`DiscardStyle`): tidy (`TidyDiscards.swift`: the latest ten loose, or seven on a narrow
screen, in one row under a chart of the earlier ones with counts), one loose pile, or by
player. The chart has four rows, three or two, whichever gives the largest tiles: two on a
phone held on its side, where it runs the width of the table.
The other players' concealed tiles are drawn standing on end and seen from above (`TileEdge`):
a thin strip, the pale body of the tile with its coloured back towards the middle of the table.
That takes much less room than a tile lying face-down, and the room goes to the sets and the
discards.
Each player's exposed sets sit on the table side of their concealed tiles: beside the column for
the players at the sides, in a row underneath for the player opposite, and in a row above the
buttons for the human. Names and concealed tiles have fixed places, sized for a full hand, so
nothing shifts as a hand shrinks. A table taller than it is wide (an iPad held upright) gives the
player opposite the full width and larger tiles. Only a short Mac window keeps everything in one
row. `swift run Snapshots <folder> layout` renders the table at iPad and Mac sizes, both
ways up.

## How the game logic is organised

- `Game` is one hand. It is a value type that only changes through `apply(_:by:)`, every action
  is `Codable`, and the shuffle comes from a seed. `Match` strings hands together and keeps score.
- `ChineseScorer` scores a finished hand against all 81 patterns and picks the best reading.
- `HongKongScorer` does the same in faan and `TaiwaneseScorer` in tai (sixteen-tile hands of
  five sets, with the dealer keeping the deal: `RuleSet.setsInHand`, `reserve`, `dealerRepeats`).
- `SichuanScorer` scores in fan. Sichuan adds a phase for giving up a suit, pays kongs and wins
  as they happen (`Game.ledger`), and lets a hand continue after a win (`Game.wonSeats`) until
  three players have won, with an end-of-wall settlement.
- `SingaporeScorer` scores in tai. Singaporean adds four animal tiles (`TileFace.isAnimal`), pays
  kongs and bonus-tile pairs as they happen (`Game.ledger`, `Game.sidePaid`), keeps the last 15
  tiles of the wall, and makes a player who feeds certain big hands pay for everyone
  (`Game.payAll`).
- `VietnameseScorer` scores in phán, six to a mủn, with Progressive Counting. Vietnamese adds
  kings and queens (more flowers), the Big Flower, and eight jokers that each stand for one kind
  of tile (`LimitedJoker`; a hand is read with every joker as the tile it stands for). Before
  play each player says which jokers to set aside (`Phase.opening`, `Action.setAside`); in play
  a joker can be set aside after a draw, pushed out of a pung (`Action.bounce`) or thrown, and
  flowers and jokers thrown safely (`Game.thrownSpecial`) make the No Flowers, No Leaves hands.
  `VietnameseSetup` holds the sets of jokers and what the extras pay. The rules follow Bridget
  Young's "How to Play Vietnamese Mahjong" (Revised and Expanded Edition, 2026), which the
  in-app help credits.
- `BritishScorer` scores points and doubles to a limit of 1,000, with nineteen special hands,
  and scores the losers' hands as well: every player settles with every other, East double.
  The kong box (`Game.reserve`) shrinks as it is used, a hand may hold one chow, and a ready
  hand is called for the player (`Game.calling`). The optional goulash after a drawn hand
  (`Game.isGoulash`) adds four wild jokers, reuses the Charleston machinery for its three
  exchanges, and allows no chows.
- `FilipinoScorer` adds small extras to a base payment for a seventeen-tile hand. Winds and
  dragons are bonus tiles there (`Game.isBonusTile`), kangs and flower bonuses are paid as they
  happen, and the jai alai pot is kept by the match (`Match.markers`). With the joker option a
  tile turned up after the deal makes every copy wild (`Game.wildFace`, `Game.isWild`).
- `IndianScorer` has nothing to add up: the first complete hand wins, and the match counts hands
  won. What it does is read hands, because a set may run across the suits: a mixed chow (three
  numbers in a row, one from each suit) or a crochet (the same number in all three), with a knit
  pair allowed beside a crochet. `reading` finds the sets, `distance` counts tiles away for the
  computer players, and both know that a joker (a flower or season here: `Game.isWild`) fits one
  to a set and never a kong or the pair. A joker on the table can be taken back
  (`Action.recoverJoker`), and a player one tile away is marked as fishing (`Game.calling`).
- `AustralianScorer` reads hands against a sheet: the Basic Hand and 47 special hands
  (`AustralianScorer.hands`), and whatever hand lists add to it (see Hand lists below). Each hand is written as parts (a pung of any wind, a chow in the first
  suit, a run mixed between the suits) and each part as the tile groups that would fill it. One
  search matches a player's tiles to the parts; allowed to leave parts unfinished, the same search
  counts how far away a hand is, for the computer players and the helper. A hand says what may be
  claimed on the way to it (`AustralianHand.Exposure`), and a claim that would leave nothing on
  the sheet is not offered. Asked to keep the reading it found, the search also gives
  `AustralianScorer.layout`: a hand part by part with the tiles in place, the ones still to come
  and the tiles it has no use for. Points go on each player's own score, for Mahjong, for fishing
  (`Game.calling`) and for flowers and kongs; a hand won is crossed off the winner's sheet for the
  rest of the match (`Match.crossedOff`).
- `RiichiScorer` scores yaku in han with fu and the points table. Riichi's extra rules live in
  `Game` beside the shared path: the dead wall and dora indicators, riichi declarations
  (`Action.riichi`, `RiichiState`), furiten, counters and stakes, and drawn-hand payments. The rule sets other than American ("classic" ones,
  `RuleSet.isClassic`) share one engine path: the same turn, claims, flowers and kongs. A new
  one supplies its tiles, a scorer returning a `HandScore`, how a win is settled, and the goals
  its computer players aim for.
- `AmericanCard` holds the card as data (`CardDefinition`) and expands each line into concrete
  tile sets. Swapping in a new card means supplying a new `CardDefinition`; nothing else changes.
- **What a hand needs to go out** is one number, `Game.minimumPoints`. Under the rules with a
  minimum of their own (Chinese Official, Hong Kong, Singaporean) it is only ever relaxed to
  nothing. Under the three that set none but give a hand a plain worth (`RuleSet.takesTableMinimum`:
  British, Australian by value, American) a table may choose an amount, and `Game.tableMinimum`
  is that amount. New Game offers the amounts that do something (`MatchConfig.minimumOffer`): the
  values the hands in play have, all but the lowest, or for the British game a fixed few. A hand
  list may suggest one (`HandSet.minimums`, a `Minimum <rules>:` line in its text), which is
  marked among the choices and never set by itself. A British hand is scored and compared (`Game.canGoOut`). A hand of a sheet, of
  an added list or of the card that can never be worth it is taken out of play where the game
  reads its hands (`Game.sheet`, `Game.addedHands`, `Game.card`; the whole of each is kept beside
  it), and one worth it only while nothing has been claimed is played concealed
  (`AustralianHand.played(atLeast:plain:)`). So going out, fishing, the helper and the computer
  players need no rule of their own for it. `Game.handUnderMinimum` is for telling the player
  why tiles that make such a hand cannot go out.
- `Bot` chooses actions for the computer players at three skill levels. `Coach` reuses the expert
  bot for hints.
- A finished hand keeps its own breakdown in its `HandResult`: a `HandSheet` for each player (the
  tiles set by set, as the scorer read them through `HandScore.reading`, with the points or fu a
  set scores by itself) and a list of `Transfer`s, one for each payment with what it was for.
  The payments are still worked out where they always were; the list is kept only when it adds
  up to exactly what was paid, so a hand saved by an earlier version simply shows no list.
  `HandBreakdown.swift` (in MahjongUI) draws it: the Breakdown and Hands pages on the result
  card, and Statistics on the home screen, which also keeps the player's ten best hands under
  each rule set (`BestHand`, saved with the settings).
- `GameSession` (in MahjongUI) drives a match on screen. It feeds actions into `Game` exactly as
  a network peer would, which is the seam for adding multiplayer later.

The built-in American card is original to this project. It follows the familiar layout of
American cards but does not reproduce any published card.

## Hand lists

A hand list is a named list of hands that can be added to any game in New Game. The player's own
are kept on the device (`HandSetLibrary`); three come with the game:
`HandSet.thompsonMaloney` (84 hands), `HandSet.u3aSocial` (a club's house values for ten hands,
meant to sit above it) and `HandSet.scoringGames` (245 hands of an Australian scoring list, meant
to be played by itself).

- **A hand's tiles are text** (`HandPattern`): `1-9 A, E S W N, single wind`, or as an American
  card prints a line, `FF 2468a 222b 888b`. The comment at the top of `HandPattern.swift` is the
  whole language. A pattern reads from text, writes back in one fixed spelling (`text`), says
  itself in plain words (`words`), and turns into readings: for each way of settling its suit and
  number letters, the parts of the hand and the tile groups that would fill each.
- **The readings go to the matcher the Australian sheet already used.** `AustralianHand` is now
  any hand of a sheet, built in or added, with its worth (`HandValue`), and `AustralianScorer`'s
  search takes the sheet as an argument. So going out, counting how far away a hand is, laying it
  out with a player's tiles and the computer players' aim all work for an added hand as they do
  for one the game came with. For the American game the same pattern is listed as card variants
  (`HandPattern.cardVariants`) and joins the card.
- **The editor draws a hand as its parts** (`PatternGlyphs`, `PartBlock`): a settled tile as
  itself, an open one as a wildcard with its number and suit. A part is set by pressing
  (`PartEditorView` in `PartBuilderView.swift`); `TileChoice` is which tile a pair, pung or kong
  may be, as those pictures hold it, and turns into the language's own words and back. The text
  of the hand stays the thing that is saved. The limits after a pattern's semicolon are
  set by pressing too (`HandEditorView.limits`, under "Only some tiles"), and
  `HandSet.duplicate` copies a hand just below itself.
- **A list is text too** (`HandSet.text`, `HandSet(text:)`): `Hand:`, `Tiles:`, `Play:`, `Score <rules>:`
  `Note:` and `Switch: off` lines under a `Mahjong Atlas hand list` heading, with `Name:`, `About:` and any
  `Minimum <rules>:` lines before the first hand. That is how lists are passed
  between players; nothing is sent by the app.
- **A hand has a switch** (`SetHand.isOn`): one switched off stays in its list and is passed over
  when the sheet or the card is worked out. `HandSet.count(for:)` counts the hands that are on,
  `whole(for:)` all of them. The switch is on the hand's own screen, with a swipe and a menu choice in the list.
- **The lists the game comes with** are in `BuiltInSets.swift`: `HandSet.builtIn` (Thompson &
  Maloney, the U3A Social House Rules, and Australian Scoring Games, 245 hands in
  `ScoringGamesList.swift`), which New Game offers, and `HandSet.gamesOwn` (the Australian sheet and the American
  card written as lists), which are only there to read and copy. The tests check that each of
  those two is the same tiles as the game's own hands.
- **`HandChoice`** is the lists chosen for one game, in order, with the place of the game's own
  hands among them. It travels in `MatchConfig` and `Game`, so a match keeps the hands it began
  with. `HandChoice.played(rules:own:)` merges the lists into one sheet, and `playedCard()` into
  one American card: a hand gives way to one above it with the same name or the same tiles.
  "The same tiles" is `AustralianScorer.sameTiles`, which deals hands of each and tries them
  against the other; on the card the variants are compared exactly.
- **In `Game`**, `sheet` is the Australian sheet in play and `addedHands` the hands added to a
  game with no sheet of its own, where `score(_:)` and `isCompleteShape` let one stand as a
  complete hand worth a fixed amount, the larger of that and the game's own count. `card` is the
  American card in play. `plainHandValue` switches the Australian game from the festival count to
  each hand its own value.
- **The editor** (`HandEditorView`, `PartEditorView`) builds a pattern part by part and keeps the
  text beside it; `SetHand.example(seed:)` gives the tiles it shows.

## Theme packs

A pack is a JSON file with `themes` (table colours) and `tileStyles` (tile colours and glyph
style). `Packs/Sunset.json` is a working example. Colours are `r g b a` values from 0 to 1. A theme's
`highlight` and `highlightDark` colour the buttons, switches and highlights on light and dark pages;
without them a pack has the app's green. Views use `.tint` for these, never `Color.accentColor`.

Version 1.0 has no way for a player to add a pack. The Settings section for it and the download
from a web address were removed so that the app makes no network connections and asks for no
access to the player's files, which keeps App Review and the privacy policy simple. `ThemeStore`
still loads any pack placed in the app's Application Support folder, and the tests cover it, so
bringing the feature back means restoring the Settings section (see the git history) and, on the
Mac, the `com.apple.security.files.user-selected.read-only` entitlement.

## Website, privacy policy and release notes

- `site/` is the website for `https://irendi.com/mahjong/`: a landing page, the privacy policy and
  a support page. It is plain HTML and CSS with relative links, no scripts and nothing loaded from
  elsewhere, so it can be copied to any web server as it is. Its pictures are renders made by the
  Snapshots tool.
- `docs/privacy-policy.md` is the privacy policy as text. `site/privacy.html` carries the same
  words; change both together.
- `docs/app-store-release.md` walks through a first App Store release, and
  `docs/app-store-listing.md` holds the draft text for the product page.
- `tools/store-screenshots.sh` takes the App Store screenshots for iPhone, iPhone Duo, iPad and Mac into
  `screenshots/`, using simulators it creates and deletes itself. It turns the iPad pictures
  upright and removes the simulator's orientation tag (`tools/strip-png-metadata.py`), which
  would otherwise make a browser or the App Store turn them again. The pictures in
  `site/images` named `iphone-…` and `ipad-…` are reduced copies of some of them.
- The app's own links (website, privacy policy, source and issues) are in `AppInfo` in
  `MahjongKit/Sources/MahjongUI/InfoScreens.swift`.
- `Apps/iOS/PrivacyInfo.xcprivacy` and `Apps/macOS/PrivacyInfo.xcprivacy` are the privacy manifests
  Apple requires. They declare that nothing is collected and that settings are kept in
  `UserDefaults`.

## Licence

The source is published under the MIT licence with the Commons Clause added: see `LICENSE`.

In plain terms, you may read the code, build it, change it and share it, but you may not sell it,
or sell a product or service whose value comes mainly from it. That includes publishing it, or a
version of it, on an app store for a price or with paid features. Anything of that kind needs the
copyright holder's permission first; ask by opening an issue.

Because of that condition this is source-available software rather than open source in the usual
sense, and it should not be described as "MIT licensed" on its own. The licence covers the
artwork and sound effects as well as the code. The app sold on the App Store is built from this
source by the copyright holder, who is not bound by the condition.
