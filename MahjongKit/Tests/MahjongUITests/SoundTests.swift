import AVFoundation
import Foundation
import Testing
import MahjongCore
@testable import MahjongUI

@Suite struct SoundTests {
    // MARK: The recordings

    @Test func everyEffectHasARecordingThatLoads() {
        for effect in SoundPlayer.Effect.allCases {
            let urls = SoundPlayer.recordings(of: effect, in: SoundPlayer.recordingsBundle)
            #expect(!urls.isEmpty, "no recording for \(effect.rawValue)")
            for url in urls {
                let buffer = SoundPlayer.load(url)
                #expect(buffer != nil, "\(url.lastPathComponent) does not load")
                #expect(buffer?.format.channelCount == 2)
                #expect(buffer?.format.sampleRate == 44_100)
                #expect((buffer?.frameLength ?? 0) > 1_000, "\(url.lastPathComponent) is empty")
            }
        }
    }

    @Test func everyCallIsRecordedInBothVoices() throws {
        for voice in SoundPlayer.Voice.allCases {
            for call in SoundPlayer.Call.allCases {
                let url = try #require(SoundPlayer.recording(of: call, in: voice, bundle: SoundPlayer.recordingsBundle),
                                       "no recording of \(call.rawValue) in the \(voice.rawValue) voice")
                #expect(url.lastPathComponent == "\(call.rawValue)_\(voice.rawValue).wav")
                let buffer = try #require(SoundPlayer.load(url), "\(url.lastPathComponent) does not load")
                #expect(buffer.format.channelCount == 2 && buffer.format.sampleRate == 44_100)
                // One word: long enough to be a word, short enough not to hold up the game.
                let seconds = Double(buffer.frameLength) / 44_100
                #expect(seconds > 0.3 && seconds < 1, "\(url.lastPathComponent) lasts \(seconds) s")
            }
        }
        // The effects and the calls are looked up by different names, so neither hides the other.
        let effects = Set(SoundPlayer.Effect.allCases.map(\.rawValue))
        #expect(SoundPlayer.Call.allCases.allSatisfy { !effects.contains($0.rawValue) })
    }

    @Test @MainActor func onePlayersCallsFollowOneAnotherAndDifferentPlayersSpeakTogether() {
        let player = SoundPlayer(volume: 0)
        let now = Date()
        let kong = player.duration(of: .kong, in: .female)
        #expect(kong > 0.3)
        #expect(player.schedule(.kong, in: .female, speaker: 1, now: now) == 0, "nothing to wait for")
        // The flower drawn to replace the kong's tile, at the same moment: said after it.
        let wait = player.schedule(.flower, in: .female, speaker: 1, now: now)
        #expect(abs((wait ?? -1) - (kong + 0.05)) < 0.001)
        // Another player does not wait for the first.
        #expect(player.schedule(.pung, in: .male, speaker: 2, now: now) == 0)
        // A third call queues behind the second; a fourth would come too late to mean anything.
        let third = player.schedule(.flower, in: .female, speaker: 1, now: now)
        #expect(abs((third ?? -1) - (kong + 0.05 + player.duration(of: .flower, in: .female) + 0.05)) < 0.001)
        #expect(player.schedule(.flower, in: .female, speaker: 1, now: now) == nil)
        // Once they have finished, the player speaks at once again.
        #expect(player.schedule(.chow, in: .female, speaker: 1, now: now.addingTimeInterval(10)) == 0)
    }

    @Test func tileSoundsComeInVariations() {
        let bundle = SoundPlayer.recordingsBundle
        #expect(SoundPlayer.recordings(of: .draw, in: bundle).count == 3)
        #expect(SoundPlayer.recordings(of: .discard, in: bundle).count == 4)
        #expect(SoundPlayer.recordings(of: .win, in: bundle).map(\.lastPathComponent) == ["win.wav"])
    }

    @Test func aMissingRecordingFallsBackToASynthesisedSoundOrSilence() {
        // The test runner's own bundle has no recordings in it.
        #expect(SoundPlayer.recordings(of: .discard, in: .main).isEmpty)
        #expect(SoundPlayer.synthesize(.discard) != nil)
        #expect(SoundPlayer.synthesize(.win)?.format.channelCount == 2)
        #expect(SoundPlayer.synthesize(.select) == nil)
    }

    @Test func aRecordingAtAnotherSampleRateIsConverted() throws {
        // Half a second of a mono 440 Hz tone at 22.05 kHz, as a remade file might arrive.
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("mahjong-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: url) }
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 22_050, channels: 1))
        let tone = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 11_025))
        tone.frameLength = 11_025
        let samples = try #require(tone.floatChannelData)
        for i in 0..<11_025 { samples[0][i] = Float(sin(2 * Double.pi * 440 * Double(i) / 22_050)) * 0.5 }
        do {
            let file = try AVAudioFile(forWriting: url, settings: [
                AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 22_050, AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
            ])
            try file.write(from: tone)
        }
        let loaded = try #require(SoundPlayer.load(url))
        #expect(loaded.format.sampleRate == 44_100)
        #expect(loaded.format.channelCount == 2)
        #expect(abs(Int(loaded.frameLength) - 22_050) < 500, "half a second at the playback rate")
        let peak = (0..<Int(loaded.frameLength)).map { abs(loaded.floatChannelData![1][$0]) }.max() ?? 0
        #expect(peak > 0.4 && peak < 0.6, "the tone is on the right-hand side too, at its own level")
    }

    @Test @MainActor func everyEffectPlaysThroughTheEngineAndLongOnesDoNotHoldUpShortOnes() {
        // Volume zero: the whole playback path runs, but nothing is heard.
        let player = SoundPlayer(volume: 0)
        guard player.start(.deal) else {
            // No audio output on this machine. Set MAHJONG_REQUIRE_AUDIO to treat that as a failure.
            #expect(ProcessInfo.processInfo.environment["MAHJONG_REQUIRE_AUDIO"] == nil, "the audio engine did not start")
            return
        }
        for effect in SoundPlayer.Effect.allCases {
            #expect(player.start(effect), "\(effect.rawValue) did not start")
        }
        // More sounds than players: the extra ones take over a player instead of waiting.
        #expect(player.soundingCount == 8)
        #expect(player.duration(of: .deal) > 3)
        #expect(player.duration(of: .select) < 0.1)
    }

    // MARK: When each effect plays

    @MainActor private func settings(advanced: Bool = false) -> AppSettings {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        settings.advancedCalls = advanced
        SoundPlayer.muted = true   // the session still reports each effect, but nothing is heard
        return settings
    }

    /// Seat 3 has just discarded the 5 Bamboo and it is for the human (seat 0) to react, if
    /// they are asked.
    @MainActor private func afterFiveBamboo(holding hand: String, advanced: Bool = false, helper: Bool = true,
                                            settings chosen: AppSettings? = nil) throws -> (GameSession, Log) {
        let filler = TileFace.parse("147m 258p 369s ESWN")
        var game = Game(rules: .chinese,
                        hands: [TileFace.parse(hand), filler, filler, TileFace.parse("5s 147m 258p 369s ESW")],
                        wall: TileFace.parse("9p 9p 9p 9p 1p 1p 1p 1p"), dealer: 3)
        if advanced { game.alwaysAsked = [0] }
        let five = try #require(game.players[3].hand.first { $0.face == TileFace.parse("5s")[0] })
        try game.apply(.discard(five.id), by: 3)
        var match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
        match.game = game
        let options = chosen ?? settings(advanced: advanced)
        options.showHelper = helper
        let s = GameSession(match: match, settings: options, persists: false)
        let log = Log()
        s.onSound = { log.effects.append($0) }
        return (s, log)
    }

    @MainActor final class Log { var effects: [SoundPlayer.Effect] = [] }

    /// A session on the human's turn with 14 tiles.
    @MainActor private func onTurn() -> (GameSession, Log) {
        // Seed 7 seats the human as East, so the hand starts on their turn.
        let match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
        let s = GameSession(match: match, settings: settings(), persists: false)
        let log = Log()
        s.onSound = { log.effects.append($0) }
        return (s, log)
    }

    @Test @MainActor func raisingAndLoweringATileTicks() {
        let (s, log) = onTurn()
        let id = s.handTiles[0].id, t0 = Date(timeIntervalSince1970: 1000)
        s.tap(id, at: t0)
        s.tap(id, at: t0.addingTimeInterval(2))
        #expect(log.effects == [.select, .select])
    }

    @Test @MainActor func discardingARaisedTileClacks() {
        let (s, log) = onTurn()
        let id = s.handTiles[0].id, t0 = Date(timeIntervalSince1970: 1000)
        s.tap(id, at: t0)                           // raise it
        s.tap(id, at: t0.addingTimeInterval(2))     // a double tap on the raised tile:
        s.tap(id, at: t0.addingTimeInterval(2.1))   // it dips, then goes
        #expect(s.handTiles.count == 13)
        #expect(log.effects == [.select, .select, .discard], "no tick for the tap that discards")
        s.stop()
    }

    @Test @MainActor func soundSwitchedOffPlaysNothing() {
        let match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
        let quiet = settings()
        quiet.sound = false
        let s = GameSession(match: match, settings: quiet, persists: false)
        let log = Log()
        s.onSound = { log.effects.append($0) }
        s.tap(s.handTiles[0].id)
        s.discardSelected()
        #expect(log.effects.isEmpty)
        s.stop()
    }

    @Test @MainActor func rearrangingTheHandSlides() {
        let (s, log) = onTurn()
        s.move(s.handTiles[0].id, by: 3)
        #expect(log.effects == [.slide])
        s.sortHand()
        #expect(log.effects == [.slide, .slide])
        s.sortHand()
        #expect(log.effects == [.slide, .slide], "sorting a sorted hand moves nothing")
    }

    @Test @MainActor func aFreshDealPlaysTheShuffleOnce() {
        let (s, log) = onTurn()
        s.freshDeal = true
        s.start()
        s.start()   // the table can appear more than once
        #expect(log.effects == [.deal])
        s.stop()
    }

    @Test @MainActor func beingOfferedADiscardCuesThePlayer() throws {
        let (s, log) = try afterFiveBamboo(holding: "55s 19m 19p ESWN CFP")
        s.start()
        #expect(s.mode == .claim)
        #expect(log.effects == [.prompt])
        s.start()
        #expect(log.effects == [.prompt], "one cue for each discard")
        s.claim(s.claimOptions.first { $0 == .pung }!)
        #expect(log.effects == [.prompt, .meld])
        s.stop()
    }

    @Test @MainActor func advancedPlayGivesNoCue() throws {
        let (s, log) = try afterFiveBamboo(holding: "55s 19m 19p ESWN CFP", advanced: true)
        s.start()
        #expect(s.mode == .claim)
        #expect(log.effects.isEmpty, "noticing the pung is the player's job")
        s.call(.pung)
        #expect(log.effects == [.meld])
        s.stop()
    }

    @Test @MainActor func aKongSoundsHeavierThanAPung() throws {
        let (s, log) = try afterFiveBamboo(holding: "555s 19m 19p ESWN CF")
        s.start()
        s.claim(s.claimOptions.first { $0 == .kong }!)
        #expect(log.effects.prefix(2) == [.prompt, .kong])
        s.stop()
    }

    @Test @MainActor func comingWithinOneTileOfMahjongCuesThePlayerOnce() throws {
        // Two tiles short: the 5 Bamboo and a partner for one of the odd tiles.
        let (s, log) = try afterFiveBamboo(holding: "123m 456m 789m 46s 9p E")
        func cues() -> Int { log.effects.filter { $0 == .ready }.count }
        s.start()
        #expect(cues() == 0)
        s.claim(try #require(s.claimOptions.first { if case .chow = $0 { true } else { false } }))
        #expect(cues() == 1, "the chow leaves four sets and a single tile to pair")
        let east = try #require(s.handTiles.first { $0.face == TileFace.parse("E")[0] })
        s.discard(east.id)
        #expect(cues() == 1, "still ready, so no second cue")
        s.stop()
    }

    @Test @MainActor func noReadyCueOnceTheHelperIsSwitchedOff() throws {
        let (s, log) = try afterFiveBamboo(holding: "123m 456m 789m 46s 9p E", helper: false)
        s.start()
        s.claim(try #require(s.claimOptions.first { if case .chow = $0 { true } else { false } }))
        #expect(s.game.players[0].melds.count == 1)
        #expect(!log.effects.contains(.ready), "the cue belongs to the closest-hands helper")
        s.stop()
    }

    // MARK: Spoken calls

    @MainActor final class Spoken {
        var calls: [String] = []
        func heard(_ call: SoundPlayer.Call, _ voice: SoundPlayer.Voice, _ seat: Seat) {
            calls.append("\(seat) \(voice.rawValue) \(call.rawValue.dropFirst(5))")
        }
    }

    @MainActor private func listening(_ options: AppSettings) -> (GameSession, Spoken) {
        let match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 7)
        let s = GameSession(match: match, settings: options, persists: false)
        let spoken = Spoken()
        s.onCall = spoken.heard
        return (s, spoken)
    }

    @Test @MainActor func theOtherPlayersSayTheirCallsEachInTheirOwnVoice() {
        let (s, spoken) = listening(settings())
        #expect(s.seat == 0)
        s.present(.claimed(1, .chow))
        s.present(.claimed(2, .pung))
        s.present(.claimed(3, .kong))
        s.present(.kong(2))
        s.present(.flower(1))
        s.present(.won(3))
        // Mei and Sofia, as the players start out named, have the woman's voice and Arthur the man's.
        #expect(spoken.calls == ["1 female chow", "2 male pung", "3 female kong", "2 male kong", "1 female flower", "3 female mahjong"])
        // An American quint has no word recorded: the tiles are heard and nothing is said.
        s.present(.claimed(1, .quint))
        #expect(spoken.calls.count == 6)
    }

    @Test @MainActor func yourOwnCallsAreSilentUntilYouChooseAVoice() throws {
        let options = settings()
        let (s, spoken) = listening(options)
        s.present(.claimed(0, .pung))
        s.present(.won(0))
        #expect(spoken.calls.isEmpty)
        options.setVoice(.male, for: 0)
        s.present(.claimed(0, .pung))
        s.present(.flower(0))
        #expect(spoken.calls == ["0 male pung", "0 male flower"])
    }

    @Test @MainActor func aRealCallAtTheTableIsSpoken() throws {
        // The human pungs the 5 Bamboo with a voice chosen: the tiles go down and the word is said.
        let (s, log) = try afterFiveBamboo(holding: "55s 19m 19p ESWN CFP")
        let spoken = Spoken()
        s.onCall = spoken.heard
        s.start()
        s.claim(s.claimOptions.first { $0 == .pung }!)
        #expect(log.effects == [.prompt, .meld])
        #expect(spoken.calls.isEmpty, "silent by default")
        s.stop()

        let options = settings()
        options.setVoice(.female, for: 0)
        let (again, _) = try afterFiveBamboo(holding: "55s 19m 19p ESWN CFP", settings: options)
        again.onCall = spoken.heard
        again.start()
        again.claim(again.claimOptions.first { $0 == .pung }!)
        #expect(spoken.calls == ["0 female pung"])
        again.stop()
    }

    @Test @MainActor func voicesCanBeChangedSilencedOrSwitchedOffAltogether() {
        let options = settings()
        let (s, spoken) = listening(options)
        options.setVoice(.male, for: 1)
        options.setVoice(.none, for: 2)
        s.present(.claimed(1, .pung))
        s.present(.claimed(2, .pung))
        #expect(spoken.calls == ["1 male pung"], "the player opposite has been silenced")
        options.spokenCalls = false
        s.present(.claimed(1, .pung))
        #expect(spoken.calls.count == 1, "spoken calls are off")
        options.spokenCalls = true
        options.sound = false
        s.present(.claimed(1, .pung))
        #expect(spoken.calls.count == 1, "all sound is off")
    }

    @Test @MainActor func theChoiceOfVoicesIsKeptAndAnOlderSettingsFileGetsTheUsualOnes() throws {
        let name = "mahjong-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        // Settings saved before there were voices.
        defaults.set(try JSONSerialization.data(withJSONObject: ["sound": true, "themeID": "jade"]), forKey: "mahjong.settings.v1")
        let old = AppSettings(defaults: defaults)
        #expect(old.spokenCalls)
        #expect((0..<4).map { old.voice($0) } == [.none, .female, .male, .female])
        old.setVoice(.female, for: 0)
        old.setVoice(.none, for: 3)
        old.spokenCalls = false
        let reopened = AppSettings(defaults: defaults)
        #expect((0..<4).map { reopened.voice($0) } == [.female, .female, .male, .none])
        #expect(!reopened.spokenCalls)
        // A player who is not at the table has no voice, and setting one changes nothing.
        reopened.setVoice(.male, for: 7)
        #expect(reopened.voice(7) == .none)
    }

    @Test @MainActor func theMatchEndsWithAJingleAfterTheLastHand() async throws {
        let match = Match(config: MatchConfig(rules: .chinese, hands: 1), seed: 42)
        let s = GameSession(match: match, settings: settings(), persists: false)
        let log = Log()
        s.onSound = { log.effects.append($0) }
        s.autoplay = true
        s.fastForDemo = true
        s.start()
        for _ in 0..<600 where !(log.effects.contains(.matchWin) || log.effects.contains(.matchLose)) {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(s.match.isOver)
        let ending = try #require(log.effects.lastIndex { [.win, .winOpponent, .wallGame].contains($0) })
        let jingle = try #require(log.effects.lastIndex { [.matchWin, .matchLose].contains($0) })
        #expect(jingle > ending, "the match jingle follows the sound that ended the hand")
        let first = s.match.standings.first == s.seat
        #expect(log.effects[jingle] == (first ? .matchWin : .matchLose))
        #expect(log.effects.contains(.discard))
        #expect(log.effects.contains(.draw))
        s.stop()
    }
}
