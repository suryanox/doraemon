import DoraemonDomain
import SwiftUI

struct AssistantChatView: View {
    @Bindable var viewModel: AssistantViewModel
    let openSettings: () -> Void

    @FocusState private var isComposerFocused: Bool

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                if let availabilityNote = viewModel.providerAvailabilityNote {
                    ProviderStatusBanner(
                        providerName: viewModel.configuration.kind.displayName,
                        reason: availabilityNote,
                        openSettings: openSettings
                    )
                }

                if let errorMessage = viewModel.errorMessage {
                    ErrorBanner(message: errorMessage) {
                        viewModel.errorMessage = nil
                    }
                }

                messageThreadView

                ComposerBarView(
                    viewModel: viewModel,
                    isFocused: $isComposerFocused
                )
            }

            FloatingPocketOrb(
                isExpanded: $viewModel.isQuickDockExpanded,
                onDictate: {
                    viewModel.openVoiceSession(captureMode: .dictate)
                },
                onVoiceAsk: {
                    viewModel.openVoiceSession(captureMode: .promptAndAct)
                },
                onSummarizeClipboard: {
                    viewModel.pasteFromClipboard(actionMode: .summarize)
                },
                onExplainClipboard: {
                    viewModel.pasteFromClipboard(actionMode: .explain)
                },
                onNewChat: {
                    viewModel.startNewConversation()
                },
                onOpenSettings: openSettings
            )
            .padding(.trailing, 14)
            .padding(.bottom, 126)
        }
        .navigationTitle(navigationTitleText)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    viewModel.startNewConversation()
                } label: {
                    Label("New Chat", systemImage: "square.and.pencil")
                }

                Button(action: openSettings) {
                    Label("Settings", systemImage: "slider.horizontal.3")
                }
            }
        }
    }

    private var navigationTitleText: String {
        viewModel.activeConversation.messages.isEmpty
            ? "Doraemon"
            : viewModel.activeConversation.title
    }

    @ViewBuilder
    private var messageThreadView: some View {
        if viewModel.activeConversation.messages.isEmpty {
            ScrollView {
                EmptyAssistantStateView(
                    providerName: viewModel.configuration.kind.displayName,
                    onSelectPrompt: { prompt in
                        viewModel.sendPromptPreset(prompt)
                    },
                    onSummarizeClipboard: {
                        viewModel.pasteFromClipboard(actionMode: .summarize)
                    },
                    onExplainClipboard: {
                        viewModel.pasteFromClipboard(actionMode: .explain)
                    },
                    onDictate: {
                        viewModel.openVoiceSession(captureMode: .dictate)
                    },
                    onStartVoice: {
                        viewModel.openVoiceSession(captureMode: .promptAndAct)
                    }
                )
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 120)
            }
            .scrollDismissesKeyboard(.interactively)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 14) {
                        ForEach(viewModel.activeConversation.messages) { message in
                            MessageBubbleView(
                                message: message,
                                isSpeaking: viewModel.speechOutputState == .speaking(messageID: message.id),
                                onToggleSpeak: {
                                    viewModel.toggleSpeak(message: message)
                                },
                                onExplain: {
                                    viewModel.runFollowUpAction(.explain, on: message)
                                },
                                onSummarize: {
                                    viewModel.runFollowUpAction(.summarize, on: message)
                                }
                            )
                            .id(message.id)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: viewModel.activeConversation.messages.last?.content) {
                    if let lastID = viewModel.activeConversation.messages.last?.id {
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo(lastID, anchor: .bottom)
                        }
                    }
                }
            }
        }
    }
}

private struct ProviderStatusBanner: View {
    let providerName: String
    let reason: String
    let openSettings: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(providerName) unavailable")
                    .font(.caption.weight(.semibold))
                Text(reason)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            Button("Settings", action: openSettings)
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.orange.opacity(0.1))
    }
}

private struct ErrorBanner: View {
    let message: String
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
            Text(message)
                .font(.caption)
                .foregroundStyle(.primary)
                .lineLimit(3)
            Spacer()
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.red.opacity(0.1))
    }
}

private struct PromptStarter: Identifiable {
    let id: String
    let icon: String
    let prompt: String
}

private struct EmptyAssistantStateView: View {
    let providerName: String
    let onSelectPrompt: (String) -> Void
    let onSummarizeClipboard: () -> Void
    let onExplainClipboard: () -> Void
    let onDictate: () -> Void
    let onStartVoice: () -> Void

    private let starters: [PromptStarter] = [
        PromptStarter(
            id: "System Design",
            icon: "cpu",
            prompt: "Design a distributed rate limiter for an API gateway. Compare token bucket vs sliding window log."
        ),
        PromptStarter(
            id: "Swift Concurrency",
            icon: "swift",
            prompt: "Explain Swift actor reentrancy with a concrete bug example and how to fix it cleanly."
        ),
        PromptStarter(
            id: "Architecture Review",
            icon: "square.stack.3d.up",
            prompt: "Compare modular monolith vs microservices for a 5-engineer backend team."
        )
    ]

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 10) {
                Image("DoraemonIcon")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: .black.opacity(0.14), radius: 8, y: 4)

                Text("Doraemon")
                    .font(.title2.weight(.bold))

                Text("Active provider: \(providerName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                Button(action: onDictate) {
                    Label("Dictate", systemImage: "waveform.and.mic")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button(action: onStartVoice) {
                    Label("Voice Prompt", systemImage: "mic.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button(action: onSummarizeClipboard) {
                    Label("Summarize", systemImage: "text.alignleft")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button(action: onExplainClipboard) {
                    Label("Explain", systemImage: "lightbulb")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Quick Prompts")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)

                ForEach(starters) { starter in
                    Button {
                        onSelectPrompt(starter.prompt)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: starter.icon)
                                .font(.body.weight(.medium))
                                .foregroundStyle(.tint)
                                .frame(width: 26)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(starter.id)
                                    .font(.subheadline.weight(.semibold))
                                Text(starter.prompt)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(12)
                        .background(
                            .secondary.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
