import DoraemonDomain
import Foundation

/// Passes work from the Share extension, Control Center controls and Shortcuts to the main app
/// through the shared App Group.
public final class HandoffStore: @unchecked Sendable {
    public static let defaultAppGroupIdentifier = "group.com.sooraj.doraemon"
    private static let handoffKey = "doraemon.shared.handoff.v1"
    private static let quickActionKey = "doraemon.pending.quickaction.v1"

    private let userDefaults: UserDefaults

    public init(appGroupIdentifier: String = HandoffStore.defaultAppGroupIdentifier) {
        self.userDefaults = UserDefaults(suiteName: appGroupIdentifier) ?? .standard
    }

    public init(userDefaults: UserDefaults) {
        self.userDefaults = userDefaults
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
