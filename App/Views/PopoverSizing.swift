import SwiftUI

/// macOS shows these as true popovers, sized to a fixed width and hugging their
/// content. iOS has no popovers on iPhone - it promotes them to full-screen
/// sheets, where that same fixed frame leaves the content floating in the middle
/// of a black void with the list clipped. So size them per platform: a real
/// popover on the Mac, a properly detented top-aligned sheet on the phone.
extension View {
    func popoverSized(width: CGFloat, detents: Set<PresentationDetent>) -> some View {
        #if os(macOS)
        return self.frame(width: width)
        #else
        return self
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .presentationDetents(detents)
            .presentationDragIndicator(.visible)
            .presentationBackground(.regularMaterial)
        #endif
    }

    /// Clamp a scroll region on the Mac, where the popover has no detents to
    /// bound it. On iOS the sheet's own height does that job, and a clamp here
    /// is what cuts the list off mid-row.
    func scrollCapOnMac(_ height: CGFloat) -> some View {
        #if os(macOS)
        return self.frame(maxHeight: height)
        #else
        return self
        #endif
    }
}
