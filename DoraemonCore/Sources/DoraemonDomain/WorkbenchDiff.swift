import Foundation

/// Word-level comparison between the original text and the model's result.
/// Used to highlight what changed, and to say plainly how much did.
public enum WorkbenchDiff {
    public struct Token: Equatable, Sendable {
        public let text: String
        /// True for a word in the result that is new or different from the original.
        public let isChanged: Bool

        public init(text: String, isChanged: Bool) {
            self.text = text
            self.isChanged = isChanged
        }
    }

    /// The result split into words and spacing (spacing is kept so line breaks survive),
    /// with every word that differs from the original flagged.
    public static func tokens(original: String, result: String) -> [Token] {
        let inserted = insertedWordIndices(original: original, result: result)

        var tokens: [Token] = []
        var wordIndex = 0
        var current = ""
        var currentIsSpace: Bool?

        func flush() {
            guard !current.isEmpty else { return }
            if currentIsSpace == true {
                tokens.append(Token(text: current, isChanged: false))
            } else {
                tokens.append(Token(text: current, isChanged: inserted.contains(wordIndex)))
                wordIndex += 1
            }
            current = ""
        }

        for character in result {
            let isSpace = character.isWhitespace
            if let kind = currentIsSpace, kind != isSpace {
                flush()
            }
            currentIsSpace = isSpace
            current.append(character)
        }
        flush()

        return tokens
    }

    /// How many words in the result are new or different.
    public static func changedWordCount(original: String, result: String) -> Int {
        insertedWordIndices(original: original, result: result).count
    }

    private static func insertedWordIndices(original: String, result: String) -> Set<Int> {
        let originalWords = words(in: original)
        let resultWords = words(in: result)
        var indices = Set<Int>()
        for change in resultWords.difference(from: originalWords) {
            if case .insert(let offset, _, _) = change {
                indices.insert(offset)
            }
        }
        return indices
    }

    private static func words(in text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map(String.init)
    }
}
