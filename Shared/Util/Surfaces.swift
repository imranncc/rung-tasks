import SwiftUI

/// The two surfaces a list is made of.
///
/// A card has to sit visibly on top of the page behind it, in both colour
/// schemes, and the pair has to be written once rather than at every call site
/// behind an `#if os`.
///
/// iOS ships exactly this idea as a pair of semantic colours, so it just uses
/// them. AppKit does not: three attempts at a semantic pairing were wrong in
/// three different ways - `underPageBackgroundColor` is the heavy grey behind a
/// document in Preview, so every card looked like it had a drop shadow, and
/// both `controlBackgroundColor` and `windowBackgroundColor` are white in light
/// mode, so the cards vanished into the page entirely. macOS has no "grouped
/// background", so the page is a stated tint rather than a borrowed one.
public enum Surfaces {
    #if os(iOS)
    /// What a task row is drawn on.
    public static let card = Color(.secondarySystemGroupedBackground)
    /// What the rows are drawn over.
    public static let page = Color(.systemGroupedBackground)
    #else
    public static let card = Color(nsColor: .textBackgroundColor)
    public static let page = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(white: 0.13, alpha: 1)
            : NSColor(white: 0.945, alpha: 1)
    })
    #endif
}
