import DoraemonDomain
import SwiftUI
import UIKit

struct MessageBubbleView: View {
    let message: ChatMessage
    let isSpeaking: Bool
    let onToggleSpeak: () -> Void
    let onExplain: () -> Void
    let onSummarize: () -> Void

    private var isUser: Bool {
        message.role == .user
    }

    var body: some View {
        HStack {
            if isUser { Spacer(minLength: 40) }

            VStack(alignment: .leading, spacing: 8) {
                if !message.attachments.isEmpty {
                    ForEach(message.attachments) { attachment in
                        AttachmentBadgeView(attachment: attachment, isOnUserBubble: isUser)
                    }
                }

                if message.content.isEmpty && message.isStreaming {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Thinking...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text(message.content)
                        .font(.body)
                        .textSelection(.enabled)
                }

                if let error = message.errorDescription {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                if !isUser && !message.isStreaming && !message.content.isEmpty {
                    HStack(spacing: 14) {
                        Button {
                            UIPasteboard.general.string = message.content
                            HapticFeedback.selection()
                        } label: {
                            Label("Copy", systemImage: "doc.on.doc")
                                .font(.caption)
                        }

                        Button(action: onToggleSpeak) {
                            Label(
                                isSpeaking ? "Stop" : "Speak",
                                systemImage: isSpeaking ? "speaker.slash.fill" : "speaker.wave.2.fill"
                            )
                            .font(.caption)
                        }

                        Button(action: onExplain) {
                            Label("Explain", systemImage: "lightbulb")
                                .font(.caption)
                        }

                        Button(action: onSummarize) {
                            Label("Summarize", systemImage: "text.alignleft")
                                .font(.caption)
                        }
                    }
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundStyle(isUser ? Color.white : Color.primary)
            .background(
                isUser ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.thinMaterial),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )

            if !isUser { Spacer(minLength: 32) }
        }
    }
}

private struct AttachmentBadgeView: View {
    let attachment: AssistantAttachment
    let isOnUserBubble: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: iconName)
                .font(.caption.weight(.semibold))
            VStack(alignment: .leading, spacing: 1) {
                Text(attachment.title ?? titleLabel)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Text(attachment.value)
                    .font(.caption2)
                    .lineLimit(1)
                    .opacity(0.85)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            isOnUserBubble ? Color.white.opacity(0.18) : Color.secondary.opacity(0.12),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
    }

    private var iconName: String {
        switch attachment.kind {
        case .url: return "link"
        case .pastedText: return "doc.on.clipboard"
        case .sharedText: return "square.and.arrow.up"
        }
    }

    private var titleLabel: String {
        switch attachment.kind {
        case .url: return "URL"
        case .pastedText: return "Pasted Text"
        case .sharedText: return "Shared Content"
        }
    }
}
