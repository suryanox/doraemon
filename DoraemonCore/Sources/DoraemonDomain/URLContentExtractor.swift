import Foundation

/// Extracted summary-ready text from a submitted web URL.
public struct ExtractedURLContent: Sendable, Equatable {
    public let url: URL
    public let title: String?
    public let textSnippet: String
    public let fetchedSuccessfully: Bool

    public init(
        url: URL,
        title: String?,
        textSnippet: String,
        fetchedSuccessfully: Bool
    ) {
        self.url = url
        self.title = title
        self.textSnippet = textSnippet
        self.fetchedSuccessfully = fetchedSuccessfully
    }
}

/// Fetches and normalizes readable context for a URL submitted to Doraemon.
public protocol URLContentExtractor: Sendable {
    func extractContent(from url: URL) async -> ExtractedURLContent
}
