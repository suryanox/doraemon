import DoraemonDomain
import Foundation

/// Deterministic offline AI provider for UI development, previews, and automated tests.
public final class MockAIService: AIService, Sendable {
    public let providerKind: AssistantProviderKind = .mock
    private let simulatedDelayNanoseconds: UInt64

    public init(simulatedDelayNanoseconds: UInt64 = 18_000_000) {
        self.simulatedDelayNanoseconds = simulatedDelayNanoseconds
    }

    public var isAvailable: Bool {
        get async { true }
    }

    public var unavailabilityReason: String? {
        get async { nil }
    }

    public func streamReply(
        for messages: [ChatMessage],
        configuration: AIProviderConfiguration
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                guard let lastUserMessage = messages.last(where: { $0.role == .user }) else {
                    continuation.finish(throwing: AIServiceError.emptyConversation)
                    return
                }

                let response = Self.buildDeterministicReply(for: lastUserMessage)
                let tokens = response.split(separator: " ", omittingEmptySubsequences: false).map { String($0) + " " }

                for token in tokens {
                    if Task.isCancelled {
                        continuation.finish(throwing: AIServiceError.cancelled)
                        return
                    }
                    if self.simulatedDelayNanoseconds > 0 {
                        try? await Task.sleep(nanoseconds: self.simulatedDelayNanoseconds)
                    }
                    continuation.yield(token)
                }
                continuation.finish()
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    public static func buildDeterministicReply(for message: ChatMessage) -> String {
        if let urlAttachment = message.attachments.first(where: { $0.kind == .url }) {
            let titleLine = urlAttachment.title.map { "Title: \($0)\n" } ?? ""
            let preview = urlAttachment.extractedContext ?? "URL submitted without fetched body."
            return """
            Summary for \(urlAttachment.value)
            \(titleLine)Key points from extracted context:
            - \(preview.prefix(240))
            - Ask follow-up questions about architecture, takeaways, or specific sections.
            """
        }

        if let pasted = message.attachments.first(where: { $0.kind == .pastedText || $0.kind == .sharedText }) {
            let wordCount = pasted.value.split(whereSeparator: \.isWhitespace).count
            let summaryTail = message.content.isEmpty
                ? "Here is a structured breakdown of the content you shared."
                : "Addressing your question: \(message.content)"
            return "Received \(wordCount) words of attached text. \(summaryTail)"
        }

        return """
        Offline Demo response for: "\(message.content)". \
        Switch to Apple Intelligence (iOS 26+) or configure an OpenAI-compatible API key in Settings \
        for live model responses.
        """
    }
}

/// Resolves the active `AIService` implementation for a chosen provider kind.
public final class AIServiceRegistry: Sendable {
    private let services: [AssistantProviderKind: any AIService]

    public init(services: [AssistantProviderKind: any AIService]) {
        self.services = services
    }

    public static func makeDefault(apiKeyProvider: @escaping @Sendable () -> String?) -> AIServiceRegistry {
        let apple = AppleIntelligenceAIService()
        let openAI = OpenAICompatibleAIService(apiKeyProvider: apiKeyProvider)
        let mock = MockAIService()
        return AIServiceRegistry(services: [
            .appleIntelligence: apple,
            .openAICompatible: openAI,
            .mock: mock
        ])
    }

    public func service(for kind: AssistantProviderKind) -> any AIService {
        services[kind] ?? MockAIService()
    }
}
