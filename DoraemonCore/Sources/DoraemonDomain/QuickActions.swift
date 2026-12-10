import Foundation

/// Deep-link / App Intent / Share Extension entry points supported by Doraemon.
public enum QuickActionRequest: Codable, Sendable, Equatable {
    case ask(initialText: String?)
    case summarizeURL(URL)
    case summarizeClipboard
    case explainClipboard
    case dictate
    case voiceSession
}

/// Encodes and decodes `doraemon://` URLs used by Control Widgets, App Intents, and Share Extensions.
public enum QuickActionURLCodec {
    public static let scheme = "doraemon"

    public static func url(for action: QuickActionRequest) -> URL? {
        var components = URLComponents()
        components.scheme = scheme

        switch action {
        case .ask(let initialText):
            components.host = "ask"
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
        case .voiceSession:
            components.host = "voice"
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
        case "ask":
            let text = components?.queryItems?.first(where: { $0.name == "text" })?.value
            return .ask(initialText: text)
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
        case "voice":
            return .voiceSession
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

/// Helper for detecting URLs in pasted or typed text.
public enum TextInputClassifier {
    public static func detectedFirstURL(in text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let direct = URL(string: trimmed),
           let scheme = direct.scheme?.lowercased(),
           scheme == "http" || scheme == "https",
           direct.host != nil {
            return direct
        }

        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        for match in detector.matches(in: trimmed, options: [], range: range) {
            if let url = match.url,
               let scheme = url.scheme?.lowercased(),
               scheme == "http" || scheme == "https" {
                return url
            }
        }
        return nil
    }

    public static func suggestedTitle(from firstMessage: String) -> String {
        let singleLine = firstMessage
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { !$0.isEmpty }) ?? "New Conversation"

        if singleLine.count <= 44 {
            return singleLine
        }
        let prefix = singleLine.prefix(41)
        return "\(prefix)..."
    }
}
