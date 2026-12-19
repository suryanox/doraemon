import DoraemonDomain
import Foundation

/// Offline stand-in for the on-device model, for trying the UI where Apple Intelligence isn't available
/// (such as the simulator) and for tests. It echoes the source text and follows Doraemon's output formats.
public final class MockAIService: AIService, Sendable {
    private let simulatedDelayNanoseconds: UInt64

    public init(simulatedDelayNanoseconds: UInt64 = 18_000_000) {
        self.simulatedDelayNanoseconds = simulatedDelayNanoseconds
    }

    public var unavailabilityReason: String? {
        get async { nil }
    }

    public func streamReply(
        prompt: String,
        instructions: String,
        temperature: Double
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                guard !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    continuation.finish(throwing: AIServiceError.emptyPrompt)
                    return
                }

                let tokens = Self.demoReply(for: prompt)
                    .split(separator: " ", omittingEmptySubsequences: false)
                    .map { String($0) + " " }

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

    /// Builds a placeholder reply in whatever format the prompt asked for.
    public static func demoReply(for prompt: String) -> String {
        let source = sourceText(in: prompt)

        var reply = "[Demo] \(source)"
        if prompt.contains("Subject ideas:") {
            reply += "\n\nSubject ideas:\n1. Quick update\n2. A note for you\n3. Following up"
        }
        if prompt.contains("What changed:") {
            reply += "\n\nWhat changed:\n- Demo mode makes no real edits."
        }
        return reply
    }

    /// The text between the closing pair of triple quotes that Doraemon's prompts end with.
    private static func sourceText(in prompt: String) -> String {
        let parts = prompt.components(separatedBy: "\"\"\"")
        guard parts.count >= 3 else { return prompt.trimmingCharacters(in: .whitespacesAndNewlines) }
        return parts[parts.count - 2].trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
