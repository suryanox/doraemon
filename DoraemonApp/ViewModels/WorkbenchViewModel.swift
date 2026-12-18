import DoraemonDomain
import DoraemonPersistence
import DoraemonSpeech
import Foundation
import Observation
import UIKit

/// Drives the Doraemon workbench: text in, tick some boxes, get polished text out.
@MainActor
@Observable
final class WorkbenchViewModel {
    private(set) var goal: WorkbenchGoal = .polish
    var inputText: String = ""
    var extraInstruction: String = ""
    var translationLanguage: WorkbenchLanguage?
    var format: WorkbenchFormat?
    private(set) var selectedOptions: Set<WorkbenchOption> = [.fixGrammar]

    private(set) var resultText: String = ""
    private(set) var isGenerating: Bool = false
    private(set) var progressNote: String?
    /// The text the current result was made from, so changes can be highlighted.
    private(set) var lastRunInput: String = ""
    /// Whether the current result is an edit of the input, so its differences are worth highlighting.
    private(set) var lastRunHighlightsChanges = false
    /// Identifies the current generation, so a cancelled one can never write into a newer one.
    private var runID = 0
    private(set) var copiedKey: String?
    private(set) var isDictating: Bool = false
    private(set) var audioLevel: Double = 0
    var errorMessage: String?

    /// Why Apple's on-device model can't be used right now, if it can't.
    private(set) var unavailabilityNote: String?

    /// Placeholder replies for trying the screens where Apple Intelligence isn't available (e.g. the simulator).
    /// Not saved: it resets every launch.
    private(set) var isOfflineDemo = false

    /// Options that were ticked when the current result was requested, used to parse it.
    private var lastRunOptions: Set<WorkbenchOption> = []

    private let handoffStore: HandoffStore
    private let liveService: any AIService
    private let demoService: any AIService
    private let urlExtractor: any URLContentExtractor
    private let speechInput: any SpeechInputService

    private var generationTask: Task<Void, Never>?
    private var textBeforeDictation: String = ""
    private var isCapturingTranscript = false
    private var hasSeenActiveSpeechState = false

    init(
        handoffStore: HandoffStore,
        liveService: any AIService,
        demoService: any AIService,
        urlExtractor: any URLContentExtractor,
        speechInput: any SpeechInputService
    ) {
        self.handoffStore = handoffStore
        self.liveService = liveService
        self.demoService = demoService
        self.urlExtractor = urlExtractor
        self.speechInput = speechInput

        speechInput.onUpdate = { [weak self] in
            self?.handleSpeechUpdate()
        }
    }

    // MARK: - State

    var canRun: Bool {
        !isGenerating && !inputText.trimmed.isEmpty
    }

    /// The model output split into text, versions, change notes and subject ideas.
    var parsedResult: WorkbenchResult {
        WorkbenchResultParser.parse(resultText, options: lastRunOptions)
    }

    /// How many settings inside "More options" are currently switched on.
    var moreOptionsActiveCount: Int {
        var count = selectedOptions.filter { $0.group == .extras }.count
        if translationLanguage != nil { count += 1 }
        if format != nil { count += 1 }
        if !extraInstruction.trimmed.isEmpty { count += 1 }
        return count
    }

    func setGoal(_ newGoal: WorkbenchGoal) {
        goal = newGoal
        selectedOptions = selectedOptions.filter { $0.isAvailable(for: newGoal) }
        if newGoal == .email { format = nil }
    }

    func toggle(_ option: WorkbenchOption) {
        selectedOptions = WorkbenchOption.toggled(option, in: selectedOptions)
        HapticFeedback.selection()
    }

    func clearInput() {
        if isDictating { stopDictation() }
        inputText = ""
        resultText = ""
        errorMessage = nil
        HapticFeedback.selection()
    }

    func refreshAvailability() async {
        unavailabilityNote = await liveService.unavailabilityReason
    }

    func setOfflineDemo(_ enabled: Bool) {
        isOfflineDemo = enabled
    }

    // MARK: - Running

