import Foundation

// MARK: - Goal

/// What Doraemon should produce from the text on the workbench.
public enum WorkbenchGoal: String, CaseIterable, Codable, Sendable, Identifiable {
    case polish
    case email
    case reply

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .polish: return "Polish"
        case .email: return "Write email"
        case .reply: return "Reply"
        }
    }

    public var icon: String {
        switch self {
        case .polish: return "wand.and.stars"
        case .email: return "envelope"
        case .reply: return "arrowshape.turn.up.left"
        }
    }

    /// Label on the main text box.
    public var inputLabel: String {
        switch self {
        case .polish: return "Your text"
        case .email: return "Context for the email"
        case .reply: return "Message you received"
        }
    }

    public var placeholder: String {
        switch self {
        case .polish: return "Paste or dictate the text you want improved…"
        case .email: return "Who is it for and what should it say? Rough notes are fine…"
        case .reply: return "Paste the message you want to reply to…"
        }
    }

    /// Title of the main action button.
    public var runTitle: String {
        switch self {
        case .polish: return "Polish text"
        case .email: return "Write email"
        case .reply: return "Write reply"
        }
    }

    fileprivate var sourceLabel: String {
        switch self {
        case .polish: return "Text"
        case .email: return "Notes and context"
        case .reply: return "Message received"
        }
    }

    /// Repeated after the text, because small models follow the last thing they read.
    fileprivate var closingReminder: String {
        switch self {
        case .polish: return "Now write the improved text, applying every instruction above. Output only the result."
        case .email: return "Now write the email. Output only the email."
        case .reply: return "Now write the reply. Output only the reply."
        }
    }
}

// MARK: - Translation and platform formats

public enum WorkbenchLanguage: String, CaseIterable, Codable, Sendable, Identifiable {
    case english = "English"
    case chinese = "Chinese (Simplified)"
    case malay = "Malay"
    case tamil = "Tamil"
    case hindi = "Hindi"
    case malayalam = "Malayalam"
    case spanish = "Spanish"
    case french = "French"
    case german = "German"
    case italian = "Italian"
    case portuguese = "Portuguese"
    case japanese = "Japanese"
    case korean = "Korean"
    case arabic = "Arabic"

    public var id: String { rawValue }
    public var displayName: String { rawValue }
}

/// Where the text is going, so it can be shaped to fit.
public enum WorkbenchFormat: String, CaseIterable, Codable, Sendable, Identifiable {
    case whatsapp
    case sms
    case slack
    case linkedin
    case tweet
    case formalLetter

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .whatsapp: return "WhatsApp"
        case .sms: return "Text message"
        case .slack: return "Slack message"
        case .linkedin: return "LinkedIn post"
        case .tweet: return "Post on X"
        case .formalLetter: return "Formal letter"
        }
    }

    public var icon: String {
        switch self {
        case .whatsapp: return "message"
        case .sms: return "text.bubble"
        case .slack: return "number"
        case .linkedin: return "person.2"
        case .tweet: return "at"
        case .formalLetter: return "doc.text"
        }
    }

    public var instruction: String {
        switch self {
        case .whatsapp:
            return "a WhatsApp message: conversational, short paragraphs, no subject line or formal sign-off, "
                + "and at most one or two emoji if they feel natural."
        case .sms:
            return "a short text message of one or two sentences, with no greeting or sign-off."
        case .slack:
            return "a concise Slack message: direct, scannable, no formal greeting or sign-off."
        case .linkedin:
            return "a LinkedIn post: a strong first line, short paragraphs separated by blank lines, "
                + "and up to three relevant hashtags at the end."
        case .tweet:
            return "a single post for X of at most 280 characters."
        case .formalLetter:
            return "a formal letter with a salutation, well-structured paragraphs and a formal closing."
        }
    }
}

// MARK: - Options

public enum WorkbenchOptionGroup: String, CaseIterable, Sendable, Identifiable {
    case fix
    case tone
    case shape
    case extras

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .fix: return "Fix"
        case .tone: return "Tone"
        case .shape: return "Length & style"
        case .extras: return "Extras"
        }
    }

    public var options: [WorkbenchOption] {
        WorkbenchOption.allCases.filter { $0.group == self }
    }

    public func options(for goal: WorkbenchGoal) -> [WorkbenchOption] {
        options.filter { $0.isAvailable(for: goal) }
    }
}

