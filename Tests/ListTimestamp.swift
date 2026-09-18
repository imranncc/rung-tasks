import Foundation
import Testing
@testable import RungCore

@Test func bothSurfacesStampEdits() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    for path in ["App/Views/TaskListView.swift", "Shared/Widget/WidgetSurface.swift"] {
        let body = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
        let toggle = try #require(body.range(of: "func toggle("))
        let save = try #require(body[toggle.upperBound...].range(of: "context.save()"))
        #expect(body[toggle.upperBound..<save.lowerBound].contains("task.modifiedAt = .now"))
    }
}
