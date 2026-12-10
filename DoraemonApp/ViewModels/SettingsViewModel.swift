import DoraemonAI
import DoraemonDomain
import DoraemonPersistence
import Foundation
import Observation

@MainActor
@Observable
final class SettingsViewModel {
    var selectedProvider: AssistantProviderKind
    var modelName: String
    var endpointString: String
    var systemPrompt: String
    var temperature: Double
    var apiKeyInput: String = ""
    var hasStoredAPIKey: Bool = false
    var availabilityDescription: String = ""
    var statusMessage: String?

    private let settingsStore: SettingsAndHandoffStore
    private let keychainStore: any KeychainStore
    private let aiRegistry: AIServiceRegistry

    init(
        settingsStore: SettingsAndHandoffStore,
        keychainStore: any KeychainStore,
        aiRegistry: AIServiceRegistry
    ) {
        self.settingsStore = settingsStore
        self.keychainStore = keychainStore
        self.aiRegistry = aiRegistry

        let config = settingsStore.loadConfiguration()
        self.selectedProvider = config.kind
        self.modelName = config.modelName
        self.endpointString = config.endpointURL.absoluteString
        self.systemPrompt = config.systemPrompt
        self.temperature = config.temperature

        loadKeychainState()
    }

    func loadKeychainState() {
        let existing = (try? keychainStore.readString(for: SettingsAndHandoffStore.apiKeyAccount)) ?? ""
        hasStoredAPIKey = !existing.isEmpty
        Task {
            await refreshAvailability()
        }
    }

    func refreshAvailability() async {
        let service = aiRegistry.service(for: selectedProvider)
        if let reason = await service.unavailabilityReason {
            availabilityDescription = reason
        } else {
            availabilityDescription = "Ready"
        }
    }

    func saveConfiguration() {
        let endpoint = URL(string: endpointString.trimmingCharacters(in: .whitespacesAndNewlines))
            ?? AIProviderConfiguration.defaultOpenAIEndpoint

        let updated = AIProviderConfiguration(
            kind: selectedProvider,
            modelName: modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "gpt-4.1-mini"
                : modelName.trimmingCharacters(in: .whitespacesAndNewlines),
            endpointURL: endpoint,
            systemPrompt: systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? AIProviderConfiguration.defaultSystemPrompt
                : systemPrompt,
            temperature: temperature
        )
        settingsStore.saveConfiguration(updated)

        let trimmedKey = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedKey.isEmpty {
            do {
                try keychainStore.saveString(trimmedKey, for: SettingsAndHandoffStore.apiKeyAccount)
                hasStoredAPIKey = true
                apiKeyInput = ""
                statusMessage = "Settings and API key saved."
            } catch {
                statusMessage = "Could not save API key: \(error.localizedDescription)"
            }
        } else {
            statusMessage = "Settings saved."
        }

        Task {
            await refreshAvailability()
        }
    }

    func clearAPIKey() {
        do {
            try keychainStore.deleteValue(for: SettingsAndHandoffStore.apiKeyAccount)
            hasStoredAPIKey = false
            apiKeyInput = ""
            statusMessage = "API key removed from Keychain."
            Task {
                await refreshAvailability()
            }
        } catch {
            statusMessage = "Could not delete API key: \(error.localizedDescription)"
        }
    }
}
