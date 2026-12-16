import SwiftUI

struct RootView: View {
    @Bindable var viewModel: AssistantViewModel

    var body: some View {
        NavigationStack {
            AssistantChatView(viewModel: viewModel)
        }
        .tint(.doraemonBlue)
    }
}
