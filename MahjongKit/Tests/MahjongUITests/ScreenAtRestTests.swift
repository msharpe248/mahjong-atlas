#if os(macOS)
import AppKit
import SwiftUI
import Testing
import MahjongCore
@testable import MahjongUI

/// A screen with nothing happening on it should cost nothing. SwiftUI can be sent round in
/// circles, laying a window out again without end, with nothing to see but a hot computer.
@MainActor @Suite(.serialized)
struct ScreenAtRestTests {
    /// The share of a processor the main thread takes while a screen is left alone, once it has
    /// had time to draw.
    private func work(_ screen: some View, for app: AppModel, then change: () -> Void = {}) -> Double {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 640), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.contentView = NSHostingView(rootView: screen.environment(app))
        window.orderBack(nil)
        defer { window.close() }
        RunLoop.main.run(until: .now + 3)
        change()
        RunLoop.main.run(until: .now + 2)
        let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        RunLoop.main.run(until: .now + 1.5)
        return Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1.5e9
    }

    private func lists(opening hand: Int?) throws -> (app: AppModel, list: String) {
        let library = HandSetLibrary(saves: false)
        let list = library.copy(try #require(HandSet.builtIn.first))
        let app = AppModel(handSets: library)
        app.demoOpenSet = list.id
        app.demoOpenHand = hand
        return (app, list.id)
    }

    @Test("A list of your own, and a hand opened from it, come to rest, and again when the hand is switched off",
          arguments: [nil, 0, 40])
    func aHandOpenedFromItsListComesToRest(hand: Int?) throws {
        let (app, list) = try lists(opening: hand)
        let share = work(NavigationStack { HandSetsView() }, for: app) {
            guard var set = app.handSets.set(list) else { return }
            set.hands[hand ?? 0].isOn = false
            app.handSets.save(set)
        }
        #expect(app.demoOpenSet == nil && app.demoOpenHand == nil, "The screens were opened")
        #expect(app.handSets.set(list)?.countOn == 83)
        #expect(share < 0.4, "The main thread was busy \(Int(share * 100))% of the time")
    }
}
#endif
