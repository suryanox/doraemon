import DoraemonDomain
import SwiftUI

// MARK: - Style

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

// MARK: - Screen

/// Doraemon's single screen: pick a mode, add text, tick what you want done, press the button.
struct WorkbenchView: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 18) {
                    if viewModel.isOfflineDemo {
                        DemoBanner { viewModel.setOfflineDemo(false) }
                    } else if let note = viewModel.unavailabilityNote {
                        UnavailableBanner(message: note) { viewModel.setOfflineDemo(true) }
                    }

                    GoalPicker(
                        selection: Binding(
                            get: { viewModel.goal },
                            set: { viewModel.setGoal($0) }
                        )
                    )
                    ComposerCardView(viewModel: viewModel)
                    OptionsPanel(viewModel: viewModel)

                    if viewModel.isGenerating || !viewModel.resultText.isEmpty || viewModel.errorMessage != nil {
                        ResultCardView(viewModel: viewModel)
                            .id("result")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: viewModel.isGenerating) { _, generating in
                guard generating else { return }
                withAnimation(.easeInOut) {
                    proxy.scrollTo("result", anchor: .top)
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom) {
            RunBar(viewModel: viewModel)
        }
        .task {
            await viewModel.refreshAvailability()
        }
    }
}

// MARK: - Mode picker

private struct GoalPicker: View {
    @Binding var selection: WorkbenchGoal
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(WorkbenchGoal.allCases) { goal in
                Button {
                    withAnimation(.snappy) { selection = goal }
                    HapticFeedback.selection()
                } label: {
                    Label(goal.title, systemImage: goal.icon)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .foregroundStyle(selection == goal ? Color.white : Color.primary)
                        .background {
                            if selection == goal {
                                Capsule()
                                    .fill(Color.doraemonBlue)
                                    .matchedGeometryEffect(id: "goal", in: namespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color(.secondarySystemGroupedBackground), in: Capsule())
    }
}

// MARK: - Options (the checkboxes)

private struct OptionsPanel: View {
    @Bindable var viewModel: WorkbenchViewModel
    @State private var showsMore = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(WorkbenchOptionGroup.allCases.filter { $0 != .extras }) { group in
                OptionGroupRow(group: group, viewModel: viewModel)
            }

            Divider()

            moreOptionsHeader

            if showsMore {
                OptionGroupRow(group: .extras, viewModel: viewModel)
                OutputPickers(viewModel: viewModel)
                AnythingElseField(text: $viewModel.extraInstruction)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .doraemonCard()
    }

    private var moreOptionsHeader: some View {
        Button {
            withAnimation(.snappy) { showsMore.toggle() }
            HapticFeedback.selection()
        } label: {
            HStack(spacing: 8) {
                Text("More options")
                    .font(.subheadline.weight(.semibold))
                if viewModel.moreOptionsActiveCount > 0 {
                    Text("\(viewModel.moreOptionsActiveCount)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.doraemonBlue, in: Capsule())
                }
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(showsMore ? 180 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(showsMore ? "Hide more options" : "Show more options")
    }
}

private struct OptionGroupRow: View {
    let group: WorkbenchOptionGroup
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        let options = group.options(for: viewModel.goal)
        if !options.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: group.title)
                FlowLayout(spacing: 8) {
                    ForEach(options) { option in
                        OptionChip(
                            option: option,
                            isOn: viewModel.selectedOptions.contains(option)
                        ) {
                            viewModel.toggle(option)
                        }
                    }
                }
            }
        }
    }
}

/// Translate-to and format-for menus.
private struct OutputPickers: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Output")
            FlowLayout(spacing: 8) {
                Menu {
                    Picker("Translate to", selection: $viewModel.translationLanguage) {
                        Text("Keep original language").tag(WorkbenchLanguage?.none)
                        ForEach(WorkbenchLanguage.allCases) { language in
                            Text(language.displayName).tag(WorkbenchLanguage?.some(language))
                        }
                    }
                    .pickerStyle(.inline)
                } label: {
                    PickerPill(
                        icon: "globe",
                        title: viewModel.translationLanguage.map { "Translate to \($0.displayName)" } ?? "Translate",
                        isOn: viewModel.translationLanguage != nil
                    )
                }

                if viewModel.goal != .email {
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
                        PickerPill(
                            icon: viewModel.format?.icon ?? "rectangle.and.pencil.and.ellipsis",
                            title: viewModel.format.map { "For \($0.title)" } ?? "Format for…",
                            isOn: viewModel.format != nil
                        )
                    }
                }
            }
        }
    }
}

private struct AnythingElseField: View {
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Anything else?")
            TextField("e.g. mention I'm free on Friday", text: $text, axis: .vertical)
                .lineLimit(1...3)
                .padding(12)
                .background(
                    Color(.tertiarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
        }
    }
}

private struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .tracking(0.6)
    }
}

/// Shared pill look for checkbox chips and menu pickers.
private struct PillBackground: ViewModifier {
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

private struct OptionChip: View {
    let option: WorkbenchOption
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: isOn ? "checkmark.square.fill" : "square")
                Text(option.title)
            }
            .modifier(PillBackground(isOn: isOn))
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.18), value: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct PickerPill: View {
    let icon: String
    let title: String
    let isOn: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
            Text(title)
            Image(systemName: "chevron.up.chevron.down")
                .font(.caption2)
        }
        .modifier(PillBackground(isOn: isOn))
    }
}

// MARK: - Run bar

private struct RunBar: View {
    @Bindable var viewModel: WorkbenchViewModel

    private var isEnabled: Bool {
        viewModel.isGenerating || viewModel.canRun
    }

    var body: some View {
        Button {
            if viewModel.isGenerating {
                viewModel.stop()
            } else {
                viewModel.run()
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: viewModel.isGenerating ? "stop.fill" : "sparkles")
                Text(viewModel.isGenerating ? "Stop" : viewModel.goal.runTitle)
            }
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                LinearGradient(
                    colors: [Color.doraemonBlue, Color.doraemonDeepBlue],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                in: Capsule()
            )
            .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

// MARK: - Banners

/// Shown when Apple Intelligence isn't available, e.g. in the simulator.
private struct UnavailableBanner: View {
    let message: String
    let useOfflineDemo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(.orange)
            Button("Try the offline demo", action: useOfflineDemo)
                .font(.subheadline.weight(.semibold))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct DemoBanner: View {
    let turnOff: () -> Void

    var body: some View {
        HStack {
            Label("Offline demo: replies are placeholders", systemImage: "testtube.2")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Button("Turn off", action: turnOff)
                .font(.subheadline.weight(.semibold))
        }
        .padding(14)
        .doraemonCard(cornerRadius: 16)
    }
}

// MARK: - Flow layout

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
