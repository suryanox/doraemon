import DoraemonDomain
import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple's free on-device model (FoundationModels, iOS 26+).
public final class AppleIntelligenceAIService: AIService, Sendable {
    public init() {}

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
                        return "The on-device model is still preparing."
                    @unknown default:
                        return "Apple Intelligence is currently unavailable."
                    }
                }
            } else {
                return "Apple Intelligence requires iOS 26 or later."
            }
            #else
            return "The FoundationModels framework is not available on this platform."
            #endif
        }
    }

    public func streamReply(
        prompt: String,
        instructions: String,
        temperature: Double
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                await self.performStream(
                    prompt: prompt,
                    instructions: instructions,
                    temperature: temperature,
                    continuation: continuation
                )
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private func performStream(
        prompt: String,
        instructions: String,
        temperature: Double,
        continuation: AsyncThrowingStream<String, Error>.Continuation
    ) async {
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPrompt.isEmpty else {
            continuation.finish(throwing: AIServiceError.emptyPrompt)
            return
        }

        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            guard SystemLanguageModel.default.isAvailable else {
                let reason = await unavailabilityReason ?? "Apple Intelligence is unavailable."
                continuation.finish(throwing: AIServiceError.providerUnavailable(reason))
                return
            }

            let session = LanguageModelSession(model: .default, instructions: instructions)
            let options = GenerationOptions(temperature: temperature)

            do {
                var emittedCharacterCount = 0
                for try await snapshot in session.streamResponse(to: trimmedPrompt, options: options) {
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
                continuation.finish(throwing: AIServiceError.generationFailed(error.localizedDescription))
            }
            return
        }
        #endif
        continuation.finish(throwing: AIServiceError.providerUnavailable("Apple Intelligence requires iOS 26 or later."))
    }
}
