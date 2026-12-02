import AVFoundation

/// Short sound effects, and the calls the players say aloud.
///
/// Each effect is one or more recordings in `Resources/Sounds` (see `docs/sound-files.md` for
/// the brief they were made to). An effect whose recording is missing falls back to a simple
/// synthesised sound where there is one, and is silent otherwise. A spoken call whose
/// recording is missing is simply not said.
@MainActor
final class SoundPlayer {
    /// The raw value is the file name, without the `.wav` extension or the variation number.
    enum Effect: String, CaseIterable, Sendable {
        case draw = "tile_draw"
        case discard = "tile_discard"
        case meld = "meld_expose"
        case kong = "kong_declare"
        case flower = "flower_reveal"
        case jokerSwap = "joker_swap"
        case pass = "charleston_pass"
        case deal = "shuffle_deal"
        case prompt = "claim_prompt"
        case ready = "hand_ready"
        case select = "tile_select"
        case slide = "tile_slide"
        case win
        case winOpponent = "win_opponent"
        case wallGame = "wall_game"
        case matchWin = "match_win"
        case matchLose = "match_lose"

        /// How loud the effect plays next to the others. The recordings all peak at about the
        /// same level, so the frequent and incidental ones are turned down here.
        var gain: Float {
            switch self {
            case .select: 0.45
            case .slide: 0.4
            case .prompt: 0.6
            case .draw: 0.8
            case .deal, .ready, .wallGame: 0.7
            case .win, .winOpponent, .matchWin, .matchLose: 0.8
            default: 1
            }
        }
    }

    /// A recorded voice for the spoken calls.
    enum Voice: String, CaseIterable, Sendable {
        case female, male

        /// The two voices were recorded at different loudness; this evens them out, and sets
        /// them a little above the tile sounds they are heard with.
        var gain: Float { self == .female ? 0.6 : 0.8 }
    }

    /// A call said aloud by the player who makes it. The raw value is the start of the file
    /// name: the recording for a voice is `call_chow_female.wav`, and so on.
    enum Call: String, CaseIterable, Sendable {
        case chow = "call_chow"
        case pung = "call_pung"
        case kong = "call_kong"
        case mahjong = "call_mahjong"
        case flower = "call_flower"
    }

    /// Skips playback altogether. Set by unit tests.
    static var muted = false
    /// Plays everything at zero volume, so the whole audio path still runs. Set by the `--mute`
    /// launch option, which the UI tests use.
    static var silent = false

