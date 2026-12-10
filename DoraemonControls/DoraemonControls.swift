import AppIntents
import DoraemonDomain
import DoraemonPersistence
import SwiftUI
import WidgetKit

@main
struct DoraemonControlsBundle: WidgetBundle {
    var body: some Widget {
        DoraemonAskControl()
        DoraemonDictateControl()
        DoraemonVoiceControl()
        DoraemonClipboardControl()
    }
}

struct LaunchAskFromControlIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask Doraemon"
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        SettingsAndHandoffStore().savePendingQuickAction(.ask(initialText: nil))
        return .result()
    }
}

struct LaunchDictateFromControlIntent: AppIntent {
    static let title: LocalizedStringResource = "Dictate to Doraemon"
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        SettingsAndHandoffStore().savePendingQuickAction(.dictate)
        return .result()
    }
}

struct LaunchVoiceFromControlIntent: AppIntent {
    static let title: LocalizedStringResource = "Voice Ask Doraemon"
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        SettingsAndHandoffStore().savePendingQuickAction(.voiceSession)
        return .result()
    }
}

struct LaunchClipboardFromControlIntent: AppIntent {
    static let title: LocalizedStringResource = "Summarize Clipboard"
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        SettingsAndHandoffStore().savePendingQuickAction(.summarizeClipboard)
        return .result()
    }
}

struct DoraemonAskControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.sooraj.doraemon.control.ask") {
            ControlWidgetButton(action: LaunchAskFromControlIntent()) {
                Label("Ask Doraemon", systemImage: "sparkles")
            }
        }
        .displayName("Ask Doraemon")
        .description("Launch Doraemon ready for a prompt or pasted text.")
    }
}

struct DoraemonDictateControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.sooraj.doraemon.control.dictate") {
            ControlWidgetButton(action: LaunchDictateFromControlIntent()) {
                Label("Dictate", systemImage: "waveform.and.mic")
            }
        }
        .displayName("Dictate to Doraemon")
        .description("Launch Doraemon directly into text dictation mode.")
    }
}

struct DoraemonVoiceControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.sooraj.doraemon.control.voice") {
            ControlWidgetButton(action: LaunchVoiceFromControlIntent()) {
                Label("Voice Ask", systemImage: "mic.fill")
            }
        }
        .displayName("Voice Ask")
        .description("Launch Doraemon directly into speech recognition.")
    }
}

struct DoraemonClipboardControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.sooraj.doraemon.control.clipboard") {
            ControlWidgetButton(action: LaunchClipboardFromControlIntent()) {
                Label("Summarize Clipboard", systemImage: "doc.on.clipboard")
            }
        }
        .displayName("Summarize Clipboard")
        .description("Summarize or explain the current clipboard link or text.")
    }
}
