import DoraemonAI
import DoraemonDomain
import DoraemonPersistence
import DoraemonSpeech
import SwiftUI

@main
struct DoraemonApp: App {
    @Environment(\.scenePhase) private var scenePhase

    @State private var assistantViewModel: AssistantViewModel

    init() {
        let settingsStore = SettingsAndHandoffStore()
        // Doraemon uses only Apple's on-device model, so no API key is ever needed.
        let aiRegistry = AIServiceRegistry.makeDefault { nil }

        let assistantVM = AssistantViewModel(
            settingsStore: settingsStore,
            aiRegistry: aiRegistry,
            urlExtractor: URLSessionURLContentExtractor(),
            speechInput: AppleSpeechInputService()
        )

        _assistantViewModel = State(initialValue: assistantVM)

        QuickActionBridge.shared.onAction = { action in
            assistantVM.handleQuickAction(action)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(viewModel: assistantViewModel)
                .onOpenURL { url in
                    if let action = QuickActionURLCodec.decode(url) {
                        assistantViewModel.handleQuickAction(action)
                    }
                }
                .onAppear {
                    processPendingExternalTriggers()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        processPendingExternalTriggers()
                    }
                }
        }
    }

    private func processPendingExternalTriggers() {
        let store = SettingsAndHandoffStore()
        if let pendingAction = store.consumePendingQuickAction() {
            assistantViewModel.handleQuickAction(pendingAction)
        }
        assistantViewModel.consumePendingHandoffIfNeeded()
    }
}
