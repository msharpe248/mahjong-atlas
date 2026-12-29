import Foundation
import MahjongCore

/// The written rules shown in the How to Play screens.
struct HelpTopic: Identifiable, Hashable {
    struct Section: Hashable {
        var heading: String
        var body: [String] = []
        var bullets: [String] = []
        /// Example tiles in compact notation, with a caption.
        var tiles: [Example] = []
    }

    struct Example: Hashable {
        var caption: String
        var notation: String
    }

    var id: String
    var title: String
    var icon: String
    var summary: String
    var american = false
    var sections: [Section]

    static let all: [HelpTopic] = [tiles, chinesePlay, chineseScoring, hongKong, taiwanese, riichi, sichuan, singaporean, vietnamese, british, filipino, indian, australian, americanPlay, americanScoring, handSets, controls]

    static let tiles = HelpTopic(
        id: "tiles", title: "The Tiles", icon: "square.grid.3x3.fill",
        summary: "Suits, winds, dragons, flowers and jokers.",
        sections: [
            Section(heading: "Three suits", body: [
                "Most of the set is made of three suits, each numbered 1 to 9, with four copies of every tile.",
            ], tiles: [
                Example(caption: "Characters (also called Craks)", notation: "123456789m"),
                Example(caption: "Dots", notation: "123456789p"),
                Example(caption: "Bamboo (Bams). The 1 is drawn as a bird.", notation: "123456789s"),
            ]),
            Section(heading: "Honors", body: [
                "Winds and dragons have no numbers, so they can only be collected as identical tiles. There are four of each.",
            ], tiles: [
                Example(caption: "Winds: East, South, West, North", notation: "ESWN"),
                Example(caption: "Dragons: Red, Green, White. In American play the white dragon is called Soap and doubles as a zero.", notation: "CFP"),
            ]),
            Section(heading: "Flowers and jokers", body: [
                "There are eight flower tiles. In Chinese play a flower is set aside as a bonus point and replaced with a fresh tile. In American play flowers are ordinary tiles that many hands ask for, and all eight count as the same tile.",
                "American sets add eight jokers, which can stand in for any tile in a group of three or more.",
                "In Indian play the eight flowers and seasons are themselves the jokers, and stay in the hand.",
            ], tiles: [
                Example(caption: "A flower and a joker", notation: "H J"),
            ]),
            Section(heading: "Reading the tiles", body: [
                "If the Chinese characters are new to you, open the Tile Guide, which names every tile. You can also turn on Numbers on Tiles (in the table menu or Settings) to add the English number to each suit tile and N, E, S or W to the winds, or switch to the Easy Read tile set, which uses large numerals and letters.",
            ]),
        ])

    static let chinesePlay = HelpTopic(
        id: "chinese-play", title: "Chinese Official: How to Play", icon: "play.circle.fill",
        summary: "Build four sets and a pair worth at least 8 points.",
        sections: [
            Section(heading: "The goal", body: [
                "Be the first to complete a hand of fourteen tiles: four sets and a pair. The finished hand must be worth at least 8 points, not counting flowers. A few special hands, such as Seven Pairs and Thirteen Orphans, break the four-sets shape.",
            ], tiles: [
                Example(caption: "Chow: three in a row in one suit", notation: "345m"),
                Example(caption: "Pung: three identical tiles", notation: "777p"),
                Example(caption: "Kong: four identical tiles", notation: "EEEE"),
                Example(caption: "A complete hand", notation: "123m 456p 789s EEE 55s"),
            ]),
            Section(heading: "The deal", body: [
                "Everyone starts with thirteen tiles. East plays first, and play passes to the right (counter-clockwise): East, South, West, North. Any flowers you are dealt are set aside and replaced automatically.",
            ]),
            Section(heading: "Your turn", body: [
                "Draw a tile from the wall, then discard one face-up. Before discarding you may declare a win, or declare a kong if you hold all four of a tile.",
            ]),
            Section(heading: "Claiming a discard", body: [
                "Discards go face-up into the middle of the table, and the newest one glows. The latest lie in the order thrown, newest last (ten of them, or seven on a narrow screen); earlier ones are sorted into a chart with one of each tile and a count, such as ×3, so you can see at a glance what has gone. Settings can keep every discard loose, or show each player's separately. On a Mac or iPad the wall stands round the discards and is taken down as tiles are drawn, so you can see how much is left. On a wide screen the walls at the top and bottom are drawn longer than the two at the sides, to leave room for the players; at a real table the four are the same length. When someone discards, other players may claim that tile to finish a set. The claimed set is laid face-up and stays that way.",
            ], bullets: [
                "Chow: only from the player just before you.",
                "Pung or Kong: from anyone.",
                "Win (Mahjong): from anyone, to complete your hand.",
                "If several players want the same tile, a win beats a pung or kong, which beats a chow. When your own call loses the tile, the table says whose call beat it, and the result of a hand says so if another player's Mahjong came before yours.",
                "After a chow or pung you discard without drawing. After a kong you draw a replacement tile.",
            ]),
            Section(heading: "Kongs", bullets: [
                "Concealed kong: all four tiles drawn by you. It stays hidden from scoring patterns that need a concealed hand.",
                "Melded kong: you hold three and claim the fourth from a discard.",
                "Added kong: you add a drawn fourth tile to a pung you already melded. Another player who needs exactly that tile may win on it; this is Robbing the Kong.",
            ]),
            Section(heading: "Winning", body: [
                "You may only go out if your hand scores 8 points or more. The game only offers Mahjong when the hand qualifies, and tells you when a hand is complete but not yet worth enough.",
                "Relaxed scoring, a switch on the New Game screen, drops that rule: any complete hand may go out. The hand is still scored in full, and everyone still pays the winner the basic 8 points.",
                "If the wall runs out with no winner, the hand is a draw and no points change hands.",
            ]),
            Section(heading: "Rounds", body: [
                "The deal moves to the next player after every hand. Every four hands the round wind changes: East, South, West, then North. A full game is sixteen hands. A pung of the round wind or of your own seat wind scores extra.",
            ]),
        ])

    static let chineseScoring = HelpTopic(
        id: "chinese-scoring", title: "Chinese Official: Scoring", icon: "sum",
        summary: "How the 81 patterns add up and who pays whom.",
        sections: [
            Section(heading: "Counting a hand", body: [
                "A winning hand scores the sum of every pattern it contains. There are 81 patterns, worth from 1 to 88 points each. They are all listed, with examples, under Winning Hands.",
            ], bullets: [
                "A pattern that is automatically part of a bigger one is not counted again. Big Four Winds, for example, already implies All Pungs.",
                "Once sets have been combined for one pattern, each remaining set may be combined with them only once more.",
                "If the tiles can be read in more than one way, the game uses the reading worth the most.",
                "Each flower adds 1 point, but flowers do not help you reach the 8-point minimum.",
            ]),
            Section(heading: "Payment", bullets: [
                "Win on a discard: the discarder pays 8 plus the hand's points. The other two players pay 8 each.",
                "Win by self-draw: all three players pay 8 plus the hand's points.",
            ]),
            Section(heading: "Good first targets", body: [
                "Eight points can feel like a lot at first. These combinations get there reliably:",
            ], bullets: [
                "Mixed Triple Chow (8): the same chow in all three suits.",
                "Mixed Straight (8): 123, 456 and 789, one in each suit.",
                "All Pungs (6) plus a pung of dragons (2).",
                "Half Flush (6) plus a pung of dragons or your wind (2).",
                "A concealed hand of All Chows (2), All Simples (2), Concealed Hand (2) and a short straight or matching chows (1 each).",
            ], tiles: [
                Example(caption: "Mixed Triple Chow", notation: "345m 345p 345s 111p 99s"),
                Example(caption: "Mixed Straight", notation: "123m 456p 789s 222m 55p"),
            ]),
        ])

    static let hongKong = HelpTopic(
        id: "hong-kong", title: "Hong Kong", icon: "building.2.fill",
        summary: "The same game with far simpler scoring: three faan to go out.",
        sections: [
            Section(heading: "How it differs", body: [
                "Hong Kong mahjong is played exactly like Chinese Official: draw and discard, chow from the player before you, pung and kong from anyone, flowers set aside and replaced. Only the scoring changes, and there is much less of it to learn.",
            ], bullets: [
                "Hands are scored in faan. Add up the faan for everything that applies; the full table is under Winning Hands.",
                "A hand needs 3 faan to go out. Relaxed scoring on the New Game screen removes that.",
                "No hand counts for more than 10 faan.",
                "The only special hand is Thirteen Orphans. Seven pairs win only if you switch that on when dealing a new game; they are then worth 4 faan.",
            ]),
            Section(heading: "Getting to three faan", body: [
                "These are the usual routes:",
            ], bullets: [
                "All in Triplets (3): four pungs and a pair.",
                "Mixed One Suit (3): one suit with winds or dragons. All One Suit is worth 7.",
                "A concealed hand of chows: Common Hand (1), Concealed Hand (1), and No Flowers or Self-Pick (1).",
                "Pungs of dragons, your seat wind or the round wind are 1 faan each and add to anything.",
            ], tiles: [
                Example(caption: "All in Triplets", notation: "222m 555p 999p 777s EE"),
                Example(caption: "Mixed One Suit with a dragon pung", notation: "123s 456s 789s CCC NN"),
            ]),
            Section(heading: "Flowers", bullets: [
                "Each flower and season has a number, 1 to 4, for East, South, West and North. The one matching your seat is 1 faan.",
                "A full set of four flowers, or four seasons, is 2 faan.",
                "Having no flowers at all is also 1 faan.",
            ]),
            Section(heading: "Payment", body: [
                "Faan turn into points on a doubling table: 3 faan is 8, 4 is 16, then 24, 32, 48, 64, 96 and 128 for the limit.",
            ], bullets: [
                "Win by self-draw: every player pays you the table amount.",
                "Win on a discard: the player who threw the tile pays twice the table amount, and nobody else pays.",
            ]),
            Section(heading: "How this game reads the rules", body: [
                "Hong Kong mahjong has no single rule book, and tables differ on the points below. This is what the game does.",
            ], bullets: [
                "Payment follows the common half-doubling table shown above. A win on a discard is paid by the player who threw the tile alone, at twice the table amount; some tables have all three players pay.",
                "The minimum of 3 faan and the limit of 10 are usual but not universal. Relaxed scoring removes the minimum.",
                "Seven pairs are not a hand in the standard game. Where you switch them on, this game counts them as 4 faan.",
                "Only one player wins on a discard: the nearest in turn after the player who threw it.",
            ]),
        ])

    static let taiwanese = HelpTopic(
        id: "taiwanese", title: "Taiwanese", icon: "16.square.fill",
        summary: "Sixteen tiles, five sets and a pair, and a dealer who keeps the deal by winning.",
        sections: [
            Section(heading: "How it differs", body: [
                "Taiwanese mahjong is played like the other Chinese styles, with chows from the player before you, pungs and kongs from anyone, and flowers set aside and replaced. Three things set it apart.",
            ], bullets: [
                "You hold sixteen tiles and go out with seventeen: five sets and a pair.",
                "The last sixteen tiles of the wall are never drawn. If nobody has gone out by then, the hand is a draw.",
                "The dealer keeps the deal after winning, and after a drawn hand. It passes on only when someone else wins.",
            ], tiles: [
                Example(caption: "A complete hand: five sets and a pair", notation: "123m 456m 789p 234s 666s 55p"),
            ]),
            Section(heading: "Scoring", body: [
                "Hands are scored in tai. Add up the tai for everything that applies; the full table is under Winning Hands. There is no minimum, so any complete hand can go out, and no limit.",
            ], bullets: [
                "A concealed hand is 1 tai and drawing the winning tile is 1. Doing both is worth 3.",
                "Pungs of dragons, your seat wind and the round wind are 1 tai each.",
                "All Triplets and Mixed One Suit are 4 each. Pure One Suit is 8.",
                "Flowers and seasons numbered for your seat are 1 tai each. A full set of four is 2.",
            ]),
            Section(heading: "The dealer", bullets: [
                "The dealer adds 1 tai, plus 2 more for every hand in a row the deal has been kept.",
                "Those tai count whenever the dealer wins. When another player wins, the dealer pays them on top of the hand.",
            ]),
            Section(heading: "Payment", bullets: [
                "Each player who pays owes 3 plus the hand's tai.",
                "Win by self-draw: all three players pay.",
                "Win on a discard: only the player who threw the tile pays.",
            ]),
            Section(heading: "Declaring a ready hand", body: [
                "If your very first discard leaves you one tile from complete, and nobody has called yet, you may declare a ready hand as you make it. Press Ready with the tile raised.",
            ], bullets: [
                "Your hand is then locked: each tile you draw either wins or is thrown for you.",
                "If you go on to win, the dealer scores Heavenly Ready (16 tai) and anyone else Earthly Ready (8).",
            ]),
            Section(heading: "Winning on flowers", bullets: [
                "Holding all eight flowers and seasons wins the hand at once, for 8 tai from every player.",
                "Holding seven wins at once from whoever holds the eighth, for 8 tai from that player alone.",
            ]),
            Section(heading: "How this game reads the rules", body: [
                "The amounts in Taiwanese mahjong are agreed by each table. This is what the game uses.",
            ], bullets: [
                "Each player who pays owes a base of 3 plus 1 for each tai. Tables set their own base and their own value for a tai.",
                "The dealer's extra is 1 tai, plus 2 for each hand in a row the deal has been kept.",
                "Only one player wins on a discard: the nearest in turn after the player who threw it.",
            ]),
        ])

