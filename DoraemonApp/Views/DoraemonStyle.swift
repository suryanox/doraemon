import DoraemonDomain
import SwiftUI

extension Color {
    static let doraemonBlue = Color(red: 0.0, green: 0.58, blue: 0.86)
    static let doraemonDeepBlue = Color(red: 0.0, green: 0.44, blue: 0.78)
    static let doraemonRed = Color(red: 0.90, green: 0.18, blue: 0.20)
}

extension View {
    func doraemonCard(cornerRadius: CGFloat = 20) -> some View {
        background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        )
    }
}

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

extension AttributedString {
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

func changeSummary(changedWords count: Int) -> String {
    switch count {
    case 0: return "Nothing to change. This already reads well."
    case 1: return "1 word changed (shown in blue)."
    default: return "\(count) words changed (shown in blue)."
    }
}
