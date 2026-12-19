import DoraemonDomain
import Observation
import SwiftUI
import UIKit

// MARK: - View model

@MainActor
@Observable
final class PolishViewModel {
    /// The quick options offered in the sheet. (The full set lives in the app.)
    static let chipOptions: [WorkbenchOption] = [
        .fixGrammar, .improveClarity, .professional, .friendly,
        .confident, .casual, .shorter, .simplify
    ]

    let originalText: String
    private(set) var selectedOptions: Set<WorkbenchOption> = [.fixGrammar]
    private(set) var resultText = ""
    private(set) var isGenerating = false
    private(set) var needsRerun = false
    private(set) var didCopy = false
    private(set) var unavailabilityNote: String?
    private(set) var errorMessage: String?
    /// True only when Apple's model isn't available and the placeholder demo is standing in (simulator only).
    private(set) var isDemo = false

    private var service: any AIService
    private let demoService: (any AIService)?
    private var task: Task<Void, Never>?
    private var autoRunTask: Task<Void, Never>?
    private var hasStarted = false
    /// Identifies the current generation, so a cancelled one can never write into a newer one.
    private var runID = 0

    init(originalText: String, service: any AIService, demoService: (any AIService)? = nil) {
        self.originalText = originalText
        self.service = service
        self.demoService = demoService
    }

    var canRun: Bool {
        !originalText.isEmpty && unavailabilityNote == nil
    }

    /// How many words differ between the original and the result.
    var changedWordCount: Int {
        WorkbenchDiff.changedWordCount(original: originalText, result: resultText)
    }

    /// Checks the model is ready, then polishes straight away with the default option.
    /// Only ever starts once, even if the sheet's view appears more than once.
    func start() async {
        guard !hasStarted else { return }
        hasStarted = true
        unavailabilityNote = await service.unavailabilityReason
        if unavailabilityNote != nil, let demoService {
            service = demoService
            isDemo = true
            unavailabilityNote = nil
        }
        if canRun { run() }
    }

    /// Ticking a chip applies it a moment later, so there's no need to press Polish again.
    func toggle(_ option: WorkbenchOption) {
        selectedOptions = WorkbenchOption.toggled(option, in: selectedOptions)
        needsRerun = true

        autoRunTask?.cancel()
        autoRunTask = Task {
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            run()
        }
    }

    func run() {
        guard canRun else { return }
        autoRunTask?.cancel()
        task?.cancel()
        runID += 1
        let id = runID

        resultText = ""
        errorMessage = nil
        didCopy = false
        needsRerun = false
        isGenerating = true
        task = Task { await generate(recheck: false, runID: id) }
    }

    func stop() {
        autoRunTask?.cancel()
        task?.cancel()
        task = nil
        runID += 1
        isGenerating = false
    }

    func copyResult() {
        guard !resultText.isEmpty else { return }
        UIPasteboard.general.string = resultText
        didCopy = true
    }

