import DoraemonDomain
import Foundation

/// Shared formatting logic so every AI provider sees consistent conversation and attachment context.
public enum PromptFormatter {
    public struct FormattedMessage: Sendable, Equatable {
        public let role: MessageRole
        public let text: String

        public init(role: MessageRole, text: String) {
            self.role = role
            self.text = text
        }
    }

    public static func renderMessageContent(_ message: ChatMessage) -> String {
        guard !message.attachments.isEmpty else {
            return message.content
        }

        var sections: [String] = []
        let trimmedBody = message.content.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedBody.isEmpty {
            sections.append(trimmedBody)
        }

        for attachment in message.attachments {
            switch attachment.kind {
            case .url:
                var urlBlock = "Attached URL: \(attachment.value)"
                if let title = attachment.title, !title.isEmpty {
                    urlBlock += "\nPage Title: \(title)"
                }
                if let extracted = attachment.extractedContext, !extracted.isEmpty {
                    urlBlock += "\nExtracted Content:\n\(extracted)"
                }
                sections.append(urlBlock)
            case .pastedText:
                sections.append("Pasted Text:\n\(attachment.value)")
            case .sharedText:
                sections.append("Shared Text:\n\(attachment.value)")
            }
        }

        return sections.joined(separator: "\n\n")
    }

    public static func buildConversationTranscript(
        messages: [ChatMessage],
        systemPrompt: String
    ) -> [FormattedMessage] {
        var formatted: [FormattedMessage] = []
        let trimmedSystem = systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedSystem.isEmpty {
            formatted.append(FormattedMessage(role: .system, text: trimmedSystem))
        }

        for message in messages where message.role != .system {
            let rendered = renderMessageContent(message)
            if !rendered.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                formatted.append(FormattedMessage(role: message.role, text: rendered))
            }
        }
        return formatted
    }
}