    static let riichi = HelpTopic(
        id: "riichi", title: "Japanese Riichi", icon: "flag.fill",
        summary: "A yaku to win, riichi to bet on a ready hand, and dora for extra value.",
        sections: [
            Section(heading: "How it differs", body: [
                "Riichi is played with 136 tiles and no flowers. The turn is the same as in the Chinese styles: draw and discard, chow from the player before you, pung and kong from anyone. What changes is what a hand needs, and several rules about discards.",
            ], bullets: [
                "A hand needs at least one yaku, a scoring pattern, to win. Four sets and a pair are not enough on their own. The yaku are listed under Winning Hands.",
                "Each player's discards are kept in front of them, in order, because they matter.",
                "The last fourteen tiles are a dead wall and are never drawn, except as replacements for kongs.",
            ]),
            Section(heading: "Riichi", body: [
                "When your hand is concealed (nothing called) and one tile from complete, you may declare riichi as you discard. It costs a 1,000-point stake, which the next winner collects.",
            ], bullets: [
                "Riichi is a yaku in itself, so a concealed ready hand can always win this way.",
                "You need at least 1,000 points to declare.",
                "After riichi your hand is locked: each tile you draw either wins or is discarded for you. You may still make a concealed kong with the tile you draw, if it leaves you waiting for the same tiles.",
                "Winning within one turn of declaring, with no call in between, scores Ippatsu as well.",
                "Your riichi discard is turned sideways, and a Riichi mark appears by your name.",
            ]),
            Section(heading: "Dora", bullets: [
                "One tile of the dead wall is turned face-up as the dora indicator. The next tile after it in sequence is the dora: after a 3 comes the 4, after a 9 the 1, and winds and dragons go round in order.",
                "Each dora in a winning hand adds one han. Dora are not yaku: a hand still needs one.",
                "Each kong turns up another indicator.",
                "A player who wins after riichi also counts the ura dora: the tiles under the indicators, revealed only then.",
            ]),
            Section(heading: "Furiten", body: [
                "If any tile you are waiting for is among your own discards, you are furiten and cannot win on anyone's discard. You can still win by drawing the tile yourself.",
            ], bullets: [
                "Letting a winning discard go by also makes you furiten, until your next draw. After riichi it lasts for the rest of the hand.",
                "The game tells you when you are furiten, and why a discard that completes your hand is not on offer.",
            ]),
            Section(heading: "Scoring and payment", body: [
                "A hand's han (from yaku and dora) and its fu (from its sets, pair and wait) set the points. The table is under Winning Hands.",
            ], bullets: [
                "Everyone starts with 25,000 points.",
                "Win on a discard: the player who threw the tile pays it all.",
                "Win by self-draw: all three pay, the dealer twice as much as the others.",
                "The dealer wins and pays half as much again, and keeps the deal after winning.",
                "If the wall runs out, players with a ready hand collect 3,000 between them from those without. A ready dealer keeps the deal.",
                "Each time the deal is kept or a hand is drawn, a counter adds 300 to the next win.",
            ]),
            Section(heading: "Calling and winning", bullets: [
                "After calling a tile you may not discard the same tile straight back, nor, after a chow, the tile at the other end of the run.",
                "If more than one player can win on a discard, they all do. The nearest in turn to the discarder also takes the counters and the riichi stakes.",
                "A hand may hold four kongs and no more.",
            ]),
            Section(heading: "Optional rules", body: [
                "Two rules can be switched on when you deal a new game.",
            ], bullets: [
                "Red fives: one five in each suit is red and counts as a dora.",
                "Abortive draws: a hand is called off, with no payment, if all four players discard the same wind first, all four declare riichi, or four kongs are made between players. A player dealt nine different terminals and honors may also call it off.",
            ]),
            Section(heading: "Two rarer rules", bullets: [
                "If the wall runs out and every tile you discarded was a terminal or an honor, with none of them called, you are paid as for a self-drawn mangan.",
                "If you discard the tile that gives another player their third dragon pung or fourth wind pung, and they go on to win with all three dragons or all four winds, you pay for it: the whole hand if they draw the winning tile, half if someone else discards it.",
            ]),
            Section(heading: "How this game reads the rules", body: [
                "Riichi clubs and sites differ on a number of smaller rules. This is what the game does.",
            ], bullets: [
                "All Simples counts in an open hand as well as a concealed one.",
                "Four han with 30 fu stays at 7,700 (11,600 for the dealer); it is not rounded up to a mangan.",
                "Thirteen han or more from yaku and dora count as a yakuman. Two yakuman in one hand are paid twice.",
                "If more than one player can win on a discard, all of them do. Some tables give it only to the nearest.",
                "Red fives and abortive draws are played only if you switch them on.",
                "A match lasts the number of hands you choose. Scores can go below zero without ending it, and there are no placement bonuses at the end.",
            ]),
        ])

    static let sichuan = HelpTopic(
        id: "sichuan", title: "Sichuan Bloody Battle", icon: "flame.fill",
        summary: "Give up a suit, no chows, and the hand goes on until three players have won.",
        sections: [
            Section(heading: "How it differs", body: [
                "Sichuan mahjong uses only the three suits: 108 tiles, with no winds, dragons or flowers. It is fast, and a hand does not stop at the first win.",
            ], bullets: [
                "Before play, everyone names one suit to give up. You must throw away every tile of that suit before anything else, and you cannot win while you hold one.",
                "There are no chows. You may pung and kong, from any player.",
                "When someone wins, they are paid at once and drop out. The others play on until three have won or the wall is gone.",
                "If more than one player can win on a discard, they all do.",
                "With four tiles or fewer left in the wall, a hand that can win has to.",
            ]),
            Section(heading: "Scoring", body: [
                "Any complete hand wins: four sets and a pair, or seven pairs. Each fan doubles what it is paid, up to three fan. The full table is under Winning Hands.",
            ], bullets: [
                "A plain hand pays 1. One fan pays 2, two fan 4, three or more 8.",
                "All Pungs, All Simples and drawing the winning tile yourself are 1 fan each.",
                "A Full Flush and Seven Pairs are 2 fan each.",
                "Each four of a kind in the hand is a Root, worth 1 fan, whether or not you declared it as a kong.",
            ], tiles: [
                Example(caption: "Full Flush", notation: "123m 456m 789m 234m 55m"),
                Example(caption: "Seven Pairs with a Root", notation: "1111m 3344m 5566p 99p"),
            ]),
            Section(heading: "Who pays", bullets: [
                "A win on a discard is paid by the player who threw the tile.",
                "A self-drawn win is paid by everyone still playing.",
                "A kong is paid for the moment it is made: 2 from everyone still playing for a concealed kong, 2 from the discarder for a kong made on a discard, and 1 from everyone still playing for adding a fourth tile to a pung.",
                "Players who have already won neither pay nor collect anything further.",
            ]),
            Section(heading: "If the wall runs out", body: [
                "The players still in settle up.",
            ], bullets: [
                "Anyone still holding the suit they gave up pays 8 to each player with a ready hand.",
                "Anyone else who is not ready pays each ready player what that hand could have won at best.",
                "Anyone not ready gives back whatever they were paid for kongs.",
            ]),
            Section(heading: "The next hand", bullets: [
                "The first player to win deals the next hand. If nobody won, the deal stays where it was.",
            ]),
            Section(heading: "How this game reads the rules", body: [
                "Written rules for Sichuan mahjong leave a good deal to the table. Where they do, this is what the game does.",
            ], bullets: [
                "You name the suit you give up after seeing your tiles, and its tiles must all be thrown before you may throw anything else.",
                "After a win, play carries on with the player after the winner; if several won on the same discard, after the last of them in turn.",
                "A hand is never paid more than three fan, which is 8.",
                "A player caught at the end still holding the suit they gave up pays each ready player that full 8.",
                "A player who is not ready pays each ready player the most that player's hand could have won, and returns their kong payments.",
                "The first player to win deals next. If nobody won, the same player deals again.",
                "Not played here: exchanging three tiles with another player before the hand; the heavenly and earthly hands (winning on the deal or on the first discard); and handing kong money on when the tile thrown after a kong gives someone else the win.",
            ]),
        ])

    static let singaporean = HelpTopic(
        id: "singaporean", title: "Singaporean", icon: "pawprint.fill",
        summary: "Four animal tiles, and payments on the spot for kongs and bonus pairs.",
        sections: [
            Section(heading: "How it differs", body: [
                "Singaporean mahjong is played like Hong Kong mahjong: draw and discard, chow from the player before you, pung and kong from anyone. It adds four animal tiles to the set, making 148, and it pays some things the moment they happen.",
            ], bullets: [
                "The cat, mouse, rooster and centipede are bonus tiles. Like flowers, they are set aside and replaced.",
                "The last fifteen tiles of the wall are never drawn. When the wall is down to them, the hand is a draw.",
                "The very last tile is not discarded. If it does not win, the hand ends there.",
                "Only one player can win on a discard: the nearest in turn after the player who threw it.",
            ], tiles: [
                Example(caption: "The animals", notation: "1234a"),
            ]),
            Section(heading: "Scoring", body: [
                "Add up the tai for everything in the hand. You need 1 tai to go out, and no hand counts for more than 5. Bonus tiles count, so a flower or an animal can be the tai that lets a plain hand out. The full table is under Winning Hands.",
            ], bullets: [
                "Each animal is 1 tai. Each flower or season with your seat's number is 1 tai: 1 East, 2 South, 3 West, 4 North.",
                "A pung of dragons, of your own wind or of the round's wind is 1 tai each.",
                "All Chows is 1 tai, or 4 (Ping Hu) with no bonus tiles at all. The pair must not be a scoring one, and a hand won on a discard must have been waiting for more than one tile.",
                "All Pungs and Half Colour are 2 tai; Full Colour is 4.",
            ]),
            Section(heading: "What a hand pays", body: [
                "A hand is worth 1, doubled for each tai: 2, 4, 8, 16 and 32 at the limit.",
            ], bullets: [
                "On a discard, the player who threw the tile pays double and the other two pay once.",
                "Drawn yourself, all three pay double.",
            ]),
            Section(heading: "Paid on the spot", body: [
                "These are paid by all three players as soon as they happen, and are kept whatever becomes of the hand.",
            ], bullets: [
                "A kong: 2 from everyone.",
                "The cat with the mouse, or the rooster with the centipede: 2 from everyone, or 4 if both arrived in the deal.",
                "The flower and the season that both carry your seat's number: the same.",
                "All four animals, all four flowers or all four seasons: 4 from everyone.",
            ]),
            Section(heading: "Paying for everyone", body: [
                "Throw a dangerous tile and you may have to pay a hand for all three players.",
            ], bullets: [
                "The discard that lets a player set down the last of the three dragons or four winds: you pay if they go on to win by drawing, or on another of your discards.",
                "A dragon or scoring wind that takes what a player has on show to 5 tai: the same.",
                "A tile of the suit to a player showing three sets of that suit, who wins a Full Colour hand on it.",
                "With fewer than four tiles left to draw, a winning tile that nobody has discarded before.",
            ]),
            Section(heading: "Tiles that have gone by", bullets: [
                "If a tile has been thrown since you last drew or called, you may not win or pung on another one like it until you have drawn again. That includes a tile you threw yourself.",
                "You may not chow the same tile you threw last.",
            ]),
            Section(heading: "The deal", bullets: [
                "The deal passes on after every win, and after a drawn hand in which someone made a kong. After a drawn hand with no kong, the same player deals again.",
            ]),
            Section(heading: "Options", body: [
                "Two rules can be switched on when you start a match.",
            ], bullets: [
                "Seven pairs win: seven pairs count as a complete hand. They score nothing themselves.",
                "Dragon and wind sets win at once: setting down pungs of all three dragons, or all four winds, ends the hand in your favour at the limit, whatever your other tiles are.",
            ]),
            Section(heading: "Winning on flowers", bullets: [
                "Holding all eight flowers and seasons wins the hand at once, whatever your other tiles. It is paid at the limit, as a hand you drew yourself.",
                "Holding seven wins as soon as another player has the eighth, which is handed over. That player pays as if they had thrown you the winning tile.",
            ]),
            Section(heading: "How this game reads the rules", body: [
                "These rules follow one published set of Singapore rules. Where it is silent or unclear, or where tables are known to differ, this is what the game does.",
            ], bullets: [
                "Every kong is paid 2 by each player, a concealed one included. The published rules name a payment only for a kong made on a discard and for adding to a pung.",
                "The flower pair that is paid on the spot is the flower and season of your own seat. The published wording could also be read as the round's wind.",
                "A hand worth more than 5 tai is paid as 5. The published rules set the limit but do not say what becomes of bigger hands.",
                "The deal passes on after every win, the dealer's own included, as the published rules say. Many tables let a dealer who wins deal again.",
                "When you pay for everyone, you pay the whole of what all three players would have paid between them.",
                "Robbing a kong is paid like a win on a discard, by the player who was making the kong.",
                "The limit of 5 and the minimum of 1 are the usual settings; other tables change them. Relaxed scoring removes the minimum.",
                "Seven pairs, where you switch them on, have no tai of their own: the published rules allow the hand but give it no value.",
                "Dragon and wind sets winning at once, where you switch it on, is paid at the limit: like a win on the discard that completed the last set, or like a self-drawn hand if you completed it from your own tiles.",
            ]),
        ])

