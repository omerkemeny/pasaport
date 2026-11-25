import Foundation
import AVFoundation
import CryptoKit
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Sound effects

enum SoundEffect: String, CaseIterable {
    case correct, wrong, complete, tap, pop, combo, stamp, levelup, pair, start
}

/// Plays the short bundled sound effects. Players are preloaded so the first "ding" is instant.
final class SoundPlayer {
    static let shared = SoundPlayer()
    var enabled = true

    private var players: [SoundEffect: [AVAudioPlayer]] = [:]
    private var next: [SoundEffect: Int] = [:]

    private init() {
        configureSession()
        for effect in SoundEffect.allCases {
            guard let url = Bundle.main.url(forResource: effect.rawValue, withExtension: "wav", subdirectory: "sounds")
                ?? Bundle.main.url(forResource: effect.rawValue, withExtension: "wav") else { continue }
            // Two voices per effect so quick repeats overlap instead of cutting off.
            var voices: [AVAudioPlayer] = []
            for _ in 0..<2 {
                if let p = try? AVAudioPlayer(contentsOf: url) {
                    p.prepareToPlay()
                    voices.append(p)
                }
            }
            players[effect] = voices
        }
    }

    private func configureSession() {
        #if os(iOS)
        // Playback so Romanian audio is heard even with the ring switch off; mix so music keeps playing.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
    }

    func play(_ effect: SoundEffect, volume: Float = 1) {
        guard enabled, let voices = players[effect], !voices.isEmpty else { return }
        let i = (next[effect] ?? 0) % voices.count
        next[effect] = i + 1
        let p = voices[i]
        p.currentTime = 0
        p.volume = volume
        p.play()
    }
}

// MARK: - Romanian voice

/// Pre-recorded Romanian for every sentence, word and answer in the course, spoken by a natural neural
/// voice ("Liana" for Piper, CC BY-NC 4.0). The clips live in one packed file; `voice.idx` maps a text key
/// to its byte range. Text that is not in the bank falls back to the phone's own Romanian voice.
final class VoiceBank {
    static let shared = VoiceBank()

    private let pack: Data?
    private let index: [String: [Int]]

    var isAvailable: Bool { pack != nil && !index.isEmpty }
    var clipCount: Int { index.count }

    private init() {
        let bundle = Bundle.main
        let packURL = bundle.url(forResource: "voice", withExtension: "pack", subdirectory: "voice")
            ?? bundle.url(forResource: "voice", withExtension: "pack")
        let indexURL = bundle.url(forResource: "voice", withExtension: "idx", subdirectory: "voice")
            ?? bundle.url(forResource: "voice", withExtension: "idx")
        if let packURL, let indexURL,
           // Memory-mapped: the pack is tens of megabytes and only the clip being played is read.
           let data = try? Data(contentsOf: packURL, options: .mappedIfSafe),
           let raw = try? Data(contentsOf: indexURL),
           let idx = try? JSONDecoder().decode([String: [Int]].self, from: raw) {
            pack = data
            index = idx
        } else {
            pack = nil
            index = [:]
        }
    }

    /// Must match `key_for` in tools/make_voice.py.
    static func key(for text: String) -> String {
        let norm = Speech.speakable(text).lowercased().split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" }).joined(separator: " ")
        return SHA256.hash(data: Data(norm.utf8)).map { String(format: "%02x", $0) }.joined().prefix(16).description
    }

    /// The recorded clip (an AAC file in memory) for this text, if it was recorded.
    func clip(for text: String) -> Data? {
        guard let pack, let range = index[VoiceBank.key(for: text)], range.count == 2,
              range[0] >= 0, range[1] > 0, range[0] + range[1] <= pack.count else { return nil }
        return pack.subdata(in: range[0]..<(range[0] + range[1]))
    }
}

final class Speech: NSObject {
    static let shared = Speech()
    var slowByDefault = false
    /// Silences all speech (used by the screenshot harness and tests).
    static var muted = false

    private let synth = AVSpeechSynthesizer()
    private lazy var voice: AVSpeechSynthesisVoice? = Speech.bestRomanianVoice()
    private var player: AVAudioPlayer?
    /// Goes up every time speech is stopped or replaced, so speech that was only scheduled can tell it is out of date.
    private var generation = 0

    /// True when Romanian can be spoken: either the recorded voice is bundled or the device has a Romanian voice.
    var hasRomanianVoice: Bool { VoiceBank.shared.isAvailable || voice != nil }

