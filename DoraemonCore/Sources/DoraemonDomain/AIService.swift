import Foundation

/// Supported AI backend providers.
public enum AssistantProviderKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case appleIntelligence
    case openAICompatible
    case mock

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .appleIntelligence:
            return "Apple Intelligence"
        case .openAICompatible:
            return "OpenAI-Compatible API"
        case .mock:
            return "Offline Demo"
        }
    }

    public var subtitle: String {
        switch self {
        case .appleIntelligence:
            return "On-device Foundation Models (iOS 26+)"
        case .openAICompatible:
            return "Remote or self-hosted HTTPS endpoint"
        case .mock:
            return "Local deterministic replies for testing"
        }
    }
}

/// User-configurable parameters for AI generation.
public struct AIProviderConfiguration: Codable, Sendable, Equatable {
    public static let defaultSystemPrompt = """
    You are Doraemon, a concise, technically sharp personal AI assistant on iPhone. \
    Help the user with software architecture, system design, programming, summarization of pasted text or URLs, and quick everyday questions. \
    Be direct, structured, and practical.
    """

    public static let defaultOpenAIEndpoint = URL(string: "https://api.openai.com/v1/chat/completions")!

    public var kind: AssistantProviderKind
    public var modelName: String
    public var endpointURL: URL
    public var systemPrompt: String
    public var temperature: Double

    public init(
        kind: AssistantProviderKind = .appleIntelligence,
        modelName: String = "gpt-4.1-mini",
        endpointURL: URL = AIProviderConfiguration.defaultOpenAIEndpoint,
        systemPrompt: String = AIProviderConfiguration.defaultSystemPrompt,
        temperature: Double = 0.4
    ) {
        self.kind = kind
        self.modelName = modelName
        self.endpointURL = endpointURL
        self.systemPrompt = systemPrompt
        self.temperature = temperature
    }
}

/// Explicit errors surfaced by AI providers.
public enum AIServiceError: Error, LocalizedError, Sendable, Equatable {
    case providerUnavailable(String)
    case missingAPIKey
    case invalidEndpoint
    case networkFailure(String)
    case httpError(statusCode: Int, message: String)
    case decodingFailure(String)
    case emptyConversation
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .providerUnavailable(let reason):
            return reason
        case .missingAPIKey:
            return """
            API key is missing. Add your API key in Settings or switch to Apple Intelligence / Offline Demo.
            """
        case .invalidEndpoint:
            return "The configured API endpoint URL is invalid."
        case .networkFailure(let message):
            return "Network request failed: \(message)"
        case .httpError(let statusCode, let message):
            return "Server returned HTTP \(statusCode): \(message)"
        case .decodingFailure(let message):
            return "Could not decode provider response: \(message)"
        case .emptyConversation:
            return "Enter a message or attach content before sending."
        case .cancelled:
            return "Response generation was cancelled."
        }
    }
}

/// Provider-independent abstraction for assistant response generation.
public protocol AIService: Sendable {
    var providerKind: AssistantProviderKind { get }
    var isAvailable: Bool { get async }
    var unavailabilityReason: String? { get async }

    func streamReply(
        for messages: [ChatMessage],
        configuration: AIProviderConfiguration
    ) -> AsyncThrowingStream<String, Error>

    func generateReply(
        for messages: [ChatMessage],
        configuration: AIProviderConfiguration
    ) async throws -> String
}

public extension AIService {
    func generateReply(
        for messages: [ChatMessage],
        configuration: AIProviderConfiguration
    ) async throws -> String {
        var result = ""
        for try await chunk in streamReply(for: messages, configuration: configuration) {
            result.append(chunk)
        }
        return result
    }
}