    static let vietnamese = HelpTopic(
        id: "vietnamese", title: "Vietnamese", icon: "crown",
        summary: "Sixteen flowers, eight jokers that each stand for one kind of tile, and scoring in phán and mủn.",
        sections: [
            Section(heading: "How it differs", body: [
                "Vietnamese mahjong (mạt chược) is played like the Hong Kong game: draw and discard, chow from the player before you, pung and kong from anyone. What sets it apart is the tile set. There are twice as many flowers, and there are jokers, each of which can stand for one kind of tile and no other. Much of the play is in what you do with them.",
            ], bullets: [
                "The Classic set has 160 tiles: the usual 144, four kings and four queens, and eight jokers.",
                "The kings and queens are flowers of two more kinds. They are set aside and replaced like the others.",
                "A hand is four sets and a pair. Thirteen Orphans also wins. There is no minimum: any complete hand goes out.",
                "Only the winner is paid, and only one player can win on a discard: the nearest in turn after the player who threw it.",
                "The last 26 tiles of the wall are never drawn. When the wall is down to them the hand is a draw, and nothing is paid.",
            ], tiles: [
                Example(caption: "The kings and the queens", notation: "1234k 1234q"),
                Example(caption: "The blue jokers: Anything, Dot, Bamboo, Character", notation: "1234j"),
                Example(caption: "The red ones: the Big Flower, then the Wind, Dragon and Number Jokers", notation: "5678j"),
            ]),
            Section(heading: "The jokers", body: [
                "A joker takes the place of a tile in your hand. Which tiles it can be is written on it.",
            ], bullets: [
                "Anything Joker: any suit tile, wind or dragon.",
                "Dot, Bamboo and Character Jokers: any tile of that suit.",
                "Number Joker: any tile of any suit, but no wind or dragon.",
                "Wind Joker: any wind. Dragon Joker: any dragon.",
                "Any number of jokers may be in a pung, a chow or the pair. A kong takes none: it is four real tiles.",
                "The Big Flower comes with the jokers but is not one. It is a flower, worth more than the others, and stands for nothing.",
            ], tiles: [
                Example(caption: "A Dot Joker as the 6 of Dots", notation: "4p 5p 2j"),
                Example(caption: "A Wind Joker making a pung of East", notation: "E E 6j"),
                Example(caption: "Not a set: a Dot Joker cannot be a bamboo", notation: "4s 5s 2j"),
                Example(caption: "A complete hand. The Wind Joker is the third East, and the Number Joker the second 9 of Characters", notation: "123m 456p 789s EE 6j 9m 8j"),
            ]),
            Section(heading: "Before play", bullets: [
                "The dealer has fourteen tiles, the others thirteen. Any flowers dealt are set aside and replaced from the back of the wall.",
                "Then each player holding a joker says whether to set it aside too, as a bonus tile, and take a replacement. Raise the jokers you want to set aside and press Set Aside, or press Keep to play with them all.",
                "An Anything Joker or a Number Joker set aside before play is worth 3 phán to anyone.",
                "A dealer dealt just one flower, and with nothing else laid down, may keep it to throw as the first discard (see Throwing flowers and jokers).",
            ]),
            Section(heading: "Setting jokers aside", body: [
                "A joker set aside scores when you win, whatever your hand. One kept in the hand helps you finish it. Deciding which is the heart of the game.",
            ], bullets: [
                "On any turn that began with a draw, you may set aside a joker you hold: raise it and press Set Aside. You draw a replacement from the back of the wall, and may go out on it.",
                "Each joker belongs to a seat and is worth more to that player: Anything to East, Dot and Wind to South, Bamboo and Dragon to West, Character and Number to North.",
                "The Anything and Number Jokers are 2 phán, or 3 for their own seat. The others are 1 phán, or 2 for their own seat. The Big Flower is always 2.",
                "An Anything Joker and a Number Joker set aside in one move are worth 1 mủn, or 9 phán before play. Set Both Aside does this.",
                "All four jokers of one colour are a Joker Set: 1 mủn more, wherever they are, or 2 mủn in all if every one is set aside. The red set is the Big Flower with the Wind, Dragon and Number Jokers.",
                "A flower you draw is set aside and replaced without asking, once you have laid any flower or joker down.",
            ]),
            Section(heading: "Pushing a joker out", bullets: [
                "If a pung of yours on the table has a joker in it and you hold the real tile, press Push Out Joker. The real tile goes into the pung, the joker comes out as a bonus tile, and you draw a replacement.",
                "Once every tile of the pung is real, a fourth can be added to make a kong.",
                "A joker in a chow stays where it is.",
            ]),
            Section(heading: "Calling", bullets: [
                "Chow only from the player before you; pung or kong from anyone. Going out comes first, then a kong, then a pung, then a chow.",
                "A pung or chow may be made with jokers from your hand. Of two players calling a pung, the one using fewer jokers has it, or the one whose jokers stand for less.",
                "A joker that is thrown can be called as the joker it is: a Dot Joker with two dots that it makes a run or a pung with.",
                "A flower that is thrown can only be gone out on. It then counts as an Anything Joker.",
                "If you let a tile go by that you could have called for a pung, you may not pung one like it until you have drawn and discarded again. The same goes for a tile you could have gone out on, though you may still draw it yourself.",
                "After the last tile of the wall has been drawn, nothing more is set aside, pushed out or made into a kong. A discard can still be called; the hand is a draw when the next player has nothing to draw.",
            ]),
            Section(heading: "Throwing flowers and jokers", body: [
                "A player who has laid down no flower and no joker, as a bonus tile or in a set on the table, may throw them instead. This is how the hands called No Flowers, No Leaves are made. Once you have laid one down you can throw neither for the rest of the hand.",
            ], bullets: [
                "A flower you draw then comes into your hand, and you choose: throw it, or press Set Aside. It cannot stay.",
                "True No Flowers, No Leaves: a complete hand with no flower, no joker and no wind or dragon. 1 mủn on top of the hand's own patterns, or 2 mủn with more than one set of jokers.",
                "Discarding Flowers and Jokers: once you have thrown three safely and hold no joker, wind or dragon, the next suit tile wins, whatever your hand looks like. 1 mủn, or 2 mủn with five thrown. The sixth thrown wins at once.",
                "Discarding Blue Jokers: three blue jokers thrown safely, and no red joker or flower, win at once for 1 mủn. Each further one is a mủn more. Here the Number Joker counts as blue.",
                "A win at once is paid as if the tile had been drawn: double by everyone.",
                "The danger: anyone who is waiting can go out on a flower, and on a joker that fits. Whoever threw it pays the whole hand for all three players, and a mủn more.",
            ]),
            Section(heading: "Scoring", body: [
                "Add up the phán for everything that applies: the hand, how it was won, and the flowers and jokers set aside. Six phán make a mủn. The full table is under Winning Hands.",
            ], bullets: [
                "1 phán each: All Runs, Fully Closed, a drawn hand that was waiting for one tile, a pung of dragons, of your seat wind or of the round's wind, a kong, a flower with your seat's number.",
                "3 phán each: All Sets, Half Flush, All Called.",
                "1 mủn each: Full Flush, All Terminals and Honors, Little Three Dragons, a bouquet of four flowers of one kind.",
                "More: Big Three Dragons 9 phán, Thirteen Orphans 13, Nine Gates and Four Closed Sets 3 mủn, All Honors, All Terminals, Little Four Winds and Four Kongs 4 mủn, Big Four Winds 8 mủn.",
                "Progressive Counting: beside a pattern worth a mủn or more, each 3-phán pattern counts as a mủn. Without one, two of them make a mủn between them and each further one is a mủn.",
                "A pattern worth a mủn or more made without a joker in the hand earns a mủn more, once. All Sets without a joker earns 1 phán.",
                "A hand that scores nothing at all is a Mosquito Hand: every player pays 1. Made without a joker, it is worth 1 mủn instead.",
            ]),
            Section(heading: "What a hand pays", body: [
                "A hand starts at half a point and doubles with every phán up to a mủn: 1, 2, 4, 8, 16, then 32 for a mủn. Each mủn after that is 32 more, and each phán left over adds 6.",
            ], bullets: [
                "On a discard, the player who threw the tile pays double and the other two pay once.",
                "Drawn yourself, all three pay double.",
                "The 6 for each phán left over is added after the doubling, so everyone pays the same for it.",
                "Robbing a kong is paid like a win on a discard, but the player whose kong it was covers what the extra phán for robbing it adds to everyone's share.",
            ]),
            Section(heading: "Paying for everyone", body: [
                "Throw a tile that was plainly dangerous and you pay the winner for all three players.",
            ], bullets: [
                "A flower or joker that is gone out on: the whole hand and a mủn more.",
                "A tile of the suit, into three or four sets of one suit on the table, if the hand is a Full Flush. The same for sets of ones and nines and All Terminals, and for sets of winds and dragons and All Honors.",
                "The third dragon, into two dragon sets on the table, for Big Three Dragons. The fourth wind, into three wind sets, for Little or Big Four Winds.",
                "Feeding the fourth of those sets, the third dragon set or the fourth wind set, if the player then draws the winning tile.",
                "With fewer than four tiles left to draw, a winning tile that nobody had thrown before.",
                "You are excused if every tile you could have thrown was as dangerous.",
            ]),
            Section(heading: "The deal", bullets: [
                "The dealer deals again after winning and after a drawn hand. Otherwise the deal passes to the right.",
                "The round's wind changes each time the deal has been all the way round.",
            ]),
            Section(heading: "Options", body: [
                "These can be chosen when you start a match. All of them are off, or at the first value given, unless you change them.",
            ], bullets: [
                "Jokers: one set (the Classic game), or two, three or four (the Modern game). Each copy of a joker then has a frame of its own shape. With them, two Anything Jokers or two Number Jokers set aside in one move are 1 mủn (9 phán before play); an Anything and a Number Joker with the same frame are 9 phán (2 mủn before play).",
                "Honor Joker: Modern game only. It stands for any wind or dragon, and is played in place of the Wind Jokers or of the Dragon Jokers.",
                "Each phán above a mủn: 6 points, 2 or 1.",
                "Bonus for each mủn: none, or 6, 10, 20 or 40 points for every mủn in the hand.",
                "Bonus for each kong: none, or 5 or 6 points, as well as the kong's phán or in place of it.",
                "Seven pairs win: Classic game only. Seven pairs are a hand worth 1 mủn, if the last tile is drawn.",
                "Discarding Flowers: three flowers thrown safely, and no joker, win at once for 1 mủn, and each further one is a mủn more.",
                "Six wins in a row: a player's sixth win running, and each after it, scores 1 mủn more.",
                "Blessing of Man: a player other than the dealer going out on their first draw scores 2 mủn.",
                "Eight Flowers: eight or more flowers set aside score 1 mủn more, ten or more 2 mủn.",
                "Bouquets by number: all four flowers with one number are a bouquet too.",
                "Robbing a bounce: the tile used to push a joker out of a pung can be gone out on by a player waiting for it.",
            ]),
            Section(heading: "Where these rules come from", body: [
                "The rules and values here are those set out by Bridget Young in \u{201C}How to Play Vietnamese Mahjong\u{201D} (Revised and Expanded Edition, 2026), which draws on accounts written in Vietnamese by players of the game. The values are the ones she gives as current. The wording here is this game's own.",
            ]),
            Section(heading: "How this game reads the rules", body: [
                "Where the book leaves something open, where it records more than one practice, or where a table does something a computer cannot, this is what the game does.",
            ], bullets: [
                "Before play, each player finishes setting aside and replacing before the next begins, the dealer first. The book has everyone replace in rounds; only the order tiles leave the back of the wall differs.",
                "Jokers may be set aside on a turn that began with a draw, a replacement tile included, and not on a turn that began by calling a tile.",
                "Jokers set aside \u{201C}at the same time\u{201D} are jokers set aside in one move.",
                "A set made by calling a tile must show at least one real tile, so that everyone can see what it is.",
                "When you pung with jokers, the game uses your real tiles first and then the jokers that stand for least.",
                "A joker pushed out of a pung scores as one set aside during play. It can be pushed out on any turn that began with a draw.",
                "A flower or joker counts as thrown safely if nobody goes out on it, even if another player calls it for a set.",
                "Hands are quick under these rules, so the level of a computer player is felt in what it does with its jokers. A Beginner sets every joker aside for its points and plays none, and throws a careless tile more often. An Intermediate player sets aside the jokers it is dealt, keeps one at a time of those it draws, and is careless now and then. An Expert weighs each one. A table of Beginners takes about 39 discards over a hand, Intermediates about 34 and Experts about 30.",
                "The game does not make you throw the jokers you were dealt at once. What matters is that none is laid down, and none is left in your hand when you go out.",
                "After three thrown safely, any later suit tile wins, not only the very next. A win at once is offered as soon as nobody has gone out on your discard, ahead of any call for it.",
                "In True No Flowers, No Leaves, a joker thrown before the third scores as one set aside during play, never at the before-play value.",
                "\u{201C}Without a joker\u{201D} means none among the tiles of the hand. Jokers set aside do not spoil it. No Flowers, No Leaves does not earn the No Jokers Bonus by itself, and the No Jokers Mosquito Hand earns nothing more.",
                "All Terminals and Honors needs both ones or nines and winds or dragons. Half Flush needs both a suit and winds or dragons.",
                "Jokers may stand for tiles in Thirteen Orphans, Seven Pairs and Nine Gates, and may stand for a tile whose four real copies are all in the hand already.",
                "Two 3-phán patterns with nothing worth a mủn beside them simply add up, and All Sets then keeps its 1 phán for having no joker.",
                "Win on Last Tile is for the player who draws it. If the last tile drawn is a flower that has to be set aside, there is nothing to replace it and the hand is a draw.",
                "A drawn hand neither adds to a run of wins nor ends it.",
                "Robbing a bounce is scored and paid like robbing a kong.",
                "The Honor Joker counts as a red joker. Set aside, it scores as the joker it is played in place of, and it takes that joker's place in the red Joker Set.",
                "A player who feeds a third dragon set or a fourth wind set pays for everyone only if the hand is then drawn. If it is won on a discard instead, the usual rules for that discard apply.",
                "You are excused from paying for everyone only if every tile you could have thrown was dangerous in the same way, and you had not begun that turn by calling a tile. The book also refuses the excuse to a player who got there by calling earlier in the hand; the game looks only at the turn in hand.",
                "If the only tiles left to throw are jokers that may not be thrown, one of them may be.",
                "Thirteen Orphans is always 13 phán. The book notes that some tables count it as 2 mủn.",
                "Scores start at nothing and may go below it. The book gives each player 300 in chips.",
                "In advanced play with False Calls Cost Points on, a wrong Mahjong costs 1 mủn (32) to each of the other players, the lighter of the two penalties the book records, and other wrong calls cost 2. The other penalties in the book are for mistakes the game does not let you make.",
                "Not included: the larger bonus for the first hand of a match to reach a mủn; the older tables of values and of payments that the book describes as history; the two rare patterns it records from single sources (Double Triplet Wait and Four Single Waits); and play with five or six players.",
            ]),
        ])

