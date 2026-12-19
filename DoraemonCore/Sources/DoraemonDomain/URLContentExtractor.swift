import Foundation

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

public protocol URLContentExtractor: Sendable {
    func extractContent(from url: URL) async -> ExtractedURLContent
}
