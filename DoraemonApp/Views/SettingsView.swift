import DoraemonDomain
import SwiftUI

struct SettingsView: View {
    @Bindable var viewModel: SettingsViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("AI Provider") {
                    Picker("Provider", selection: $viewModel.selectedProvider) {
                        ForEach(AssistantProviderKind.allCases) { kind in
                            Text(kind.displayName).tag(kind)
                        }
                    }
                    .onChange(of: viewModel.selectedProvider) {
                        Task { await viewModel.refreshAvailability() }
                    }

                    LabeledContent("Status") {
                        Text(statusLabelText)
                            .foregroundStyle(
                                viewModel.availabilityDescription == "Ready" ? .green : .secondary
                            )
                    }

                    Text(viewModel.selectedProvider.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if viewModel.selectedProvider == .openAICompatible {
                    Section("OpenAI-Compatible Endpoint") {
                        TextField("Endpoint URL", text: $viewModel.endpointString)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)

                        TextField("Model Name", text: $viewModel.modelName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        let keyPrompt = viewModel.hasStoredAPIKey
                            ? "API Key stored in Keychain (enter to replace)"
                            : "Enter API Key"
                        SecureField(keyPrompt, text: $viewModel.apiKeyInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                        if viewModel.hasStoredAPIKey {
                            Button("Remove Stored API Key", role: .destructive) {
                                viewModel.clearAPIKey()
                            }
                        }
                    }
                }

                Section("Assistant Behavior") {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Temperature")
                            Spacer()
                            Text(String(format: "%.2f", viewModel.temperature))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        Slider(value: $viewModel.temperature, in: 0...1, step: 0.05)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("System Instructions")
                            .font(.subheadline)
                        TextEditor(text: $viewModel.systemPrompt)
                            .frame(minHeight: 96)
                    }
                }

                Section {
                    Button("Save Settings") {
                        viewModel.saveConfiguration()
                    }
                    .frame(maxWidth: .infinity, alignment: .center)

                    if let statusMessage = viewModel.statusMessage {
                        Text(statusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("iPhone Floating Quick-Access Setup") {
                    QuickAccessGuideRow(
                        title: "AssistiveTouch Floating Button",
                        detail: """
                        Settings > Accessibility > Touch > AssistiveTouch > Custom Actions \
                        (Single/Double Tap or Long Press) > select a Doraemon Shortcut.
                        """
                    )
                    QuickAccessGuideRow(
                        title: "Action Button / Back Tap",
                        detail: """
                        Assign 'Ask Doraemon', 'Dictate', 'Summarize Clipboard', 'Explain Clipboard', \
                        or 'Voice Ask' in Settings > Action Button or Back Tap.
                        """
                    )
                    QuickAccessGuideRow(
                        title: "Control Center",
                        detail: """
                        Swipe down to Control Center > Edit > Add a Control > \
                        choose Doraemon Quick Ask or Voice.
                        """
                    )
                    QuickAccessGuideRow(
                        title: "Safari & App Share Sheet",
                        detail: "Use the iOS Share button on any webpage or selected text and tap Doraemon."
                    )
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        viewModel.saveConfiguration()
                        dismiss()
                    }
                }
            }
        }
    }
    private var statusLabelText: String {
        viewModel.availabilityDescription.isEmpty ? "Checking..." : viewModel.availabilityDescription
    }
}

private struct QuickAccessGuideRow: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