/// A checkbox the user can tick before pressing the main button.
public enum WorkbenchOption: String, CaseIterable, Codable, Sendable, Identifiable, Hashable {
    // Fix
    case fixGrammar
    case improveClarity
    case simplify
    case complexWords
    // Tone
    case professional
    case friendly
    case confident
    case polite
    case casual
    case diplomatic
    // Length & style
    case shorter
    case expand
    case bulletPoints
    case summarize
    case oneLine
    // Extras
    case moreEmojis
    case explainChanges
    case subjectIdeas

    public var id: String { rawValue }

    public var group: WorkbenchOptionGroup {
        switch self {
        case .fixGrammar, .improveClarity, .simplify, .complexWords:
            return .fix
        case .professional, .friendly, .confident, .polite, .casual, .diplomatic:
            return .tone
        case .shorter, .expand, .bulletPoints, .summarize, .oneLine:
            return .shape
        case .moreEmojis, .explainChanges, .subjectIdeas:
            return .extras
        }
    }

    public var title: String {
        switch self {
        case .fixGrammar: return "Fix grammar"
        case .improveClarity: return "Improve clarity"
        case .simplify: return "Use simple words"
        case .complexWords: return "Use complex words"
        case .professional: return "Professional"
        case .friendly: return "Friendly"
        case .confident: return "Confident"
        case .polite: return "Polite"
        case .casual: return "Casual"
        case .diplomatic: return "Diplomatic"
        case .shorter: return "Shorter"
        case .expand: return "Expand"
        case .bulletPoints: return "Bullet points"
        case .summarize: return "TL;DR"
        case .oneLine: return "One-liner"
        case .moreEmojis: return "Add more emojis"
        case .explainChanges: return "Explain changes"
        case .subjectIdeas: return "Subject ideas"
        }
    }

    /// The instruction sent to the model when this box is ticked.
    public var instruction: String {
        switch self {
        case .fixGrammar:
            return "Correct all grammar, spelling, punctuation and capitalisation mistakes."
        case .improveClarity:
            return "Improve clarity and flow: tighten wording, fix awkward phrasing and make the logic easy to follow."
        case .simplify:
            return "Use simple, plain words and short sentences that anyone can understand."
        case .complexWords:
            return "Use richer, more sophisticated vocabulary and a more elevated, formal register, "
                + "without changing the meaning or making it hard to follow."
        case .professional:
            return "Use a professional, polished tone suitable for the workplace."
        case .friendly:
            return "Use a warm, friendly tone."
        case .confident:
            return "Use a confident, direct tone without hedging."
        case .polite:
            return "Make it courteous and polite."
        case .casual:
            return "Use a relaxed, casual, conversational tone."
        case .diplomatic:
            return "Be tactful and diplomatic: soften blunt or critical phrasing while keeping the message clear."
        case .shorter:
            return "Make it noticeably shorter and more concise without losing the key points."
        case .expand:
            return "Expand it with fuller sentences and a little more detail, elaborating only on what is already there."
        case .bulletPoints:
            return "Format the result as concise bullet points."
        case .summarize:
            return "Reduce it to a brief TL;DR covering only the main points."
        case .oneLine:
            return "Reduce it to a single sentence that captures the essential message."
        case .moreEmojis:
            return "Add more emojis: sprinkle relevant, friendly emojis through the text, roughly one or two per "
                + "sentence where they fit naturally, without changing the wording or meaning."
        case .explainChanges:
            return "After the rewritten text, add a line containing exactly \"What changed:\" followed by two to "
                + "five short bullet points explaining the main edits you made and why."
        case .subjectIdeas:
            return "After the email, add a line containing exactly \"Subject ideas:\" followed by three alternative "
                + "subject lines, one per line."
        }
    }

    public func isAvailable(for goal: WorkbenchGoal) -> Bool {
        switch self {
        case .subjectIdeas: return goal == .email
        default: return true
        }
    }

    /// Options that contradict this one. Ticking this option unticks these.
    /// Must stay symmetric: if A lists B, B must list A.
    public var conflicts: Set<WorkbenchOption> {
        switch self {
        case .professional: return [.casual]
        case .casual: return [.professional, .diplomatic]
        case .diplomatic: return [.casual]
        case .shorter: return [.expand]
        case .expand: return [.shorter, .summarize, .oneLine]
        case .summarize: return [.expand]
        case .oneLine: return [.expand, .bulletPoints]
        case .bulletPoints: return [.oneLine]
        default: return []
        }
    }

