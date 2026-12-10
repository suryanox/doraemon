import DoraemonDomain
import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// On-device Apple Intelligence provider powered by FoundationModels on iOS 26+.
public final class AppleIntelligenceAIService: AIService, Sendable {
    public let providerKind: AssistantProviderKind = .appleIntelligence

    public init() {}

    public var isAvailable: Bool {
        get async {
            await unavailabilityReason == nil
        }
    }

    public var unavailabilityReason: String? {
        get async {
            #if canImport(FoundationModels)
            if #available(iOS 26.0, macOS 26.0, *) {
                switch SystemLanguageModel.default.availability {
                case .available:
                    return nil
                case .unavailable(let reason):
                    switch reason {
                    case .deviceNotEligible:
                        return "This device does not support Apple Intelligence."
                    case .appleIntelligenceNotEnabled:
                        return "Apple Intelligence is turned off in Settings."
                    case .modelNotReady:
                        return "On-device Apple Intelligence model is still preparing."
                    @unknown default:
                        return "Apple Intelligence is currently unavailable."
                    }
                }
            } else {
                return "Apple Intelligence Foundation Models requires iOS 26 or later."
            }
            #else
            return "FoundationModels framework is not available on this platform."
            #endif
        }
    }

    public func streamReply(
        for messages: [ChatMessage],
        configuration: AIProviderConfiguration
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                await self.performStream(
                    messages: messages,
                    configuration: configuration,
                    continuation: continuation
                )
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private func performStream(
        messages: [ChatMessage],
        configuration: AIProviderConfiguration,
        continuation: AsyncThrowingStream<String, Error>.Continuation
    ) async {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            guard SystemLanguageModel.default.isAvailable else {
                let reason = await unavailabilityReason ?? "Apple Intelligence is unavailable."
                continuation.finish(throwing: AIServiceError.providerUnavailable(reason))
                return
            }

            let transcriptMessages = PromptFormatter.buildConversationTranscript(
                messages: messages,
                systemPrompt: configuration.systemPrompt
            )
            guard !transcriptMessages.isEmpty else {
                continuation.finish(throwing: AIServiceError.emptyConversation)
                return
            }

            let session = LanguageModelSession(
                model: .default,
                instructions: configuration.systemPrompt
            )
            let promptText = Self.composePrompt(from: transcriptMessages)
            let options = GenerationOptions(temperature: configuration.temperature)

            do {
                var emittedCharacterCount = 0
                let responseStream = session.streamResponse(to: promptText, options: options)
                for try await snapshot in responseStream {
                    if Task.isCancelled {
                        continuation.finish(throwing: AIServiceError.cancelled)
                        return
                    }
                    let current = snapshot.content
                    if current.count > emittedCharacterCount {
                        let delta = String(current.dropFirst(emittedCharacterCount))
                        emittedCharacterCount = current.count
                        continuation.yield(delta)
                    }
                }
                continuation.finish()
            } catch is CancellationError {
                continuation.finish(throwing: AIServiceError.cancelled)
            } catch {
                continuation.finish(throwing: AIServiceError.networkFailure(error.localizedDescription))
            }
            return
        }
        #endif
        continuation.finish(throwing: AIServiceError.providerUnavailable(
            "Apple Intelligence requires iOS 26 or later."
        ))
    }

    private static func composePrompt(from messages: [PromptFormatter.FormattedMessage]) -> String {
        let nonSystem = messages.filter { $0.role != .system }
        if nonSystem.count == 1, let only = nonSystem.first {
            return only.text
        }
        return nonSystem.map { message in
            let speaker = message.role == .user ? "User" : "Assistant"
            return "\(speaker): \(message.text)"
        }.joined(separator: "\n\n")
    }
}
