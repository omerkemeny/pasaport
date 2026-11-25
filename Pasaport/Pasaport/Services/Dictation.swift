import Foundation
import Observation
#if os(iOS)
import AVFoundation
import Speech
#endif

/// Speech-to-text for Romanian, so interview answers can be spoken instead of typed.
/// Uses Apple's speech recognizer (needs microphone + speech recognition permission; Romanian recognition
/// usually needs an internet connection). On platforms without it, `isSupported` is false and the mic is hidden.
@Observable
final class Dictation {
    enum Status: Equatable {
        case idle
        /// Waiting for the permission prompts.
        case requesting
        case listening
        /// Recording has stopped; waiting for the recognizer's final words.
        case finishing
        case denied
        case unavailable
        case failed(String)
    }

    private(set) var status: Status = .idle
    /// Live transcript of the current recording.
    private(set) var transcript: String = ""

    /// True while the microphone is open (the UI shows the stop button).
    var isListening: Bool { status == .listening }
    var isBusy: Bool { status == .listening || status == .requesting || status == .finishing }

    #if os(iOS)
    // Created on first use: views may build many short-lived `Dictation` values.
    @ObservationIgnored private lazy var recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ro-RO"))
    @ObservationIgnored private lazy var engine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var onFinal: ((String) -> Void)?
    @ObservationIgnored private var tapInstalled = false

    var isSupported: Bool { SFSpeechRecognizer.supportedLocales().contains { $0.identifier.hasPrefix("ro") } }

    /// Starts listening, or stops if already listening. `onFinal` receives the transcript when recording ends.
    func toggle(onFinal: @escaping (String) -> Void) {
        switch status {
        case .listening:
            stop()
            return
        case .requesting, .finishing:
            return
        case .idle, .denied, .unavailable, .failed:
            break
        }
        self.onFinal = onFinal
        status = .requesting
        SFSpeechRecognizer.requestAuthorization { auth in
            DispatchQueue.main.async {
                guard self.status == .requesting else { return }
                guard auth == .authorized else { self.status = .denied; return }
                AVAudioApplication.requestRecordPermission { granted in
                    DispatchQueue.main.async {
                        guard self.status == .requesting else { return }
                        guard granted else { self.status = .denied; return }
                        self.begin()
                    }
                }
            }
        }
    }

    private func begin() {
        guard let recognizer, recognizer.isAvailable else { status = .unavailable; return }
        Speech.shared.stop()
        transcript = ""
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetoothHFP])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.request = request

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            // A zero sample rate means the microphone is not available (e.g. another app holds it);
            // installing a tap with it would raise an exception.
            guard format.sampleRate > 0, format.channelCount > 0 else {
                cleanUp()
                status = .unavailable
                return
            }
            if tapInstalled { input.removeTap(onBus: 0) }
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            tapInstalled = true
            engine.prepare()
            try engine.start()
            status = .listening

            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                DispatchQueue.main.async {
                    guard let self, self.status == .listening || self.status == .finishing else { return }
                    if let result {
                        self.transcript = result.bestTranscription.formattedString
                        if result.isFinal { self.finish() }
                    }
                    if error != nil { self.finish() }
                }
            }
        } catch {
            cleanUp()
            status = .failed(error.localizedDescription)
        }
    }

    /// Stops recording; the last words arrive a moment later and are then delivered to `onFinal`.
    func stop() {
        switch status {
        case .requesting:
            status = .idle
            onFinal = nil
        case .listening:
            status = .finishing
            if engine.isRunning { engine.stop() }
            if tapInstalled { engine.inputNode.removeTap(onBus: 0); tapInstalled = false }
            request?.endAudio()
            task?.finish()
            // Do not wait forever for the final result.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                if self?.status == .finishing { self?.finish() }
            }
        case .idle, .finishing, .denied, .unavailable, .failed:
            break
        }
    }

    private func finish() {
        guard status == .listening || status == .finishing else { return }
        let text = transcript
        cleanUp()
        status = .idle
        let callback = onFinal
        onFinal = nil
        callback?(text)
    }

    private func cleanUp() {
        if engine.isRunning { engine.stop() }
        if tapInstalled { engine.inputNode.removeTap(onBus: 0); tapInstalled = false }
        task?.cancel()
        task = nil
        request = nil
        // Back to the normal playback session so sound effects and Romanian audio work again.
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }
    #else
    var isSupported: Bool { false }
    func toggle(onFinal: @escaping (String) -> Void) {}
    func stop() {}
    #endif
}