    /// Groups where only one option can be on at a time.
    private var isSingleChoice: Bool {
        group == .fix || group == .tone
    }

    /// Returns the selection after the user taps this option's checkbox.
    public static func toggled(
        _ option: WorkbenchOption,
        in selection: Set<WorkbenchOption>
    ) -> Set<WorkbenchOption> {
        var updated = selection
        if updated.contains(option) {
            updated.remove(option)
        } else {
            updated.subtract(option.conflicts)
            if option.isSingleChoice {
                updated = updated.filter { $0.group != option.group }
            }
            updated.insert(option)
        }
        return updated
    }
}

// MARK: - Request and prompt building

public struct WorkbenchRequest: Sendable, Equatable {
    public var goal: WorkbenchGoal
    public var text: String
    public var options: Set<WorkbenchOption>
    public var extraInstruction: String
    public var translateTo: WorkbenchLanguage?
    public var format: WorkbenchFormat?
    /// Set on a second attempt after the model handed the text back unchanged.
    public var recheck: Bool

    public init(
        goal: WorkbenchGoal = .polish,
        text: String = "",
        options: Set<WorkbenchOption> = [],
        extraInstruction: String = "",
        translateTo: WorkbenchLanguage? = nil,
        format: WorkbenchFormat? = nil,
        recheck: Bool = false
    ) {
        self.goal = goal
        self.text = text
        self.options = options
        self.extraInstruction = extraInstruction
        self.translateTo = translateTo
        self.format = format
        self.recheck = recheck
    }

    public var isRunnable: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

public enum WorkbenchPromptBuilder {
    public static let systemPrompt = """
    You are Doraemon, a precise writing assistant. Return ONLY the finished text itself. \
    Never add an introduction, preface, label, comment, explanation, note or closing remark, and never write \
    phrases such as "Here is the fixed text", "Here's your reply", "Sure" or "Certainly". \
    The first word of your reply must be the first word of the result, and the last word must be the last word \
    of the result. No surrounding quotation marks, and no markdown unless bullet points are requested. \
    Reply in the same language as the user's text unless told otherwise. \
    Never invent facts, names, numbers or commitments that are not in the source text. \
    Apply the requested edits; only return the input unchanged if it is already perfect.
    """

    public static func userPrompt(for request: WorkbenchRequest) -> String {
        let orderedOptions = WorkbenchOption.allCases.filter {
            request.options.contains($0) && $0.isAvailable(for: request.goal)
        }
        let format = request.goal == .email ? nil : request.format
        var lines: [String] = []

        switch request.goal {
        case .polish:
            lines.append("Rewrite the text below, keeping the author's meaning, facts, names, numbers and links.")
        case .email:
            lines.append(
                "Write a complete, ready-to-send email based on the notes or context below. "
                    + "Start with a line in the form \"Subject: ...\", then a blank line, then the greeting, "
                    + "body and sign-off. If the recipient's name is not given, use a neutral greeting."
            )
        case .reply:
            lines.append(
                "The text below is a message I received. Write my reply to it, addressing every question "
                    + "or request it contains."
            )
        }

        if orderedOptions.isEmpty {
            if request.goal == .polish, request.translateTo == nil, format == nil {
                lines.append("No specific changes were requested, so only fix obvious typos.")
            }
        } else {
            lines.append("Apply all of these:")
            lines.append(contentsOf: orderedOptions.map { "- \($0.instruction)" })
        }

        if let language = request.translateTo {
            lines.append("Write the final result in \(language.displayName).")
        }
        if let format {
            lines.append("Final format: write it as \(format.instruction)")
        }

        let extra = request.extraInstruction.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty {
            lines.append("Additional instructions from me: \(extra)")
        }

        if request.recheck {
            lines.append(
                "Your previous answer was identical to the input. Check the text again carefully for any grammar, "
                    + "spelling, punctuation or wording improvements and apply them. "
                    + "Only if the text is truly perfect, return it unchanged."
            )
        }

        let source = request.text.trimmingCharacters(in: .whitespacesAndNewlines)
        lines.append("")
        lines.append("\(request.goal.sourceLabel):")
        lines.append("\"\"\"")
        lines.append(source)
        lines.append("\"\"\"")
        lines.append("")
        lines.append(request.goal.closingReminder)

        return lines.joined(separator: "\n")
    }

