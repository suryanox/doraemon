import DoraemonDomain
import SwiftUI

struct ComposerBarView: View {
    @Bindable var viewModel: AssistantViewModel
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        VStack(spacing: 8) {
            actionModeStrip

            if viewModel.isExtractingURL {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Extracting URL context...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 16)
            } else if let pending = viewModel.pendingAttachment {
                pendingAttachmentBanner(pending)
            }

            HStack(alignment: .bottom, spacing: 8) {
                Button {
                    viewModel.pasteFromClipboard()
                } label: {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 18, weight: .medium))
                        .frame(width: 34, height: 34)
                }
                .accessibilityLabel("Paste from clipboard")

                TextField(placeholderText, text: $viewModel.draftText, axis: .vertical)
                    .lineLimit(1...6)
                    .focused(isFocused)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        .secondary.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )

                Button {
                    viewModel.openVoiceSession(captureMode: .promptAndAct)
                } label: {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 18, weight: .medium))
                        .frame(width: 34, height: 34)
                }
                .accessibilityLabel("Voice prompt")

                sendOrStopButton
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
        .padding(.top, 8)
        .background(.bar)
    }

    private var actionModeStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(AssistantActionMode.allCases) { mode in
                    let isSelected = viewModel.selectedActionMode == mode
                    Button {
                        viewModel.selectedActionMode = mode
                        HapticFeedback.selection()
                    } label: {
                        Label(mode.displayName, systemImage: mode.systemImage)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .background(
                                isSelected ? Color.accentColor : Color.secondary.opacity(0.12),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    viewModel.openVoiceSession(captureMode: .dictate)
                } label: {
                    Label("Dictate", systemImage: "waveform.and.mic")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .foregroundStyle(Color.accentColor)
                        .background(Color.accentColor.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
        }
    }

    private var placeholderText: String {
        switch viewModel.selectedActionMode {
        case .ask:
            return "Ask Doraemon, paste a URL, or dictate..."
        case .explain:
            return "Text or URL to explain..."
        case .summarize:
            return "Text or URL to summarize..."
        }
    }

    private func pendingAttachmentBanner(_ pending: AssistantAttachment) -> some View {
        let fallbackTitle = pending.kind == .url ? "Attached URL" : "Attached Snippet"
        return HStack(spacing: 8) {
            Image(systemName: pending.kind == .url ? "link" : "doc.text")
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 1) {
                Text(pending.title ?? fallbackTitle)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Text(pending.value)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                viewModel.removePendingAttachment()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 12)
    }

    @ViewBuilder
    private var sendOrStopButton: some View {
        if viewModel.isGenerating {
            Button {
                viewModel.cancelGeneration()
            } label: {
                Image(systemName: "stop.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.red)
            }
            .accessibilityLabel("Stop generating")
        } else {
            Button {
                Task { await viewModel.sendCurrentInput() }
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 30))
            }
            .disabled(!canSend)
            .accessibilityLabel("Send message")
        }
    }

    private var canSend: Bool {
        !viewModel.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || viewModel.pendingAttachment != nil
    }
}
