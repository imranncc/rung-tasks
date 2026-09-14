import Foundation

/// The colours a list or a course tag can be given.
///
/// Four shades of each of six hues, in hue order, which is what makes the
/// swatch grid read as rows of a colour rather than a jumble: the picker lays
/// them out eight to a row, and seeding picks every fourth one so six new tags
/// come out visibly different rather than four shades of red.
public enum Palette {
    public static let colors: [String] = [
        "#C6412F", "#E2603F", "#F08A5D", "#8C2D20",   // brick
        "#D9730D", "#E5A22F", "#E5C62F", "#9A5A06",   // amber
        "#1B7355", "#2E9E72", "#5FBF8F", "#0E4A36",   // pine
        "#2C6FD1", "#4A90E2", "#7FB3F0", "#1A4880",   // blue
        "#7A5BD1", "#9B7BE5", "#BFA8F0", "#4E3690",   // violet
        "#B5407E", "#D467A0", "#5B6976", "#2B333B",   // magenta, slate
    ]

    /// The first colour nothing is already using.
    ///
    /// A new course should not arrive wearing the same dot as an existing one,
    /// which is the whole point of the sidebar's colour. Once every colour is
    /// spoken for it wraps rather than refusing - a repeated colour is a much
    /// smaller problem than a tag that cannot be created.
    public static func next(after taken: [String]) -> String {
        let used = Set(taken.map { $0.uppercased() })
        return colors.first { !used.contains($0.uppercased()) }
            ?? colors[taken.count % colors.count]
    }
}
