import DoraemonDomain
import Foundation

/// URLSession-based OpenAI-compatible Chat Completions client supporting Server-Sent Events streaming.
public final class OpenAICompatibleAIService: AIService, Sendable {
    public let providerKind: AssistantProviderKind = .openAICompatible

    private let session: URLSession
    private let apiKeyProvider: @Sendable () -> String?

    public init(
        session: URLSession = .shared,
        apiKeyProvider: @escaping @Sendable () -> String?
    ) {
        self.session = session
        self.apiKeyProvider = apiKeyProvider
    }

    public var isAvailable: Bool {
        get async {
            await unavailabilityReason == nil
        }
    }

    public var unavailabilityReason: String? {
        get async {
            let key = apiKeyProvider()?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return key.isEmpty ? "API key not configured." : nil
        }
    }

    public func streamReply(
        for messages: [ChatMessage],
        configuration: AIProviderConfiguration
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                await self.performStreamingRequest(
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

    private func performStreamingRequest(
        messages: [ChatMessage],
        configuration: AIProviderConfiguration,
        continuation: AsyncThrowingStream<String, Error>.Continuation
    ) async {
        guard let apiKey = apiKeyProvider()?.trimmingCharacters(in: .whitespacesAndNewlines),
              !apiKey.isEmpty else {
            continuation.finish(throwing: AIServiceError.missingAPIKey)
            return
        }

        guard let scheme = configuration.endpointURL.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            continuation.finish(throwing: AIServiceError.invalidEndpoint)
            return
        }

        let transcript = PromptFormatter.buildConversationTranscript(
            messages: messages,
            systemPrompt: configuration.systemPrompt
        )
        guard transcript.contains(where: { $0.role == .user }) else {
            continuation.finish(throwing: AIServiceError.emptyConversation)
            return
        }

        do {
            let request = try Self.makeRequest(
                transcript: transcript,
                configuration: configuration,
                apiKey: apiKey
            )
            let (bytes, response) = try await session.bytes(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                continuation.finish(throwing: AIServiceError.networkFailure("Missing HTTP response."))
                return
            }
            guard (200...299).contains(httpResponse.statusCode) else {
                let errorBody = try await Self.readErrorBody(from: bytes)
                continuation.finish(throwing: AIServiceError.httpError(
                    statusCode: httpResponse.statusCode,
                    message: errorBody
                ))
                return
            }

            for try await line in bytes.lines {
                if Task.isCancelled {
                    continuation.finish(throwing: AIServiceError.cancelled)
                    return
                }
                if let delta = Self.parseSSELine(line) {
                    if delta == Self.doneSentinel { break }
                    continuation.yield(delta)
                }
            }
            continuation.finish()
        } catch is CancellationError {
            continuation.finish(throwing: AIServiceError.cancelled)
        } catch let error as AIServiceError {
            continuation.finish(throwing: error)
        } catch {
            continuation.finish(throwing: AIServiceError.networkFailure(error.localizedDescription))
        }
    }

    private static func readErrorBody(from bytes: URLSession.AsyncBytes) async throws -> String {
        var errorBody = ""
        for try await line in bytes.lines {
            errorBody.append(line)
            if errorBody.count > 1_024 { break }
        }
        return errorBody.isEmpty ? "Request rejected" : errorBody
    }

    static let doneSentinel = "__DORAEMON_SSE_DONE__"

    public static func makeRequest(
        transcript: [PromptFormatter.FormattedMessage],
        configuration: AIProviderConfiguration,
        apiKey: String
    ) throws -> URLRequest {
        var request = URLRequest(url: configuration.endpointURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let payload = ChatCompletionsRequest(
            model: configuration.modelName,
            messages: transcript.map { .init(role: $0.role.rawValue, content: $0.text) },
            temperature: configuration.temperature,
            stream: true
        )
        request.httpBody = try JSONEncoder().encode(payload)
        return request
    }

    public static func parseSSELine(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("data:") else {
            return nil
        }
        let payload = trimmed.dropFirst("data:".count).trimmingCharacters(in: .whitespacesAndNewlines)
        if payload == "[DONE]" {
            return doneSentinel
        }
        guard let data = payload.data(using: .utf8),
              let chunk = try? JSONDecoder().decode(ChatCompletionsStreamChunk.self, from: data) else {
            return nil
        }
        return chunk.choices.first?.delta.content
    }
}

private struct ChatCompletionsRequest: Encodable {
    struct MessagePayload: Encodable {
        let role: String
        let content: String
    }

    let model: String
    let messages: [MessagePayload]
    let temperature: Double
    let stream: Bool
}

private struct ChatCompletionsStreamChunk: Decodable {
    let choices: [ChatCompletionsChoice]
}

private struct ChatCompletionsChoice: Decodable {
    let delta: ChatCompletionsDelta
}

private struct ChatCompletionsDelta: Decodable {
    let content: String?
}
