import AVFoundation
import Foundation

/// Native AVSpeechSynthesizer wrapper for assistant voice output.
@MainActor
public final class AVSpeechOutputService: NSObject, SpeechOutputService {
    public private(set) var state: SpeechOutputState = .idle {
        didSet { onStateChange?(state) }
    }

    public var onStateChange: (@MainActor (SpeechOutputState) -> Void)?

    private let synthesizer = AVSpeechSynthesizer()
    private var activeMessageID: UUID?

    public override init() {
        super.init()
        synthesizer.delegate = self
    }

    public func speak(_ text: String, messageID: UUID?) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
        #endif

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.voice = AVSpeechSynthesisVoice(language: Locale.current.identifier)
            ?? AVSpeechSynthesisVoice(language: "en-US")

        activeMessageID = messageID
        state = .speaking(messageID: messageID)
        synthesizer.speak(utterance)
    }

    public func pause() {
        guard case .speaking(let id) = state else { return }
        if synthesizer.pauseSpeaking(at: .word) {
            state = .paused(messageID: id)
        }
    }

    public func resume() {
        guard case .paused(let id) = state else { return }
        if synthesizer.continueSpeaking() {
            state = .speaking(messageID: id)
        }
    }

    public func stop() {
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }
        activeMessageID = nil
        state = .idle
    }
}

extension AVSpeechOutputService: AVSpeechSynthesizerDelegate {
    nonisolated public func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didFinish utterance: AVSpeechUtterance
    ) {
        Task { @MainActor [weak self] in
            self?.activeMessageID = nil
            self?.state = .idle
        }
    }

    nonisolated public func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didCancel utterance: AVSpeechUtterance
    ) {
        Task { @MainActor [weak self] in
            self?.activeMessageID = nil
            self?.state = .idle
        }
    }
}
