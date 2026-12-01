import Foundation

/// The 81 scoring patterns ("fans") of Chinese Official mahjong, highest value first.
public enum Fan: Int, CaseIterable, Codable, Sendable, Identifiable {
    // 88
    case bigFourWinds, bigThreeDragons, allGreen, nineGates, fourKongs, sevenShiftedPairs, thirteenOrphans
    // 64
    case allTerminals, littleFourWinds, littleThreeDragons, allHonors, fourConcealedPungs, pureTerminalChows
    // 48
    case quadrupleChow, fourPureShiftedPungs
    // 32
    case fourPureShiftedChows, threeKongs, allTerminalsAndHonors
    // 24
    case sevenPairs, greaterHonorsAndKnittedTiles, allEvenPungs, fullFlush, pureTripleChow, pureShiftedPungs
    case upperTiles, middleTiles, lowerTiles
    // 16
    case pureStraight, threeSuitedTerminalChows, pureShiftedChows, allFives, triplePung, threeConcealedPungs
    // 12
    case lesserHonorsAndKnittedTiles, knittedStraight, upperFour, lowerFour, bigThreeWinds
    // 8
    case mixedStraight, reversibleTiles, mixedTripleChow, mixedShiftedPungs, chickenHand, lastTileDraw
    case lastTileClaim, outWithReplacementTile, robbingTheKong, twoConcealedKongs
    // 6
    case allPungs, halfFlush, mixedShiftedChows, allTypes, meldedHand, twoDragonPungs
    // 4
    case outsideHand, fullyConcealedHand, twoMeldedKongs, lastTile
    // 2
    case dragonPung, prevalentWind, seatWind, concealedHand, allChows, tileHog, doublePung
    case twoConcealedPungs, concealedKong, allSimples
    // 1
    case pureDoubleChow, mixedDoubleChow, shortStraight, twoTerminalChows, pungOfTerminalsOrHonors
    case meldedKong, oneVoidedSuit, noHonors, edgeWait, closedWait, singleWait, selfDrawn, flowerTiles

    public var id: Int { rawValue }

    public var points: Int {
        switch rawValue {
        case ...Fan.thirteenOrphans.rawValue: return 88
        case ...Fan.pureTerminalChows.rawValue: return 64
        case ...Fan.fourPureShiftedPungs.rawValue: return 48
        case ...Fan.allTerminalsAndHonors.rawValue: return 32
        case ...Fan.lowerTiles.rawValue: return 24
        case ...Fan.threeConcealedPungs.rawValue: return 16
        case ...Fan.bigThreeWinds.rawValue: return 12
        case ...Fan.twoConcealedKongs.rawValue: return 8
        case ...Fan.twoDragonPungs.rawValue: return 6
        case ...Fan.lastTile.rawValue: return 4
        case ...Fan.allSimples.rawValue: return 2
        default: return 1
        }
    }