    /// Writing tasks need faithful output, so generation stays close to the source.
    public static let temperature = 0.3
}

// MARK: - Result parsing

/// Model output split into the text to use, optional change notes and subject ideas.
public struct WorkbenchResult: Equatable, Sendable {
    public var text: String
    public var changeNotes: String?
    public var subjectIdeas: [String]

    public init(
        text: String = "",
        changeNotes: String? = nil,
        subjectIdeas: [String] = []
    ) {
        self.text = text
        self.changeNotes = changeNotes
        self.subjectIdeas = subjectIdeas
    }
}

public enum WorkbenchResultParser {
    private enum Section {
        case main
        case changes
        case subjects
    }

    /// True when the model handed back the same words it was given (ignoring spacing).
    public static func isUnchanged(_ result: String, comparedTo original: String) -> Bool {
        func collapsed(_ value: String) -> String {
            value.components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
                .joined(separator: " ")
        }
        let output = collapsed(result)
        return !output.isEmpty && output == collapsed(original)
    }

    public static func parse(_ raw: String, options: Set<WorkbenchOption>) -> WorkbenchResult {
        var main: [String] = []
        var changes: [String] = []
        var subjects: [String] = []
        var section = Section.main

        for line in raw.components(separatedBy: .newlines) {
            if let marker = marker(in: line, options: options) {
                section = marker
                continue
            }
            switch section {
            case .main: main.append(line)
            case .changes: changes.append(line)
            case .subjects: subjects.append(line)
            }
        }

        let mainText = main.joined(separator: "\n").trimmed
        let notes = changes.joined(separator: "\n").trimmed
        let ideas = subjects.map(cleanBullet).filter { !$0.isEmpty }

        return WorkbenchResult(
            text: mainText,
            changeNotes: notes.isEmpty ? nil : notes,
            subjectIdeas: ideas
        )
    }

    private static func marker(in line: String, options: Set<WorkbenchOption>) -> Section? {
        let cleaned = line.trimmingCharacters(in: CharacterSet(charactersIn: "*#_-: \t")).lowercased()
        guard cleaned.count <= 30 else { return nil }

        if options.contains(.explainChanges), cleaned.hasPrefix("what changed") {
            return .changes
        }
        if options.contains(.subjectIdeas),
           cleaned.hasPrefix("subject ideas") || cleaned.hasPrefix("other subject")
            || cleaned.hasPrefix("alternative subject") {
            return .subjects
        }
        return nil
    }

    private static func cleanBullet(_ line: String) -> String {
        let withoutBullet = line.replacingOccurrences(
            of: #"^\s*(?:[-*•]|\d+[.)])\s*"#,
            with: "",
            options: .regularExpression
        )
        return withoutBullet.trimmingCharacters(in: CharacterSet(charactersIn: " \t\"“”"))
    }
}

// MARK: - Long text

/// Apple's on-device model has a small context window, so very long text is summarised in pieces first.
public enum WorkbenchChunker {
    public static let chunkSize = 6_000
    public static let condenseThreshold = 7_000

    public static func needsCondensing(_ request: WorkbenchRequest) -> Bool {
        request.text.count > condenseThreshold
            && (request.options.contains(.summarize) || request.options.contains(.oneLine))
    }

    /// Splits text into pieces of at most `maxCharacters`, preferring line and word boundaries.
    public static func chunks(from text: String, maxCharacters: Int = WorkbenchChunker.chunkSize) -> [String] {
        let source = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty else { return [] }
        guard maxCharacters > 0, source.count > maxCharacters else { return [source] }

        var result: [String] = []
        var current = ""

        func add(_ piece: String) {
            if !current.isEmpty, current.count + piece.count + 1 > maxCharacters {
                result.append(current)
                current = ""
            }
            current += current.isEmpty ? piece : "\n" + piece
        }

        for line in source.components(separatedBy: "\n") {
            var remaining = Substring(line)
            while remaining.count > maxCharacters {
                let limit = remaining.index(remaining.startIndex, offsetBy: maxCharacters)
                let cut = remaining[..<limit].lastIndex(of: " ") ?? limit
                add(String(remaining[..<cut]))
                remaining = remaining[cut...].drop(while: { $0 == " " })
            }
            add(String(remaining))
        }
        if !current.isEmpty {
            result.append(current)
        }
        return result
    }
}

private extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
