@testable import DoraemonAI
@testable import DoraemonDomain
@testable import DoraemonPersistence
@testable import DoraemonSpeech
import Foundation
import Testing

@Suite("QuickActionURLCodec")
struct QuickActionURLCodecTests {
    @Test("Round-trips all quick actions")
    func roundTripsAllActions() throws {
        let sampleURL = try #require(
            URL(string: "https://developer.apple.com/documentation/foundationmodels")
        )
        let actions: [QuickActionRequest] = [
            .ask(initialText: nil),
            .ask(initialText: "Explain actor reentrancy in Swift"),
            .summarizeURL(sampleURL),
            .summarizeClipboard,
            .explainClipboard,
            .dictate,
            .voiceSession
        ]

        for action in actions {
            let encoded = try #require(QuickActionURLCodec.url(for: action))
            let decoded = QuickActionURLCodec.decode(encoded)
            #expect(decoded == action)
        }
    }

    @Test("Rejects unrelated schemes and unknown hosts")
    func rejectsInvalidURLs() throws {
        let wrongScheme = try #require(URL(string: "https://example.com/ask"))
        let unknownHost = try #require(URL(string: "doraemon://unknown"))
        let missingURLParam = try #require(URL(string: "doraemon://summarize-url"))

        #expect(QuickActionURLCodec.decode(wrongScheme) == nil)
        #expect(QuickActionURLCodec.decode(unknownHost) == nil)
        #expect(QuickActionURLCodec.decode(missingURLParam) == nil)
    }
}

@Suite("TextInputClassifier")
struct TextInputClassifierTests {
    @Test("Detects standalone and embedded HTTP URLs")
    func detectsURLs() {
        #expect(TextInputClassifier.detectedFirstURL(in: "https://swift.org")?.absoluteString == "https://swift.org")
        #expect(
            TextInputClassifier.detectedFirstURL(
                in: "Check out https://example.com/architecture for details"
            )?.absoluteString == "https://example.com/architecture"
        )
        #expect(TextInputClassifier.detectedFirstURL(in: "Just plain architectural notes") == nil)
    }

    @Test("Generates concise conversation titles")
    func generatesTitles() {
        #expect(TextInputClassifier.suggestedTitle(from: "\n  Design a rate limiter \n details") == "Design a rate limiter")
        let long = String(repeating: "a", count: 60)
        let title = TextInputClassifier.suggestedTitle(from: long)
        #expect(title.count == 44)
        #expect(title.hasSuffix("..."))
    }

    @Test("ActionPromptBuilder constructs Ask, Explain, and Summarize prompts")
    func buildsActionPrompts() {
        let urlAttachment = AssistantAttachment(kind: .url, value: "https://swift.org")

        #expect(
            ActionPromptBuilder.buildPrompt(mode: .ask, userText: "How do actors work?", attachments: [])
            == "How do actors work?"
        )
        #expect(
            ActionPromptBuilder.buildPrompt(mode: .explain, userText: "Consistent hashing", attachments: [])
                .contains("Explain the following clearly")
        )
        #expect(
            ActionPromptBuilder.buildPrompt(mode: .summarize, userText: "", attachments: [urlAttachment])
                .contains("Summarize this link concisely")
        )
    }
}

@Suite("PromptFormatter & URL Parsing")
struct PromptFormatterAndURLTests {
    @Test("Formats message attachments consistently")
    func formatsMessageWithAttachments() {
        let attachment = AssistantAttachment(
            kind: .url,
            value: "https://example.com/post",
            title: "System Design Notes",
            extractedContext: "Event sourcing decouples writes from read projections."
        )
        let message = ChatMessage(
            role: .user,
            content: "Summarize the trade-offs",
            attachments: [attachment]
        )

        let transcript = PromptFormatter.buildConversationTranscript(
            messages: [message],
            systemPrompt: "Be concise."
        )

        #expect(transcript.count == 2)
        #expect(transcript[0].role == .system)
        #expect(transcript[1].text.contains("Summarize the trade-offs"))
        #expect(transcript[1].text.contains("Page Title: System Design Notes"))
        #expect(transcript[1].text.contains("Event sourcing decouples writes"))
    }

    @Test("Strips scripts and styles while extracting HTML title")
    func parsesHTMLCleanly() {
        let html = """
        <html>
          <head>
            <title>Swift Concurrency &amp; Actors</title>
            <style>body { color: red; }</style>
            <script>console.log("ignore me")</script>
          </head>
          <body>
            <h1>Actor Isolation</h1>
            <p>Actors protect mutable state &amp; prevent data races.</p>
          </body>
        </html>
        """

        let parsed = URLSessionURLContentExtractor.parseHTMLOrPlainText(html, maxLength: 500)
        #expect(parsed.title == "Swift Concurrency & Actors")
        #expect(parsed.text.contains("Actor Isolation"))
        #expect(parsed.text.contains("prevent data races."))
        #expect(!parsed.text.contains("ignore me"))
        #expect(!parsed.text.contains("color: red"))
    }
}

