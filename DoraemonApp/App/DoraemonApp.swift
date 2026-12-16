import DoraemonAI
import DoraemonDomain
import DoraemonPersistence
import DoraemonSpeech
import SwiftUI

@main
struct DoraemonApp: App {
    @Environment(\.scenePhase) private var scenePhase

    @State private var viewModel: WorkbenchViewModel

    init() {
        let viewModel = WorkbenchViewModel(
            handoffStore: HandoffStore(),
            liveService: AppleIntelligenceAIService(),
            demoService: MockAIService(),
            urlExtractor: URLSessionURLContentExtractor(),
            speechInput: AppleSpeechInputService()
        )
        _viewModel = State(initialValue: viewModel)

        QuickActionBridge.shared.onAction = { action in
            viewModel.handleQuickAction(action)
        }
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                WorkbenchView(viewModel: viewModel)
            }
            .tint(.doraemonBlue)
            .onOpenURL { url in
                if let action = QuickActionURLCodec.decode(url) {
                    viewModel.handleQuickAction(action)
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
        if let pendingAction = HandoffStore().consumePendingQuickAction() {
            viewModel.handleQuickAction(pendingAction)
        }
        viewModel.consumePendingHandoffIfNeeded()
    }
}
