import DoraemonAI
import DoraemonDomain
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Entry point of the "Polish with Doraemon" action extension. It reads the selected text, shows the
/// polish sheet, and can hand the result back to the app the text came from.
@objc(ActionViewController)
final class ActionViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground

        Task { @MainActor [weak self] in
            guard let self else { return }
            let text = await Self.extractText(from: self.extensionContext)
            self.showPolishView(for: text)
        }
    }

    private func showPolishView(for text: String) {
        #if targetEnvironment(simulator)
        // Use the real model when the Mac supports it, and only fall back to the offline demo if it doesn't.
        let demoService: (any AIService)? = MockAIService()
        #else
        let demoService: (any AIService)? = nil
        #endif
        let viewModel = PolishViewModel(
            originalText: text,
            service: AppleIntelligenceAIService(),
            demoService: demoService
        )
        let root = PolishView(
            viewModel: viewModel,
            onReplace: { [weak self] result in self?.finish(with: result) },
            onClose: { [weak self] in self?.close() }
        )

        let host = UIHostingController(rootView: root)
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        host.didMove(toParent: self)
    }

    /// Hands the polished text back to the app it came from. Only some apps swap it in for the selection
    /// (Safari doesn't), so it is also copied to the clipboard as a fallback.
    private func finish(with text: String) {
        UIPasteboard.general.string = text

        let item = NSExtensionItem()
        item.attachments = [
            NSItemProvider(item: text as NSString, typeIdentifier: UTType.plainText.identifier)
        ]
        extensionContext?.completeRequest(returningItems: [item])
    }

    private func close() {
        extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
    }

    // MARK: - Reading the selection

    private static func extractText(from context: NSExtensionContext?) async -> String {
        guard let items = context?.inputItems as? [NSExtensionItem] else { return "" }

        for item in items {
            for provider in item.attachments ?? [] {
                for type in [UTType.plainText, UTType.text]
                where provider.hasItemConformingToTypeIdentifier(type.identifier) {
                    if let text = await loadText(from: provider, typeIdentifier: type.identifier), !text.isEmpty {
                        return text
                    }
                }
            }
        }
        return ""
    }

    private static func loadText(from provider: NSItemProvider, typeIdentifier: String) async -> String? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: typeIdentifier, options: nil) { item, _ in
                if let string = item as? String {
                    continuation.resume(returning: string.trimmingCharacters(in: .whitespacesAndNewlines))
                } else if let attributed = item as? NSAttributedString {
                    continuation.resume(returning: attributed.string.trimmingCharacters(in: .whitespacesAndNewlines))
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}
