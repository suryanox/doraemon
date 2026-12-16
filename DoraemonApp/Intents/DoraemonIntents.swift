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
            HandoffStore().savePendingQuickAction(action)
        }
    }
}

struct OpenDoraemonIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Doraemon"
    static let description = IntentDescription("Opens Doraemon, optionally with text already in the box.")
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Text")
    var text: String?

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickActionBridge.shared.dispatch(.open(initialText: text))
        return .result()
    }
}

struct SummarizeClipboardIntent: AppIntent {
    static let title: LocalizedStringResource = "Summarize Clipboard with Doraemon"
    static let description = IntentDescription("Opens Doraemon and summarizes the text on your clipboard.")
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickActionBridge.shared.dispatch(.summarizeClipboard)
        return .result()
    }
}

struct ExplainClipboardIntent: AppIntent {
    static let title: LocalizedStringResource = "Simplify Clipboard with Doraemon"
    static let description = IntentDescription("Opens Doraemon and rewrites the text on your clipboard in simple words.")
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickActionBridge.shared.dispatch(.explainClipboard)
        return .result()
    }
}

struct DictateToDoraemonIntent: AppIntent {
    static let title: LocalizedStringResource = "Dictate to Doraemon"
    static let description = IntentDescription("Opens Doraemon and starts listening.")
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickActionBridge.shared.dispatch(.dictate)
        return .result()
    }
}

struct SummarizeURLIntent: AppIntent {
    static let title: LocalizedStringResource = "Summarize URL with Doraemon"
    static let description = IntentDescription("Opens Doraemon and summarizes a web page.")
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
            intent: OpenDoraemonIntent(),
            phrases: [
                "Open \(.applicationName)"
            ],
            shortTitle: "Open Doraemon",
            systemImageName: "sparkles"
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
                "Simplify clipboard with \(.applicationName)",
                "Simplify in \(.applicationName)"
            ],
            shortTitle: "Simplify Clipboard",
            systemImageName: "lightbulb"
        )
    }
}
