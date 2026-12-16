import DoraemonDomain
import SwiftUI

struct RootView: View {
    @Bindable var viewModel: AssistantViewModel
    @Bindable var settingsViewModel: SettingsViewModel
    @State private var isSettingsPresented = false

    var body: some View {
        NavigationStack {
            AssistantChatView(
                viewModel: viewModel,
                openSettings: { isSettingsPresented = true },
                useOfflineDemo: {
                    settingsViewModel.selectedProvider = .mock
                    settingsViewModel.saveConfiguration()
                    Task { await viewModel.refreshProviderNote() }
                }
            )
        }
        .tint(.doraemonBlue)
        .sheet(
            isPresented: $isSettingsPresented,
            onDismiss: {
                Task { await viewModel.refreshProviderNote() }
            },
            content: {
                SettingsView(viewModel: settingsViewModel)
            }
        )
    }
}
