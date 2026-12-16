import Foundation

/// Entry points supported by Doraemon from Control Center, Shortcuts, the Share sheet and deep links.
public enum QuickActionRequest: Codable, Sendable, Equatable {
    case open(initialText: String?)
    case summarizeURL(URL)
    case summarizeClipboard
    case explainClipboard
    case dictate
}

/// Encodes and decodes `doraemon://` URLs used by Control Widgets, App Intents, and Share Extensions.
public enum QuickActionURLCodec {
    public static let scheme = "doraemon"

    public static func url(for action: QuickActionRequest) -> URL? {
        var components = URLComponents()
        components.scheme = scheme

        switch action {
        case .open(let initialText):
            components.host = "open"
            if let initialText, !initialText.isEmpty {
                components.queryItems = [URLQueryItem(name: "text", value: initialText)]
            }
        case .summarizeURL(let targetURL):
            components.host = "summarize-url"
            components.queryItems = [URLQueryItem(name: "url", value: targetURL.absoluteString)]
        case .summarizeClipboard:
            components.host = "summarize-clipboard"
        case .explainClipboard:
            components.host = "explain-clipboard"
        case .dictate:
            components.host = "dictate"
        }

        return components.url
    }

    public static func decode(_ url: URL) -> QuickActionRequest? {
        guard url.scheme?.lowercased() == scheme else {
            return nil
        }

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let host = url.host?.lowercased() ?? ""

        switch host {
        case "open":
            let text = components?.queryItems?.first(where: { $0.name == "text" })?.value
            return .open(initialText: text)
        case "summarize-url":
            guard
                let rawURL = components?.queryItems?.first(where: { $0.name == "url" })?.value,
                let targetURL = URL(string: rawURL)
            else {
                return nil
            }
            return .summarizeURL(targetURL)
        case "summarize-clipboard":
            return .summarizeClipboard
        case "explain-clipboard":
            return .explainClipboard
        case "dictate":
            return .dictate
        default:
            return nil
        }
    }
}

/// Payload written by the Share Extension and consumed by the main app via App Group storage.
public struct SharedHandoffPayload: Codable, Sendable, Equatable {
    public let id: UUID
    public let createdAt: Date
    public let text: String?
    public let url: URL?

    public init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        text: String? = nil,
        url: URL? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.text = text
        self.url = url
    }
}
