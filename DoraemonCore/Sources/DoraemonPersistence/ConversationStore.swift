import DoraemonDomain
import Foundation
import SwiftData

/// Persistence boundary for conversations and messages.
@MainActor
public protocol ConversationStore {
    func fetchConversationSummaries() throws -> [ConversationSummary]
    func fetchConversation(id: UUID) throws -> Conversation?
    func saveConversation(_ conversation: Conversation) throws
    func deleteConversation(id: UUID) throws
}

@MainActor
public final class SwiftDataConversationStore: ConversationStore {
    private let modelContext: ModelContext

    public init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    public static func makeDefaultContainer(
        inMemoryOnly: Bool = false,
        appGroupIdentifier: String? = nil
    ) throws -> ModelContainer {
        let schema = Schema([ConversationRecord.self, MessageRecord.self])
        let configuration: ModelConfiguration
        if inMemoryOnly {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else if let appGroupIdentifier,
                  let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
            let storeURL = groupURL.appendingPathComponent("Doraemon.sqlite")
            configuration = ModelConfiguration(schema: schema, url: storeURL)
        } else {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        }
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    public func fetchConversationSummaries() throws -> [ConversationSummary] {
        let descriptor = FetchDescriptor<ConversationRecord>(
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        let records = try modelContext.fetch(descriptor)
        return records.map { record in
            let sortedMessages = record.messages.sorted {
                if $0.sortIndex != $1.sortIndex {
                    return $0.sortIndex < $1.sortIndex
                }
                return $0.createdAt < $1.createdAt
            }
            let preview = sortedMessages.last?.content
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? "Empty conversation"
            return ConversationSummary(
                id: record.id,
                title: record.title,
                createdAt: record.createdAt,
                updatedAt: record.updatedAt,
                previewText: preview,
                messageCount: sortedMessages.count
            )
        }
    }

    public func fetchConversation(id: UUID) throws -> Conversation? {
        let predicate = #Predicate<ConversationRecord> { $0.id == id }
        let descriptor = FetchDescriptor<ConversationRecord>(predicate: predicate)
        guard let record = try modelContext.fetch(descriptor).first else {
            return nil
        }
        let sortedMessages = record.messages
            .sorted {
                if $0.sortIndex != $1.sortIndex {
                    return $0.sortIndex < $1.sortIndex
                }
                return $0.createdAt < $1.createdAt
            }
            .map { messageRecord in
                let attachments: [AssistantAttachment]
                if let data = messageRecord.attachmentsData,
                   let decoded = try? JSONDecoder().decode([AssistantAttachment].self, from: data) {
                    attachments = decoded
                } else {
                    attachments = []
                }
                return ChatMessage(
                    id: messageRecord.id,
                    role: MessageRole(rawValue: messageRecord.roleRawValue) ?? .user,
                    content: messageRecord.content,
                    createdAt: messageRecord.createdAt,
                    attachments: attachments,
                    isStreaming: false,
                    errorDescription: messageRecord.errorDescription
                )
            }
        return Conversation(
            id: record.id,
            title: record.title,
            createdAt: record.createdAt,
            updatedAt: record.updatedAt,
            messages: sortedMessages
        )
    }

    public func saveConversation(_ conversation: Conversation) throws {
        let targetID = conversation.id
        let predicate = #Predicate<ConversationRecord> { $0.id == targetID }
        let descriptor = FetchDescriptor<ConversationRecord>(predicate: predicate)

        let record: ConversationRecord
        if let existing = try modelContext.fetch(descriptor).first {
            record = existing
            record.title = conversation.title
            record.updatedAt = conversation.updatedAt
        } else {
            record = ConversationRecord(
                id: conversation.id,
                title: conversation.title,
                createdAt: conversation.createdAt,
                updatedAt: conversation.updatedAt
            )
            modelContext.insert(record)
        }

        let existingByID = Dictionary(uniqueKeysWithValues: record.messages.map { ($0.id, $0) })
        let incomingIDs = Set(conversation.messages.map(\.id))

        for stale in record.messages where !incomingIDs.contains(stale.id) {
            modelContext.delete(stale)
        }

        var updatedRecords: [MessageRecord] = []
        for (index, message) in conversation.messages.enumerated() {
            let encodedAttachments = message.attachments.isEmpty
                ? nil
                : try? JSONEncoder().encode(message.attachments)

            if let existingMessage = existingByID[message.id] {
                existingMessage.roleRawValue = message.role.rawValue
                existingMessage.content = message.content
                existingMessage.attachmentsData = encodedAttachments
                existingMessage.errorDescription = message.errorDescription
                existingMessage.sortIndex = index
                updatedRecords.append(existingMessage)
            } else {
                let inserted = MessageRecord(
                    id: message.id,
                    roleRawValue: message.role.rawValue,
                    content: message.content,
                    createdAt: message.createdAt,
                    attachmentsData: encodedAttachments,
                    errorDescription: message.errorDescription,
                    sortIndex: index,
                    conversation: record
                )
                modelContext.insert(inserted)
                updatedRecords.append(inserted)
            }
        }
        record.messages = updatedRecords
        try modelContext.save()
    }

    public func deleteConversation(id: UUID) throws {
        let predicate = #Predicate<ConversationRecord> { $0.id == id }
        let descriptor = FetchDescriptor<ConversationRecord>(predicate: predicate)
        if let record = try modelContext.fetch(descriptor).first {
            modelContext.delete(record)
            try modelContext.save()
        }
    }
}
