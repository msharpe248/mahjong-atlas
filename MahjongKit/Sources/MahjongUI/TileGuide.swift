import SwiftUI
import MahjongCore

/// What each tile is called: English, Chinese with pinyin, and the American table name.
struct TileGuideEntry: Identifiable, Hashable {
    var face: TileFace
    var english: String
    var chinese: String
    var pinyin: String
    /// The name used at an American table, when it differs from the English one.
    var american: String?

    var id: Int { face.index }

    struct Group: Identifiable, Hashable {
        var title: String
        var note: String
        var entries: [TileGuideEntry]
        var id: String { title }
    }

    private static let numerals = ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
    private static let numeralPinyin = ["yī", "èr", "sān", "sì", "wǔ", "liù", "qī", "bā", "jiǔ"]

    private static func suit(_ suit: Suit, glyph: String, pinyin: String, american: String) -> [TileGuideEntry] {
        (1...9).map { rank in
            let face = TileFace(index: suit.rawValue * 9 + rank - 1)
            return TileGuideEntry(face: face, english: face.name(), chinese: numerals[rank - 1] + glyph,
                                  pinyin: numeralPinyin[rank - 1] + " " + pinyin, american: "\(rank) \(american)")
        }
    }

    private static func honors(_ first: Int, _ names: [(String, String, String?)]) -> [TileGuideEntry] {
        names.enumerated().map { i, n in
            let face = TileFace(index: first + i)
            return TileGuideEntry(face: face, english: face.name(), chinese: n.0, pinyin: n.1, american: n.2)
        }
    }

    static let groups: [Group] = [
        Group(title: "Characters",
              note: "The Chinese numeral for 1 to 9 above 萬, \u{201C}ten thousand\u{201D}. American players call them Craks.",
              entries: suit(.characters, glyph: "萬", pinyin: "wàn", american: "Crak")),
        Group(title: "Dots",
              note: "Count the circles. Also called Circles or Coins.",
              entries: suit(.dots, glyph: "餅", pinyin: "bǐng", american: "Dot")),
        Group(title: "Bamboo",
              note: "Count the sticks. The 1 is drawn as a bird. American players call them Bams.",
              entries: suit(.bamboo, glyph: "條", pinyin: "tiáo", american: "Bam")),
        Group(title: "Winds",
              note: "Four of each. A wind tile shows the character for its compass direction.",
              entries: honors(27, [("東", "dōng", "East"), ("南", "nán", "South"), ("西", "xī", "West"), ("北", "běi", "North")])),
        Group(title: "Dragons",
              note: "Four of each. The white dragon is a blank or framed tile; American players call it Soap and also use it as a zero.",
              entries: honors(31, [("紅中", "hóng zhōng", "Red"), ("發財", "fā cái", "Green"), ("白板", "bái bǎn", "Soap")])),
        Group(title: "Flowers",
              note: "One of each. In Chinese play each is a bonus point; in American play all eight flowers and seasons count as the same tile, Flower. In Indian play they are the jokers.",
              entries: honors(34, [("梅", "méi", "Flower"), ("蘭", "lán", "Flower"), ("菊", "jú", "Flower"), ("竹", "zhú", "Flower")])),
        Group(title: "Seasons",
              note: "One of each. They behave exactly like the flowers.",
              entries: honors(38, [("春", "chūn", "Flower"), ("夏", "xià", "Flower"), ("秋", "qiū", "Flower"), ("冬", "dōng", "Flower")])),
        Group(title: "Animals",
              note: "Singaporean sets only, one of each. They are bonus tiles like the flowers. The cat catches the mouse and the rooster eats the centipede: holding either pair is paid at once.",
              entries: honors(43, [("貓", "māo", nil), ("鼠", "shǔ", nil), ("雞", "jī", nil), ("蜈蚣", "wú gōng", nil)])),
        Group(title: "Joker",
              note: "American sets have eight jokers, which can stand in for any tile in a group of three or more. A British goulash adds four, which can stand for any tile at all. Indian play has no joker tile of its own: the flowers and seasons are its jokers.",
              entries: [TileGuideEntry(face: .joker, english: "Joker", chinese: "百搭", pinyin: "bǎi dā", american: nil)]),
        Group(title: "Kings and queens",
              note: "Vietnamese sets only, one of each. They are flowers of two more kinds: a tile scores for the player whose seat has its number, 1 East, 2 South, 3 West, 4 North.",
              entries: honors(47, [("皇", "huáng", nil), ("皇", "huáng", nil), ("皇", "huáng", nil), ("皇", "huáng", nil),
                                   ("后", "hòu", nil), ("后", "hòu", nil), ("后", "hòu", nil), ("后", "hòu", nil)])),
        Group(title: "Vietnamese jokers",
              note: "Each stands for one kind of tile only: any tile, a dot, a bamboo, a character, a wind, a dragon, or any suit tile. The blue ones are the Anything, Dot, Bamboo and Character Jokers; the rest are red. The Big Flower comes with the red jokers but is a flower worth more than the others, and stands for nothing. The Honor Joker, for any wind or dragon, is played only with more than one set of jokers, where each copy of a joker has a frame of its own shape. The second name is the Vietnamese one.",
              entries: [("Tổng", 55), ("Thùng", 56), ("Soọc", 57), ("Màn", 58), ("Đại Hoa", 59), ("Hỉ", 60), ("Nguyên", 61), ("Hợp", 62), ("Nhị Khẩu", 63)].map { name, index in
                  let face = TileFace(index: index)
                  return TileGuideEntry(face: face, english: face.name(), chinese: face.limitedJoker?.glyph ?? "花", pinyin: name, american: nil)
              }),
    ]
}

/// The tile guide: every tile with its names, for players who do not read the characters.
struct TileGuideView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var settings = app.settings
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Show numbers and wind letters on the tiles", isOn: $settings.showIndices)
                        .font(.headline)
                    Text("Adds the English number to the corner of every suit tile and N, E, S or W to the winds, here and at the table.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                ForEach(TileGuideEntry.groups) { group in
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(group.title).font(.title3.bold())
                            Text(group.note).font(.subheadline).foregroundStyle(.secondary)
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 172), spacing: 10, alignment: .topLeading)], alignment: .leading, spacing: 10) {
                            ForEach(group.entries) { entry in
                                cell(entry)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: 760, alignment: .leading)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Tile Guide")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private func cell(_ entry: TileGuideEntry) -> some View {
        HStack(alignment: .center, spacing: 10) {
            TileView(face: entry.face, width: 44, style: app.tileStyle, showIndex: app.settings.showIndices, american: false)
                .shadow(color: .black.opacity(0.2), radius: 1.5, y: 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.english).font(.system(size: 15, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(entry.chinese)  \(entry.pinyin)").font(.system(size: 13)).foregroundStyle(.secondary)
                if let american = entry.american, american != entry.english {
                    Text(american).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(8)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.english), \(entry.pinyin)\(entry.american.map { $0 == entry.english ? "" : ", American name \($0)" } ?? "")")
        .accessibilityIdentifier("guide-tile")
    }
}
