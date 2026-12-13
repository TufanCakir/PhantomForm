import AVFAudio
import Foundation
import Observation
import OSLog

@MainActor
@Observable
final class GameMusic {
    private(set) var isEnabled: Bool
    private(set) var volume: Double
    private(set) var isPlaying = false
    private(set) var title = ""
    private(set) var waveform: [Double] = []
    private(set) var loadFailed = false
    private(set) var duration: TimeInterval = 0

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let playback = MusicPlayback()
    @ObservationIgnored private var preparing = false
    @ObservationIgnored private var active = true
    @ObservationIgnored private var wantsPlayback = true
    @ObservationIgnored private var restartPending = false
    @ObservationIgnored private var revision = 0
    @ObservationIgnored private var syncTask: Task<Void, Never>?

    private var positionAtUpdate: TimeInterval = 0
    private var updateTime = ContinuousClock.now

    var position: TimeInterval {
        guard isPlaying, duration > 0 else { return positionAtUpdate }
        let elapsed = updateTime.duration(to: .now).components
        let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
        return (positionAtUpdate + seconds).truncatingRemainder(dividingBy: duration)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isEnabled = defaults.object(forKey: "musicEnabled") as? Bool ?? true
        volume = min(1, max(0, defaults.object(forKey: "musicVolume") as? Double ?? 0.40))
    }

    func prepare() async {
        guard !preparing, duration == 0 else { return }
        preparing = true
        loadFailed = false
        defer { preparing = false }
        do {
            let track = try await playback.prepare()
            try Task.checkCancellation()
            title = track.title
            waveform = track.waveform
            duration = track.duration
            schedulePlaybackUpdate()
        } catch is CancellationError {
            // A later appearance can prepare the track again.
        } catch {
            loadFailed = true
            Self.logger.error("Music preparation failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        if enabled { wantsPlayback = true }
        defaults.set(enabled, forKey: "musicEnabled")
        schedulePlaybackUpdate()
    }

    func setVolume(_ value: Double) {
        volume = min(1, max(0, value))
        defaults.set(volume, forKey: "musicVolume")
        schedulePlaybackUpdate()
    }

    func togglePlayback() {
        if !isEnabled {
            setEnabled(true)
        } else {
            wantsPlayback.toggle()
            schedulePlaybackUpdate()
        }
    }

    func restart() {
        restartPending = true
        updatePosition(0, playing: isPlaying)
        schedulePlaybackUpdate()
    }

    func setActive(_ active: Bool) {
        guard self.active != active else { return }
        self.active = active
        schedulePlaybackUpdate()
    }

    private var shouldPlay: Bool { active && isEnabled && wantsPlayback }

    private func schedulePlaybackUpdate() {
        if !shouldPlay, isPlaying { updatePosition(position, playing: false) }
        revision += 1
        guard duration > 0, syncTask == nil else { return }

        // A single reconciler lets AVAudioSession finish each transition.
        // Changes made during an await are picked up before committing playback.
        syncTask = Task { await reconcilePlayback() }
    }

    private func reconcilePlayback() async {
        defer { syncTask = nil }

        while !Task.isCancelled {
            let current = revision
            let play = shouldPlay
            let releaseSession = !active || !isEnabled
            let restart = restartPending
            restartPending = false

            let pausedPosition = await playback.apply(volume: Float(volume), restart: restart, pause: !play)
            guard current == revision else { continue }

            do {
                if play {
                    try await playback.activate()
                    guard current == revision, !Task.isCancelled else { continue }
                    let startedAt = try await playback.play()
                    guard current == revision else { continue }
                    updatePosition(startedAt, playing: true)
                } else {
                    updatePosition(pausedPosition, playing: false)
                    // Retain the active session during a manual pause in the foreground.
                    if releaseSession {
                        try await playback.deactivate()
                    }
                }
            } catch {
                Self.logger.error("Music playback update failed: \(error.localizedDescription, privacy: .public)")
                guard current == revision else { continue }
                if play {
                    wantsPlayback = false
                    updatePosition(pausedPosition, playing: false)
                }
            }

            if current == revision { return }
        }
    }

    private func updatePosition(_ time: TimeInterval, playing: Bool) {
        positionAtUpdate = time
        updateTime = .now
        isPlaying = playing
    }

    private static let logger = Logger(subsystem: "PhantomForm", category: "Music")
}

private actor MusicPlayback {
    struct Metadata: Sendable {
        let title: String
        let waveform: [Double]
        let duration: TimeInterval
    }

    private enum PlaybackError: Error {
        case activationFailed, deactivationFailed, playbackFailed
    }

    private var player: AVAudioPlayer?
    private var metadata: Metadata?
    private var categoryConfigured = false
    private var sessionActive = false

    func prepare() throws -> Metadata {
        if let metadata { return metadata }
        try Task.checkCancellation()
        let track = try MusicSynth.renderBundledTrack()
        try Task.checkCancellation()
        let audio = try AVAudioPlayer(data: track.audio)
        audio.numberOfLoops = -1
        let info = Metadata(title: track.title, waveform: track.waveform, duration: audio.duration)
        player = audio
        metadata = info
        return info
    }

    func apply(volume: Float, restart: Bool, pause: Bool) -> TimeInterval {
        guard let player else { return 0 }
        if pause, player.isPlaying { player.pause() }
        player.volume = volume
        if restart { player.currentTime = 0 }
        return player.currentTime
    }

    func activate() async throws {
        guard !sessionActive else { return }
        let session = AVAudioSession.sharedInstance()
        if !categoryConfigured {
            try session.setCategory(.ambient)
            categoryConfigured = true
        }

        if #available(iOS 27.0, *) {
            guard try await session.activate(options: []) else {
                throw PlaybackError.activationFailed
            }
        } else {
            try session.setActive(true)
        }
        sessionActive = true
    }

    func play() throws -> TimeInterval {
        guard let player, player.isPlaying || player.play() else {
            throw PlaybackError.playbackFailed
        }
        return player.currentTime
    }

    func deactivate() async throws {
        guard sessionActive else { return }
        let session = AVAudioSession.sharedInstance()
        if #available(iOS 27.0, *) {
            guard try await session.deactivate(options: []) else {
                throw PlaybackError.deactivationFailed
            }
        } else {
            try session.setActive(false)
        }
        sessionActive = false
    }
}

