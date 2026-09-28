#if os(iOS)
import UIKit
import SwiftUI

/// Filing a screenshot used to be: open the app, open Assist, tap plus, find
/// the photo, send. This is the same thing in one gesture, and it finishes
/// inside the share sheet - he never leaves whatever he was looking at.
@objc(ShareViewController)
final class ShareViewController: UIViewController {

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        // Read on the main actor throughout: NSExtensionItem is not Sendable,
        // so handing it to a detached task is a data race Swift 6 will not
        // allow - and there is nothing slow here to get off the main thread for.
        Task {
            let items = (self.extensionContext?.inputItems as? [NSExtensionItem]) ?? []
            let (files, note, batch) = await SharedItems.read(items)
            self.show(files, note: note, batch: batch)
        }
    }

    @MainActor
    private func show(_ files: [AssistAttachment], note: String, batch: ShareInput.Batch) {
        let host = UIHostingController(
            rootView: ShareRoot(files: files, note: note, batch: batch) { [weak self] in
                self?.extensionContext?.completeRequest(returningItems: nil)
            })
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }
}
#endif