    static let british = HelpTopic(
        id: "british", title: "British", icon: "crown.fill",
        summary: "Points and doubles, one chow a hand, special hands, and everyone settles with everyone.",
        sections: [
            Section(heading: "How it differs", body: [
                "British mahjong keeps the old Chinese way of scoring. Sets score points, patterns double them, and every player's hand is scored, not only the winner's. These are the rules of the British Mah-Jong Association as clubs teach them.",
            ], bullets: [
                "Any complete hand can go out: the rules set no minimum, though a table may set one of its own in New Game. But a hand may hold only one chow, so most hands are built from pungs.",
                "Chow only from the player before you; pung and kong from anyone. You cannot take a discard to add to a pung you have already shown.",
                "Fourteen tiles are set aside as the kong box. Flowers and kongs are replaced from it. When the rest of the wall is gone, the hand is a draw and nothing is scored.",
                "A player one tile from going out has to say so: “calling”, or “fishing” when it is a special hand. The game says it for you, and marks the player's name.",
            ]),
            Section(heading: "Points", bullets: [
                "Going out: 20, and 2 more if you drew the winning tile yourself.",
                "A pung: 2 exposed, 4 concealed. A kong: 8 exposed, 16 concealed.",
                "Twice that for ones, nines, winds and dragons.",
                "A pair of dragons, of your own wind or of the wind of the round: 2.",
                "Each flower or season: 4. A chow scores nothing.",
            ]),
            Section(heading: "Doubles", body: [
                "The points are doubled once for each of these. No hand scores more than 1,000.",
            ], bullets: [
                "For every player: each set of dragons; a set of your own wind; a set of the round's wind; your own flower; your own season. All four flowers, or all four seasons, are two doubles.",
                "For the player who goes out: one suit only, with or without winds and dragons; no chows; all concealed; nothing but ones, nines, winds and dragons.",
                "For the way of going out: the last tile of the wall or the discard after it; a tile from the kong box; robbing a kong; and the original call, a hand ready after its first discard and not changed since.",
            ], tiles: [
                Example(caption: "A clean hand with no chows: two doubles before anything else", notation: "222m 555m 999m EEE CC"),
            ]),
            Section(heading: "Settling up", bullets: [
                "Each loser pays the winner what the winner's hand scored.",
                "Then the losers settle between themselves: the lower score pays the higher the difference.",
                "East pays double and is paid double.",
                "Letting off a cannon: if you throw the winning tile to a player showing three sets of one suit, of winds, of ones and nines or of green tiles, and the tile is one of those, you pay the winner for all three players and the losers do not settle.",
            ]),
            Section(heading: "Special hands", body: [
                "Nineteen special hands score a fixed amount: the limit of 1,000, or half of it. Flowers are added on top. Most must be kept concealed. A loser who was one tile from one scores two fifths of it. They are all listed under Winning Hands.",
            ], tiles: [
                Example(caption: "The Wriggling Snake", notation: "1123456789m ESWN"),
                Example(caption: "Knitting: the same numbers in two suits", notation: "1234567m 1234567p"),
                Example(caption: "The Gates of Heaven", notation: "1112345678999s 5s"),
            ]),
            Section(heading: "The deal", bullets: [
                "East keeps the deal by going out, up to three times running. When anyone else goes out, the deal passes to the right.",
                "After a drawn hand East deals again.",
            ]),
            Section(heading: "The goulash", body: [
                "Switch this on when you start a match and a drawn hand is followed by a goulash, dealt by the same East.",
            ], bullets: [
                "Four jokers join the set. A joker stands for any tile you like, in your hand or in a set you put down.",
                "Before play, everyone exchanges three tiles with the player opposite, then with the player to the right, then with the player to the left. Jokers cannot be passed.",
                "No chows are allowed, except inside a special hand.",
                "A discarded joker is dead: nobody may take it.",
                "The hand is scored as usual, with each joker counted as the tile that scores you most. There is no double for having no chows, since nobody could have one.",
            ], tiles: [
                Example(caption: "Two jokers finish this hand: one makes the pung of fives, one pairs the dragon", notation: "222m 55m 777p EEE C JJ"),
            ]),
            Section(heading: "A minimum to go out", body: [
                "The rules let any complete hand go out. A table that wants to be rid of cheap hands can say what a hand must be worth first: 100, 200, 500 or 1,000, under A hand needs at least in New Game. A hand list may suggest an amount of its own, which is offered beside them.",
            ], bullets: [
                "A hand may go out only when its whole score comes to the amount: its points with every double, flowers included, or the fixed amount of a special hand. Until it does there is no Mahjong, and the game says what the hand is worth and what it needs.",
                "At 1,000 only a hand worth the limit goes out.",
                "Hands added from a hand list that are worth less are left out of the game. One that is worth enough only while no set has been claimed is played concealed.",
                "Every hand is still scored when somebody goes out. But a player one tile from a special hand that is worth too little to go out scores nothing for fishing for it.",
            ]),
            Section(heading: "How this game reads the rules", body: [
                "These are the British Mah-Jong Association rules as set out in a club handbook. Where the handbook is silent or brief, this is what the game does.",
            ], bullets: [
                "The minimum to go out is this game's own option, not the Association's. The amount is compared with what the hand would score in full, flowers and all, since that is the figure the table settles on.",
                "With a minimum set, every claim the rules allow is still offered. The game does not work out whether a claim leaves your hand able to reach the amount.",
                "East pays double and is paid double in every settlement, including between two losers. The handbook says it only of East going out.",
                "The handbook says you may not go out unless you called on an earlier turn. Because the game calls for you the moment your hand is ready, that never stops you.",
                "“Concealed” means no set was claimed from a discard. The tile you go out on may still be a discard, except for Buried Treasure, which must be drawn.",
                "Your own flower and season go by your seat: 1 for East, 2 South, 3 West, 4 North, whatever the wind of the round.",
                "A special hand with sets exposed is worth 500. If the same tiles score more as an ordinary hand with its doubles, you are paid that instead.",
                "The five special ways of going out, from Heaven's Blessing to Twofold Fortune, are paid the limit of 1,000. The handbook lists them without a figure.",
                "Flowers on a special hand score 4 each with their own doubles, added to the fixed amount, even where that takes it past 1,000.",
                "The original call is kept only while the hand is unchanged: every tile drawn is thrown, and no kong is made.",
                "In a goulash, four joker tiles are always added (the handbook lets the 2 of Bamboo stand in where a set has none). A joker can help you claim a pung or a kong from a discard, but a kong declared from your own hand needs four real tiles. A joker cannot be a fifth copy of a tile. For a player who does not go out, each joker turns a pair into a pung.",
            ]),
        ])

    static let filipino = HelpTopic(
        id: "filipino", title: "Filipino", icon: "sun.max.fill",
        summary: "Sixteen tiles, only the three suits in play, and small extras added to every win.",
        sections: [
            Section(heading: "How it differs", body: [
                "Filipino mahjong is quick and simple to score. Everything that is not a suit tile is a flower.",
            ], bullets: [
                "Winds and dragons are flowers, like the flowers and seasons themselves. Draw one and it is set aside and replaced, so your hand only ever holds Characters, Dots and Bamboo.",
                "You hold sixteen tiles and go out on the seventeenth: five sets and a pair.",
                "Seven pairs and one set of three is a winning hand too (siete pares).",
                "Chow only from the player before you; pong and kang from anyone.",
                "A kang of four tiles you drew yourself is a secret, and stays face down. Adding a fourth tile you draw to a pong you have shown is a sagasa. You cannot take a discard for either.",
                "Going out on a discard is todas; drawing the winning tile yourself is bunot.",
            ], tiles: [
                Example(caption: "Five sets and a pair", notation: "123m 456m 789m 222p 678s 55s"),
                Example(caption: "Seven pairs and a set", notation: "1133m 5577p 2244s 99s 666p"),
            ]),
            Section(heading: "What a hand is paid", body: [
                "Going out is worth 4. Extras add 1 or 2 each. The full list is under Winning Hands.",
            ], bullets: [
                "1 each: all chows; all pongs; a concealed hand; all five sets shown; going out within the first five discards; going out with no flowers.",
                "2 each: a straight from 1 to 9 in one suit (escalera); a full flush; seven pairs.",
                "1 for the wait: back to back (two pairs, either of which would do), or a single tile that alone would finish the hand. When that single tile is the middle of a run it is called paningit.",
            ]),
            Section(heading: "Who pays", bullets: [
                "On a discard, the player who threw the tile pays double and the other two pay once.",
                "If you drew the tile yourself, all three pay double.",
            ]),
            Section(heading: "Paid at once", body: [
                "All three players pay these the moment they happen, and they are kept even if nobody goes out.",
            ], bullets: [
                "A kang made with a discard: 1. A secret, or a sagasa: 2.",
                "A hand dealt no flowers at all: 1.",
                "A thirteenth flower: 1.",
            ]),
            Section(heading: "The deal", bullets: [
                "The dealer (mano) deals again after winning. When anyone else wins, the deal passes to the right.",
                "If the wall runs out the hand is dealt again by the same dealer.",
            ]),
            Section(heading: "Options", body: [
                "Three customs can be switched on when you start a match.",
            ], bullets: [
                "Joker: after the deal a tile is turned up from the back of the wall, and for that hand every tile like it is a joker. A joker can stand for any suit tile in your hand, and can help make a pong or kang you claim. Your jokers are marked with a star. A discarded joker is dead: nobody may take it. Hold all four and you win on the spot (pop eye), paid as a plain hand drawn from the wall.",
                "Jai alai pot: every hand won earns a marker, or two for bunot. The first player to five markers collects a full stake of 4 from each of the others.",
                "Doubles double the hand: two dice are rolled for each hand, and if they match, every payment in it is doubled.",
            ]),
            Section(heading: "How this game reads the rules", body: [
                "Filipino mahjong is a house game: there is no rule book, and written accounts disagree. This is what the game does.",
            ], bullets: [
                "Going out is worth 4, with extras of 1 and 2: a full stake, a quarter and a half. Your own table may use other amounts.",
                "Payments made at once come from all three players. The written accounts give the amounts but not who pays.",
                "A secret or a sagasa is paid twice what a kang from a discard is. One written account has it the other way round.",
                "Flowers are not paid for tile by tile: only a hand with none, and a thirteenth flower. No account gives a price for a single flower.",
                "In seven pairs and a set, the set may be a pong or a run, and may be one you have already shown.",
                "The extras for your wait are given automatically; you do not have to announce the wait. Paningit takes the place of Single, not both.",
                "A quick win is one made while five or fewer tiles have been discarded in the hand, by all players together.",
                "Only one player wins on a discard: the nearest in turn after the player who threw it. A player who can go out on the tile you add for a sagasa may take it.",
                "The round's wind has no effect on play or payment.",
                "Joker: all four copies of the tile turned up are jokers, and the tile is the first suit tile from the back of the wall. A joker may be part of a pong or kang you claim, but not a run you claim. The written accounts say only that the tile “can represent any other suit tile”.",
                "Pop eye, holding all four jokers, is paid as a plain hand drawn from the wall: 4, doubled, from each player. The account that mentions it gives no amount.",
                "Jai alai: the pot is settled as a full stake of 4 from each of the other three players when someone reaches five markers. Markers beyond five are carried over.",
                "Doubles on the dice apply to that one hand, including what is paid at once during it.",
            ]),
        ])