nonisolated enum MusicSynth {
    private struct Score: Decodable {
        struct Mix: Decodable {
            let lead: Double
            let bass: Double
            let pad: Double
            let pulse: Double
        }

        let title: String
        let bpm: Double
        let melody: [Int?]
        let bass: [Int]
        let chords: [[Int]]
        let mix: Mix

        var valid: Bool {
            !title.isEmpty && (50...180).contains(bpm) && !bass.isEmpty
                && bass.count <= 32 && melody.count == bass.count * 4
                && chords.count * 2 == bass.count
                && chords.allSatisfy { (1...4).contains($0.count) }
                && (melody.compactMap { $0 } + bass + chords.flatMap { $0 }).allSatisfy { (24...96).contains($0) }
                && [mix.lead, mix.bass, mix.pad, mix.pulse].allSatisfy { (0...1).contains($0) }
        }
    }

    struct Track: Sendable {
        let title: String
        let audio: Data
        let waveform: [Double]
    }

    private enum Voice { case lead, bass, pad, pulse }

    private static let sampleRate = 22_050

    static func renderBundledTrack(bundle: Bundle = .main) throws -> Track {
        guard let url = bundle.url(forResource: "musik", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let score = try JSONDecoder().decode(Score.self, from: Data(contentsOf: url))
        guard score.valid else { throw CocoaError(.fileReadCorruptFile) }

        let eighth = 30 / score.bpm
        var samples = [Double](repeating: 0, count: Int((Double(score.melody.count) * eighth * Double(sampleRate)).rounded()))
        for (index, note) in score.melody.enumerated() {
            if let note {
                add(note, at: Double(index) * eighth, duration: eighth * 0.92,
                    gain: score.mix.lead, voice: .lead, to: &samples)
            }
        }
        for (index, note) in score.bass.enumerated() {
            let start = Double(index) * eighth * 4
            add(note, at: start, duration: eighth * 3.6, gain: score.mix.bass, voice: .bass, to: &samples)
            add(33, at: start, duration: 0.18, gain: score.mix.pulse, voice: .pulse, to: &samples)
        }
        for (index, chord) in score.chords.enumerated() {
            for note in chord {
                add(note, at: Double(index) * eighth * 8, duration: eighth * 7.92,
                    gain: score.mix.pad / Double(chord.count), voice: .pad, to: &samples)
            }
        }

        let peak = samples.reduce(0) { max($0, abs($1)) }
        let gain = peak > 0 ? 0.78 / peak : 0
        let bars = (0..<40).map { index in
            let span = (index * samples.count / 40)..<((index + 1) * samples.count / 40)
            return samples[span].reduce(0) { max($0, abs($1) * gain) }
        }

        return Track(title: score.title, audio: wav(samples, gain: gain), waveform: bars)
    }

    private static func add(
        _ note: Int, at start: Double, duration: Double, gain: Double,
        voice: Voice, to samples: inout [Double]
    ) {
        let offset = Int((start * Double(sampleRate)).rounded())
        let length = min(samples.count - offset, Int(duration * Double(sampleRate)))
        guard length > 0 else { return }
        let angularFrequency = 2 * Double.pi * 440 * pow(2, Double(note - 69) / 12)
        let attack = voice == .pad ? 0.16 : 0.012
        let release = voice == .pad ? 0.28 : 0.085

        for index in 0..<length {
            let time = Double(index) / Double(sampleRate)
            let phase = angularFrequency * time
            let envelope = max(0, min(1, time / attack, (duration - time) / release))
            let signal: Double
            switch voice {
            case .lead:
                signal = (sin(phase) + 0.28 * sin(phase * 2) + 0.12 * sin(phase * 3)) * exp(-4 * time)
            case .bass:
                signal = sin(phase) + 0.16 * sin(phase * 2)
            case .pad:
                signal = 0.65 * sin(phase) + 0.35 * sin(phase * 1.004)
            case .pulse:
                signal = sin(phase + 2.5 * (1 - exp(-35 * time))) * exp(-22 * time)
            }
            samples[offset + index] += signal * envelope * gain
        }
    }

    private static func wav(_ samples: [Double], gain: Double) -> Data {
        let bytes = UInt32(samples.count * MemoryLayout<Int16>.size)
        var data = Data()
        data.reserveCapacity(Int(bytes) + 44)

        func append<T: FixedWidthInteger>(_ value: T) {
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: "RIFF".utf8)
        append(bytes + 36)
        data.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16))
        append(UInt16(1))
        append(UInt16(1))
        append(UInt32(sampleRate))
        append(UInt32(sampleRate * 2))
        append(UInt16(2))
        append(UInt16(16))
        data.append(contentsOf: "data".utf8)
        append(bytes)
        for sample in samples {
            append(Int16((sample * gain * Double(Int16.max)).rounded()))
        }
        return data
    }
}
