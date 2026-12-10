import AppIntents
import DoraemonDomain
import DoraemonPersistence
import Foundation

@MainActor
final class QuickActionBridge {
    static let shared = QuickActionBridge()
    var onAction: ((QuickActionRequest) -> Void)?

    func dispatch(_ action: QuickActionRequest) {
        if let onAction {
            onAction(action)
        } else {
            SettingsAndHandoffStore().savePendingQuickAction(action)
        }
    }
}

struct AskDoraemonIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask Doraemon"
    static let description = IntentDescription("Opens Doraemon ready for a question or prompt.")
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Prompt")
    var prompt: String?

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickActionBridge.shared.dispatch(.ask(initialText: prompt))
        return .result()
    }
}

struct SummarizeClipboardIntent: AppIntent {
    static let title: LocalizedStringResource = "Summarize Clipboard with Doraemon"
    static let description = IntentDescription("Opens Doraemon and summarizes the text or URL on your clipboard.")
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickActionBridge.shared.dispatch(.summarizeClipboard)
        return .result()
    }
}

struct ExplainClipboardIntent: AppIntent {
    static let title: LocalizedStringResource = "Explain Clipboard with Doraemon"
    static let description = IntentDescription("Opens Doraemon and explains the text or URL on your clipboard.")
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickActionBridge.shared.dispatch(.explainClipboard)
        return .result()
    }
}

struct DictateToDoraemonIntent: AppIntent {
    static let title: LocalizedStringResource = "Dictate to Doraemon"
    static let description = IntentDescription("Opens Doraemon in dictation mode to capture spoken text or prompts.")
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickActionBridge.shared.dispatch(.dictate)
        return .result()
    }
}

struct StartVoiceSessionIntent: AppIntent {
    static let title: LocalizedStringResource = "Talk to Doraemon"
    static let description = IntentDescription("Opens Doraemon directly into conversational voice prompt mode.")
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickActionBridge.shared.dispatch(.voiceSession)
        return .result()
    }
}

struct SummarizeURLIntent: AppIntent {
    static let title: LocalizedStringResource = "Summarize URL with Doraemon"
    static let description = IntentDescription("Opens Doraemon to summarize and explain a web page URL.")
    static let openAppWhenRun: Bool = true

    @Parameter(title: "URL")
    var url: URL

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickActionBridge.shared.dispatch(.summarizeURL(url))
        return .result()
    }
}

struct DoraemonShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AskDoraemonIntent(),
            phrases: [
                "Ask \(.applicationName)",
                "Open \(.applicationName)"
            ],
            shortTitle: "Ask Doraemon",
            systemImageName: "sparkles"
        )
        AppShortcut(
            intent: SummarizeClipboardIntent(),
            phrases: [
                "Summarize clipboard with \(.applicationName)",
                "Summarize in \(.applicationName)"
            ],
            shortTitle: "Summarize Clipboard",
            systemImageName: "text.alignleft"
        )
        AppShortcut(
            intent: ExplainClipboardIntent(),
            phrases: [
                "Explain clipboard with \(.applicationName)",
                "Explain in \(.applicationName)"
            ],
            shortTitle: "Explain Clipboard",
            systemImageName: "lightbulb"
        )
        AppShortcut(
            intent: DictateToDoraemonIntent(),
            phrases: [
                "Dictate to \(.applicationName)",
                "Dictate with \(.applicationName)"
            ],
            shortTitle: "Dictate",
            systemImageName: "waveform.and.mic"
        )
        AppShortcut(
            intent: StartVoiceSessionIntent(),
            phrases: [
                "Talk to \(.applicationName)",
                "Voice ask \(.applicationName)"
            ],
            shortTitle: "Voice Ask",
            systemImageName: "mic.fill"
        )
    }
}