    static let indian = HelpTopic(
        id: "indian", title: "Indian", icon: "point.3.connected.trianglepath.dotted",
        summary: "Sets that run across the suits, flowers as jokers, and the first Mahjong wins.",
        sections: [
            Section(heading: "How it differs", body: [
                "This is a race to a complete hand. Nothing is scored: the first player to call Mahjong wins the hand. What sets the game apart is that a set can run across the three suits.",
            ], bullets: [
                "A hand is four sets and a pair: fourteen tiles.",
                "Beside the pung, the chow and the kong there are two more sets. A mixed chow is three numbers in a row with one tile from each suit. A crochet, also called a knit triple, is the same number in all three suits.",
                "The pair is two identical tiles. It may instead be a knit pair, the same number in two suits, but only in a hand that also holds a crochet. The knit pair need not be the crochet's number.",
                "Winds and dragons make only pungs, kongs and pairs.",
            ], tiles: [
                Example(caption: "Mixed chow: 2, 3, 4 with one tile from each suit", notation: "2s 3p 4m"),
                Example(caption: "Crochet: the same number in all three suits", notation: "6m 6p 6s"),
                Example(caption: "Not a set: two of the three tiles are from one suit", notation: "2s 3s 4m"),
                Example(caption: "A complete hand. The sevens are a knit pair, allowed because of the crochet of sixes", notation: "6m 6p 6s 2s 3p 4m 111m EEE 7p 7s"),
            ]),
            Section(heading: "Claiming a discard", bullets: [
                "Pung or kong from anyone; chow only from the player before you. Mahjong comes before a pung or kong, and those come before a chow.",
                "A mixed chow or a crochet cannot be made with a discard. They are built from tiles you draw, and stay in your hand.",
                "The exception is the tile that finishes your hand: you may call Mahjong on any discard that completes it, whatever set it completes.",
                "A kong is four real tiles. After one you draw a tile from the back of the wall. Nothing is held back: play goes on to the last tile, and if nobody has gone out by then the hand is a draw.",
            ]),
            Section(heading: "Jokers", body: [
                "The four flowers and four seasons are the jokers. They are not set aside: they stay in your hand, marked with a star.",
            ], bullets: [
                "A joker stands for one missing tile in a pung, a chow, a mixed chow or a crochet. One joker to a set.",
                "A kong takes no joker, and nor does the pair, knit or not.",
                "A joker can help you claim a discard: one tile like it and a joker make a pung, and one tile of the run and a joker make a chow.",
                "A discarded joker is dead: nobody may take it, even to go out.",
                "Taking a joker back: on your turn, if a pung or chow on the table has a joker in it and you hold the real tile it stands for, you may swap them, as long as you put the joker straight down again with two tiles from your hand as a new pung or chow. Press Take Joker and choose. You cannot take a joker just to keep it.",
            ], tiles: [
                Example(caption: "A joker as the 3 of Bamboo", notation: "2s 1h 4s"),
                Example(caption: "A joker finishing a crochet", notation: "5m 5p 6h"),
            ]),
            Section(heading: "Fishing", body: [
                "A player who needs one tile to finish is fishing. The game marks it beside the player's name as soon as a discard leaves their hand one tile away, and takes the mark off if that changes.",
            ]),
            Section(heading: "Winning and the match", bullets: [
                "Call Mahjong on a tile you draw, or on a discard, that completes four sets and a pair.",
                "Winning a hand counts 1. The match goes to whoever has won the most hands.",
                "The deal passes to the right after every hand, whether it was won or drawn.",
            ]),
            Section(heading: "Options", bullets: [
                "Play without jokers: the flowers and seasons are left out, which leaves 136 tiles. Every set has to be made of real tiles. Nothing else changes.",
            ]),
            Section(heading: "How this game reads the rules", body: [
                "Mahjong in India is a game of house rules. This is the form with mixed chows, crochets and knit pairs, in which any four sets and a pair win. Where its rules are silent, this is what the game does.",
            ], bullets: [
                "There is no scoring in these rules. So that a match has a result, the game counts 1 for each hand won, and nothing is paid between players.",
                "The rules say you must be fishing before you may call Mahjong. The game marks fishing for you whenever your hand is one tile away, so that never stops a win, even on your first draw.",
                "You do not say which tile a joker stands for. In a chow, any tile that would complete the run can take its place: beside a 4 and a 5, either the 3 or the 6.",
                "A joker may be taken back from any player's pung or chow on the table, your own included. The rules say only “from an exposed set”.",
                "If taking a joker back completes your hand, you may call Mahjong at once.",
                "A crochet with a joker in it is still a crochet, and allows a knit pair.",
                "A hand may hold any number of chows, mixed chows and crochets.",
                "A pung on the table with a joker in it cannot be made into a kong. A tile added to a pung of real tiles may be taken by a player who goes out on it.",
                "Only one player wins on a discard: the nearest in turn after the player who threw it.",
                "You may go out on a tile you discarded or let pass earlier.",
                "A drawn hand counts for nobody. The winds of the seats and of the round have no effect.",
                "In advanced play with False Calls Cost Points on, a wrong Mahjong costs 1 to each of the other players and other wrong calls cost nothing, since a whole hand is worth only 1.",
                "Not included: the club games played in India from a list of special hands, with a different rule for each round, a goulash, a kitty and bought discards. This game plays the one form described here.",
            ]),
        ])

    static let australian = HelpTopic(
        id: "australian", title: "Australian", icon: "list.bullet.rectangle",
        summary: "Western style: the Basic Hand or a special hand from the sheet, with points for fishing.",
        sections: [
            Section(heading: "How it differs", body: [
                "This is the Western style of the game as Australian clubs play it. You do not go out with any four sets and a pair. You go out with a hand from the sheet: the Basic Hand, or one of the special hands. Winning Hands shows the whole sheet, and the strip above your tiles shows the hands you are nearest to.",
                "Press a hand in the strip to see it laid out with your own tiles: each part of the hand with the tiles you have, the ones still to come outlined in orange, and underneath the tiles that hand has no use for. It shows the nearest way to make the hand; there can be others just as near.",
                "Nobody pays anybody. Points go on your own score, for going out, for fishing, and for flowers and kongs.",
            ], bullets: [
                "144 tiles. Flowers and seasons are set aside as you draw them and replaced from the back of the wall. The suit this game calls Dots is the one Australian players call Circles.",
                "You hold thirteen tiles and go out on the fourteenth.",
                "The Basic Hand is four sets and a pair in one suit, with winds and dragons if you like. Only one of the four sets may be a chow.",
                "The special hands are fixed patterns. Many run across the suits, which the Basic Hand never does.",
            ], tiles: [
                Example(caption: "A Basic Hand: one suit, winds and dragons, one chow", notation: "111m 345m 999m EEE CC"),
                Example(caption: "Not a Basic Hand: two chows", notation: "123m 456m 999m EEE CC"),
            ]),
            Section(heading: "Words on the sheet", bullets: [
                "A run is single tiles in order, such as 1 to 7 in one suit.",
                "A mixed chow is three numbers in a row with one tile from each suit.",
                "A knitted triple is the same number in all three suits. A knitted pair is the same number in two suits.",
                "A run mixed between the suits has no two neighbours in the same suit: the tile after a Bamboo is never a Bamboo.",
                "Where the sheet says pung, a kong will do.",
            ], tiles: [
                Example(caption: "Mixed chow", notation: "2s 3p 4m"),
                Example(caption: "Knitted triple, and a knitted pair", notation: "6m 6p 6s 8m 8s"),
                Example(caption: "Gertie's Garter: 1 to 7 in two suits", notation: "1234567m 1234567s"),
                Example(caption: "Silk Road: 1 to 9 mixed between the suits, with a pung and a pair in one suit", notation: "1m 2p 3s 4m 5p 6s 7m 8p 9s 222m 55m"),
            ]),
            Section(heading: "Claiming a discard", body: [
                "Each hand on the sheet says what may be claimed on the way to it.",
            ], bullets: [
                "Concealed: every tile comes from the wall, except that the tile which completes the hand may be a discard.",
                "Pungs open: pungs and kongs may be claimed from any player.",
                "Open, which is the Basic Hand alone: pungs and kongs from any player, and its one chow from the player before you.",
                "So a claimed chow commits you to the Basic Hand, and a claimed pung rules out every concealed hand.",
                "Mahjong may be called on any discard that completes a hand open to you. Mahjong comes before a pung or kong, and those before a chow.",
                "After a kong you draw a tile from the back of the wall. Four tiles drawn from the wall and set down as a kong still count as concealed.",
                "Play goes on to the last tile of the wall.",
            ]),
            Section(heading: "Fishing", body: [
                "A player one tile from a hand on the sheet is fishing. The game marks it beside the player's name when a discard leaves their hand one tile away, and takes the mark off if that changes.",
                "Fishing scores. If the hand ends while you are fishing, because somebody else went out or because the wall ran out, you score the fishing points. You may be fishing even when every copy of the tile you need is already on the table.",
            ]),
            Section(heading: "Points", bullets: [
                "Mahjong: \(AustralianScorer.mahjong), whichever hand it is.",
                "The last tile picked from the wall yourself: \(AustralianScorer.selfPicked) more.",
                "Fishing when the hand ends: \(AustralianScorer.fishing). You score for Mahjong or for fishing, never both.",
                "Each kong: \(AustralianScorer.kong), but only if you went out or were fishing.",
                "Each flower or season with your seat's number (1 East, 2 South, 3 West, 4 North): \(AustralianScorer.ownFlower), whatever else happens.",
                "A bouquet, all four flowers or all four seasons: \(AustralianScorer.bouquet), whatever else happens.",
                "East passes to the next player after every hand, whoever won, and scores nothing extra.",
            ]),
            Section(heading: "Scoring by value", body: [
                "The points above are the flat count, in which every hand is worth the same. New Game calls it Flat, and offers another, By value, in which each hand scores its own. That is for playing with a hand list whose hands are worth different amounts, as the books most clubs use have them.",
            ], bullets: [
                "Going out scores what the hand is worth in its list. Some hands are worth less when a pung or chow was claimed on the way.",
                "Fishing scores what the dearest hand you are one tile from gives for it.",
                "A hand no list gives a value to, the Basic Hand and the rest of the sheet's own hands among them, scores the amount chosen in New Game: 100, 200, 250 or 500.",
                "Nothing is added for kongs, flowers or picking the last tile from the wall.",
                "If your tiles make more than one hand, the dearest is the one counted and crossed off.",
            ]),
            Section(heading: "A minimum to go out", body: [
                "Where hands score their own values, a table can say what a hand must be worth before it may go out, under A hand needs at least in New Game. Clubs use it to keep their players off the cheap hands.",
                "The amounts offered are the values of the hands in play, all but the lowest: with the Thompson & Maloney list and hands of no value at 250, they are 500, 1,000, 1,500 and 2,000, where 500 leaves out only the hands with no value of their own. An amount between two values would leave the same hands as the next value up, so there is nothing to type.",
            ], bullets: [
                "Each amount is shown with what a hand of that value gives for fishing, since clubs often word the rule that way. A minimum of 1,000 is the rule that a hand must fish for 400 or more.",
                "A hand list can suggest an amount, and New Game marks it as suggested. It is not set for you: whoever deals decides.",
                "A hand that can never be worth the amount is off the sheet for the match. Nobody can go out with it, be marked as fishing for it, or score for being one tile from it.",
                "A hand worth the amount only while no set has been claimed is played concealed: it is marked Concealed and a claim toward it is not offered. Its last tile may still be a discard.",
                "A hand no list gives a value to is worth the amount chosen for such hands, 500 at most. So a minimum of 1,000 or more leaves the Basic Hand out, unless a list gives it a value as the U3A Social House Rules list does.",
                "New Game says how many hands each amount leaves in play. Winning Hands shows the sheet as it is played, and says how many hands were left out.",
                "Where every hand in play is worth the same, as with the sheet's own hands alone, there is no amount to offer.",
                "If your tiles make a hand that was left out, the game says so, with what the hand is worth.",
                "In the flat count every hand is worth the same, so there is no minimum to set.",
            ]),
            Section(heading: "Crossing off", body: [
                "When you go out, that hand is crossed off your sheet for the rest of the match: you need a different one next time. That includes the Basic Hand. Each player has their own sheet, and Winning Hands marks what you have crossed off. Being one tile from a crossed-off hand is not fishing.",
            ]),
            Section(heading: "Options", bullets: [
                "Goulash after a drawn hand: when nobody goes out, the next hand opens with three exchanges of three tiles, with the player opposite, then the player on your right, then the player on your left. Play then goes on as usual.",
                "Goulash exchanges are between pairs: the second and third exchanges of a goulash are swaps between two players, as the first is. East swaps with South and West with North, then East with North and South with West.",
                "Hands can be won again: nothing is crossed off, so you may go out with the same hand as often as you can make it.",
                "Crossing off starts again each round: a hand you have gone out with is crossed off for the rest of the round only. When the round wind changes, every sheet is clear again.",
                "East stays after a drawn hand: the same player is East again when nobody went out. Otherwise East passes on after every hand.",
                "No fishing points in a drawn hand: fishing scores only in a hand somebody won. Flowers still score.",
                "Hand lists: New Game can add other hands to the sheet, such as the Thompson & Maloney list the game comes with, and can leave the sheet's own hands out. The Hand Lists topic says how.",
            ]),
            Section(heading: "How this game reads the rules", body: [
                "There is no one rule book for this game. Clubs agree on a book or write their own sheet of hands, and the sheets differ. The play and the points here follow the published rules of Mahjong WA for the Perth Mahjong Festival. The sheet is this game's own, in its own words: 48 hands gathered from Australian club lists and from the long-standing hands of the Western game.",
            ], bullets: [
                "In the flat count every hand scores the same for Mahjong. Hands are ranked as limit, half limit and so on only when you choose By value, and then by the values of the hand lists in play.",
                "Whether a hand is Concealed or Pungs open follows the list it came from where that list says, and otherwise the usual custom: hands of pungs may be claimed, hands of runs, chows and pairs may not.",
                "The game marks fishing for you. Clubs make you declare it and show a fish token, and a player who forgets scores nothing; here you cannot forget.",
                "If your tiles make more than one hand, the first of them on the sheet is counted and crossed off, except that the Basic Hand is counted only when nothing else fits. Where each hand has its own value, the dearest is counted.",
                "A claim that would leave you with no hand on your sheet still to play for is not offered. In advanced play, calling for one is refused.",
                "A hand may hold one chow that is claimed. Chows drawn from the wall are limited only by the hand you are making.",
                "In hands of seven pairs the pairs are all different, except where the sheet says otherwise. Knitted pairs and knitted triples may repeat a number.",
                "A tile added to a pung on the table may be taken by a player who goes out on it. A kong set down from the hand cannot be robbed.",
                "Only one player goes out on a discard: the nearest in turn after the player who threw it. You may go out on a tile you discarded or let pass earlier.",
                "A bouquet scores its 4 as well as the 1 for the flower in it that is your own.",
                "A round is four deals, one with each player as East. Where East stays after a drawn hand, that hand is not one of the four, so a round lasts until East has passed four times.",
                "Where crossing off starts again each round, every player's sheet is cleared together when the round wind changes, not each player's at their own turn as East.",
                "Where fishing scores nothing in a drawn hand, neither do the kongs of a player who was fishing, which in the flat count score only with it.",
                "Nothing is held back as a kong box: replacements come from the back of the wall, and the hand is drawn when the wall is gone.",
                "The goulash here is the exchange of tiles alone. No tiles are added and no kitty is kept.",
                "In a goulash the exchange with the player opposite is a swap. The other two go round the table: three tiles to the player on your right while three come from your left, then the other way. Where the exchanges are between pairs, each is a swap instead, and the pairs go by the seats of the hand about to be played. Either way, tiles you were given in one exchange may be given away in the next.",
                "In advanced play, wrong calls cost nothing, since points here only ever go on a player's own score.",
                "The minimum to go out is compared with what a hand scores for going out, not with what it gives for fishing. A club that words its rule as a fishing score means the same hands wherever fishing is two fifths of the value, as it is all through the Thompson & Maloney list.",
                "The minimum holds everyone at the table, the computer players included. A club that holds only its experienced players to it has no counterpart here; a learner plays without one.",
                "An amount remembered from an earlier game is kept only if it still means something with the lists now chosen. It comes to the next value up among the hands in play, or to no minimum if it would leave every hand in or every hand out.",
                "Not included: the count of points and doubles that the books clubs use give an ordinary hand (the British rules in this game score that way; here such a hand scores a fixed amount of your choosing); jokers, which some clubs add and on which they differ; a kitty; hands tied to a date or named for a person or a club; and timed sessions.",
            ]),
        ])

