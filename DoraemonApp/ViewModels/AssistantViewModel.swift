import DoraemonAI
import DoraemonDomain
import DoraemonPersistence
import DoraemonSpeech
import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class AssistantViewModel {
    var conversationSummaries: [ConversationSummary] = []
    var activeConversation: Conversation
    var draftText: String = ""
    var pendingAttachment: AssistantAttachment?
    var selectedActionMode: AssistantActionMode = .ask
    var isGenerating: Bool = false
    var isExtractingURL: Bool = false
    var errorMessage: String?
    var providerAvailabilityNote: String?

    var isVoiceSheetPresented: Bool = false
    var voiceCaptureMode: VoiceCaptureMode = .promptAndAct
    var autoSpeakVoiceReplies: Bool = true
    var isQuickDockExpanded: Bool = false

    private(set) var speechInputState: SpeechInputState = .idle
    private(set) var liveVoiceTranscript: String = ""
    private(set) var liveAudioLevel: Double = 0
    private(set) var speechOutputState: SpeechOutputState = .idle

    var configuration: AIProviderConfiguration

    private let conversationStore: any ConversationStore
    private let settingsStore: SettingsAndHandoffStore
    private let keychainStore: any KeychainStore
    private let aiRegistry: AIServiceRegistry
    private let urlExtractor: any URLContentExtractor
    let speechInput: any SpeechInputService
    let speechOutput: any SpeechOutputService

    private var generationTask: Task<Void, Never>?

    init(
        conversationStore: any ConversationStore,
        settingsStore: SettingsAndHandoffStore,
        keychainStore: any KeychainStore,
        aiRegistry: AIServiceRegistry,
        urlExtractor: any URLContentExtractor,
        speechInput: any SpeechInputService,
        speechOutput: any SpeechOutputService
    ) {
        self.conversationStore = conversationStore
        self.settingsStore = settingsStore
        self.keychainStore = keychainStore
        self.aiRegistry = aiRegistry
        self.urlExtractor = urlExtractor
        self.speechInput = speechInput
        self.speechOutput = speechOutput
        self.configuration = settingsStore.loadConfiguration()
        self.activeConversation = Conversation()

        bindSpeechCallbacks()
        loadInitialState()
    }

    private func bindSpeechCallbacks() {
        speechInput.onUpdate = { [weak self] in
            guard let self else { return }
            self.speechInputState = self.speechInput.state
            self.liveVoiceTranscript = self.speechInput.transcript
            self.liveAudioLevel = self.speechInput.audioLevel
        }

        speechOutput.onStateChange = { [weak self] newState in
            self?.speechOutputState = newState
        }
    }

    func loadInitialState() {
        refreshSummaries()
        if let mostRecent = conversationSummaries.first,
           let loaded = try? conversationStore.fetchConversation(id: mostRecent.id) {
            activeConversation = loaded
        }
        Task {
            await refreshProviderAvailability()
        }
    }

    func refreshSummaries() {
        do {
            conversationSummaries = try conversationStore.fetchConversationSummaries()
        } catch {
            errorMessage = "Could not load conversation history: \(error.localizedDescription)"
        }
    }

    func refreshProviderAvailability() async {
        configuration = settingsStore.loadConfiguration()
        let service = aiRegistry.service(for: configuration.kind)
        providerAvailabilityNote = await service.unavailabilityReason
    }

    func startNewConversation() {
        cancelGeneration()
        speechOutput.stop()
        activeConversation = Conversation()
        draftText = ""
        pendingAttachment = nil
        selectedActionMode = .ask
        errorMessage = nil
        HapticFeedback.selection()
    }

    func selectConversation(id: UUID) {
        cancelGeneration()
        speechOutput.stop()
        do {
            if let loaded = try conversationStore.fetchConversation(id: id) {
                activeConversation = loaded
                errorMessage = nil
                HapticFeedback.selection()
            }
        } catch {
            errorMessage = "Could not open conversation: \(error.localizedDescription)"
        }
    }

    func deleteConversations(at offsets: IndexSet) {
        for index in offsets {
            guard conversationSummaries.indices.contains(index) else { continue }
            let targetID = conversationSummaries[index].id
            try? conversationStore.deleteConversation(id: targetID)
            if activeConversation.id == targetID {
                activeConversation = Conversation()
            }
        }
        refreshSummaries()
    }

    func pasteFromClipboard(actionMode: AssistantActionMode? = nil) {
        errorMessage = nil

        if let clipboardURL = UIPasteboard.general.url,
           let scheme = clipboardURL.scheme?.lowercased(),
           scheme == "http" || scheme == "https" {
            HapticFeedback.impact(.light)
            attachAndOptionallyAct(url: clipboardURL, actionMode: actionMode)
            return
        }

        guard let pasted = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !pasted.isEmpty else {
            errorMessage = "Clipboard is empty."
            HapticFeedback.notification(.warning)
            return
        }

        HapticFeedback.impact(.light)

        if let detectedURL = TextInputClassifier.detectedFirstURL(in: pasted),
           pasted == detectedURL.absoluteString {
            attachAndOptionallyAct(url: detectedURL, actionMode: actionMode)
            return
        }

        if pasted.count > 220 || pasted.contains("\n") || actionMode != nil {
            pendingAttachment = AssistantAttachment(kind: .pastedText, value: pasted)
            if let actionMode {
                Task { await sendCurrentInput(mode: actionMode) }
            }
        } else {
            draftText = draftText.isEmpty ? pasted : "\(draftText)\n\(pasted)"
        }
    }

    func attachURL(_ url: URL) async {
        isExtractingURL = true
        defer { isExtractingURL = false }

        let extracted = await urlExtractor.extractContent(from: url)
        pendingAttachment = AssistantAttachment(
            kind: .url,
            value: url.absoluteString,
            title: extracted.title,
            extractedContext: extracted.textSnippet
        )
    }

    func removePendingAttachment() {
        pendingAttachment = nil
        HapticFeedback.selection()
    }

    func sendPromptPreset(_ text: String) {
        draftText = text
        selectedActionMode = .ask
        Task {
            await sendCurrentInput(mode: .ask)
        }
    }

    func runFollowUpAction(_ mode: AssistantActionMode, on message: ChatMessage) {
        let content = message.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return }
        draftText = ActionPromptBuilder.buildPrompt(
            mode: mode,
            userText: content,
            attachments: []
        )
        Task {
            await sendCurrentInput(mode: .ask)
        }
    }

    func sendCurrentInput(
        mode: AssistantActionMode? = nil,
        speakReplyWhenDone: Bool = false
    ) async {
        let activeMode = mode ?? selectedActionMode
        let trimmedText = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        let attachments = await resolveAttachmentsForSubmission(trimmedText: trimmedText)
        guard !trimmedText.isEmpty || !attachments.isEmpty else { return }

        cancelGeneration()
        speechOutput.stop()
        errorMessage = nil

        let promptBody = ActionPromptBuilder.buildPrompt(
            mode: activeMode,
            userText: trimmedText,
            attachments: attachments
        )
        guard !promptBody.isEmpty else { return }

        if activeConversation.messages.isEmpty {
            activeConversation.title = TextInputClassifier.suggestedTitle(from: promptBody)
        }

        let userMessage = ChatMessage(role: .user, content: promptBody, attachments: attachments)
        let assistantID = UUID()
        let assistantMessage = ChatMessage(id: assistantID, role: .assistant, content: "", isStreaming: true)

        activeConversation.messages.append(userMessage)
        activeConversation.messages.append(assistantMessage)
        activeConversation.updatedAt = Date()

        draftText = ""
        pendingAttachment = nil
        selectedActionMode = .ask
        isGenerating = true
        HapticFeedback.impact(.medium)
        persistActiveConversation()

        configuration = settingsStore.loadConfiguration()
        let service = aiRegistry.service(for: configuration.kind)
        let requestMessages = Array(activeConversation.messages.dropLast())

        generationTask = Task {
            await streamAssistantReply(
                using: service,
                requestMessages: requestMessages,
                assistantMessageID: assistantID,
                speakReplyWhenDone: speakReplyWhenDone
            )
        }
    }

    func cancelGeneration() {
        generationTask?.cancel()
        generationTask = nil
        if let lastIndex = activeConversation.messages.indices.last,
           activeConversation.messages[lastIndex].isStreaming {
            activeConversation.messages[lastIndex].isStreaming = false
            persistActiveConversation()
        }
        isGenerating = false
    }

    private func attachAndOptionallyAct(url: URL, actionMode: AssistantActionMode?) {
        Task {
            await attachURL(url)
            if let actionMode {
                await sendCurrentInput(mode: actionMode)
            }
        }
    }

    private func resolveAttachmentsForSubmission(trimmedText: String) async -> [AssistantAttachment] {
        if let pendingAttachment {
            return [pendingAttachment]
        }
        if let detectedURL = TextInputClassifier.detectedFirstURL(in: trimmedText),
           trimmedText == detectedURL.absoluteString {
            let extracted = await urlExtractor.extractContent(from: detectedURL)
            return [
                AssistantAttachment(
                    kind: .url,
                    value: detectedURL.absoluteString,
                    title: extracted.title,
                    extractedContext: extracted.textSnippet
                )
            ]
        }
        return []
    }

    private func streamAssistantReply(
        using service: any AIService,
        requestMessages: [ChatMessage],
        assistantMessageID: UUID,
        speakReplyWhenDone: Bool
    ) async {
        var accumulated = ""
        do {
            for try await delta in service.streamReply(for: requestMessages, configuration: configuration) {
                if Task.isCancelled { break }
                accumulated.append(delta)
                updateAssistantMessage(id: assistantMessageID, content: accumulated, isStreaming: true, error: nil)
            }

            let finalContent = accumulated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "No response text was returned."
                : accumulated
            updateAssistantMessage(id: assistantMessageID, content: finalContent, isStreaming: false, error: nil)
            isGenerating = false
            persistActiveConversation()
            HapticFeedback.notification(.success)

            if speakReplyWhenDone {
                speechOutput.speak(finalContent, messageID: assistantMessageID)
            }
        } catch {
            let message = error.localizedDescription
            let contentToKeep = accumulated.isEmpty ? "Unable to complete response." : accumulated
            updateAssistantMessage(
                id: assistantMessageID,
                content: contentToKeep,
                isStreaming: false,
                error: message
            )
            errorMessage = message
            isGenerating = false
            persistActiveConversation()
            HapticFeedback.notification(.error)
        }
    }

    private func updateAssistantMessage(
        id: UUID,
        content: String,
        isStreaming: Bool,
        error: String?
    ) {
        guard let index = activeConversation.messages.firstIndex(where: { $0.id == id }) else {
            return
        }
        activeConversation.messages[index].content = content
        activeConversation.messages[index].isStreaming = isStreaming
        activeConversation.messages[index].errorDescription = error
        activeConversation.updatedAt = Date()
    }

    private func persistActiveConversation() {
        do {
            try conversationStore.saveConversation(activeConversation)
            refreshSummaries()
        } catch {
            errorMessage = "Could not save conversation: \(error.localizedDescription)"
        }
    }

    func consumePendingHandoffIfNeeded() {
        guard let payload = settingsStore.consumePendingHandoff() else {
            return
        }

        startNewConversation()

        if let sharedURL = payload.url {
            Task {
                await attachURL(sharedURL)
                draftText = payload.text ?? ""
                await sendCurrentInput(mode: .summarize)
            }
            return
        }

        if let sharedText = payload.text?.trimmingCharacters(in: .whitespacesAndNewlines),
           !sharedText.isEmpty {
            if let detectedURL = TextInputClassifier.detectedFirstURL(in: sharedText),
               sharedText == detectedURL.absoluteString {
                Task {
                    await attachURL(detectedURL)
                    await sendCurrentInput(mode: .summarize)
                }
            } else {
                pendingAttachment = AssistantAttachment(kind: .sharedText, value: sharedText)
                Task {
                    await sendCurrentInput(mode: .summarize)
                }
            }
        }
    }
}
