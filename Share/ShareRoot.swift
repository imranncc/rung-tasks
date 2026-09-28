#if os(iOS)
import SwiftUI
import SwiftData

/// The share sheet showing the same Assist he already knows, writing to the
/// same store. Nothing here is a second implementation of anything.
struct ShareRoot: View {
    let files: [AssistAttachment]
    let note: String
    let batch: ShareInput.Batch
    let done: () -> Void

    @State private var container: ModelContainer?
    @State private var failure: String?

    var body: some View {
        Group {
            if let container {
                AssistView(seed: files, seedText: note, onClose: done)
                    .modelContainer(container)
            } else if let failure {
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.largeTitle).foregroundStyle(.secondary)
                    Text("Rung couldn't open this share.")
                        .font(.headline)
                    Text(failure).font(.caption).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Close", action: done).buttonStyle(.borderedProminent)
                }
                .padding(30)
            } else {
                ProgressView()
            }
        }
        .task {
            // Empty input would otherwise restore the most recent conversation.
            if batch == .incomplete {
                failure = "Some items could not be read. Close and share each item separately."
                return
            }
            guard batch == .ready, ShareInput.canStart(hasAttachments: !files.isEmpty, note: note) else {
                failure = "No readable content. Try sharing text, an image or a PDF."
                return
            }
            do { container = try RungStore.container() }
            catch { failure = ShareInput.storeFailure(error) }
        }
    }
}
#endif