    /// Small on-device models sometimes hand the text straight back. When that happens, ask once more
    /// with a stronger instruction before concluding the text is already fine.
    private func generate(recheck: Bool, runID id: Int) async {
        let prompt = WorkbenchPromptBuilder.userPrompt(
            for: WorkbenchRequest(goal: .polish, text: originalText, options: selectedOptions, recheck: recheck)
        )
        resultText = ""

        do {
            let replies = service.streamReply(
                prompt: prompt,
                instructions: WorkbenchPromptBuilder.systemPrompt,
                temperature: WorkbenchPromptBuilder.temperature
            )
            for try await delta in replies {
                guard id == runID, !Task.isCancelled else { return }
                resultText.append(delta)
            }
            // A cancelled stream simply ends, so confirm this run is still the current one.
            guard id == runID, !Task.isCancelled else { return }
            resultText = resultText.trimmingCharacters(in: .whitespacesAndNewlines)

            if resultText.isEmpty {
                isGenerating = false
                errorMessage = "The model returned nothing. Try again."
                return
            }
            if !recheck, WorkbenchResultParser.isUnchanged(resultText, comparedTo: originalText) {
                await generate(recheck: true, runID: id)
                return
            }
            isGenerating = false
        } catch {
            guard id == runID else { return }
            isGenerating = false
            if error is CancellationError { return }
            if let serviceError = error as? AIServiceError, serviceError == .cancelled { return }
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - View

struct PolishView: View {
    @Bindable var viewModel: PolishViewModel
    let onReplace: (String) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(spacing: 16) {
                    originalCard
                    chips
                    resultCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }

            actionBar
        }
        .background(Color(.systemGroupedBackground))
        .task {
            await viewModel.start()
        }
    }

    private var header: some View {
        HStack {
            Label("Polish with Doraemon", systemImage: "wand.and.stars")
                .font(.headline)
                .foregroundStyle(Color.doraemonBlue)
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel("Close")
        }
        .padding(16)
    }

    private var originalCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ORIGINAL")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .tracking(0.6)
            if viewModel.originalText.isEmpty {
                Text("No text was shared. Select some text and try again.")
                    .foregroundStyle(.secondary)
            } else {
                Text(viewModel.originalText)
                    .lineLimit(4)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .doraemonCard(cornerRadius: 16)
    }

    private var chips: some View {
        FlowLayout(spacing: 8) {
            ForEach(PolishViewModel.chipOptions) { option in
                OptionChip(
                    option: option,
                    isOn: viewModel.selectedOptions.contains(option)
                ) {
                    viewModel.toggle(option)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var resultCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("RESULT")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.doraemonBlue)
                .tracking(0.6)

            if viewModel.isDemo {
                Label("Offline demo: replies are placeholders", systemImage: "testtube.2")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }

            if let note = viewModel.unavailabilityNote {
                Label(note, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
            } else if viewModel.resultText.isEmpty && viewModel.isGenerating {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Polishing…").foregroundStyle(.secondary)
                }
            } else if !viewModel.resultText.isEmpty {
                Text(AttributedString.highlightingChanges(
                    original: viewModel.originalText,
                    result: viewModel.resultText
                ))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)

                if !viewModel.isGenerating {
                    Label(
                        changeSummary(changedWords: viewModel.changedWordCount),
                        systemImage: viewModel.changedWordCount == 0 ? "checkmark.seal.fill" : "pencil.line"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            } else if viewModel.needsRerun {
                Text("Applying your change…")
                    .foregroundStyle(.secondary)
            }

            if let error = viewModel.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .doraemonCard(cornerRadius: 16)
    }

    // MARK: Actions

    private var actionBar: some View {
        VStack(spacing: 8) {
            if showsResultActions {
                Text("Replace also copies the text. If the app doesn't swap it in, just paste.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 10) {
                if viewModel.isGenerating {
                    barButton("Stop", icon: "stop.fill", prominent: true) { viewModel.stop() }
                } else if showsResultActions {
                    barButton(
                        viewModel.didCopy ? "Copied" : "Copy",
                        icon: viewModel.didCopy ? "checkmark" : "doc.on.doc",
                        prominent: false
                    ) { viewModel.copyResult() }

                    barButton("Replace", icon: "arrow.left.arrow.right", prominent: true) {
                        onReplace(viewModel.resultText)
                    }
                } else {
                    barButton("Polish", icon: "sparkles", prominent: true) { viewModel.run() }
                        .disabled(!viewModel.canRun)
                        .opacity(viewModel.canRun ? 1 : 0.45)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    /// A finished result that still matches the ticked options.
    private var showsResultActions: Bool {
        !viewModel.isGenerating && !viewModel.resultText.isEmpty && !viewModel.needsRerun
    }

    private func barButton(
        _ title: String,
        icon: String,
        prominent: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(prominent ? Color.white : Color.doraemonBlue)
                .background(
                    prominent ? Color.doraemonBlue : Color.doraemonBlue.opacity(0.12),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }
}