    private var info: (name: String, chinese: String, text: String, example: String?) {
        switch self {
        case .bigFourWinds: ("Big Four Winds", "大四喜", "Pungs or kongs of all four winds.", "EEE SSS WWW NNN 55m")
        case .bigThreeDragons: ("Big Three Dragons", "大三元", "Pungs or kongs of all three dragons.", "CCC FFF PPP 234m 88p")
        case .allGreen: ("All Green", "绿一色", "Only 2, 3, 4, 6, 8 of bamboo and green dragons.", "234s 234s 666s 888s FF")
        case .nineGates: ("Nine Gates", "九莲宝灯", "A concealed 1112345678999 in one suit, won on any tile of that suit.", "1112345678999m 5m")
        case .fourKongs: ("Four Kongs", "四杠", "Four kongs, melded or concealed.", "2222m 5555p 7777s EEEE 99m")
        case .sevenShiftedPairs: ("Seven Shifted Pairs", "连七对", "Seven consecutive pairs in one suit.", "22m 33m 44m 55m 66m 77m 88m")
        case .thirteenOrphans: ("Thirteen Orphans", "十三幺", "One of every terminal and honor, with any one of them doubled.", "19m 19p 19s ESWN CFP 1m")
        case .allTerminals: ("All Terminals", "清幺九", "Only 1s and 9s.", "111m 999m 111p 999p 99s")
        case .littleFourWinds: ("Little Four Winds", "小四喜", "Three wind pungs and a pair of the fourth wind.", "EEE SSS WWW NN 234m")
        case .littleThreeDragons: ("Little Three Dragons", "小三元", "Two dragon pungs and a pair of the third dragon.", "CCC FFF PP 123m 678p")
        case .allHonors: ("All Honors", "字一色", "Only winds and dragons.", "EEE SSS WWW CCC FF")
        case .fourConcealedPungs: ("Four Concealed Pungs", "四暗刻", "Four pungs or kongs made without claiming a discard.", "222m 444p 666s 888s NN")
        case .pureTerminalChows: ("Pure Terminal Chows", "一色双龙会", "Two 123s, two 789s and a pair of 5s, all in one suit.", "123m 123m 789m 789m 55m")
        case .quadrupleChow: ("Quadruple Chow", "一色四同顺", "Four identical chows.", "234p 234p 234p 234p 99m")
        case .fourPureShiftedPungs: ("Four Pure Shifted Pungs", "一色四节高", "Four pungs in one suit, each one number higher than the last.", "333m 444m 555m 666m 22s")
        case .fourPureShiftedChows: ("Four Pure Shifted Chows", "一色四步高", "Four chows in one suit, each shifted up by one or by two.", "123s 234s 345s 456s 99p")
        case .threeKongs: ("Three Kongs", "三杠", "Three kongs.", "2222m 6666p 9999s 345m WW")
        case .allTerminalsAndHonors: ("All Terminals and Honors", "混幺九", "Only 1s, 9s and honor tiles.", "111m 999p EEE CCC 99s")
        case .sevenPairs: ("Seven Pairs", "七对", "Seven pairs. Four of a kind counts as two pairs.", "11m 44m 88p 22s 77s EE CC")
        case .greaterHonorsAndKnittedTiles: ("Greater Honors and Knitted Tiles", "七星不靠", "All seven honors plus seven different tiles from the knitted sequences 147, 258, 369.", "ESWN CFP 147m 28p 39s")
        case .allEvenPungs: ("All Even Pungs", "全双刻", "Pungs and a pair of even numbers only.", "222m 444m 666p 888s 44s")
        case .fullFlush: ("Full Flush", "清一色", "Every tile from the same suit.", "123m 345m 567m 999m 22m")
        case .pureTripleChow: ("Pure Triple Chow", "一色三同顺", "Three identical chows.", "456s 456s 456s 123m 88p")
        case .pureShiftedPungs: ("Pure Shifted Pungs", "一色三节高", "Three pungs in one suit, each one number higher.", "444p 555p 666p 123m 99s")
        case .upperTiles: ("Upper Tiles", "全大", "Only 7s, 8s and 9s.", "789m 789p 777s 888s 99p")
        case .middleTiles: ("Middle Tiles", "全中", "Only 4s, 5s and 6s.", "456m 456p 444s 555s 66p")
        case .lowerTiles: ("Lower Tiles", "全小", "Only 1s, 2s and 3s.", "123m 123p 111s 222s 33p")
        case .pureStraight: ("Pure Straight", "清龙", "123, 456 and 789 in one suit.", "123m 456m 789m 222p 55s")
        case .threeSuitedTerminalChows: ("Three-Suited Terminal Chows", "三色双龙会", "123 and 789 in two suits, with a pair of 5s in the third.", "123m 789m 123p 789p 55s")
        case .pureShiftedChows: ("Pure Shifted Chows", "一色三步高", "Three chows in one suit, each shifted up by one or by two.", "123m 345m 567m 222p 99s")
        case .allFives: ("All Fives", "全带五", "Every set and the pair contains a 5.", "345m 456p 555s 567s 55p")
        case .triplePung: ("Triple Pung", "三同刻", "Pungs of the same number in all three suits.", "444m 444p 444s 123m 99s")
        case .threeConcealedPungs: ("Three Concealed Pungs", "三暗刻", "Three pungs or kongs made without claiming a discard.", "222m 555p 888s 123m 99p")
        case .lesserHonorsAndKnittedTiles: ("Lesser Honors and Knitted Tiles", "全不靠", "Fourteen different tiles drawn from the honors and the knitted sequences 147, 258, 369.", "ESWN CP 147m 25p 369s")
        case .knittedStraight: ("Knitted Straight", "组合龙", "147 in one suit, 258 in another and 369 in the third.", "147m 258p 369s 456m EE")
        case .upperFour: ("Upper Four", "大于五", "Only 6s, 7s, 8s and 9s.", "678m 789m 666p 789s 88p")
        case .lowerFour: ("Lower Four", "小于五", "Only 1s, 2s, 3s and 4s.", "123m 234m 444p 123s 22p")
        case .bigThreeWinds: ("Big Three Winds", "三风刻", "Pungs or kongs of three winds.", "EEE SSS WWW 456m 99p")
        case .mixedStraight: ("Mixed Straight", "花龙", "123, 456 and 789, each in a different suit.", "123m 456p 789s 222m 55p")
        case .reversibleTiles: ("Reversible Tiles", "推不倒", "Only tiles that look the same upside down: 1 2 3 4 5 8 9 dots, 2 4 5 6 8 9 bamboo, white dragon.", "123p 444p 888p 456s PP")
        case .mixedTripleChow: ("Mixed Triple Chow", "三色三同顺", "The same chow in all three suits.", "345m 345p 345s 111p 99s")
        case .mixedShiftedPungs: ("Mixed Shifted Pungs", "三色三节高", "Three pungs in three suits, each one number higher.", "333m 444p 555s 123m 99p")
        case .chickenHand: ("Chicken Hand", "无番和", "A winning hand that scores nothing else (flowers aside).", nil)
        case .lastTileDraw: ("Last Tile Draw", "妙手回春", "Winning by drawing the very last tile of the wall.", nil)
        case .lastTileClaim: ("Last Tile Claim", "海底捞月", "Winning on the discard that follows the last tile of the wall.", nil)
        case .outWithReplacementTile: ("Out with Replacement Tile", "杠上开花", "Winning on the replacement tile drawn after a kong.", nil)
        case .robbingTheKong: ("Robbing the Kong", "抢杠和", "Winning on the tile another player adds to a melded pung.", nil)
        case .twoConcealedKongs: ("Two Concealed Kongs", "双暗杠", "Two concealed kongs.", "2222m 7777p 345s 678s EE")
        case .allPungs: ("All Pungs", "碰碰和", "Four pungs or kongs and a pair.", "222m 555p 777s EEE 99m")
        case .halfFlush: ("Half Flush", "混一色", "One suit plus honor tiles.", "123m 456m 789m EEE CC")
        case .mixedShiftedChows: ("Mixed Shifted Chows", "三色三步高", "Three chows in three suits, each shifted up by one.", "123m 234p 345s 777p EE")
        case .allTypes: ("All Types", "五门齐", "All three suits, winds and dragons.", "123m 456p 789s EEE CC")
        case .meldedHand: ("Melded Hand", "全求人", "Four melded sets, won on a discard for the pair.", "123m 456p 777s EEE 99m")
        case .twoDragonPungs: ("Two Dragon Pungs", "双箭刻", "Two pungs or kongs of dragons.", "CCC FFF 123m 456p 99s")
        case .outsideHand: ("Outside Hand", "全带幺", "Every set and the pair contains a terminal or honor.", "123m 789p 111s EEE 99m")
        case .fullyConcealedHand: ("Fully Concealed Hand", "不求人", "No melded sets, won by self-draw.", nil)
        case .twoMeldedKongs: ("Two Melded Kongs", "双明杠", "Two kongs, at least one of them melded.", "2222m 7777p 345s 678s EE")
        case .lastTile: ("Last Tile", "和绝张", "Winning on a tile when the other three are already visible on the table.", nil)
        case .dragonPung: ("Dragon Pung", "箭刻", "A pung or kong of dragons.", "CCC")
        case .prevalentWind: ("Prevalent Wind", "圈风刻", "A pung or kong of the round wind.", "EEE")
        case .seatWind: ("Seat Wind", "门风刻", "A pung or kong of your own seat wind.", "SSS")
        case .concealedHand: ("Concealed Hand", "门前清", "No melded sets, won on a discard.", nil)
        case .allChows: ("All Chows", "平和", "Four chows and a pair that is not an honor.", "123m 456m 345p 678s 22p")
        case .tileHog: ("Tile Hog", "四归一", "All four of a tile used without declaring a kong.", "111m 123m")
        case .doublePung: ("Double Pung", "双同刻", "Pungs of the same number in two suits.", "333m 333p")
        case .twoConcealedPungs: ("Two Concealed Pungs", "双暗刻", "Two pungs made without claiming a discard.", "222m 555p")
        case .concealedKong: ("Concealed Kong", "暗杠", "A kong of four tiles you drew yourself.", "7777p")
        case .allSimples: ("All Simples", "断幺", "No 1s, 9s or honors.", "234m 456m 345p 678s 22p")
        case .pureDoubleChow: ("Pure Double Chow", "一般高", "Two identical chows.", "345m 345m")
        case .mixedDoubleChow: ("Mixed Double Chow", "喜相逢", "The same chow in two suits.", "345m 345p")
        case .shortStraight: ("Short Straight", "连六", "Two consecutive chows in one suit.", "123m 456m")
        case .twoTerminalChows: ("Two Terminal Chows", "老少副", "123 and 789 in one suit.", "123m 789m")
        case .pungOfTerminalsOrHonors: ("Pung of Terminals or Honors", "幺九刻", "A pung of 1s, 9s or a wind that is not your seat or the round wind.", "111m")
        case .meldedKong: ("Melded Kong", "明杠", "A kong made by claiming a discard or adding to a melded pung.", "7777p")
        case .oneVoidedSuit: ("One Voided Suit", "缺一门", "Only two of the three suits.", nil)
        case .noHonors: ("No Honors", "无字", "No winds or dragons.", nil)
        case .edgeWait: ("Edge Wait", "边张", "Waiting only for a 3 to finish 1-2 or a 7 to finish 8-9.", "12m 3m")
        case .closedWait: ("Closed Wait", "坎张", "Waiting only for the middle tile of a chow.", "46m 5m")
        case .singleWait: ("Single Wait", "单钓将", "Waiting only for the tile that completes the pair.", "5m 5m")
        case .selfDrawn: ("Self-Drawn", "自摸", "Winning on a tile you drew yourself.", nil)
        case .flowerTiles: ("Flower Tiles", "花牌", "One point per flower. Flowers do not count toward the 8-point minimum.", nil)
        }
    }

    public var name: String { info.name }
    public var chineseName: String { info.chinese }
    public var summary: String { info.text }
    /// Example tiles in compact notation, if the pattern can be pictured.
    public var example: String? { info.example }
}

public struct FanCount: Codable, Sendable, Hashable, Identifiable {
    public var fan: Fan
    public var count: Int
    public var id: Int { fan.rawValue }
    public var points: Int { fan.points * count }
}