    static let handSets = HelpTopic(
        id: "hand-lists", title: "Hand Lists", icon: "square.stack.3d.up.fill",
        summary: "Add hands to any game: a list the game comes with, one passed to you, or one you make.",
        sections: [
            Section(heading: "What a hand list is", body: [
                "A hand list is a named list of hands. Each hand has a name, its tiles, a rule for what may be claimed on the way to it, and what it is worth in each game it is meant for.",
                "Every game plays as it always has until you add a list. The game comes with three, and you can make your own, change them, and pass them to other players as text.",
            ]),
            Section(heading: "Adding lists to a game", body: [
                "New Game shows the lists that have hands for the rules you have chosen. Switch on the ones you want. Your choice is remembered for each set of rules, so you only come back here when something changes.",
            ], bullets: [
                "The order matters. Where two hands have the same name, or are the same tiles under different names, the one in the list higher up is the one played, with its name and its worth. Use the arrows to move a list up or down.",
                "A list you switch on goes to the top.",
                "In the Australian and American games the sheet's own hands, or the card's own lines, are a row there too. Move a list above that row and its hands take the place of the game's where they clash. Switch the row off to play from your lists alone.",
                "Winning Hands shows the hands in play at the table, the added ones included, with what each is worth.",
                "A match keeps the hands it began with. Changing or deleting a list does not touch a match already under way.",
            ]),
            Section(heading: "What an added hand does", bullets: [
                "Australian: the hand joins the sheet. You can go out with it, fish for it, and it is crossed off when you have made it, like any other.",
                "American: the hand is a line of the card, with its worth and whether it must be concealed. Jokers go in its groups of three or more, as on any line.",
                "Every other game: the hand is a complete hand in itself, worth the amount its list gives in that game's own count: points, faan, tai, han, fan or phán. It is paid as that game pays a hand of that worth.",
                "A hand is only in the games it has a worth for. A list can serve several games, with a different worth in each.",
                "A hand of fourteen tiles is for the games played with thirteen in hand. A hand of seventeen is for Taiwanese and Filipino, where sixteen are held.",
            ]),
            Section(heading: "Looking at a list", body: [
                "Hand Lists, on the home screen and in New Game, shows every list. Open one to see its hands. Each hand is shown with an example in tiles, one of the hands that would make it, and with its description, how it may be played and what it is worth.",
                "A hand that can be made in more than one way shows an example of each, up to three. Press a hand for its parts, and for Another, which shows a different example.",
                "When such a hand wins in the Australian game, the result says only the way that was made. Every way is listed here, and in Winning Hands at the table.",
            ], bullets: [
                "An example is one hand among the many that may fit. Where a hand allows any suit or any number, the example picks one.",
                "A hand that needs five of a tile, as some American lines do, is shown with jokers for the tiles past the four there are.",
            ]),
            Section(heading: "The games' own hands", body: [
                "Two games are played from a list of their own: the Australian game from its sheet, and the American game from its card. Both are in Hand Lists, under “The games' own hands”, to read and to copy.",
                "They cannot be changed, and they are not offered in New Game, because those games already play them. A copy is yours: change a hand, switch one off, add your own. Then in New Game switch your copy on and switch the sheet's own hands, or the card's own lines, off.",
            ], bullets: [
                "The Australian sheet gives no hand a value of its own, so each hand of the list is marked as having none. It scores what every hand scores in the flat count, and the amount chosen in New Game where each hand has its own value. Give a hand of your copy a worth and it scores that.",
                "The lines of the American card have no names. In the list each is called by its part of the card and its place in it: Evens 3.",
                "The other games count patterns in a hand and have no list of whole hands to show.",
            ]),
            Section(heading: "Making and changing a list", body: [
                "Make a new list in Hand Lists, or copy one of the game's to change it: open it and choose Copy to My Lists. The lists the game comes with cannot be changed. A list of your own says so at the top, with its name in a box to type over; press a hand to change its name, its tiles or what it is worth. Changes are kept as you make them.",
                "Each hand of your own list can be switched off: open it and use Play this hand, at the top. It stays in the list as it is, marked Off, and new games are played without it until you switch it on again. To switch several, stay in the list: swipe a hand to the right on iPhone and iPad, or press and hold it (right-click on a Mac), and choose Switch Off or Switch On. On and Off at the head of the hands switch every one.",
                "A hand is built out of parts, and each part is drawn as its tiles. Under the hand are the parts there are to add: a pung, a pair, a chow, a kong, one tile, a run from 1 to 9, or tiles you pick one by one. Press one, say which tiles it may be, and it joins the hand. The count above the parts says how many tiles the hand has so far: a whole hand is 14.",
                "A tile that is settled, such as the East wind or the 5 of Dots, is drawn as itself. One that is still open is drawn with a broken line inside it: a question mark where any number will do, or the number where it is given, and the suit underneath.",
                "Press a part to change it or take it out. Press and hold it, or right-click it on a Mac, to move it earlier or later.",
                "As you build, an example of the whole hand is shown in real tiles, and Another shows a different one.",
                "There are four of each tile, and a hand can ask for more than that: four pungs of dragons, when there are three dragons. Such a hand says so where its example would be, names the part that asks too much, and cannot be played until it is put right.",
                "To take a hand out of a list, open it and choose Delete This Hand at the foot of the screen, or press and hold it in the list (right-click on a Mac) and choose Delete Hand. A hand you add and leave without a name, tiles or worth is not kept.",
                "Many hands of a list are one hand with a part changed. Duplicate This Hand, at the foot of a hand, puts a copy just below it in the list and opens the copy, ready to be changed; Duplicate in the list's press-and-hold menu does the same.",
                "Under a hand's parts, Only some tiles keeps the hand to some numbers of a suit wherever they fall: only the green Bamboos, nothing above a 4, no 1s or 9s. Choose the suit, or every suit, then press the numbers on and off. With all nine on there is no limit.",
                "A list for the British, Australian or American game can carry a suggested minimum: what a hand should be worth before it may go out, for a table that wants to be rid of cheap hands. Give it under Suggested minimum, as the amount for going out and not for fishing. New Game marks that amount among its choices under A hand needs at least. It is a suggestion: the game is dealt with no minimum unless whoever deals chooses one.",
            ], bullets: [
                "Switching a hand off leaves it out of that list only. If the same hand is in another list you have added, or is one of the game's own and those are being played, it is played from there. The Basic Hand of the Australian game is always played.",
                "Which tile a pair, pung or kong may be: one press for any tile, any numbered tile, any 1 or 9, any wind, any dragon, or any wind or dragon. Or choose more closely: a suit, then the numbers, then the winds and dragons beside them.",
                "Any suit means the part may be in any of the three, whatever the other parts are in. None leaves numbered tiles out of the part.",
                "Suit A, B and C are suits of the player's choosing: they differ from each other, and each is the same suit wherever the hand uses it. Where a hand uses one, Only some tiles also says which suits it may be.",
                "A shared number is a number that is not fixed but is the same wherever the hand uses it, such as a pung of the same number in each suit. Set a part to it with The same number as in other parts, and choose how far above it a tile is where the hand wants a number and the one two higher. The pictures mark it x, and a second and third shared number y and z. Only some tiles says which numbers it may be.",
                "Two things can still only be typed, under As text: a part that may be one set of numbers in one suit and another set in another, and a chow of shared numbers.",
                "With every number chosen, pressing one number chooses that one alone. After that each press adds a number or takes it away. Winds and dragons work the same way.",
                "A chow is any three in a row, or three you choose. Tiles you pick one by one are pressed into a row, and pressing one in the row takes it away.",
                "Under More are the rarer parts: five of a tile, numbers in a row, a mixed chow, a knitted pair or triple, and a mixed run.",
                "As text, under the parts, shows the same hand as a line of text. You can type there instead, and the parts follow. A part written there in a way the pictures cannot show, such as numbers in two different suits, is kept as it is and can still be moved or taken out.",
                "A, B and C stand for suits of the player's choosing. They differ from each other, and each is the same suit wherever its letter is used in the hand.",
                "x, y and z do the same for numbers: pungs of x in suits A, B and C are the same number in all three suits.",
                "A hand may have more than one way of being made. Each way is its own list of parts.",
                "Concealed means every tile but the last comes from the wall. Pungs may be claimed, or any pung, kong or chow may, where the hand says so. A switch says the last tile must come from the wall too.",
                "For each game, switch the hand on and give its worth. Where a game counts it, you can also give what a player left one tile away scores, and a smaller worth for a hand with a pung or chow claimed. In the Australian game a worth of 0 is a hand with no value of its own.",
            ]),
            Section(heading: "Writing a hand as text", body: [
                "Parts are separated by commas. A list of tiles on its own means every tile listed. A word in front makes it a choice of one tile from those that follow.",
            ], bullets: [
                "1-9 A, E S W N, single wind: 1 to 9 in one suit, each wind, and one more wind.",
                "pung 1 A, pung 9 A, 2-8 A, single 2-8 A: in one suit, pungs of 1 and 9, a run from 2 to 8, and one of the run paired.",
                "7 different pairs terminal honour: seven pairs, all different, of 1s, 9s, winds and dragons.",
                "chow A, chow B, chow C, pung own, pair dragon: a chow in each suit, a pung of your own wind, a pair of dragons.",
                "pung x A, pung x B, pung x C, pung honour, pair any; x 2-8: the same number in all three suits, none of them a 1 or 9.",
                "The words for how many are single, pair, pung, kong, quint and sextet. A number in front repeats the part: 4 pungs. “different” keeps the repeats to different tiles.",
                "chow A is any three in a row in that suit; chow 123 dots is those three. run 4 A is any four in a row, held as single tiles.",
                "mixed chow is three in a row, one from each suit. knitted pair and knitted triple are one number in two or three suits. mixed run 1-7 is those numbers in order with no two neighbours in the same suit.",
                "Suits are bamboo, characters and dots, or the letters A, B and C. Winds are E, S, W and N. Dragons are red, green and white.",
                "Kinds of tile: wind, dragon, honour (either), terminal (1 or 9), number (any suited tile), any, own (your own wind), flower. In a plain list write each wind, each dragon.",
                "dragon of A is the dragon that goes with suit A: Characters with Red, Bamboo with Green, Dots with White.",
                "odd and even stand for 1 3 5 7 9 and 2 4 6 8.",
                "After a semicolon, x 2-8 keeps a number letter to those numbers, and A characters dots keeps a suit letter to those suits.",
                "Also after a semicolon, a suit and then numbers keeps the whole hand to those tiles of the suit: 3 mixed chows, red green white, pair W; bamboo 2 3 4 6 8 uses only the green Bamboos. A 1-4 does the same for a suit letter, and numbers 3-7 for every suit. A long run across the suits cannot be limited this way.",
                "A hand can also be written as an American card prints it: FF 2468a 222b 888b. Add the word run for numbers that may all slide up or down together.",
            ]),
            Section(heading: "Passing a list on", body: [
                "A list is also a piece of text. Open a list and choose Share as Text or Copy as Text, and send it however you like: a message, an email, a page on a website. Whoever receives it copies the text, opens Hand Lists, and chooses Paste a List.",
                "Nothing is sent by the game itself. The text holds the whole list and nothing else.",
            ], bullets: [
                "The text starts with the line “Mahjong Atlas hand list”, then Name and About, then each hand: Hand, one Tiles line for each way of making it, Play, a Score line for each game, and a Note if there is one.",
                "A suggested minimum is a line after About that names the rules: Minimum australian: 1000.",
                "A hand that is switched off has the line Switch: off, and is still off when the text is pasted in.",
                "Play is concealed, pungs or open, with “from the wall” after it if the last tile must be drawn.",
                "A Score line names the rules and gives the worth: Score australian: 1000, fishing 400, exposed 500, exposed fishing 200. Score australian: plain is a hand with no value of its own.",
                "If pasted text cannot be read, the game says which line is wrong and why.",
            ]),
            Section(heading: "The Thompson & Maloney list", body: [
                "The first list the game comes with holds 84 hands: the special hands of the Western game as Patricia Thompson and Betty Maloney list them in The Mah Jong Player's Companion, the book most Australian clubs play from. It is for the Australian game and the British game.",
                "The hands are written here in this game's own hand language from the book's synopsis of special hands, and were checked against it line by line. The descriptions on the sheet are this game's own words.",
            ], bullets: [
                "Each hand has the value the book gives it: 500, 1,000, 1,500 or 2,000. A player left one tile from it scores two fifths of that, as in the book.",
                "The book marks the hands whose pungs may be claimed. Where it lets them be claimed at full worth, so does the list; where it halves the hand for it, so does the list.",
                "In the British game the same hands are worth 1,000 at most, the limit there.",
                "With the list above the sheet's own hands in the Australian game, 25 of the sheet's hands give way to the list's, by name or because they are the same tiles.",
                "Under the flat count the values do nothing: every hand is worth the same. Choose By value for the scoring in New Game to play for them.",
            ]),
            Section(heading: "The U3A Social House Rules list", body: [
                "The second list the game comes with is one club's own: the house values of a U3A social group that plays the Western game from Thompson and Maloney's book, as its scoring guide of December 2026 gives them. It is for the Australian game.",
                "It holds the ten hands the guide gives values of its own. The group plays the other hands as the book has them, so the list is meant to sit above the Thompson & Maloney list: switch both on in New Game, with this one higher.",
            ], bullets: [
                "Nobody pays anybody. The winner scores the hand and anyone fishing scores for that, which is By value for the scoring in New Game.",
                "Ordinary Mahjong, four sets and a pair in one suit with winds and dragons, is worth 1,000 kept concealed and 500 with a set claimed. It is the Basic Hand of this game, which takes that worth.",
                "Purity is two hands, 2,000 with four pungs and 1,500 with a chow, each halved with a set claimed. Three Great Scholars is two hands the same way, 2,000 and 1,500.",
                "Fishing is two fifths of a hand's worth, but for Buried Treasure, where the guide gives 1,000.",
                "The guide's other rules are options of the Australian game: Crossing off starts again each round, East stays after a drawn hand, No fishing points in a drawn hand, Goulash after a drawn hand, and Goulash exchanges are between pairs.",
                "The group keeps its experienced players to hands that give 400 or more for fishing. That is A hand needs at least, set to 1,000, in New Game: the hands worth 500 are left out, and a hand worth 1,000 that is halved with a set claimed is played concealed. The list suggests that amount, so New Game marks it; a learner leaves it at No minimum.",
            ]),
            Section(heading: "The Australian Scoring Games list", body: [
                "The third list the game comes with is a long one: 245 hands from a list of scoring games used in Australian club and tournament play, compiled by a Mah Jong scoring group and revised in 2026. It holds the special hands of Thompson and Maloney's book and many more that clubs have added to them. It is for the Australian game.",
                "It is meant to be played by itself: in New Game switch it on, switch the sheet's own hands off, and choose By value for the scoring. The Thompson & Maloney list is not needed with it, since the book's hands are here, some of them at other values.",
            ], bullets: [
                "Each hand is worth 500, 1,000, 1,500 or 2,000, with two fifths of that for fishing.",
                "Most hands must be kept concealed. Where the list lets a hand be played with pungs or chows claimed, it says what the hand is worth then: the same, or half.",
                "Ordinary Mahjong, four sets and a pair in one suit with winds and dragons, is worth 1,000 concealed or with sets claimed. It is the Basic Hand of this game, which takes that worth.",
                "With so many hands on the sheet there is nearly always one close by, so a hand is over sooner than from a shorter sheet. A hand needs at least, set to 1,000 in New Game, takes out the 55 hands worth 500.",
                "Where the list gives a hand two names, the first is the hand's name here and the other is in its note.",
                "Three of the list's house rules are options of the Australian game: No fishing points in a drawn hand, Goulash after a drawn hand, and Goulash exchanges are between pairs.",
            ]),
            Section(heading: "How this game reads the rules", body: [
                "Adding hands to a game raises questions no rule book answers, and the source of the list that comes with the game leaves some things open. These are the readings the game uses.",
            ], bullets: [
                "Two hands are the same when every hand of tiles that makes one also makes the other, however each was written. The game settles it by dealing a few hundred hands of each and trying them against the other. On the American card, where every reading of a line can be listed, it compares the lists exactly.",
                "Two names are the same if they differ only in capitals, accents, spaces and punctuation.",
                "A list's suggested minimum never sets itself. Where two lists in a game suggest different amounts, each is marked with its list. Under the Australian rules and on the American card a suggestion that falls between two values is marked on the next value up, which leaves the same hands; one that would leave every hand in, or none, is not shown.",
                "When a lower hand gives way because it is the same tiles, its name is kept as “also called” on the hand that stands.",
                "Within one list, the order of the hands settles a tie between two of them.",
                "When your tiles make more than one hand: in the Australian flat count, the first on the sheet is counted, and the Basic Hand only when nothing else fits. Where hands score their own values, the dearest is counted. On the American card, the dearest line.",
                "In the games with no sheet of their own, the game's usual count of the tiles and the added hand's worth are compared, and the larger is paid. The order of the lists settles clashes between lists only.",
                "That includes the British game: its own special hands stand unless an added hand of the same tiles is worth more.",
                "An added hand's worth counts toward the minimum a game asks for before a hand may go out. In Riichi it is a yaku in itself, counted at thirty fu, and thirteen han or more is a yakuman.",
                "Nothing is added to an added hand's worth for flowers, kongs or how it was won, except what the game adds to every hand when it pays.",
                "Jokers and other wild tiles do not stand in for the tiles of an added hand. The American game is the exception, where they go in groups of three or more as usual. A hand of singles and pairs earns nothing extra there for having no jokers.",
                "Where a hand says pung, a kong will do, in the games where a kong draws another tile. A part written as kong, quint or sextet is that many tiles held in the hand.",
                "Your own wind is the wind of your seat for the hand being played.",
                "Flowers can be part of a hand only in the American game. A hand that asks for them is left out everywhere else.",
                "In Sichuan an added hand cannot use the suit you gave up, and a hand that needs winds or dragons cannot be made.",
                "The Australian game always keeps its Basic Hand, even with the rest of the sheet's own hands left out. A hand of a list that is the same tiles as the Basic Hand gives way to it wherever the list stands, so that it is still counted only when nothing else fits.",
                "That list hand gives the Basic Hand its worth, though, where it has one. This is how a club gives an ordinary hand a value of its own: a hand in its list with the Basic Hand's tiles, worth say 1,000, or 500 with a set claimed. The first list to give one is the one used.",
                "A copy of the Australian sheet or the American card, played with the game's own hands off and nothing changed, plays as the game does. The copy's hands are grouped under its name, not under the sheet's headings.",
                "The game's own hands can be left out only in the Australian and American games. Elsewhere the game's rules are always in play.",
                "Australian, scored by value: going out scores the hand's worth and nothing else. A hand no list gives a worth to, the Basic Hand among them, scores the amount chosen in New Game. A worth of 0 in a list counts as none. Fishing scores what the dearest hand you are one tile from gives for it.",
                "Where a list gives no amount for fishing, it is two fifths of the hand's worth.",
                "British: a loser one tile from an added hand scores its fishing amount, if that is more than their tiles score otherwise.",
                "Computer players aim for added hands. In the games with no sheet of their own, beginners do not.",
                "Games played with hand lists, or with Australian hands at their own values, are counted under their own heading in Statistics.",
                "A hand is checked against the tiles there are. One that no tiles can make is refused. One that only jokers could make up, such as two pungs of the same tile, is kept for the American game alone: it is shown with jokers in its example, and left out of every other game.",
                "The pungs, kongs or pairs of one part that is repeated, such as 4 pungs, are different tiles unless they are pairs or single tiles that may repeat.",
                "A list holds at most 400 hands, and a hand at most twelve ways of being made. A hand that can be made in too many different ways to search is refused: name its suits and numbers more closely.",
                "The Thompson & Maloney list follows the book on which hands may have their pungs claimed, and every other hand is concealed. Where the book lets a hand hold a chow in place of a pung, as in Imperial Jade and Three Great Scholars, the chow may be claimed too.",
                "In that list the pairs of a seven-pair hand are all different unless the book lets a pair repeat, as it does for All Pair Honours, All Pair Jade and Knitting.",
                "In that list the dragon that goes with a suit, for Golden Gates and Dragon's Gates, is the one the list's other hands pair with it: Green with Bamboo, Red with Characters, White with Dots.",
                "In that list Big Robert is two hands, one for any three runs and a dearer one for runs of the same numbers. Three Great Scholars is two hands as well, one of four pungs and one with a chow, so that a club's list can value them apart.",
                "In that list the two tiles paired in Grand Sequence are different tiles of the run. In Numbers in Parallel the pung and the pair are both winds or both dragons. The pair in Ruby Jade is Bamboo. Mixed Pung, from the book's page of hands of any combination, is any four pungs and a pair, kept concealed.",
                "Left out of that list: Ordinary Mah Jong, Purity, the All Honour Hand and Concealed Mah Jong (Buried Treasure), which the book scores by counting points and doubles, not at a fixed value.",
                "The U3A Social House Rules list, where its guide leaves room: an ordinary hand with a chow is marked concealed and all from the wall for its 1,000, and is read as concealed, like the hand of four pungs.",
                "In that list Imperial Jade and Three Great Scholars have the tiles the book gives them: a pung of Green Dragons with green Bamboos, and the three dragon pungs with a fourth set and a pair in one suit. The guide's own wording of the two is looser.",
                "In that list Buried Treasure says no kongs. A list cannot forbid one, so four of a tile drawn and set down still count.",
                "Left out of that list: the guide's goulash, which adds four blank tiles that stand for any tile and limits the hands that may be played in it (the goulash here is the exchange of tiles alone); the bonuses it offers groups that play without limits; and its two tables of hands and scores from other games.",
                "The Australian Scoring Games list is written from its table of hands. Eight of its hands are left out, because they cannot be written exactly: Any Dam Thing; Tiddly Winks and South West News, a run across the suits with one of its tiles paired; Willy Nilly, Cool & Stupid and Duck Soup, runs across the suits that say which suits must fall where; and All Kong Hand and Three Kongs, which depend on kongs.",
                "In that list, Fab Ones is followed by the same hand for each other number. They are nine hands here, Fab Ones to Fab Nines. One hand is under a plainer name than the list gives it: Run, Pung & Honour Pair.",
                "In that list “five odd honours” is five different winds and dragons, as its own Five Odd Honours spells out, though its glossary counts 1s and 9s among the honours. “A mixed pair” is the same number in two suits, and “a mixed pung” the same number in all three.",
                "In that list the green Bamboos are 2, 3, 4, 6 and 8 throughout, where two of its rows give 2, 4, 5, 6 and 8. Ordinary Mahjong's pair is in the suit or is a wind or dragon, the hand being all one suit. Concealed Mah Jong is all from the wall and so kept concealed, though the list also gives it a worth with sets claimed. Island Moon is four chows in one suit and a pair of Dots.",
                "In that list Hachi Ban's three pairs, and the pung and pair of Numbers in Parallel, may be any winds or dragons, mixed or not. The pair of Three Great Scholars is in the suit of its fourth set, or is a pair of winds. The pair of Christmas at Moorefield may be any numbered tile. Mandarin is three of the winds four times each and a pair of the fourth; Crazy Monkey is all four of each dragon and a pair of your own wind.",
                "Where that list says no kongs, as for Concealed Mah Jong and Mixed Pungs, four of a tile drawn and set down still count: a list cannot forbid a kong. Where it lets chows be claimed, the Australian game's own rule still holds, that a hand may hold one claimed chow.",
                "Left out of that list's house rules: East scoring double for going out, 1,000 for all four flowers or all four seasons, and its goulash with four flower tiles made wild.",
                "Not included: the books' count of points and doubles for an ordinary hand in the Australian game; hands that depend on how the last tile came, other than from the wall; hands that depend on the wind of the round; the British game's special hands as a list of their own, since several of them depend on how the hand was won and not on its tiles; changing the hands the game comes with, other than by playing a copy; and sending lists between devices by anything but text you pass on yourself.",
            ]),
        ])

