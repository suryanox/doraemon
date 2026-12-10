import DoraemonDomain
import Foundation
import SwiftData

@Model
public final class ConversationRecord {
    @Attribute(.unique) public var id: UUID
    public var title: String
    public var createdAt: Date
    public var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \MessageRecord.conversation)
    public var messages: [MessageRecord]

    public init(
        id: UUID = UUID(),
        title: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        messages: [MessageRecord] = []
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.messages = messages
    }
}

@Model
public final class MessageRecord {
    @Attribute(.unique) public var id: UUID
    public var roleRawValue: String
    public var content: String
    public var createdAt: Date
    public var attachmentsData: Data?
    public var errorDescription: String?
    public var sortIndex: Int
    public var conversation: ConversationRecord?

    public init(
        id: UUID = UUID(),
        roleRawValue: String,
        content: String,
        createdAt: Date = Date(),
        attachmentsData: Data? = nil,
        errorDescription: String? = nil,
        sortIndex: Int = 0,
        conversation: ConversationRecord? = nil
    ) {
        self.id = id
        self.roleRawValue = roleRawValue
        self.content = content
        self.createdAt = createdAt
        self.attachmentsData = attachmentsData
        self.errorDescription = errorDescription
        self.sortIndex = sortIndex
        self.conversation = conversation
    }
}
