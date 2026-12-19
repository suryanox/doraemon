import Foundation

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

public protocol AIService: Sendable {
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
