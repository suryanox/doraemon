import DoraemonDomain
import Foundation

extension AssistantViewModel {
    func openVoiceSession(captureMode: VoiceCaptureMode = .promptAndAct) {
        voiceCaptureMode = captureMode
        isVoiceSheetPresented = true
        HapticFeedback.impact(.medium)
        Task {
            do {
                try await speechInput.startListening()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func toggleVoiceRecording() {
        if speechInput.state.isActive {
            speechInput.stopListening()
        } else {
            Task {
                do {
                    try await speechInput.startListening()
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    func cancelVoiceSession() {
        speechInput.stopListening()
        isVoiceSheetPresented = false
    }

    func insertDictationIntoDraft() {
        let spoken = liveVoiceTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        speechInput.stopListening()
        isVoiceSheetPresented = false

        guard !spoken.isEmpty else { return }
        let current = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        draftText = current.isEmpty ? spoken : "\(current)\n\(spoken)"
        HapticFeedback.selection()
    }

    func submitVoiceTranscript(actionMode: AssistantActionMode = .ask) {
        let spoken = liveVoiceTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        speechInput.stopListening()
        isVoiceSheetPresented = false

        guard !spoken.isEmpty else { return }
        let current = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        draftText = current.isEmpty ? spoken : "\(current)\n\(spoken)"
        let shouldSpeak = autoSpeakVoiceReplies
        Task {
            await sendCurrentInput(mode: actionMode, speakReplyWhenDone: shouldSpeak)
        }
    }

    func toggleSpeak(message: ChatMessage) {
        switch speechOutputState {
        case .speaking(let activeID) where activeID == message.id:
            speechOutput.stop()
        default:
            speechOutput.speak(message.content, messageID: message.id)
        }
        HapticFeedback.selection()
    }

    func stopSpeaking() {
        speechOutput.stop()
    }

    func handleQuickAction(_ action: QuickActionRequest) {
        switch action {
        case .ask(let initialText):
            if let initialText, !initialText.isEmpty {
                startNewConversation()
                draftText = initialText
            }
        case .summarizeURL(let url):
            startNewConversation()
            Task {
                await attachURL(url)
                await sendCurrentInput(mode: .summarize)
            }
        case .summarizeClipboard:
            startNewConversation()
            pasteFromClipboard(actionMode: .summarize)
        case .explainClipboard:
            startNewConversation()
            pasteFromClipboard(actionMode: .explain)
        case .dictate:
            openVoiceSession(captureMode: .dictate)
        case .voiceSession:
            openVoiceSession(captureMode: .promptAndAct)
        }
    }
}
