import DoraemonDomain
import SwiftUI

struct ResultContentView: View {
    @Bindable var viewModel: WorkbenchViewModel
    @State private var showsChanges = true

    var body: some View {
        let result = viewModel.parsedResult

        VStack(alignment: .leading, spacing: 14) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if result.text.isEmpty && viewModel.isGenerating {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text(viewModel.progressNote ?? "Working on it…")
                                .foregroundStyle(.secondary)
                        }
                    } else if !result.text.isEmpty {
                        if viewModel.lastRunHighlightsChanges {
                            Text(AttributedString.highlightingChanges(original: viewModel.lastRunInput, result: result.text))
                                .font(.body)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            Text(result.text)
                                .font(.body)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    if !result.subjectIdeas.isEmpty {
                        subjectIdeas(result.subjectIdeas)
                    }

                    if let notes = result.changeNotes {
                        DisclosureGroup("What changed", isExpanded: $showsChanges) {
                            Text(notes)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 6)
                        }
                        .font(.subheadline.weight(.semibold))
                    }

                    if viewModel.lastRunHighlightsChanges, !viewModel.isGenerating, !result.text.isEmpty {
                        let changed = WorkbenchDiff.changedWordCount(original: viewModel.lastRunInput, result: result.text)
                        Label(
                            changeSummary(changedWords: changed),
                            systemImage: changed == 0 ? "checkmark.seal.fill" : "pencil.line"
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }

                    if let error = viewModel.errorMessage {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }

            if !viewModel.isGenerating && !result.text.isEmpty {
                actions(for: result)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func subjectIdeas(_ ideas: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SUBJECT IDEAS")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .tracking(0.6)

            ForEach(ideas, id: \.self) { idea in
                let key = "subject-\(idea)"
                Button {
                    viewModel.copy(idea, key: key)
                } label: {
                    HStack {
                        Text(idea)
                            .font(.subheadline)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        Image(systemName: viewModel.copiedKey == key ? "checkmark" : "doc.on.doc")
                            .font(.caption)
                            .foregroundStyle(Color.doraemonBlue)
                    }
                    .padding(10)
                    .background(
                        Color(.tertiarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func actions(for result: WorkbenchResult) -> some View {
        HStack(spacing: 8) {
            Button {
                viewModel.copy(result.text, key: "main")
            } label: {
                ResultActionLabel(
                    title: viewModel.copiedKey == "main" ? "Copied" : "Copy",
                    icon: viewModel.copiedKey == "main" ? "checkmark" : "doc.on.doc"
                )
            }

            Button {
                viewModel.refine(with: result.text)
            } label: {
                ResultActionLabel(title: "Refine", icon: "arrow.uturn.up")
            }

            Button {
                viewModel.run()
            } label: {
                ResultActionLabel(title: "Retry", icon: "arrow.clockwise")
            }
        }
        .buttonStyle(.plain)
    }
}

private struct ResultActionLabel: View {
    let title: String
    let icon: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
            Text(title)
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(Color.doraemonBlue)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            Color.doraemonBlue.opacity(0.12),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }
}