    func run() {
        guard canRun else { return }
        if isDictating { stopDictation() }

        generationTask?.cancel()
        runID += 1
        let id = runID

        errorMessage = nil
        resultText = ""
        progressNote = nil
        copiedKey = nil
        isGenerating = true
        lastRunOptions = selectedOptions
        lastRunInput = inputText
        lastRunHighlightsChanges = goal == .polish
            && translationLanguage == nil
            && format == nil
            && selectedOptions.isDisjoint(with: [.summarize, .oneLine, .actionItems, .threeVersions])
        HapticFeedback.impact(.medium)

        let request = WorkbenchRequest(
            goal: goal,
            text: inputText,
            options: selectedOptions,
            extraInstruction: extraInstruction,
            translateTo: translationLanguage,
            format: format
        )
        let service = isOfflineDemo ? demoService : liveService

        generationTask = Task {
            await execute(request: request, service: service, runID: id)
        }
    }

    func stop() {
        generationTask?.cancel()
        generationTask = nil
        runID += 1
        isGenerating = false
        progressNote = nil
        HapticFeedback.impact(.light)
    }

    private func execute(request: WorkbenchRequest, service: any AIService, runID id: Int) async {
        do {
            var effective = request
            if WorkbenchChunker.needsCondensing(request) {
                effective.text = try await condense(request.text, service: service)
            }
            progressNote = nil

            // Small on-device models sometimes hand the text straight back. If that happens, ask once more
            // with a stronger instruction before concluding the text is already fine.
            var attempt = 0
            while true {
                effective.recheck = attempt > 0
                resultText = ""

                let stream = service.streamReply(
                    prompt: WorkbenchPromptBuilder.userPrompt(for: effective),
                    instructions: WorkbenchPromptBuilder.systemPrompt,
                    temperature: WorkbenchPromptBuilder.temperature
                )
                for try await delta in stream {
                    guard id == runID, !Task.isCancelled else { return }
                    resultText.append(delta)
                }
                // A cancelled stream simply ends, so confirm this run is still the current one.
                guard id == runID, !Task.isCancelled else { return }
                resultText = resultText.trimmed

                let echoed = request.goal == .polish
                    && WorkbenchResultParser.isUnchanged(resultText, comparedTo: effective.text)
                if echoed && attempt == 0 {
                    attempt = 1
                    continue
                }
                break
            }

            isGenerating = false
            if resultText.isEmpty {
                errorMessage = "The model returned nothing. Try again."
                HapticFeedback.notification(.warning)
            } else {
                HapticFeedback.notification(.success)
            }
        } catch {
            guard id == runID else { return }
            progressNote = nil
            isGenerating = false
            if error is CancellationError { return }
            if let serviceError = error as? AIServiceError, serviceError == .cancelled { return }
            errorMessage = error.localizedDescription
            HapticFeedback.notification(.error)
        }
    }

    /// Summarises very long text in pieces so it fits the on-device model's context window.
    private func condense(_ text: String, service: any AIService) async throws -> String {
        let chunks = WorkbenchChunker.chunks(from: text)
        var partials: [String] = []

        for (index, chunk) in chunks.enumerated() {
            try Task.checkCancellation()
            progressNote = "Reading part \(index + 1) of \(chunks.count)…"
            let chunkRequest = WorkbenchRequest(goal: .polish, text: chunk, options: [.summarize])
            let reply = try await service.generateReply(
                prompt: WorkbenchPromptBuilder.userPrompt(for: chunkRequest),
                instructions: WorkbenchPromptBuilder.systemPrompt,
                temperature: WorkbenchPromptBuilder.temperature
            )
            partials.append(reply.trimmed)
        }
        return partials.joined(separator: "\n\n")
    }

    // MARK: - Result actions