    private static func bestRomanianVoice() -> AVSpeechSynthesisVoice? {
        let ro = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("ro") }
        // Prefer the highest quality voice the user has downloaded.
        return ro.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "ro-RO")
    }

    /// Text cleaned for speaking: blanks and bracketed notes are not read out.
    static func speakable(_ text: String) -> String {
        var t = text.replacingOccurrences(of: "___", with: " ")
        if let range = t.range(of: #"\([^)]*\)"#, options: .regularExpression) { t.removeSubrange(range) }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func speak(_ text: String, slow: Bool = false) {
        let clean = Speech.speakable(text)
        guard !clean.isEmpty, !Speech.muted else { return }
        stop()

        // The recorded teacher's voice first. Clips are recorded at a calm learner's pace already;
        // "slow" stretches them further without changing the pitch.
        if let data = VoiceBank.shared.clip(for: clean), let p = try? AVAudioPlayer(data: data) {
            p.enableRate = true
            p.rate = slow ? 0.72 : (slowByDefault ? 0.86 : 1.0)
            p.prepareToPlay()
            p.play()
            player = p
            return
        }

        // Anything not recorded (rare): the system voice, slowed down so it is easier to follow.
        let u = AVSpeechUtterance(string: clean)
        u.voice = voice
        let base = AVSpeechUtteranceDefaultSpeechRate
        u.rate = (slow || slowByDefault) ? base * 0.66 : base * 0.82
        u.pitchMultiplier = 1.0
        u.preUtteranceDelay = 0.02
        synth.speak(u)
    }

    /// Says `text` after a pause — unless something else was said, or `stop()` was called, in the meantime.
    /// Use this instead of a bare timer: a sentence that belongs to one question must never start during the next.
    func speak(_ text: String, slow: Bool = false, after delay: TimeInterval) {
        let ticket = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, self.generation == ticket else { return }
            self.speak(text, slow: slow)
        }
    }

    /// Silences everything: the clip that is playing, speech still waiting to start, and speech scheduled for later.
    func stop() {
        generation += 1
        player?.stop()
        player = nil
        // Not only when `isSpeaking`: the system voice can take a second to start, and an utterance that is
        // still queued would otherwise be heard later, over the next question.
        synth.stopSpeaking(at: .immediate)
    }
}

// MARK: - Haptics

enum Haptics {
    static var enabled = true

    static func success() {
        #if os(iOS)
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }

    static func error() {
        #if os(iOS)
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
        #endif
    }

    static func tap() {
        #if os(iOS)
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    static func thud() {
        #if os(iOS)
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        #endif
    }
}

// MARK: - Feedback facade

/// One place that turns game events into sound + haptics, respecting the profile switches.
enum Feedback {
    static func apply(profile: Profile) {
        SoundPlayer.shared.enabled = profile.soundOn
        Haptics.enabled = profile.hapticsOn
        Speech.shared.slowByDefault = profile.slowSpeech
    }

    static func correct(combo: Int = 0) {
        SoundPlayer.shared.play(combo >= 5 && combo % 5 == 0 ? .combo : .correct, volume: 0.8)
        Haptics.success()
    }

    static func wrong() {
        SoundPlayer.shared.play(.wrong, volume: 0.7)
        Haptics.error()
    }

    /// Navigation and plain button taps: a light haptic only. Moving around the app is silent.
    static func tap() {
        Haptics.tap()
    }

    /// A deliberate choice inside an exercise (picking an option): the quietest possible tick.
    static func select() {
        SoundPlayer.shared.play(.tap, volume: 0.5)
        Haptics.tap()
    }

    static func pop() {
        SoundPlayer.shared.play(.pop, volume: 0.6)
        Haptics.tap()
    }

    static func pair() {
        SoundPlayer.shared.play(.pair, volume: 0.7)
        Haptics.tap()
    }

    /// A lesson opens: the booklet is set down and two soft notes step up.
    static func start() {
        SoundPlayer.shared.play(.start, volume: 0.85)
        Haptics.tap()
    }

    static func complete() {
        SoundPlayer.shared.play(.complete)
        Haptics.success()
    }

    static func stamp() {
        SoundPlayer.shared.play(.stamp)
        Haptics.thud()
    }

    static func levelUp() {
        SoundPlayer.shared.play(.levelup)
        Haptics.success()
    }
}
