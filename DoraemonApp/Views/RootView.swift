import DoraemonDomain
import SwiftUI

struct RootView: View {
    @Bindable var viewModel: AssistantViewModel
    @Bindable var settingsViewModel: SettingsViewModel
    @State private var columnVisibility: NavigationSplitViewVisibility = .detailOnly
    @State private var isSettingsPresented = false

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            ConversationListView(viewModel: viewModel)
        } detail: {
            AssistantChatView(
                viewModel: viewModel,
                openSettings: { isSettingsPresented = true }
            )
        }
        .sheet(
            isPresented: $isSettingsPresented,
            onDismiss: {
                Task { await viewModel.refreshProviderAvailability() }
            },
            content: {
                SettingsView(viewModel: settingsViewModel)
            }
        )
        .sheet(isPresented: $viewModel.isVoiceSheetPresented) {
            VoiceAssistantSheet(viewModel: viewModel)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

private struct ConversationListView: View {
    @Bindable var viewModel: AssistantViewModel

    var body: some View {
        List {
            if viewModel.conversationSummaries.isEmpty {
                ContentUnavailableView(
                    "No Conversations Yet",
                    systemImage: "bubble.left.and.bubble.right",
                    description: Text("Ask a question, paste a link, or start a voice chat.")
                )
            } else {
                ForEach(viewModel.conversationSummaries) { summary in
                    Button {
                        viewModel.selectConversation(id: summary.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(summary.title)
                                    .font(.headline)
                                    .lineLimit(1)
                                Spacer()
                                Text(summary.updatedAt, style: .time)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Text(summary.previewText)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        .padding(.vertical, 2)
                    }
                    .tint(.primary)
                }
                .onDelete(perform: viewModel.deleteConversations)
            }
        }
        .navigationTitle("History")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    viewModel.startNewConversation()
                } label: {
                    Label("New Chat", systemImage: "square.and.pencil")
                }
            }
        }
    }
}
