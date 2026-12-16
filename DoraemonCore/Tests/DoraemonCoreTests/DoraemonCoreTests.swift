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
            .open(initialText: nil),
            .open(initialText: "Fix this email before I send it"),
            .summarizeURL(sampleURL),
            .summarizeClipboard,
            .explainClipboard,
            .dictate
        ]

        for action in actions {
            let encoded = try #require(QuickActionURLCodec.url(for: action))
            let decoded = QuickActionURLCodec.decode(encoded)
            #expect(decoded == action)
        }
    }

    @Test("Rejects unrelated schemes and unknown hosts")
    func rejectsInvalidURLs() throws {
        let wrongScheme = try #require(URL(string: "https://example.com/open"))
        let unknownHost = try #require(URL(string: "doraemon://unknown"))
        let missingURLParam = try #require(URL(string: "doraemon://summarize-url"))

        #expect(QuickActionURLCodec.decode(wrongScheme) == nil)
        #expect(QuickActionURLCodec.decode(unknownHost) == nil)
        #expect(QuickActionURLCodec.decode(missingURLParam) == nil)
    }
}

@Suite("Web page text extraction")
struct URLExtractionTests {
    @Test("Strips scripts and styles while extracting the HTML title")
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

@Suite("Offline demo service")
struct MockAIServiceTests {
    @Test("Streams a reply that echoes the source text and rejects blank prompts")
    func streamsAndValidates() async throws {
        let service = MockAIService(simulatedDelayNanoseconds: 0)
        let prompt = "Rewrite this.\n\nText:\n\"\"\"\nhello world\n\"\"\""

        let reply = try await service.generateReply(prompt: prompt, instructions: "", temperature: 0.3)
        #expect(reply.contains("hello world"))

        await #expect(throws: AIServiceError.emptyPrompt) {
            _ = try await service.generateReply(prompt: "  \n", instructions: "", temperature: 0.3)
        }
    }

    @Test("Prompt builder, demo model and parser agree on the three-versions format")
    func threeVersionsRoundTrip() {
        let request = WorkbenchRequest(
            goal: .reply,
            text: "Can you join on Friday?",
            options: [.threeVersions]
        )
        let reply = MockAIService.demoReply(for: WorkbenchPromptBuilder.userPrompt(for: request))
        let result = WorkbenchResultParser.parse(reply, options: [.threeVersions])

        #expect(result.variants.map(\.label) == ["Short", "Warm", "Firm"])
        #expect(result.variants.allSatisfy { $0.text.contains("Can you join on Friday?") })
    }

    @Test("Prompt builder, demo model and parser agree on subject ideas and change notes")
    func extrasRoundTrip() {
        let request = WorkbenchRequest(
            goal: .email,
            text: "Tell Sam the meeting moved",
            options: [.subjectIdeas, .explainChanges]
        )
        let reply = MockAIService.demoReply(for: WorkbenchPromptBuilder.userPrompt(for: request))
        let result = WorkbenchResultParser.parse(reply, options: [.subjectIdeas, .explainChanges])

        #expect(result.subjectIdeas.count == 3)
        #expect(result.changeNotes != nil)
        #expect(result.text.contains("Tell Sam the meeting moved"))
    }
}

@Suite("Handoff and speech state")
struct HandoffAndSpeechTests {
    @Test("HandoffStore delivers each pending handoff and quick action exactly once")
    func handoffIsConsumedOnce() {
        let suiteName = "com.sooraj.doraemon.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = HandoffStore(userDefaults: defaults)

        let payload = SharedHandoffPayload(text: "Fix this", url: URL(string: "https://example.com"))
        store.savePendingHandoff(payload)
        #expect(store.consumePendingHandoff() == payload)
        #expect(store.consumePendingHandoff() == nil)

        store.savePendingQuickAction(.summarizeClipboard)
        #expect(store.consumePendingQuickAction() == .summarizeClipboard)
        #expect(store.consumePendingQuickAction() == nil)
    }

    @Test("Speech input state reports activity accurately")
    func speechStateHelpers() {
        #expect(SpeechInputState.idle.isActive == false)
        #expect(SpeechInputState.requestingPermission.isActive == true)
        #expect(SpeechInputState.listening.isActive == true)
        #expect(SpeechInputState.stopping.isActive == true)
        #expect(SpeechInputState.failed("err").isActive == false)
    }
}
