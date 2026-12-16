import Foundation

/// Explicit errors surfaced while generating text.
public enum AIServiceError: Error, LocalizedError, Sendable, Equatable {
    case providerUnavailable(String)
    case emptyPrompt
    case generationFailed(String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .providerUnavailable(let reason):
            return reason
        case .emptyPrompt:
            return "There is no text to work on."
        case .generationFailed(let message):
            return "The model couldn't finish: \(message)"
        case .cancelled:
            return "Generation was cancelled."
        }
    }
}

/// Text generation backend. Doraemon uses Apple's on-device model, plus an offline demo for the simulator.
public protocol AIService: Sendable {
    /// `nil` when the model is ready, otherwise a human-readable reason it can't be used.
    var unavailabilityReason: String? { get async }

    func streamReply(
        prompt: String,
        instructions: String,
        temperature: Double
    ) -> AsyncThrowingStream<String, Error>
}

public extension AIService {
    func generateReply(
        prompt: String,
        instructions: String,
        temperature: Double
    ) async throws -> String {
        var result = ""
        for try await chunk in streamReply(prompt: prompt, instructions: instructions, temperature: temperature) {
            result.append(chunk)
        }
        return result
    }
}
