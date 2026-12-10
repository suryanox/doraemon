import DoraemonDomain
import Foundation

/// Fetches lightweight text context from an HTTP/HTTPS URL for summarization.
public final class URLSessionURLContentExtractor: URLContentExtractor, Sendable {
    private let session: URLSession
    private let maxSnippetLength: Int

    public init(session: URLSession = .shared, maxSnippetLength: Int = 4_000) {
        self.session = session
        self.maxSnippetLength = maxSnippetLength
    }

    public func extractContent(from url: URL) async -> ExtractedURLContent {
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("Doraemon/1.0 (Personal Assistant)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            if let httpResponse = response as? HTTPURLResponse,
               !(200...299).contains(httpResponse.statusCode) {
                return ExtractedURLContent(
                    url: url,
                    title: nil,
                    textSnippet: "Could not fetch page content (HTTP \(httpResponse.statusCode)).",
                    fetchedSuccessfully: false
                )
            }

            let rawText = String(decoding: data, as: UTF8.self)
            let parsed = Self.parseHTMLOrPlainText(rawText, maxLength: maxSnippetLength)
            return ExtractedURLContent(
                url: url,
                title: parsed.title,
                textSnippet: parsed.text,
                fetchedSuccessfully: true
            )
        } catch {
            return ExtractedURLContent(
                url: url,
                title: nil,
                textSnippet: "Could not fetch page content (\(error.localizedDescription)).",
                fetchedSuccessfully: false
            )
        }
    }

    public static func parseHTMLOrPlainText(
        _ raw: String,
        maxLength: Int = 4_000
    ) -> (title: String?, text: String) {
        let title = extractHTMLTitle(from: raw)
        var cleaned = raw
            .replacingOccurrences(of: "(?is)<script[^>]*>.*?</script>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "(?is)<style[^>]*>.*?</style>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "(?is)<noscript[^>]*>.*?</noscript>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "(?is)<[^>]+>", with: " ", options: .regularExpression)

        cleaned = decodeBasicHTMLEntities(cleaned)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if cleaned.count > maxLength {
            cleaned = String(cleaned.prefix(maxLength)) + "..."
        }
        return (title: title, text: cleaned)
    }

    private static func extractHTMLTitle(from raw: String) -> String? {
        guard let regex = try? NSRegularExpression(
            pattern: "<title[^>]*>(.*?)</title>",
            options: [.caseInsensitive, .dotMatchesLineSeparators]
        ) else {
            return nil
        }
        let range = NSRange(raw.startIndex..<raw.endIndex, in: raw)
        guard let match = regex.firstMatch(in: raw, options: [], range: range),
              let captureRange = Range(match.range(at: 1), in: raw) else {
            return nil
        }
        let title = decodeBasicHTMLEntities(String(raw[captureRange]))
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? nil : title
    }

    private static func decodeBasicHTMLEntities(_ input: String) -> String {
        input
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
    }
}
