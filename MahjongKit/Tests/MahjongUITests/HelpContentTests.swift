import Foundation
import Testing
@testable import MahjongCore
@testable import MahjongUI

@Suite struct HelpContentTests {
    /// Rule sets whose rules vary from table to table, or whose written sources leave things
    /// open. Each one's help topic has to end by saying which reading the game uses.
    private let topics = ["hong-kong", "taiwanese", "riichi", "sichuan", "singaporean", "vietnamese", "british", "filipino", "indian", "australian", "hand-lists"]

    @Test func everyRuleSetWithOpenQuestionsSaysHowTheGameReadsThem() throws {
        for id in topics {
            let topic = try #require(HelpTopic.all.first { $0.id == id }, "no help topic \(id)")
            let last = try #require(topic.sections.last)
            #expect(last.heading == "How this game reads the rules", "\(topic.title) should end with the game's readings")
            #expect(last.bullets.count >= 3)
        }
    }

    @Test func everyRuleSetHasAHelpTopic() {
        // Chinese Official and American each have a pair of topics, for play and for scoring.
        #expect(HelpTopic.all.count >= RuleSet.allCases.count)
        #expect(HelpTopic.all.contains { $0.id == "chinese-scoring" })
        #expect(Set(HelpTopic.all.map(\.id)).count == HelpTopic.all.count)
    }

    @Test func everyExampleInHelpIsMadeOfRealTiles() {
        for topic in HelpTopic.all {
            for section in topic.sections {
                for example in section.tiles {
                    #expect(!TileFace.parse(example.notation).isEmpty, "\(topic.title): “\(example.caption)” shows no tiles")
                }
            }
        }
    }

    @Test func theAppsOwnLinksPointAtTheSiteAndTheIssueTracker() {
        #expect(AppInfo.website.absoluteString == "https://irendi.com/mahjong/")
        #expect(AppInfo.privacyPolicy.absoluteString == "https://irendi.com/mahjong/privacy.html")
        #expect(AppInfo.source.absoluteString == "https://github.com/msharpe248/mahjong-atlas")
        #expect(AppInfo.issues.absoluteString == AppInfo.source.absoluteString + "/issues")
        #expect(AppInfo.name == "Mahjong Atlas" && AppInfo.supportEmail.hasSuffix("@irendi.com"))
        #expect([AppInfo.website, AppInfo.privacyPolicy, AppInfo.source, AppInfo.issues].allSatisfy { $0.scheme == "https" })
    }
}
