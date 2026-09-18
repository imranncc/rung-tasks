import Foundation
import Testing
@testable import RungCore

@Test func verifyCompletionFieldPair() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    let bytes = try Data(contentsOf: root.appendingPathComponent("examples/schema.json"))
    let fixture = try JSONDecoder().decode([String:[String:String]].self, from: bytes)
    func defects(_ fields: [String:String]) -> [String] {
        let required = ["CD_isCompleted":"BOOLEAN", "CD_completedAt":"DATE/TIME"]
        return required.keys.filter { fields[$0] != required[$0] }.sorted()
    }
    for environment in ["Development", "Production"] {
        var fields = try #require(fixture[environment])
        #expect(defects(fields).isEmpty)
        fields["CD_completedAt"] = nil
        #expect(defects(fields) == ["CD_completedAt"])
        fields["CD_completedAt"] = "STRING"
        #expect(defects(fields) == ["CD_completedAt"])
    }
}
