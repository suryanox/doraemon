import XCTest
@testable import DoraemonDomain

final class WorkbenchTests: XCTestCase {
    // MARK: - Options

    func testTickingToneUnticksConflictingTone() {
        var selection: Set<WorkbenchOption> = [.professional, .fixGrammar]
        selection = WorkbenchOption.toggled(.casual, in: selection)

        XCTAssertTrue(selection.contains(.casual))
        XCTAssertFalse(selection.contains(.professional))
        XCTAssertTrue(selection.contains(.fixGrammar))
    }

    func testCompatibleTonesCanBeCombined() {
        var selection: Set<WorkbenchOption> = [.professional]
        selection = WorkbenchOption.toggled(.friendly, in: selection)

        XCTAssertEqual(selection, [.professional, .friendly])
    }

    func testTappingTickedOptionRemovesIt() {
        let selection = WorkbenchOption.toggled(.shorter, in: [.shorter, .fixGrammar])
        XCTAssertEqual(selection, [.fixGrammar])
    }

    func testConflictsAreSymmetric() {
        for option in WorkbenchOption.allCases {
            for other in option.conflicts {
                XCTAssertTrue(
                    other.conflicts.contains(option),
                    "\(option) conflicts with \(other), but not the other way round"
                )
            }
        }
    }

    func testNoOptionConflictsWithItself() {
        for option in WorkbenchOption.allCases {
            XCTAssertFalse(option.conflicts.contains(option))
        }
    }

    func testSubjectIdeasOnlyAvailableForEmail() {
        XCTAssertTrue(WorkbenchOption.subjectIdeas.isAvailable(for: .email))
        XCTAssertFalse(WorkbenchOption.subjectIdeas.isAvailable(for: .reply))
        XCTAssertFalse(WorkbenchOptionGroup.extras.options(for: .polish).contains(.subjectIdeas))
    }

    // MARK: - Prompts

    func testPolishPromptContainsSelectedInstructionsAndText() {
        let request = WorkbenchRequest(
            goal: .polish,
            text: "  i has went to store  ",
            options: [.fixGrammar, .professional]
        )
        let prompt = WorkbenchPromptBuilder.userPrompt(for: request)

        XCTAssertTrue(prompt.contains(WorkbenchOption.fixGrammar.instruction))
        XCTAssertTrue(prompt.contains(WorkbenchOption.professional.instruction))
        XCTAssertFalse(prompt.contains(WorkbenchOption.casual.instruction))
        XCTAssertTrue(prompt.contains("i has went to store"))
    }

    func testEmailPromptAsksForSubjectLine() {
        let request = WorkbenchRequest(goal: .email, text: "Tell Sam the meeting moved to 3pm")
        let prompt = WorkbenchPromptBuilder.userPrompt(for: request)

        XCTAssertTrue(prompt.contains("Subject:"))
        XCTAssertTrue(prompt.contains("Tell Sam the meeting moved to 3pm"))
    }

    func testExtraInstructionIsIncluded() {
        let request = WorkbenchRequest(
            goal: .reply,
            text: "Can you join Friday?",
            extraInstruction: "say yes but I must leave by 4"
        )
        let prompt = WorkbenchPromptBuilder.userPrompt(for: request)

        XCTAssertTrue(prompt.contains("say yes but I must leave by 4"))
    }

    func testTranslationIsRequested() {
        let request = WorkbenchRequest(text: "Good morning", translateTo: .spanish)
        let prompt = WorkbenchPromptBuilder.userPrompt(for: request)

        XCTAssertTrue(prompt.contains("Write the final result in Spanish."))
        XCTAssertFalse(prompt.contains("only fix obvious typos"))
    }