    static let americanPlay = HelpTopic(
        id: "american-play", title: "American: How to Play", icon: "play.circle.fill",
        summary: "Match a hand on the card, with jokers and the Charleston.", american: true,
        sections: [
            Section(heading: "The goal", body: [
                "Be the first to hold fourteen tiles that exactly match one of the hands printed on the card. You can see the whole card under Winning Hands, and the strip above your tiles shows which hands you are closest to.",
            ]),
            Section(heading: "The Charleston", body: [
                "Before play starts, everyone trades unwanted tiles in a ritual called the Charleston.",
            ], bullets: [
                "First Charleston (compulsory): pass three tiles right, then three across, then three left.",
                "Second Charleston (only if everyone agrees): three left, three across, three right.",
                "Courtesy pass: you and the player opposite may trade up to three tiles.",
                "On the last pass of each Charleston you may pass \"blind\": choose fewer than three of your own tiles and the rest are forwarded, unseen, from the tiles coming to you.",
                "Jokers may never be passed.",
            ]),
            Section(heading: "Your turn", body: [
                "East starts with fourteen tiles and discards. After that each player draws a tile and discards one. There are no chows in American mahjong: hands are built from pairs, pungs, kongs, quints and single tiles.",
            ]),
            Section(heading: "Calling a discard", bullets: [
                "You may call a discard to complete a pung, kong or quint. The group is exposed face-up on the table.",
                "You may call a discard for a pair or a single tile only if it gives you Mahjong.",
                "Hands marked C (concealed) cannot have any exposures, so they can only call the final tile for Mahjong.",
                "If two players call the same tile, Mahjong wins; otherwise the player next in turn gets it.",
            ]),
            Section(heading: "Jokers", bullets: [
                "A joker can replace any tile in a group of three or more.",
                "A joker can never be used in a pair or as a single tile.",
                "A discarded joker is dead and cannot be called.",
                "Joker exchange: on your turn, if you hold the real tile that a joker is standing in for in anyone's exposure, you may swap it in and take the joker.",
            ], tiles: [
                Example(caption: "A kong made with two jokers", notation: "77mJJ"),
            ]),
            Section(heading: "Ending the hand", body: [
                "The hand ends when someone declares Mahjong, or as a wall game with no winner when the tiles run out. East then passes to the next player.",
            ]),
        ])

