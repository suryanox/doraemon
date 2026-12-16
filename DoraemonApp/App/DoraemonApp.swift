import DoraemonAI
import DoraemonDomain
import DoraemonPersistence
import DoraemonSpeech
import SwiftUI

@main
struct DoraemonApp: App {
    @Environment(\.scenePhase) private var scenePhase

    @State private var assistantViewModel: AssistantViewModel
    @State private var settingsViewModel: SettingsViewModel

    init() {
        let settingsStore = SettingsAndHandoffStore()
        let keychainStore = SecurityKeychainStore()
        let aiRegistry = AIServiceRegistry.makeDefault {
            try? keychainStore.readString(for: SettingsAndHandoffStore.apiKeyAccount)
        }

        let assistantVM = AssistantViewModel(
            settingsStore: settingsStore,
            aiRegistry: aiRegistry,
            urlExtractor: URLSessionURLContentExtractor(),
            speechInput: AppleSpeechInputService()
        )
        let settingsVM = SettingsViewModel(
            settingsStore: settingsStore,
            keychainStore: keychainStore,
            aiRegistry: aiRegistry
        )

        _assistantViewModel = State(initialValue: assistantVM)
        _settingsViewModel = State(initialValue: settingsVM)

        QuickActionBridge.shared.onAction = { action in
            assistantVM.handleQuickAction(action)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(
                viewModel: assistantViewModel,
                settingsViewModel: settingsViewModel
            )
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