    func copy(_ text: String, key: String) {
        guard !text.isEmpty else { return }
        UIPasteboard.general.string = text
        copiedKey = key
        HapticFeedback.notification(.success)
        Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if copiedKey == key { copiedKey = nil }
        }
    }

    /// Moves a result back into the input box so another round of options can be applied.
    func refine(with text: String) {
        guard !text.isEmpty else { return }
        inputText = text
        resultText = ""
        errorMessage = nil
        setGoal(.polish)
        HapticFeedback.selection()
    }

    // MARK: - Input helpers

    func pasteFromClipboard() {
        guard let pasted = UIPasteboard.general.string?.trimmed, !pasted.isEmpty else {
            errorMessage = "Clipboard is empty."
            HapticFeedback.notification(.warning)
            return
        }
        errorMessage = nil
        inputText = inputText.trimmed.isEmpty ? pasted : inputText + "\n" + pasted
        HapticFeedback.impact(.light)
    }

    // MARK: - Dictation

    func toggleDictation() {
        if isDictating {
            stopDictation()
        } else {
            startDictation()
        }
    }

    private func startDictation() {
        errorMessage = nil
        textBeforeDictation = inputText
        isCapturingTranscript = true
        hasSeenActiveSpeechState = false
        HapticFeedback.impact(.medium)

        Task {
            do {
                try await speechInput.startListening()
            } catch {
                isCapturingTranscript = false
                isDictating = false
                errorMessage = error.localizedDescription
                HapticFeedback.notification(.error)
            }
        }
    }

    private func stopDictation() {
        speechInput.stopListening()
        HapticFeedback.impact(.light)
    }

    private func handleSpeechUpdate() {
        let state = speechInput.state
        audioLevel = speechInput.audioLevel
        isDictating = state == .listening || state == .requestingPermission

        guard isCapturingTranscript else { return }

        if state.isActive { hasSeenActiveSpeechState = true }

        let spoken = speechInput.transcript.trimmed
        if !spoken.isEmpty {
            inputText = Self.merge(base: textBeforeDictation, spoken: spoken)
        }

        switch state {
        case .idle:
            if hasSeenActiveSpeechState { isCapturingTranscript = false }
        case .failed(let message):
            isCapturingTranscript = false
            errorMessage = message
        default:
            break
        }
    }

    private static func merge(base: String, spoken: String) -> String {
        guard !base.isEmpty else { return spoken }
        let separator = base.hasSuffix(" ") || base.hasSuffix("\n") ? "" : " "
        return base + separator + spoken
    }

    // MARK: - Entry points (Share sheet, Control Center, Shortcuts, Action Button)

    func handleQuickAction(_ action: QuickActionRequest) {
        switch action {
        case .open(let text):
            if let text, !text.trimmed.isEmpty {
                inputText = text
            }
        case .dictate:
            if !isDictating { startDictation() }
        case .summarizeClipboard:
            if loadClipboardReplacingInput() {
                selectedOptions = [.summarize]
                run()
            }
        case .explainClipboard:
            if loadClipboardReplacingInput() {
                selectedOptions = [.simplify]
                run()
            }
        case .summarizeURL(let url):
            Task { await loadAndSummarize(url) }
        }
    }

    func consumePendingHandoffIfNeeded() {
        guard let payload = handoffStore.consumePendingHandoff() else { return }

        if let url = payload.url {
            Task { await loadAndSummarize(url) }
            return
        }
        if let text = payload.text?.trimmed, !text.isEmpty {
            setGoal(.polish)
            inputText = text
            resultText = ""
        }
    }

    private func resetOutputStyle() {
        translationLanguage = nil
        format = nil
        extraInstruction = ""
    }

    private func loadClipboardReplacingInput() -> Bool {
        guard let pasted = UIPasteboard.general.string?.trimmed, !pasted.isEmpty else {
            errorMessage = "Clipboard is empty."
            HapticFeedback.notification(.warning)
            return false
        }
        setGoal(.polish)
        resetOutputStyle()
        inputText = pasted
        return true
    }

    private func loadAndSummarize(_ url: URL) async {
        let extracted = await urlExtractor.extractContent(from: url)
        guard extracted.fetchedSuccessfully else {
            inputText = url.absoluteString
            errorMessage = "Couldn't read that page. Paste the article text instead."
            return
        }
        setGoal(.polish)
        resetOutputStyle()
        inputText = [extracted.title, extracted.textSnippet]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
        selectedOptions = [.summarize]
        run()
    }
}

private extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
