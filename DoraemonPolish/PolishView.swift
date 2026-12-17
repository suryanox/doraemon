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

    private let service: any AIService
    private var task: Task<Void, Never>?

    init(originalText: String, service: any AIService) {
        self.originalText = originalText
        self.service = service
    }

    var canRun: Bool {
        !originalText.isEmpty && unavailabilityNote == nil
    }

    /// Checks the model is ready, then polishes straight away with the default option.
    func start() async {
        unavailabilityNote = await service.unavailabilityReason
        if canRun { run() }
    }

    func toggle(_ option: WorkbenchOption) {
        selectedOptions = WorkbenchOption.toggled(option, in: selectedOptions)
        needsRerun = true
    }

    func run() {
        guard canRun else { return }
        task?.cancel()
        resultText = ""
        errorMessage = nil
        didCopy = false
        needsRerun = false
        isGenerating = true

        let prompt = WorkbenchPromptBuilder.userPrompt(
            for: WorkbenchRequest(goal: .polish, text: originalText, options: selectedOptions)
        )
        task = Task { await stream(prompt: prompt) }
    }

    func stop() {
        task?.cancel()
        task = nil
        isGenerating = false
    }

    func copyResult() {
        guard !resultText.isEmpty else { return }
        UIPasteboard.general.string = resultText
        didCopy = true
    }

    private func stream(prompt: String) async {
        do {
            let replies = service.streamReply(
                prompt: prompt,
                instructions: WorkbenchPromptBuilder.systemPrompt,
                temperature: WorkbenchPromptBuilder.temperature
            )
            for try await delta in replies {
                if Task.isCancelled { return }
                resultText.append(delta)
            }
            resultText = resultText.trimmingCharacters(in: .whitespacesAndNewlines)
            isGenerating = false
            if resultText.isEmpty {
                errorMessage = "The model returned nothing. Try again."
            }
        } catch {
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
                Text(viewModel.resultText)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if viewModel.needsRerun {
                Text("Tap Polish to apply your changes.")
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
                Text("Replace also copies the text, in case the app doesn't swap it in.")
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
