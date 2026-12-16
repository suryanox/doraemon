import AppIntents
import DoraemonDomain
import DoraemonPersistence
import SwiftUI
import WidgetKit

@main
struct DoraemonControlsBundle: WidgetBundle {
    var body: some Widget {
        DoraemonOpenControl()
        DoraemonDictateControl()
        DoraemonClipboardControl()
    }
}

struct LaunchOpenFromControlIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Doraemon"
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        HandoffStore().savePendingQuickAction(.open(initialText: nil))
        return .result()
    }
}

struct LaunchDictateFromControlIntent: AppIntent {
    static let title: LocalizedStringResource = "Dictate to Doraemon"
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        HandoffStore().savePendingQuickAction(.dictate)
        return .result()
    }
}

struct LaunchClipboardFromControlIntent: AppIntent {
    static let title: LocalizedStringResource = "Summarize Clipboard"
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        HandoffStore().savePendingQuickAction(.summarizeClipboard)
        return .result()
    }
}

struct DoraemonOpenControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.sooraj.doraemon.control.open") {
            ControlWidgetButton(action: LaunchOpenFromControlIntent()) {
                Label("Open Doraemon", systemImage: "sparkles")
            }
        }
        .displayName("Open Doraemon")
        .description("Open Doraemon ready for text.")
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
        .description("Open Doraemon and start listening.")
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
        .description("Summarize whatever text is on the clipboard.")
    }
}