    func testFormatIsAppliedToPolishAndReplyButNotEmail() {
        let polish = WorkbenchRequest(goal: .polish, text: "Hello", format: .linkedin)
        XCTAssertTrue(WorkbenchPromptBuilder.userPrompt(for: polish).contains("LinkedIn post"))

        let email = WorkbenchRequest(goal: .email, text: "Hello", format: .linkedin)
        XCTAssertFalse(WorkbenchPromptBuilder.userPrompt(for: email).contains("LinkedIn post"))
    }

    func testThreeVersionsUsesGoalSpecificLabels() {
        let request = WorkbenchRequest(goal: .reply, text: "Can you join?", options: [.threeVersions])
        let prompt = WorkbenchPromptBuilder.userPrompt(for: request)

        XCTAssertTrue(prompt.contains("Option 1: Short"))
        XCTAssertTrue(prompt.contains("Option 2: Warm"))
        XCTAssertTrue(prompt.contains("Option 3: Firm"))
    }

    func testUnavailableOptionsAreLeftOutOfPrompt() {
        let request = WorkbenchRequest(goal: .reply, text: "Hi", options: [.subjectIdeas])
        let prompt = WorkbenchPromptBuilder.userPrompt(for: request)

        XCTAssertFalse(prompt.contains("Subject ideas"))
    }

    func testBlankTextIsNotRunnable() {
        XCTAssertFalse(WorkbenchRequest(text: " \n ").isRunnable)
        XCTAssertTrue(WorkbenchRequest(text: "hello").isRunnable)
    }

    func testRecheckAddsAStrongerInstruction() {
        let normal = WorkbenchRequest(text: "hello", options: [.fixGrammar])
        let recheck = WorkbenchRequest(text: "hello", options: [.fixGrammar], recheck: true)

        XCTAssertFalse(WorkbenchPromptBuilder.userPrompt(for: normal).contains("identical to the input"))
        XCTAssertTrue(WorkbenchPromptBuilder.userPrompt(for: recheck).contains("identical to the input"))
    }

    func testPromptRepeatsTheTaskAfterTheText() {
        let prompt = WorkbenchPromptBuilder.userPrompt(for: WorkbenchRequest(text: "hello", options: [.fixGrammar]))
        XCTAssertTrue(prompt.hasSuffix("Output only the result."))
    }

    func testDetectsOutputThatMatchesTheInput() {
        XCTAssertTrue(WorkbenchResultParser.isUnchanged("hello  world\n", comparedTo: "hello world"))
        XCTAssertFalse(WorkbenchResultParser.isUnchanged("Hello world", comparedTo: "hello world"))
        XCTAssertFalse(WorkbenchResultParser.isUnchanged("", comparedTo: ""))
    }

    func testDiffFlagsOnlyTheChangedWords() {
        let original = "i has went to store"
        let result = "I have gone to the store"
        let changed = WorkbenchDiff.tokens(original: original, result: result).filter(\.isChanged).map(\.text)

        XCTAssertEqual(changed, ["I", "have", "gone", "the"])
        XCTAssertEqual(WorkbenchDiff.changedWordCount(original: original, result: result), 4)
    }

    func testDiffKeepsSpacingAndLineBreaks() {
        let tokens = WorkbenchDiff.tokens(original: "a b", result: "a\n\nb")

        XCTAssertEqual(tokens.map(\.text).joined(), "a\n\nb")
        XCTAssertTrue(tokens.allSatisfy { !$0.isChanged })
    }

    func testDiffOfIdenticalTextIsEmpty() {
        XCTAssertEqual(WorkbenchDiff.changedWordCount(original: "same words here", result: "same words here"), 0)
    }

    // MARK: - Result parsing

    func testParsesThreeVersions() {
        let raw = """
        Option 1: Short
        Sure, Friday works.

        Option 2: Warm
        Thanks for asking! Friday works well for me.

        Option 3: Firm
        I can do Friday, but I must leave by 4.
        """
        let result = WorkbenchResultParser.parse(raw, options: [.threeVersions])

        XCTAssertTrue(result.hasVariants)
        XCTAssertEqual(result.variants.count, 3)
        XCTAssertEqual(result.variants[1].label, "Warm")
        XCTAssertEqual(result.variants[2].text, "I can do Friday, but I must leave by 4.")
    }