@Suite("AI Services")
struct AIServiceTests {
    @Test("MockAIService streams deterministic replies and handles empty conversation")
    func mockStreamsAndValidates() async throws {
        let service = MockAIService(simulatedDelayNanoseconds: 0)
        let config = AIProviderConfiguration(kind: .mock)

        let reply = try await service.generateReply(
            for: [ChatMessage(role: .user, content: "Explain CAP theorem")],
            configuration: config
        )
        #expect(reply.contains("Explain CAP theorem"))

        await #expect(throws: AIServiceError.emptyConversation) {
            _ = try await service.generateReply(for: [], configuration: config)
        }
    }

    @Test("OpenAICompatibleAIService validates API key and parses SSE lines")
    func openAIValidationAndSSE() async throws {
        let missingKeyService = OpenAICompatibleAIService(apiKeyProvider: { nil })
        #expect(await missingKeyService.isAvailable == false)

        await #expect(throws: AIServiceError.missingAPIKey) {
            _ = try await missingKeyService.generateReply(
                for: [ChatMessage(role: .user, content: "Hello")],
                configuration: AIProviderConfiguration(kind: .openAICompatible)
            )
        }

        let deltaLine = #"data: {"choices":[{"delta":{"content":"Hello"}}]}"#
        #expect(OpenAICompatibleAIService.parseSSELine(deltaLine) == "Hello")
        #expect(OpenAICompatibleAIService.parseSSELine("data: [DONE]") == OpenAICompatibleAIService.doneSentinel)
        #expect(OpenAICompatibleAIService.parseSSELine(": keep-alive") == nil)
    }

    @Test("OpenAICompatibleAIService streams SSE via URLSession")
    func openAIStreamsWithMockProtocol() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        let session = URLSession(configuration: configuration)

        StubURLProtocol.handler = { request in
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
            let sse = """
            data: {"choices":[{"delta":{"content":"Distributed "}}]}
            data: {"choices":[{"delta":{"content":"consensus"}}]}
            data: [DONE]
            """
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "text/event-stream"]
            )!
            return (response, Data(sse.utf8))
        }

        let service = OpenAICompatibleAIService(session: session, apiKeyProvider: { "test-key" })
        let output = try await service.generateReply(
            for: [ChatMessage(role: .user, content: "What is Raft?")],
            configuration: AIProviderConfiguration(kind: .openAICompatible)
        )
        #expect(output == "Distributed consensus")
    }
}

@Suite("Persistence & Speech State")
struct PersistenceAndSpeechTests {
    @MainActor
    @Test("SwiftDataConversationStore saves, updates, lists, and deletes conversations")
    func swiftDataRoundTrip() throws {
        let container = try SwiftDataConversationStore.makeDefaultContainer(inMemoryOnly: true)
        let store = SwiftDataConversationStore(modelContext: container.mainContext)

        let attachment = AssistantAttachment(kind: .pastedText, value: "let x = 1")
        var conversation = Conversation(
            title: "Swift Actor Question",
            messages: [
                ChatMessage(role: .user, content: "Review this snippet", attachments: [attachment]),
                ChatMessage(role: .assistant, content: "Looks clean.")
            ]
        )

        try store.saveConversation(conversation)

        let summaries = try store.fetchConversationSummaries()
        #expect(summaries.count == 1)
        #expect(summaries.first?.title == "Swift Actor Question")
        #expect(summaries.first?.messageCount == 2)

        let loaded = try #require(try store.fetchConversation(id: conversation.id))
        #expect(loaded.messages.count == 2)
        #expect(loaded.messages[0].attachments == [attachment])

        conversation.messages.append(ChatMessage(role: .user, content: "Follow-up"))
        conversation.updatedAt = Date().addingTimeInterval(10)
        try store.saveConversation(conversation)

        let reloaded = try #require(try store.fetchConversation(id: conversation.id))
        #expect(reloaded.messages.count == 3)

        try store.deleteConversation(id: conversation.id)
        #expect(try store.fetchConversationSummaries().isEmpty)
    }

    @Test("SettingsAndHandoffStore persists config and consumes handoff once")
    func settingsAndHandoff() {
        let suiteName = "com.sooraj.doraemon.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SettingsAndHandoffStore(userDefaults: defaults)
        var config = AIProviderConfiguration()
        config.kind = .openAICompatible
        config.modelName = "gpt-4.1"
        store.saveConfiguration(config)
        #expect(store.loadConfiguration() == config)

        let payload = SharedHandoffPayload(text: "Explain Raft", url: URL(string: "https://raft.github.io"))
        store.savePendingHandoff(payload)
        #expect(store.consumePendingHandoff() == payload)
        #expect(store.consumePendingHandoff() == nil)

        store.savePendingQuickAction(.summarizeClipboard)
        #expect(store.consumePendingQuickAction() == .summarizeClipboard)
        #expect(store.consumePendingQuickAction() == nil)
    }

    @Test("Speech state helpers report activity accurately")
    func speechStateHelpers() {
        #expect(SpeechInputState.idle.isActive == false)
        #expect(SpeechInputState.listening.isActive == true)
        #expect(SpeechInputState.failed("err").isActive == false)

        #expect(SpeechOutputState.idle.isSpeaking == false)
        #expect(SpeechOutputState.speaking(messageID: nil).isSpeaking == true)
        #expect(SpeechOutputState.paused(messageID: nil).isSpeaking == false)
    }
}

private final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