    /// Everything is played in this format; recordings are converted to it when loaded.
    nonisolated static let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2)!

    private let bundle: Bundle
    private let volume: Float
    private let engine = AVAudioEngine()
    /// Several players, so that sounds overlap instead of queueing behind a long one.
    private var voices: [(node: AVAudioPlayerNode, busyUntil: Date)] = []
    private var buffers: [Effect: [AVAudioPCMBuffer]] = [:]
    private var calls: [String: AVAudioPCMBuffer] = [:]
    /// When each speaker's last call ends, so that one player's calls follow one another.
    private var speakingUntil: [Int: Date] = [:]
    private var lastVariation: [Effect: Int] = [:]
    private var ready = false

    /// The bundle the recordings ship in.
    nonisolated static var recordingsBundle: Bundle { .module }

    init(bundle: Bundle = .module, volume: Float = 0.7) {
        self.bundle = bundle
        self.volume = volume
    }

    private func prepare() {
        guard !ready else { return }
        ready = true
        #if os(iOS)
        // Ambient: obeys the silent switch and plays alongside the player's own music. The
        // session is activated when the engine starts; activating it here would block the screen.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        #endif
        for _ in 0..<8 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: Self.format)
            voices.append((node, .distantPast))
        }
        engine.mainMixerNode.outputVolume = Self.silent ? 0 : volume
        for effect in Effect.allCases {
            let recorded = Self.recordings(of: effect, in: bundle).compactMap { Self.load($0) }
            buffers[effect] = recorded.isEmpty ? [Self.synthesize(effect)].compactMap { $0 } : recorded
        }
        for voice in Voice.allCases {
            for call in Call.allCases {
                if let url = Self.recording(of: call, in: voice, bundle: bundle) { calls[Self.key(call, voice)] = Self.load(url) }
            }
        }
    }

    private static func key(_ call: Call, _ voice: Voice) -> String { "\(call.rawValue)_\(voice.rawValue)" }

    /// Plays an effect, picking one of its variations at random without repeating the last one.
    func play(_ effect: Effect, after delay: TimeInterval = 0) {
        guard !Self.muted else { return }
        if delay > 0 {
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                self?.play(effect)
            }
            return
        }
        start(effect)
    }

    /// Starts an effect now, whatever `muted` says.
    /// - Returns: `false` if there was nothing to play or no audio output to play it on.
    @discardableResult
    func start(_ effect: Effect) -> Bool {
        prepare()
        guard let variations = buffers[effect], !variations.isEmpty else { return false }
        var pick = Int.random(in: 0..<variations.count)
        if variations.count > 1, pick == lastVariation[effect] { pick = (pick + 1) % variations.count }
        lastVariation[effect] = pick
        return start(variations[pick], gain: effect.gain)
    }

    private func start(_ buffer: AVAudioPCMBuffer, gain: Float) -> Bool {
        if !engine.isRunning {
            do { try engine.start() } catch { return false }
        }
        // Use a player that has finished; failing that, cut off the one that will finish soonest.
        let now = Date()
        let index = voices.firstIndex { $0.busyUntil <= now }
            ?? voices.indices.min { voices[$0].busyUntil < voices[$1].busyUntil } ?? 0
        let node = voices[index].node
        node.volume = gain
        node.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !node.isPlaying { node.play() }
        voices[index].busyUntil = now + Double(buffer.frameLength) / Self.format.sampleRate
        return true
    }

    // MARK: Spoken calls

    /// The longest a call waits for the same player's earlier call to finish. A call that
    /// would have to wait longer is dropped: by then the moment has passed.
    static let longestWait: TimeInterval = 1.5

    /// Says a call in a voice. Calls by the same `speaker` (a seat) follow one another instead
    /// of sounding together, as when a kong is followed at once by the flower drawn for it.
    /// - Returns: How long from now the call starts, or `nil` if it is not said at all.
    @discardableResult
    func speak(_ call: Call, in voice: Voice, speaker: Int) -> TimeInterval? {
        guard !Self.muted else { return nil }
        return schedule(call, in: voice, speaker: speaker)
    }

    /// Says a call, whatever `muted` says.
    @discardableResult
    func schedule(_ call: Call, in voice: Voice, speaker: Int, now: Date = Date()) -> TimeInterval? {
        prepare()
        guard let buffer = calls[Self.key(call, voice)] else { return nil }
        let wait = max(0, (speakingUntil[speaker] ?? .distantPast).timeIntervalSince(now))
        guard wait <= Self.longestWait else { return nil }
        speakingUntil[speaker] = now + wait + Double(buffer.frameLength) / Self.format.sampleRate + 0.05
        if wait > 0 {
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(wait))
                _ = self?.start(buffer, gain: voice.gain)
            }
        } else {
            _ = start(buffer, gain: voice.gain)
        }
        return wait
    }

    /// How long a call lasts in a voice, in seconds; zero if there is no recording of it.
    func duration(of call: Call, in voice: Voice) -> TimeInterval {
        prepare()
        return Double(calls[Self.key(call, voice)]?.frameLength ?? 0) / Self.format.sampleRate
    }

    /// The recording of a call in a voice: `call_pung_male.wav`.
    nonisolated static func recording(of call: Call, in voice: Voice, bundle: Bundle) -> URL? {
        bundle.url(forResource: "\(call.rawValue)_\(voice.rawValue)", withExtension: "wav")
    }

    /// How many effects are sounding at this moment.
    var soundingCount: Int { voices.filter { $0.busyUntil > Date() }.count }

    /// How long the effect lasts (its longest variation), in seconds.
    func duration(of effect: Effect) -> TimeInterval {
        prepare()
        let frames = buffers[effect]?.map(\.frameLength).max() ?? 0
        return Double(frames) / Self.format.sampleRate
    }

    // MARK: Recordings

    /// The recordings for an effect: `name_1.wav`, `name_2.wav` and so on if there are numbered
    /// variations, otherwise `name.wav`.
    nonisolated static func recordings(of effect: Effect, in bundle: Bundle) -> [URL] {
        var urls: [URL] = []
        for n in 1...9 {
            guard let url = bundle.url(forResource: "\(effect.rawValue)_\(n)", withExtension: "wav") else { break }
            urls.append(url)
        }
        if urls.isEmpty, let url = bundle.url(forResource: effect.rawValue, withExtension: "wav") {
            urls.append(url)
        }
        return urls
    }

    /// Reads a sound file into a buffer in the playback format. Mono files are played equally
    /// from both sides, and other sample rates are converted.
    nonisolated static func load(_ url: URL) -> AVAudioPCMBuffer? {
        guard let file = try? AVAudioFile(forReading: url), file.length > 0 else { return nil }
        let source = file.processingFormat
        let frames = AVAudioFrameCount(file.length)
        guard let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: frames) else { return nil }
        do { try file.read(into: input) } catch { return nil }
        guard let from = input.floatChannelData, input.frameLength > 0,
              let stereoFormat = AVAudioFormat(standardFormatWithSampleRate: source.sampleRate, channels: 2),
              let stereo = AVAudioPCMBuffer(pcmFormat: stereoFormat, frameCapacity: input.frameLength),
              let to = stereo.floatChannelData else { return nil }
        stereo.frameLength = input.frameLength
        let right = min(1, Int(source.channelCount) - 1)
        let count = Int(input.frameLength)
        to[0].update(from: from[0], count: count)
        to[1].update(from: from[right], count: count)
        guard source.sampleRate != format.sampleRate else { return stereo }

        // A different sample rate: resample to the playback rate.
        guard let converter = AVAudioConverter(from: stereoFormat, to: format) else { return nil }
        let capacity = AVAudioFrameCount(Double(count) * format.sampleRate / source.sampleRate) + 64
        guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        var supplied = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, outStatus in
            if supplied {
                outStatus.pointee = .endOfStream
                return nil
            }
            supplied = true
            outStatus.pointee = .haveData
            return stereo
        }
        guard error == nil, status != .error, output.frameLength > 0 else { return nil }
        return output
    }

    // MARK: Synthesised stand-ins

    /// A stand-in for an effect with no recording: a tile "clack" is a burst of noise with a
    /// fast decay over a low knock; a win is a short chime. Incidental effects have none.
    nonisolated static func synthesize(_ effect: Effect) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        var samples: [Float] = []
        func clack(at start: Double, loudness: Float, pitch: Double) {
            let length = Int(rate * 0.09)
            let offset = Int(rate * start)
            if samples.count < offset + length { samples += [Float](repeating: 0, count: offset + length - samples.count) }
            var seed: UInt32 = 12345 &+ UInt32(offset)
            var low: Float = 0
            for i in 0..<length {
                seed = seed &* 1_664_525 &+ 1_013_904_223
                let noise = Float(seed >> 8) / Float(1 << 24) * 2 - 1
                low += 0.35 * (noise - low)
                let t = Double(i) / rate
                let envelope = Float(exp(-t * 70))
                let knock = Float(sin(2 * .pi * pitch * t)) * Float(exp(-t * 45))
                samples[offset + i] += loudness * (0.55 * low * envelope + 0.6 * knock)
            }
        }
        func tone(at start: Double, frequency: Double, duration: Double, loudness: Float) {
            let length = Int(rate * duration)
            let offset = Int(rate * start)
            if samples.count < offset + length { samples += [Float](repeating: 0, count: offset + length - samples.count) }
            for i in 0..<length {
                let t = Double(i) / rate
                let envelope = Float(min(1, t * 200) * exp(-t * 5))
                samples[offset + i] += loudness * envelope * Float(sin(2 * .pi * frequency * t) + 0.3 * sin(4 * .pi * frequency * t))
            }
        }
        switch effect {
        case .draw, .jokerSwap: clack(at: 0, loudness: 0.25, pitch: 520)
        case .discard: clack(at: 0, loudness: 0.7, pitch: 330)
        case .pass, .deal:
            for i in 0..<3 { clack(at: Double(i) * 0.07, loudness: 0.4, pitch: 380 + Double(i) * 40) }
        case .meld, .kong:
            clack(at: 0, loudness: 0.7, pitch: 300)
            clack(at: 0.1, loudness: 0.8, pitch: 260)
        case .win, .winOpponent:
            for (i, f) in [523.25, 659.25, 783.99, 1046.5].enumerated() {
                tone(at: Double(i) * 0.11, frequency: f, duration: 0.7, loudness: 0.22)
            }
        case .flower, .prompt, .ready, .select, .slide, .wallGame, .matchWin, .matchLose:
            return nil
        }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channels = buffer.floatChannelData else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        for (i, s) in samples.enumerated() {
            let value = max(-1, min(1, s))
            channels[0][i] = value
            channels[1][i] = value
        }
        return buffer
    }
}
