import DoraemonAI
import DoraemonDomain
import DoraemonPersistence
import DoraemonSpeech
import SwiftData
import SwiftUI

@main
struct DoraemonApp: App {
    @Environment(\.scenePhase) private var scenePhase

    private let modelContainer: ModelContainer
    @State private var assistantViewModel: AssistantViewModel
    @State private var settingsViewModel: SettingsViewModel

    init() {
        let container: ModelContainer
        do {
            container = try SwiftDataConversationStore.makeDefaultContainer(
                appGroupIdentifier: SettingsAndHandoffStore.defaultAppGroupIdentifier
            )
        } catch {
            do {
                container = try SwiftDataConversationStore.makeDefaultContainer(inMemoryOnly: false)
            } catch {
                do {
                    container = try SwiftDataConversationStore.makeDefaultContainer(inMemoryOnly: true)
                } catch {
                    fatalError("Failed to initialize SwiftData ModelContainer: \(error)")
                }
            }
        }
        self.modelContainer = container

        let settingsStore = SettingsAndHandoffStore()
        let keychainStore = SecurityKeychainStore()
        let aiRegistry = AIServiceRegistry.makeDefault {
            try? keychainStore.readString(for: SettingsAndHandoffStore.apiKeyAccount)
        }
        let conversationStore = SwiftDataConversationStore(modelContext: container.mainContext)

        let assistantVM = AssistantViewModel(
            conversationStore: conversationStore,
            settingsStore: settingsStore,
            keychainStore: keychainStore,
            aiRegistry: aiRegistry,
            urlExtractor: URLSessionURLContentExtractor(),
            speechInput: AppleSpeechInputService(),
            speechOutput: AVSpeechOutputService()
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
        .modelContainer(modelContainer)
    }

    private func processPendingExternalTriggers() {
        let store = SettingsAndHandoffStore()
        if let pendingAction = store.consumePendingQuickAction() {
            assistantViewModel.handleQuickAction(pendingAction)
        }
        assistantViewModel.consumePendingHandoffIfNeeded()
    }
}
