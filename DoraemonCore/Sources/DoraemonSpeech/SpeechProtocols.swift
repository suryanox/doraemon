import Foundation

public enum SpeechInputState: Sendable, Equatable {
    case idle
    case requestingPermission
    case listening
    case stopping
    case failed(String)

    public var isActive: Bool {
        switch self {
        case .requestingPermission, .listening, .stopping:
            return true
        case .idle, .failed:
            return false
        }
    }
}

public enum SpeechOutputState: Sendable, Equatable {
    case idle
    case speaking(messageID: UUID?)
    case paused(messageID: UUID?)

    public var isSpeaking: Bool {
        if case .speaking = self { return true }
        return false
    }
}

public enum SpeechServiceError: Error, LocalizedError, Sendable, Equatable {
    case speechPermissionDenied
    case microphonePermissionDenied
    case recognizerUnavailable
    case audioEngineFailure(String)

    public var errorDescription: String? {
        switch self {
        case .speechPermissionDenied:
            return "Speech recognition permission was denied. Enable it in Settings > Privacy & Security."
        case .microphonePermissionDenied:
            return "Microphone permission was denied. Enable it in Settings > Privacy & Security > Microphone."
        case .recognizerUnavailable:
            return "On-device speech recognizer is currently unavailable for this locale."
        case .audioEngineFailure(let message):
            return "Audio input failed: \(message)"
        }
    }
}

@MainActor
public protocol SpeechInputService: AnyObject {
    var state: SpeechInputState { get }
    var transcript: String { get }
    var audioLevel: Double { get }
    var onUpdate: (@MainActor () -> Void)? { get set }

    func startListening() async throws
    func stopListening()
}

@MainActor
public protocol SpeechOutputService: AnyObject {
    var state: SpeechOutputState { get }
    var onStateChange: (@MainActor (SpeechOutputState) -> Void)? { get set }

    func speak(_ text: String, messageID: UUID?)
    func pause()
    func resume()
    func stop()
}