    func testParsesBoldedVersionHeaders() {
        let raw = "**Option 1: Brief**\nHi Sam.\n\n**Option 2: Formal**\nDear Sam,"
        let result = WorkbenchResultParser.parse(raw, options: [.threeVersions])

        XCTAssertEqual(result.variants.map(\.label), ["Brief", "Formal"])
    }

    func testVersionsAreIgnoredWhenOptionNotTicked() {
        let raw = "Option 1: Short\nHello"
        let result = WorkbenchResultParser.parse(raw, options: [])

        XCTAssertTrue(result.variants.isEmpty)
        XCTAssertEqual(result.text, raw)
    }

    func testSplitsOutChangeNotes() {
        let raw = "Hello there.\n\nWhat changed:\n- Fixed the greeting\n- Removed filler"
        let result = WorkbenchResultParser.parse(raw, options: [.explainChanges])

        XCTAssertEqual(result.text, "Hello there.")
        XCTAssertEqual(result.changeNotes, "- Fixed the greeting\n- Removed filler")
    }

    func testChangeMarkerIsIgnoredWhenOptionNotTicked() {
        let raw = "Hello.\nWhat changed:\n- something"
        let result = WorkbenchResultParser.parse(raw, options: [])

        XCTAssertNil(result.changeNotes)
        XCTAssertEqual(result.text, raw)
    }

    func testLongSentenceStartingWithWhatChangedIsNotAMarker() {
        let raw = "What changed my mind about the whole plan was the budget review on Monday."
        let result = WorkbenchResultParser.parse(raw, options: [.explainChanges])

        XCTAssertNil(result.changeNotes)
        XCTAssertEqual(result.text, raw)
    }

    func testParsesSubjectIdeas() {
        let raw = "Subject: Update\n\nHi Sam,\nThe meeting moved.\n\nSubject ideas:\n1. Quick update\n- \"Meeting moved\"\n• 2024 plan"
        let result = WorkbenchResultParser.parse(raw, options: [.subjectIdeas])

        XCTAssertTrue(result.text.hasPrefix("Subject: Update"))
        XCTAssertEqual(result.subjectIdeas, ["Quick update", "Meeting moved", "2024 plan"])
    }

    // MARK: - Long text

    func testChunkerKeepsPiecesUnderLimitAndLosesNoWords() {
        let sentence = "alpha beta gamma delta. "
        let text = String(repeating: sentence, count: 500)
        let chunks = WorkbenchChunker.chunks(from: text, maxCharacters: 2_000)

        XCTAssertGreaterThan(chunks.count, 1)
        XCTAssertTrue(chunks.allSatisfy { $0.count <= 2_000 })

        let originalWords = text.split(whereSeparator: \.isWhitespace).count
        let chunkedWords = chunks.joined(separator: " ").split(whereSeparator: \.isWhitespace).count
        XCTAssertEqual(originalWords, chunkedWords)
    }

    func testShortTextIsASingleChunk() {
        XCTAssertEqual(WorkbenchChunker.chunks(from: "  hello  "), ["hello"])
        XCTAssertEqual(WorkbenchChunker.chunks(from: "   "), [])
    }

    func testOnlyLongSummariesNeedCondensing() {
        let long = String(repeating: "word ", count: 3_000)
        XCTAssertTrue(WorkbenchChunker.needsCondensing(WorkbenchRequest(text: long, options: [.summarize])))
        XCTAssertFalse(WorkbenchChunker.needsCondensing(WorkbenchRequest(text: long, options: [.fixGrammar])))
        XCTAssertFalse(WorkbenchChunker.needsCondensing(WorkbenchRequest(text: "short", options: [.summarize])))
    }
}
