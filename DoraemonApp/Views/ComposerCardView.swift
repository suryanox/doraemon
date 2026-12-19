import DoraemonDomain
import SwiftUI

/// The main text box: type, dictate with the mic, and pick a format or translation underneath.
struct ComposerCardView: View {
    @Bindable var viewModel: WorkbenchViewModel
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Text(viewModel.goal.inputLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !viewModel.inputText.isEmpty {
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

            HStack(spacing: 10) {
                MicButton(
                    isActive: viewModel.isDictating,
                    level: viewModel.audioLevel
                ) {
                    isFocused = false
                    viewModel.toggleDictation()
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if viewModel.goal != .email {
                            formatMenu
                        }
                        translateMenu
                    }
                }
                .scrollClipDisabled()
            }
        }
        .padding(16)
        .doraemonCard()
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(isFocused ? Color.doraemonBlue.opacity(0.6) : Color.clear, lineWidth: 1.5)
        )
        .animation(.snappy(duration: 0.2), value: isFocused)
        .animation(.snappy(duration: 0.2), value: viewModel.inputText.isEmpty)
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
            OutputPill(
                icon: viewModel.format?.icon ?? "rectangle.and.pencil.and.ellipsis",
                title: viewModel.format.map { "For \($0.title)" } ?? "Format for…",
                isOn: viewModel.format != nil
            )
        }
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
            OutputPill(
                icon: "globe",
                title: viewModel.translationLanguage.map { "To \($0.displayName)" } ?? "Translate",
                isOn: viewModel.translationLanguage != nil
            )
        }
    }

    private var wordCountText: String {
        let count = viewModel.inputText.split(whereSeparator: \.isWhitespace).count
        return count == 1 ? "1 word" : "\(count) words"
    }
}

/// A small menu pill used for the format and translate pickers.
private struct OutputPill: View {
    let icon: String
    let title: String
    let isOn: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
            Text(title)
                .lineLimit(1)
            Image(systemName: "chevron.up.chevron.down")
                .font(.caption2)
        }
        .fixedSize()
        .modifier(PillBackground(isOn: isOn))
    }
}

/// Icon-only dictation button.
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
