import DoraemonDomain
import SwiftUI

struct ComposerCardView: View {
    @Bindable var viewModel: WorkbenchViewModel
    @Binding var showsPolished: Bool
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            Group {
                if showsPolished {
                    ResultContentView(viewModel: viewModel)
                } else {
                    editor
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            if !showsPolished {
                toolsRow
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(16)
        .doraemonCard()
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(isFocused ? Color.doraemonBlue.opacity(0.6) : Color.clear, lineWidth: 1.5)
        )
        .animation(.snappy(duration: 0.2), value: isFocused)
        .animation(.snappy(duration: 0.2), value: showsPolished)
        .onChange(of: viewModel.isGenerating) { _, generating in
            if generating { isFocused = false }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            HStack(spacing: 2) {
                TabButton(title: "Original", isOn: !showsPolished, isEnabled: true) {
                    showsPolished = false
                }
                TabButton(title: "Polished", isOn: showsPolished, isEnabled: viewModel.hasResult) {
                    showsPolished = true
                }
            }
            .padding(3)
            .background(Color(.tertiarySystemFill), in: Capsule())

            Spacer(minLength: 0)

            if !showsPolished, !viewModel.inputText.isEmpty {
                Text(wordCountText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button {
                    viewModel.clearInput()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Clear text")
            }
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $viewModel.inputText)
                    .focused($isFocused)
                    .scrollContentBackground(.hidden)

                if viewModel.inputText.isEmpty {
                    Text(viewModel.goal.placeholder)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
            .frame(maxHeight: .infinity)

            if let error = viewModel.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }

    private var toolsRow: some View {
        HStack(spacing: 10) {
            MicButton(
                isActive: viewModel.isDictating,
                level: viewModel.audioLevel
            ) {
                isFocused = false
                viewModel.toggleDictation()
            }

            if viewModel.goal != .email {
                formatMenu
            }
            translateMenu

            Spacer(minLength: 0)
        }
    }

    private var formatMenu: some View {
        Menu {
            Picker("Format for", selection: $viewModel.format) {
                Text("No special format").tag(WorkbenchFormat?.none)
                ForEach(WorkbenchFormat.allCases) { format in
                    Label(format.title, systemImage: format.icon)
                        .tag(WorkbenchFormat?.some(format))
                }
            }
            .pickerStyle(.inline)
        } label: {
            ToolLabel(
                icon: viewModel.format?.icon ?? "rectangle.and.pencil.and.ellipsis",
                title: viewModel.format?.title
            )
        }
        .accessibilityLabel("Format for")
    }

    private var translateMenu: some View {
        Menu {
            Picker("Translate to", selection: $viewModel.translationLanguage) {
                Text("Keep original language").tag(WorkbenchLanguage?.none)
                ForEach(WorkbenchLanguage.allCases) { language in
                    Text(language.displayName).tag(WorkbenchLanguage?.some(language))
                }
            }
            .pickerStyle(.inline)
        } label: {
            ToolLabel(icon: "globe", title: viewModel.translationLanguage?.displayName)
        }
        .accessibilityLabel("Translate")
    }

    private var wordCountText: String {
        let count = viewModel.inputText.split(whereSeparator: \.isWhitespace).count
        return count == 1 ? "1 word" : "\(count) words"
    }
}

private struct TabButton: View {
    let title: String
    let isOn: Bool
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isOn ? Color.primary : Color.secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(isOn ? Color(.systemBackground) : Color.clear, in: Capsule())
                .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

private struct ToolLabel: View {
    let icon: String
    let title: String?

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
            if let title {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
        }
        .foregroundStyle(title == nil ? Color.secondary : Color.doraemonBlue)
        .padding(.horizontal, title == nil ? 0 : 14)
        .frame(minWidth: 40, minHeight: 40)
        .background(
            title == nil ? Color(.tertiarySystemFill) : Color.doraemonBlue.opacity(0.14),
            in: Capsule()
        )
    }
}

private struct MicButton: View {
    let isActive: Bool
    let level: Double
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isActive ? "stop.fill" : "mic.fill")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(isActive ? Color.doraemonRed : Color.doraemonBlue, in: Circle())
                .scaleEffect(isActive ? 1 + min(max(level, 0), 1) * 0.12 : 1)
                .animation(.easeOut(duration: 0.1), value: level)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isActive ? "Stop dictation" : "Start dictation")
    }
}
