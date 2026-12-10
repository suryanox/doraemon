import DoraemonDomain
import Foundation
import Security

/// Abstraction over secret storage (Keychain in production, in-memory in tests).
public protocol KeychainStore: Sendable {
    func readString(for account: String) throws -> String?
    func saveString(_ value: String, for account: String) throws
    func deleteValue(for account: String) throws
}

public enum KeychainStoreError: Error, LocalizedError, Sendable, Equatable {
    case unhandledStatus(Int32)
    case invalidData

    public var errorDescription: String? {
        switch self {
        case .unhandledStatus(let status):
            return "Keychain operation failed with OSStatus \(status)."
        case .invalidData:
            return "Keychain item data could not be decoded as UTF-8."
        }
    }
}

public final class SecurityKeychainStore: KeychainStore {
    private let service: String

    public init(service: String = "com.sooraj.doraemon.credentials") {
        self.service = service
    }

    public func readString(for account: String) throws -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw KeychainStoreError.unhandledStatus(status)
        }
        guard let data = item as? Data, let value = String(data: data, encoding: .utf8) else {
            throw KeychainStoreError.invalidData
        }
        return value
    }

    public func saveString(_ value: String, for account: String) throws {
        guard let data = value.data(using: .utf8) else {
            throw KeychainStoreError.invalidData
        }

        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addQuery = baseQuery
            addQuery.merge(attributes) { _, new in new }
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainStoreError.unhandledStatus(addStatus)
            }
            return
        }

        guard updateStatus == errSecSuccess else {
            throw KeychainStoreError.unhandledStatus(updateStatus)
        }
    }

    public func deleteValue(for account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainStoreError.unhandledStatus(status)
        }
    }
}

/// Persists non-sensitive AI configuration and Share Extension handoff payloads.
public final class SettingsAndHandoffStore: @unchecked Sendable {
    public static let defaultAppGroupIdentifier = "group.com.sooraj.doraemon"
    private static let configurationKey = "doraemon.provider.configuration.v1"
    private static let handoffKey = "doraemon.shared.handoff.v1"
    private static let quickActionKey = "doraemon.pending.quickaction.v1"
    public static let apiKeyAccount = "openai_compatible_api_key"

    private let userDefaults: UserDefaults

    public init(appGroupIdentifier: String = SettingsAndHandoffStore.defaultAppGroupIdentifier) {
        self.userDefaults = UserDefaults(suiteName: appGroupIdentifier) ?? .standard
    }

    public init(userDefaults: UserDefaults) {
        self.userDefaults = userDefaults
    }

    public func loadConfiguration() -> AIProviderConfiguration {
        guard
            let data = userDefaults.data(forKey: Self.configurationKey),
            let decoded = try? JSONDecoder().decode(AIProviderConfiguration.self, from: data)
        else {
            return AIProviderConfiguration()
        }
        return decoded
    }

    public func saveConfiguration(_ configuration: AIProviderConfiguration) {
        if let data = try? JSONEncoder().encode(configuration) {
            userDefaults.set(data, forKey: Self.configurationKey)
        }
    }

    public func savePendingHandoff(_ payload: SharedHandoffPayload) {
        if let data = try? JSONEncoder().encode(payload) {
            userDefaults.set(data, forKey: Self.handoffKey)
        }
    }

    public func consumePendingHandoff() -> SharedHandoffPayload? {
        guard let data = userDefaults.data(forKey: Self.handoffKey) else {
            return nil
        }
        userDefaults.removeObject(forKey: Self.handoffKey)
        return try? JSONDecoder().decode(SharedHandoffPayload.self, from: data)
    }

    public func savePendingQuickAction(_ action: QuickActionRequest) {
        if let data = try? JSONEncoder().encode(action) {
            userDefaults.set(data, forKey: Self.quickActionKey)
        }
    }

    public func consumePendingQuickAction() -> QuickActionRequest? {
        guard let data = userDefaults.data(forKey: Self.quickActionKey) else {
            return nil
        }
        userDefaults.removeObject(forKey: Self.quickActionKey)
        return try? JSONDecoder().decode(QuickActionRequest.self, from: data)
    }
}
