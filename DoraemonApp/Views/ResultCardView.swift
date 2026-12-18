import DoraemonDomain
import SwiftUI

/// The result card: streamed output plus versions, subject ideas, change notes and actions.
struct ResultCardView: View {
    @Bindable var viewModel: WorkbenchViewModel
    @State private var showsChanges = true

    var body: some View {
        let result = viewModel.parsedResult

        VStack(alignment: .leading, spacing: 14) {
            header

            if result.text.isEmpty && viewModel.isGenerating {
                Text(viewModel.progressNote ?? "Working on it…")
                    .foregroundStyle(.secondary)
            } else if result.hasVariants {
                ForEach(result.variants) { variant in
                    VariantCard(viewModel: viewModel, variant: variant)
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

            if !viewModel.isGenerating && !result.text.isEmpty {
                actions(for: result)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .doraemonCard()
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private var header: some View {
        HStack {
            Label("Result", systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.doraemonBlue)
            Spacer()
            if viewModel.isGenerating {
                ProgressView().controlSize(.small)
            }
        }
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

    @ViewBuilder
    private func actions(for result: WorkbenchResult) -> some View {
        if result.hasVariants {
            Button {
                viewModel.run()
            } label: {
                ResultActionLabel(title: "Try again", icon: "arrow.clockwise")
            }
            .buttonStyle(.plain)
        } else {
            HStack(spacing: 8) {
                Button {
                    viewModel.copy(result.text, key: "main")
                } label: {
                    ResultActionLabel(
                        title: viewModel.copiedKey == "main" ? "Copied" : "Copy",
                        icon: viewModel.copiedKey == "main" ? "checkmark" : "doc.on.doc"
                    )
                }

                ShareLink(item: result.text) {
                    ResultActionLabel(title: "Share", icon: "square.and.arrow.up")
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
}

// MARK: - Version card

private struct VariantCard: View {
    @Bindable var viewModel: WorkbenchViewModel
    let variant: WorkbenchVariant

    private var key: String { "variant-\(variant.number)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(variant.label.uppercased())
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.doraemonBlue)
                .tracking(0.6)

            Text(variant.text)
                .font(.body)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)

            if !viewModel.isGenerating {
                HStack(spacing: 8) {
                    Button {
                        viewModel.copy(variant.text, key: key)
                    } label: {
                        ResultActionLabel(
                            title: viewModel.copiedKey == key ? "Copied" : "Copy",
                            icon: viewModel.copiedKey == key ? "checkmark" : "doc.on.doc"
                        )
                    }

                    ShareLink(item: variant.text) {
                        ResultActionLabel(title: "Share", icon: "square.and.arrow.up")
                    }

                    Button {
                        viewModel.refine(with: variant.text)
                    } label: {
                        ResultActionLabel(title: "Refine", icon: "arrow.uturn.up")
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(
            Color(.tertiarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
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
