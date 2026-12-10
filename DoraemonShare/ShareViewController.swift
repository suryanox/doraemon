import DoraemonDomain
import DoraemonPersistence
import SwiftUI
import UIKit
import UniformTypeIdentifiers

@objc(ShareViewController)
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        extractAndOpen()
    }

    private func extractAndOpen() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let payload = await Self.extractPayload(from: extensionContext)
            if let payload {
                SettingsAndHandoffStore().savePendingHandoff(payload)
                if let url = QuickActionURLCodec.url(for: .ask(initialText: nil)) {
                    _ = self.openHostURL(url)
                }
            }
            self.extensionContext?.completeRequest(returningItems: nil)
        }
    }

    @discardableResult
    private func openHostURL(_ url: URL) -> Bool {
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                application.open(url, options: [:], completionHandler: nil)
                return true
            }
            responder = current.next
        }
        return false
    }

    private static func extractPayload(from context: NSExtensionContext?) async -> SharedHandoffPayload? {
        guard let items = context?.inputItems as? [NSExtensionItem] else {
            return nil
        }

        var foundURL: URL?
        var foundText: String?

        for item in items {
            guard let providers = item.attachments else { continue }
            for provider in providers {
                if foundURL == nil, provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                    foundURL = try? await loadURL(from: provider)
                }
                if foundText == nil, provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    foundText = try? await loadString(from: provider)
                }
            }
        }

        if foundURL == nil && (foundText?.isEmpty ?? true) {
            return nil
        }
        return SharedHandoffPayload(text: foundText, url: foundURL)
    }

    private static func loadURL(from provider: NSItemProvider) async throws -> URL? {
        try await withCheckedThrowingContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { item, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let url = item as? URL {
                    continuation.resume(returning: url)
                } else if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private static func loadString(from provider: NSItemProvider) async throws -> String? {
        try await withCheckedThrowingContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: item as? String)
                }
            }
        }
    }
}
