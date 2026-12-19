import DoraemonDomain
import SwiftUI

struct WorkbenchView: View {
    @Bindable var viewModel: WorkbenchViewModel
    @State private var showsPolished = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if viewModel.isOfflineDemo {
                    DemoBanner { viewModel.setOfflineDemo(false) }
                } else if let note = viewModel.unavailabilityNote {
                    UnavailableBanner(message: note) { viewModel.setOfflineDemo(true) }
                }

                ComposerCardView(viewModel: viewModel, showsPolished: $showsPolished)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { ScreenBackground() }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom) {
            OptionsDock(viewModel: viewModel)
        }
        .onChange(of: viewModel.isGenerating) { _, generating in
            if generating { showsPolished = true }
        }
        .onChange(of: viewModel.hasResult) { _, hasResult in
            if !hasResult { showsPolished = false }
        }
        .task {
            await viewModel.refreshAvailability()
        }
    }
}

private struct OptionsDock: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            DockMenu(group: .fix, viewModel: viewModel)
            DockMenu(group: .tone, viewModel: viewModel)
            PolishButton(viewModel: viewModel)
                .frame(maxWidth: .infinity)
                .offset(y: -14)
            DockMenu(group: .shape, viewModel: viewModel)
            DockMenu(group: .extras, viewModel: viewModel)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
        .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        .padding(.horizontal, 16)
        .padding(.top, 22)
        .padding(.bottom, 6)
    }
}

private struct DockMenu: View {
    let group: WorkbenchOptionGroup
    @Bindable var viewModel: WorkbenchViewModel

    private var options: [WorkbenchOption] {
        group.options(for: viewModel.goal)
    }

    private var active: [WorkbenchOption] {
        options.filter { viewModel.selectedOptions.contains($0) }
    }

    private var title: String {
        switch group {
        case .fix: return "Fix"
        case .tone: return "Tone"
        case .shape: return "Length"
        case .extras: return "Extras"
        }
    }

    private var icon: String {
        switch group {
        case .fix: return "wand.and.stars"
        case .tone: return "face.smiling"
        case .shape: return "text.alignleft"
        case .extras: return "plus.circle"
        }
    }

    var body: some View {
        if !options.isEmpty {
            Menu {
                ForEach(options) { option in
                    Button {
                        viewModel.toggle(option)
                    } label: {
                        if viewModel.selectedOptions.contains(option) {
                            Label(option.title, systemImage: "checkmark")
                        } else {
                            Text(option.title)
                        }
                    }
                }
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: icon)
                        .font(.title3)
                    Text(title)
                        .font(.caption2.weight(.semibold))
                }
                .foregroundStyle(active.isEmpty ? Color.secondary : Color.doraemonBlue)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(title)
            .accessibilityValue(active.isEmpty ? "None" : active.map(\.title).joined(separator: ", "))
        }
    }
}

private struct PolishButton: View {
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
            Image(systemName: viewModel.isGenerating ? "stop.fill" : "sparkles")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(
                    LinearGradient(
                        colors: [Color.doraemonBlue, Color.doraemonDeepBlue],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    in: Circle()
                )
                .overlay(Circle().strokeBorder(Color(.systemGroupedBackground), lineWidth: 4))
                .shadow(color: Color.doraemonBlue.opacity(0.35), radius: 10, y: 5)
                .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(viewModel.isGenerating ? "Stop" : "Polish text")
    }
}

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
