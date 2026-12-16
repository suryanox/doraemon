import DoraemonDomain
import SwiftUI

/// The main text box: paste, type or dictate.
struct ComposerBarView: View {
    @Bindable var viewModel: AssistantViewModel
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Text(viewModel.goal.inputLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !viewModel.inputText.isEmpty {
                    Button {
                        viewModel.clearInput()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel("Clear text")
                }
                Button {
                    viewModel.pasteFromClipboard()
                } label: {
                    Label("Paste", systemImage: "doc.on.clipboard")
                        .font(.subheadline.weight(.semibold))
                }
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $viewModel.inputText)
                    .focused($isFocused)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 150)

                if viewModel.inputText.isEmpty {
                    Text(viewModel.goal.placeholder)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }

            HStack {
                Text(wordCountText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                DictateButton(
                    isActive: viewModel.isDictating,
                    level: viewModel.audioLevel
                ) {
                    isFocused = false
                    viewModel.toggleDictation()
                }
            }
        }
        .padding(16)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isFocused = false }
            }
        }
    }

    private var wordCountText: String {
        let count = viewModel.inputText.split(whereSeparator: \.isWhitespace).count
        return count == 1 ? "1 word" : "\(count) words"
    }
}

private struct DictateButton: View {
    let isActive: Bool
    let level: Double
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: isActive ? "stop.fill" : "mic.fill")
                Text(isActive ? "Listening…" : "Dictate")
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(isActive ? Color.doraemonRed : Color.doraemonBlue, in: Capsule())
            .scaleEffect(isActive ? 1 + min(max(level, 0), 1) * 0.08 : 1)
            .animation(.easeOut(duration: 0.1), value: level)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isActive ? "Stop dictation" : "Start dictation")
    }
}
