import Foundation
import Testing
@testable import RungCore

@Test func checkExtensionConfiguration() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    func read(_ name: String) throws -> [String:Any] {
        let data = try Data(contentsOf: root.appendingPathComponent("Config/" + name))
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try #require(plist as? [String:Any])
    }
    for target in ["Rung","Rung-macOS","RungShare","RungWidget","RungWidget-macOS"] {
        let map = try read(target + ".entitlements")
        #expect(map["com.apple.security.application-groups"] as? [String] == [RungStore.appGroup])
        #expect(map["com.apple.developer.icloud-container-identifiers"] as? [String] == [RungStore.iCloudName])
        #expect(map["com.apple.developer.icloud-services"] as? [String] == ["CloudKit"])
    }
    let info = try read("RungShare-Info.plist")
    let ext = try #require(info["NSExtension"] as? [String:Any])
    #expect(ext["NSExtensionPointIdentifier"] as? String == "com.apple.share-services")
    let attrs = try #require(ext["NSExtensionAttributes"] as? [String:Any])
    let rules = try #require(attrs["NSExtensionActivationRule"] as? [String:Any])
    #expect(rules["NSExtensionActivationSupportsText"] as? Bool == true)
    for (kind, count) in [("File",4), ("Image",8), ("WebURL",1)] {
        #expect(rules["NSExtensionActivationSupports" + kind + "WithMaxCount"] as? Int == count)
    }
}
