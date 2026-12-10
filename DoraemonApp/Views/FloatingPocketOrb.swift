import SwiftUI

/// AssistiveTouch-inspired in-app floating quick-action orb using Doraemon's icon.
struct FloatingPocketOrb: View {
    @Binding var isExpanded: Bool
    let onDictate: () -> Void
    let onVoiceAsk: () -> Void
    let onSummarizeClipboard: () -> Void
    let onExplainClipboard: () -> Void
    let onNewChat: () -> Void
    let onOpenSettings: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var committedOffset: CGSize = .zero

    var body: some View {
        VStack(alignment: .trailing, spacing: 10) {
            if isExpanded {
                VStack(alignment: .trailing, spacing: 8) {
                    quickActionChip(title: "Dictate", icon: "waveform.and.mic") {
                        toggleExpanded()
                        onDictate()
                    }
                    quickActionChip(title: "Voice Prompt", icon: "mic.fill") {
                        toggleExpanded()
                        onVoiceAsk()
                    }
                    quickActionChip(title: "Summarize Clipboard", icon: "text.alignleft") {
                        toggleExpanded()
                        onSummarizeClipboard()
                    }
                    quickActionChip(title: "Explain Clipboard", icon: "lightbulb") {
                        toggleExpanded()
                        onExplainClipboard()
                    }
                    quickActionChip(title: "New Chat", icon: "square.and.pencil") {
                        toggleExpanded()
                        onNewChat()
                    }
                    quickActionChip(title: "Quick Setup", icon: "slider.horizontal.3") {
                        toggleExpanded()
                        onOpenSettings()
                    }
                }
                .transition(.scale(scale: 0.9, anchor: .bottomTrailing).combined(with: .opacity))
            }

            Button(action: toggleExpanded) {
                ZStack {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .shadow(color: .black.opacity(0.22), radius: 10, y: 4)

                    if isExpanded {
                        Circle()
                            .fill(Color.accentColor)
                            .padding(4)
                        Image(systemName: "xmark")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                    } else {
                        Image("DoraemonIcon")
                            .resizable()
                            .scaledToFill()
                            .clipShape(Circle())
                            .padding(3)
                    }
                }
                .overlay(
                    Circle()
                        .strokeBorder(.white.opacity(0.4), lineWidth: 1)
                )
                .frame(width: 54, height: 54)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Doraemon floating pocket")
        }
        .offset(
            x: committedOffset.width + dragOffset.width,
            y: committedOffset.height + dragOffset.height
        )
        .gesture(
            DragGesture()
                .onChanged { value in
                    dragOffset = value.translation
                }
                .onEnded { value in
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        committedOffset.width = min(max(committedOffset.width + value.translation.width, -240), 0)
                        committedOffset.height = min(max(committedOffset.height + value.translation.height, -380), 0)
                        dragOffset = .zero
                    }
                    HapticFeedback.selection()
                }
        )
    }

    private func toggleExpanded() {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            isExpanded.toggle()
        }
        HapticFeedback.impact(.light)
    }

    private func quickActionChip(
        title: String,
        icon: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }
}
