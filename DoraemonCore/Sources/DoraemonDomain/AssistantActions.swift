import Foundation

/// High-level action modes Doraemon can perform on typed, pasted, shared, or dictated input.
public enum AssistantActionMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case ask
    case explain
    case summarize

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .ask:
            return "Ask"
        case .explain:
            return "Explain"
        case .summarize:
            return "Summarize"
        }
    }

    public var systemImage: String {
        switch self {
        case .ask:
            return "sparkles"
        case .explain:
            return "lightbulb"
        case .summarize:
            return "text.alignleft"
        }
    }
}

/// How the voice sheet handles recognized speech.
public enum VoiceCaptureMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case promptAndAct
    case dictate

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .promptAndAct:
            return "Prompt AI"
        case .dictate:
            return "Dictate Text"
        }
    }
}

/// Builds consistent prompts for Explain, Summarize, and Ask workflows.
public enum ActionPromptBuilder {
    public static func buildPrompt(
        mode: AssistantActionMode,
        userText: String,
        attachments: [AssistantAttachment]
    ) -> String {
        let trimmed = userText.trimmingCharacters(in: .whitespacesAndNewlines)

        switch mode {
        case .ask:
            if !trimmed.isEmpty {
                return trimmed
            }
            guard let first = attachments.first else {
                return ""
            }
            return first.kind == .url
                ? "Summarize and explain this link."
                : "Explain and summarize this text."

        case .explain:
            if trimmed.isEmpty, let first = attachments.first {
                return first.kind == .url
                    ? "Explain the concepts, architecture, and key ideas in this link clearly with concrete takeaways."
                    : "Explain this clearly, breaking down key concepts, intent, and important details."
            }
            if attachments.isEmpty {
                return "Explain the following clearly, breaking down key concepts and practical implications:\n\n\(trimmed)"
            }
            return "Explain the attached content with focus on: \(trimmed)"

        case .summarize:
            if trimmed.isEmpty, let first = attachments.first {
                return first.kind == .url
                    ? "Summarize this link concisely with key takeaways and important details."
                    : "Summarize the attached text concisely into key points."
            }
            if attachments.isEmpty {
                return "Summarize the following concisely into key bullet points:\n\n\(trimmed)"
            }
            return "Summarize the attached content concisely with focus on: \(trimmed)"
        }
    }
}
