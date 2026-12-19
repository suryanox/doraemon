import DoraemonDomain
import SwiftUI

// MARK: - Screen

/// Doraemon's single screen: add text, pick what you want done, press the button.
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
        .background { ScreenBackground() }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom) {
            RunBar(viewModel: viewModel)
        }
        .task {
            await viewModel.refreshAvailability()
        }
    }
}

// MARK: - Options

/// Every option group, one scrolling row of chips each.
private struct OptionsPanel: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            ForEach(WorkbenchOptionGroup.allCases) { group in
                OptionGroupRow(group: group, viewModel: viewModel)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
                // One tidy scrolling row per group, instead of a wall of wrapped chips.
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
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
                .scrollClipDisabled()
            }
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
