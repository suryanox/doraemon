import DoraemonDomain
import Observation
import SwiftUI
import UIKit

@MainActor
@Observable
final class PolishViewModel {
    let originalText: String
    private(set) var resultText = ""
    private(set) var isGenerating = false
    private(set) var unavailabilityNote: String?
    private(set) var errorMessage: String?
    private(set) var isDemo = false

    private var service: any AIService
    private let demoService: (any AIService)?
    private var task: Task<Void, Never>?
    private var hasStarted = false
    private var runID = 0

    private let options: Set<WorkbenchOption> = [.fixGrammar]

    init(originalText: String, service: any AIService, demoService: (any AIService)? = nil) {
        self.originalText = originalText
        self.service = service
        self.demoService = demoService
    }

    var canRun: Bool {
        !originalText.isEmpty && unavailabilityNote == nil
    }

    var canCopy: Bool {
        !isGenerating && !resultText.isEmpty
    }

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

    func run() {
        guard canRun else { return }
        task?.cancel()
        runID += 1
        let id = runID

        resultText = ""
        errorMessage = nil
        isGenerating = true
        task = Task { await generate(recheck: false, runID: id) }
    }

    @discardableResult
    func copyResult() -> Bool {
        guard canCopy else { return false }
        UIPasteboard.general.string = resultText
        return true
    }

    private func generate(recheck: Bool, runID id: Int) async {
        let prompt = WorkbenchPromptBuilder.userPrompt(
            for: WorkbenchRequest(goal: .polish, text: originalText, options: options, recheck: recheck)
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

struct PolishView: View {
    @Bindable var viewModel: PolishViewModel
    let onCopied: () -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(perform: onClose)

            chip
                .padding(.horizontal, 16)
                .padding(.top, 20)
        }
        .task {
            await viewModel.start()
        }
    }

    private var chip: some View {
        VStack(alignment: .leading, spacing: 12) {
            content

            if viewModel.isDemo {
                Label("Offline demo: replies are placeholders", systemImage: "testtube.2")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }

            copyButton
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.originalText.isEmpty {
            Text("No text was shared. Select some text and try again.")
                .foregroundStyle(.secondary)
        } else if let note = viewModel.unavailabilityNote {
            Label(note, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(.orange)
        } else if let error = viewModel.errorMessage {
            Label(error, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(.red)
        } else if viewModel.resultText.isEmpty {
            HStack(spacing: 8) {
                ProgressView()
                Text("Fixing grammar…").foregroundStyle(.secondary)
            }
        } else {
            ScrollView {
                Text(viewModel.resultText)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 280)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var copyButton: some View {
        if viewModel.errorMessage != nil {
            button("Try again", icon: "arrow.clockwise") { viewModel.run() }
        } else {
            button("Copy", icon: "doc.on.doc") {
                if viewModel.copyResult() { onCopied() }
            }
            .disabled(!viewModel.canCopy)
            .opacity(viewModel.canCopy ? 1 : 0.45)
        }
    }

    private func button(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(Color.white)
                .background(Color.doraemonBlue, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
