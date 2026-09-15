import SwiftUI
#if canImport(PDFKit)
import PDFKit
#endif

/// Opening what you handed over. A chip you cannot tap is a dead end: you can
/// see that a screenshot went in but not check that it was the right one.
struct AttachmentPreview: View {
    let attachment: AssistAttachment
    let done: () -> Void

    private var bytes: Data? { AttachmentStore.bytes(for: attachment) }

    var body: some View {
        NavigationStack {
            Group {
                if let bytes, attachment.isPDF {
                    PDFPreview(data: bytes)
                } else if let bytes, let image = platformImage(bytes) {
                    ZoomableImage(image: image)
                } else {
                    missing
                }
            }
            .navigationTitle(attachment.name)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done", action: done)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 620, idealWidth: 820, minHeight: 520, idealHeight: 760)
        #endif
    }

    private var missing: some View {
        ContentUnavailableView(
            "Not on this device",
            systemImage: attachment.isPDF ? "doc" : "photo",
            description: Text("The chat kept the name, but the file itself stays on "
                              + "the device it was sent from."))
    }

    private func platformImage(_ data: Data) -> Image? {
        #if os(iOS)
        UIImage(data: data).map(Image.init(uiImage:))
        #else
        NSImage(data: data).map(Image.init(nsImage:))
        #endif
    }
}

/// Pinch and drag, because the point of opening a screenshot of a schedule is
/// to read the small print.
private struct ZoomableImage: View {
    let image: Image
    @State private var scale: CGFloat = 1
    @State private var settled: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var settledOffset: CGSize = .zero

    var body: some View {
        image
            .resizable()
            .scaledToFit()
            .scaleEffect(scale)
            .offset(offset)
            .gesture(
                MagnifyGesture()
                    .onChanged { scale = max(1, settled * $0.magnification) }
                    .onEnded { _ in
                        settled = scale
                        if scale <= 1 { reset() }
                    })
            .simultaneousGesture(
                DragGesture()
                    .onChanged { g in
                        guard scale > 1 else { return }
                        offset = CGSize(width: settledOffset.width + g.translation.width,
                                        height: settledOffset.height + g.translation.height)
                    }
                    .onEnded { _ in settledOffset = offset })
            .onTapGesture(count: 2) {
                if scale > 1 { reset() } else { scale = 2.5; settled = 2.5 }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black.opacity(0.03))
            .clipped()
    }

    private func reset() {
        scale = 1; settled = 1
        offset = .zero; settledOffset = .zero
    }
}

#if canImport(PDFKit)
private struct PDFPreview: View {
    let data: Data
    var body: some View { PDFKitView(data: data) }
}

#if os(iOS)
private struct PDFKitView: UIViewRepresentable {
    let data: Data
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = PDFDocument(data: data)
        return view
    }
    func updateUIView(_ view: PDFView, context: Context) {}
}
#else
private struct PDFKitView: NSViewRepresentable {
    let data: Data
    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = PDFDocument(data: data)
        return view
    }
    func updateNSView(_ view: PDFView, context: Context) {}
}
#endif
#else
private struct PDFPreview: View {
    let data: Data
    var body: some View {
        ContentUnavailableView("Can't show PDFs here", systemImage: "doc")
    }
}
#endif
