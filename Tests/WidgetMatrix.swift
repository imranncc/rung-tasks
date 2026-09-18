import Foundation
import Testing
@testable import RungCore

import WidgetKit

@Test func allNineWidgetSizes() {
    let families: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge]
    let matrix: [(WidgetTextSize, [Int])] = [(.small, [3,4,11]), (.medium, [3,4,10]), (.large, [2,3,8])]
    for (size, expected) in matrix {
        #expect(families.map { WidgetLayout.rows(for: $0, size: size) } == expected)
    }
}
