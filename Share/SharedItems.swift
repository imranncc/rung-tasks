#if os(iOS)
import Foundation
import UIKit
import UniformTypeIdentifiers

/// Turns whatever the share sheet hands over into the attachments the assistant
/// already understands.
@MainActor
enum SharedItems {

    /// An extension runs on a fraction of the app's memory, and a modern phone
    /// screenshot is far more pixels than the model needs to read a date off a
    /// poster. Shrink before anything else touches it.
    static let longestSide: CGFloat = 1600

    /// - Returns: the files he shared, plus any text that came with them, which
    ///   becomes the opening message.
    static func read(_ items: [NSExtensionItem]) async -> (files: [AssistAttachment], note: String, batch: ShareInput.Batch) {
        var files: [AssistAttachment] = []
        var notes: [String] = []
        var offered = 0

        for item in items {
            for provider in item.attachments ?? [] {
                offered += 1
                if let file = await attachment(from: provider) {
                    files.append(file)
                } else if let text = await text(from: provider),
                          !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    notes.append(text)
                }
            }
        }
        return (files, notes.joined(separator: "\n"),
                ShareInput.batch(offered: offered, readable: files.count + notes.count))
    }

    private static func attachment(from provider: NSItemProvider) async -> AssistAttachment? {
        for type in [UTType.pdf, .png, .jpeg, .image, .fileURL] {
            guard provider.hasItemConformingToTypeIdentifier(type.identifier) else { continue }
            guard let (raw, name) = await load(provider, type) else { continue }
            let bytes = type.conforms(to: .image) ? shrink(raw) : raw
            if let made = AssistAttachment.make(data: bytes, name: name) { return made }
        }
        return nil
    }

    private static func text(from provider: NSItemProvider) async -> String? {
        for type in [UTType.plainText, .url] {
            guard provider.hasItemConformingToTypeIdentifier(type.identifier) else { continue }
            if let value = await loadString(provider, type), !value.isEmpty { return value }
        }
        return nil
    }

    private static func load(_ provider: NSItemProvider, _ type: UTType) async -> (Data, String)? {
        await withCheckedContinuation { continuation in
            // Hoisted out of the closure so it captures only Sendable values.
            let fallback = provider.suggestedName ?? "Shared"
            provider.loadItem(forTypeIdentifier: type.identifier) { value, _ in
                switch value {
                case let url as URL:
                    let name = url.deletingPathExtension().lastPathComponent
                    if url.isFileURL, let data = try? Data(contentsOf: url) {
                        continuation.resume(returning: (data, name.isEmpty ? fallback : name))
                    } else {
                        continuation.resume(returning: nil)
                    }
                case let data as Data:
                    continuation.resume(returning: (data, fallback))
                case let image as UIImage:
                    if let data = image.pngData() {
                        continuation.resume(returning: (data, fallback))
                    } else {
                        continuation.resume(returning: nil)
                    }
                default:
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private static func loadString(_ provider: NSItemProvider, _ type: UTType) async -> String? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: type.identifier) { value, _ in
                switch value {
                case let string as String: continuation.resume(returning: string)
                case let url as URL: continuation.resume(returning: ShareInput.webLink(url))
                default: continuation.resume(returning: nil)
                }
            }
        }
    }

    /// Kept as a separate step so it is obvious this is about the extension's
    /// memory ceiling, not about picture quality.
    static func shrink(_ data: Data) -> Data {
        guard let image = UIImage(data: data) else { return data }
        let side = max(image.size.width, image.size.height)
        guard side > longestSide else { return data }
        let ratio = longestSide / side
        let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let smaller = UIGraphicsImageRenderer(size: size).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return smaller.jpegData(compressionQuality: 0.8) ?? data
    }
}
#endif
