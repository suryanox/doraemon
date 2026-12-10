import Foundation

/// Role of a participant in an assistant conversation.
public enum MessageRole: String, Codable, Sendable, CaseIterable {
    case system
    case user
    case assistant
}

/// Metadata attached to a user prompt, such as a pasted block or shared URL.
public struct AssistantAttachment: Identifiable, Codable, Sendable, Equatable, Hashable {
    public enum Kind: String, Codable, Sendable, Equatable, Hashable {
        case url
        case pastedText
        case sharedText
    }

    public let id: UUID
    public let kind: Kind
    public let value: String
    public let title: String?
    public let extractedContext: String?

    public init(
        id: UUID = UUID(),
        kind: Kind,
        value: String,
        title: String? = nil,
        extractedContext: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.value = value
        self.title = title
        self.extractedContext = extractedContext
    }
}

/// Domain representation of a single message in a conversation thread.
public struct ChatMessage: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let role: MessageRole
    public var content: String
    public let createdAt: Date
    public var attachments: [AssistantAttachment]
    public var isStreaming: Bool
    public var errorDescription: String?

    public init(
        id: UUID = UUID(),
        role: MessageRole,
        content: String,
        createdAt: Date = Date(),
        attachments: [AssistantAttachment] = [],
        isStreaming: Bool = false,
        errorDescription: String? = nil
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.createdAt = createdAt
        self.attachments = attachments
        self.isStreaming = isStreaming
        self.errorDescription = errorDescription
    }
}

/// Lightweight summary for conversation lists and history pickers.
public struct ConversationSummary: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let title: String
    public let createdAt: Date
    public let updatedAt: Date
    public let previewText: String
    public let messageCount: Int

    public init(
        id: UUID,
        title: String,
        createdAt: Date,
        updatedAt: Date,
        previewText: String,
        messageCount: Int
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.previewText = previewText
        self.messageCount = messageCount
    }
}

/// Full conversation domain aggregate.
public struct Conversation: Identifiable, Sendable, Equatable {
    public let id: UUID
    public var title: String
    public let createdAt: Date
    public var updatedAt: Date
    public var messages: [ChatMessage]

    public init(
        id: UUID = UUID(),
        title: String = "New Conversation",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        messages: [ChatMessage] = []
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.messages = messages
    }
}
