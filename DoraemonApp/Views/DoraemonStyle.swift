import DoraemonDomain
import SwiftUI

// Shared by the Doraemon app and the "Polish with Doraemon" action extension.

extension Color {
    static let doraemonBlue = Color(red: 0.0, green: 0.58, blue: 0.86)
    static let doraemonDeepBlue = Color(red: 0.0, green: 0.44, blue: 0.78)
    static let doraemonRed = Color(red: 0.90, green: 0.18, blue: 0.20)
}

extension View {
    /// The rounded card surface used throughout the app.
    func doraemonCard(cornerRadius: CGFloat = 20) -> some View {
        background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        )
    }
}

/// The screen backdrop: the grouped background with a soft blue glow fading in from the top.
struct ScreenBackground: View {
    var body: some View {
        ZStack(alignment: .top) {
            Color(.systemGroupedBackground)
            LinearGradient(
                colors: [Color.doraemonBlue.opacity(0.16), Color.doraemonBlue.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 320)
        }
        .ignoresSafeArea()
    }
}

/// Shared pill look for checkbox chips and menu pickers.
struct PillBackground: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        content
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundStyle(isOn ? Color.doraemonBlue : Color.primary)
            .background(
                isOn ? Color.doraemonBlue.opacity(0.14) : Color(.tertiarySystemGroupedBackground),
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(
                    isOn ? Color.doraemonBlue.opacity(0.5) : Color.clear,
                    lineWidth: 1
                )
            )
    }
}

/// A tickable option chip: solid blue with a checkmark when on, a quiet outlined pill when off.
struct OptionChip: View {
    let option: WorkbenchOption
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                }
                Text(option.title)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .foregroundStyle(isOn ? Color.white : Color.primary)
            .background(
                isOn ? Color.doraemonBlue : Color(.secondarySystemGroupedBackground),
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(
                    isOn ? Color.clear : Color(.separator).opacity(0.5),
                    lineWidth: 1
                )
            )
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.18), value: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Wraps its children onto multiple rows, like text.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            usedWidth = max(usedWidth, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: proposal.width ?? usedWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Showing what changed

extension AttributedString {
    /// The result text with every new or different word in bold Doraemon blue.
    static func highlightingChanges(original: String, result: String) -> AttributedString {
        var output = AttributedString()
        for token in WorkbenchDiff.tokens(original: original, result: result) {
            var piece = AttributedString(token.text)
            if token.isChanged {
                piece.foregroundColor = Color.doraemonBlue
                piece.font = .body.weight(.semibold)
            }
            output.append(piece)
        }
        return output
    }
}

/// A plain-language line saying how much the text changed.
func changeSummary(changedWords count: Int) -> String {
    switch count {
    case 0: return "Nothing to change. This already reads well."
    case 1: return "1 word changed (shown in blue)."
    default: return "\(count) words changed (shown in blue)."
    }
}