    static let americanScoring = HelpTopic(
        id: "american-scoring", title: "American: The Card and Scoring", icon: "list.bullet.rectangle.fill",
        summary: "Reading the card, hand values and payment.", american: true,
        sections: [
            Section(heading: "Reading the card", bullets: [
                "Numbers are suit tiles. The three colours stand for three different suits, not particular ones: any suit may play any colour.",
                "F is a flower, N E W S are winds, D is a dragon and 0 is the white dragon (Soap) used as a zero.",
                "A dragon in a suit's colour must match that suit: Red with Craks, Green with Bams, White with Dots.",
                "X means the hand may be exposed; C means it must stay concealed until Mahjong.",
                "Notes such as \"any run\" or \"any like number\" tell you the numbers may slide up or down together.",
            ]),
            Section(heading: "Payment", bullets: [
                "Win on a discard: the discarder pays double the hand's value; the others pay the value.",
                "Win by drawing the tile yourself: everyone pays double.",
                "Jokerless: a winning hand with no jokers is worth double (hands in Singles & Pairs excepted, since they can never use jokers).",
            ]),
            Section(heading: "A minimum to go out", body: [
                "A table that wants to be rid of the cheaper lines can say what a line must be worth before it may go out, under A hand needs at least in New Game. The amounts offered are the values on the card above the lowest: 30, 35, 40, 45, 50 and 75 on the card as it comes.",
            ], bullets: [
                "The amount is the value printed beside the line, before anything is doubled for how the hand was won.",
                "Lines worth less are left off the card for the match. Winning Hands does not show them, the strip above your tiles leaves them out, and the computer players do not play for them.",
                "If your tiles match a line that was left off, the game says so, with what the line is worth.",
                "A hand list added to the card can suggest an amount, which New Game marks.",
                "This is the game's own option. Cards as they are published set no minimum.",
            ]),
            Section(heading: "About this card", body: [
                "The card in this app is its own House Card. It is laid out like the cards American players are used to, but the hands are original to the app.",
            ]),
        ])

    static let controls = HelpTopic(
        id: "controls", title: "Playing on Your Device", icon: "hand.tap.fill",
        summary: "Touch, mouse and keyboard controls.",
        sections: [
            Section(heading: "iPhone and iPad", bullets: [
                "Tap a tile to raise it; tap it again to lower it.",
                "Double-tap a raised tile to discard it, or press Discard.",
                "Or drag a tile onto the discards in the middle of the table and let go. A quick swipe towards them works too.",
                "Drag a tile sideways to rearrange your hand. The tiles it passes move aside to show the gap it will go into when you let go. Sort tidies it again, and is there whoever's turn it is.",
                "The strip above your tiles shows the hands you are closest to. In Chinese play it also shows what your hand is worth: its points once it is complete, or, when you are one tile away, each tile that would finish it with what the hand would then be worth: first for claiming the tile from a discard, then for drawing it yourself (\"7 points, or 8 if you draw it\"). A value too small to go out is shown in red, with what is needed. Raise a tile on your turn to see what discarding it would leave you waiting for.",
                "During the Charleston, tap the tiles you want to pass, then Pass.",
                "When you can claim a discard, the choices appear as buttons above your hand.",
            ]),
            Section(heading: "Mac", bullets: [
                "Click a tile to raise it; click again to lower it. Double-click a raised tile to discard it.",
                "Left and Right arrows move the selection; Return discards or confirms.",
                "Letter keys: P pung, K kong, C chow, M mahjong, Esc pass, H hint, S sort, J joker swap.",
                "Drag a tile sideways to rearrange, or onto the discards to throw it.",
                "The Game menu has New Game, Hands, Winning Hands, the Tile Guide and Statistics.",
            ]),
            Section(heading: "Advanced play: calling tiles yourself", body: [
                "Normally the game offers Chow, Pung, Kong or Mahjong only when you can actually make that call. Switch on Call Tiles Yourself in Settings and it stops helping: you have to follow the table and speak up.",
            ], bullets: [
                "After every discard you get a few seconds to call it. The bar under the buttons shows the time running out. Do nothing, or press Pass, and play moves on.",
                "The call buttons are the same every time, whether or not you can use the tile.",
                "On your own turn, Mahjong and Kong (or Joker, in American play) are always offered. For a kong or a joker swap, raise the tile first if there is more than one possibility. Indian play with jokers offers Joker as well as Kong, and shows the ways to take a joker back for you to choose from.",
                "A call you cannot make is refused and you are told why. There is no penalty unless you switch on False Calls Cost Points in Settings. Then a wrong Mahjong pays 10 points to each of the other players, and any other wrong call pays 2 to each. Being told to raise a tile first is not a false call.",
                "The window is longer at a relaxed pace and shorter at a fast one.",
            ]),
            Section(heading: "After a hand", bullets: [
                "The result shows the winning tiles, what they scored and what each player won or lost.",
                "When a hand ends, the result says which hand of the match it was, such as hand 10 of 16, and shows the winner's tiles in the order of the hand that was made: the sets on the table first, then the tiles in the hand set by set, or part by part for a hand from a sheet, a card or a hand list. The centre of the table says which hand it is while you play.",
                "Breakdown shows every player's tiles set by set, what each hand scored line by line, and every payment with what it was for. Where the rules give a set a value of its own (points in British play, fu in riichi) the value is under the set. Under the other rules a set scores nothing by itself, and the patterns the hand holds are listed instead.",
                "The tiles are grouped the way the hand was counted. When the same tiles can be read in more than one way, the game uses the reading worth the most.",
                "Under Chinese Official, Hong Kong, Taiwanese, Singaporean, Vietnamese, riichi, Sichuan and Filipino rules, only the hand that goes out is scored, but the breakdown also counts each of the other hands as it stood. This partial count is not a score: nobody is paid for it, and it changes nothing in the match. It is there to show how far along a hand was.",
                "The partial count takes two things: the finished sets, on the table or complete in the hand, and the flowers or other bonus tiles set aside. A pattern counts when every set that makes it is there, so a pung of dragons counts, and so do two finished chows that go together. Nothing counts that needs the whole hand (one suit, all pungs, all chows), that needs the pair, or that depends on how a hand goes out, such as drawing the last tile yourself or having claimed nothing. In Hong Kong play the faan for having no flowers is left out for the same reason.",
                "Tiles in the hand that can be read more than one way are read the way that counts for most in the partial count, and among those the way with the most finished sets. A hand that held nothing of this kind says so. Chinese Official flowers are in the count, though they do not help a hand reach the 8 points it needs to go out.",
                "In riichi the partial count is in han, and no fu are worked out. It takes the yaku that finished sets make by themselves: a pung of dragons or of the seat or round wind, three concealed pungs, three kongs, the three-colour chows and pungs, the straight, and twin chows in a concealed hand. Big Three Dragons, Big Four Winds, four concealed pungs and four kongs count as the yakuman they are, and alone. A riichi already declared counts, because it has been made and paid for. Dora count only where they lie in a finished set, red fives included, and are listed even though dora alone never let a hand go out. Ura dora are not counted.",
                "In Sichuan play the one thing finished sets can bring is a root: all four of a tile in finished sets, as a kong or as a pung with the fourth in a chow. In Filipino play it is a pure straight: three finished runs from 1 to 9 in one suit. Kangs and flowers were paid for at once during the hand, so they are not counted again. Under these two rules most unfinished hands count for nothing.",
                "In Vietnamese play the partial count takes the flowers and jokers set aside, which score whatever the hand, and the sets that score by themselves: dragons, the seat and round winds, and kongs. Three dragon sets count as Big Three Dragons and four wind sets as Big Four Winds.",
                "This game's reading: there is no partial count under the other rules. British and Australian play already score every hand. Indian play adds nothing up, and the American card pays only for a finished hand.",
                "Under every set of rules, a hand that did not go out also says how many tiles it still needed for a complete hand of any kind, and names the hands or scoring patterns it was closest to. These are the ones the strip above your tiles shows during play, counted the same way, so a pattern can be further off than a plain complete hand. The count looks only at the shape of the hand: in Chinese Official play a complete hand still needs 8 points to go out.",
                "A player who was one tile from a complete hand is shown with the tiles that would have finished it. These are the tiles that complete the hand's shape: where a hand needs a minimum to go out, some of them might not have been enough.",
                "Review the Play, at the top of a breakdown, steps through the hand from the deal with every player's tiles face up. A step is usually one discard, anything called on it, and the next player's draw. The tile just thrown and the tile just drawn are outlined in orange. The arrows move one step, the slider moves anywhere, and the end buttons go to the deal and to the finish.",
                "Beside each player, Review the Play says how many tiles the hand is from complete, or Ready with the tiles it is waiting for, and the step says when a player becomes ready. Ready means one tile from a complete shape, whatever it would score. The page shows what was held, drawn and thrown. It does not judge a discard or say what would have been better.",
                "The play is kept with the match for every hand finished in this version of the game or a later one. A hand finished in an earlier version has no Review the Play.",
                "Hands lists the match so far, hand by hand. Choose a hand to open its breakdown.",
                "Statistics, on the home screen, counts the hands and matches you have played under each set of rules, and keeps the ten best hands you have won under each, with their tiles. They are ranked by what the hand was worth, then by what it added to your score. Settings can clear them.",
            ]),
            Section(heading: "Help while you play", bullets: [
                "Hint asks the expert computer player what it would do.",
                "The strip above your tiles shows the hands or scoring patterns you are closest to. You can turn it off in Settings. Press one to see it laid out with your own tiles: each part of the hand with the tiles you have, the ones still to come outlined in orange, and underneath the tiles that hand has no use for. It shows the nearest way to make the hand; there can be others just as near. A question mark stands for a tile that could be any of a great many, as when a set has only its first tile. The number of tiles away counts every tile still to come, so a hand that keeps to one suit is further off than its sets alone suggest when few of that suit are held.",
                "To play for one of those hands, press it and tick Aim for this hand. Your tiles are then kept in that hand's order, part by part, with the tiles it has no use for at the end and faded. The hand moves to the front of the strip, followed by the tiles it still needs and how many of each you have not yet seen. Hint advises for that hand alone, and when a discard is offered the game says whether calling it fits the hand or would rule it out. In the Charleston the faded tiles are the ones to pass. You cannot drag tiles into a different order or use Sort while a hand is chosen, though you can still drag a tile to the discards. The choice lasts until you untick it, press the cross on the hand in the strip, choose another hand, or the hand ends. It is also let go if the sets on your table put the hand out of reach.",
                "Sometimes any of several tiles would serve the hand equally: with six of seven pairs and two odd tiles, either could become the last pair. The one kept is the one with more copies you have not yet seen, counting the discards and the sets on the table, and the other is faded. If they are level, the tile that comes first in the usual order is kept, and you lose nothing by keeping the other instead. The same goes for the odd tile a hand of sets keeps to grow its pair from.",
                "A faded tile is one the chosen hand does not need, in the nearest way of making it with your tiles. It is not advice that the tile is safe to throw: what the other players are collecting is not taken into account. Nor is the chosen hand necessarily the best one to play for. The strip goes on showing the others, so you can change.",
                "The menu button on the table opens the rules, the list of winning hands, the Tile Guide and the hands played so far without leaving the game.",
            ]),
        ])
}
