import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func attachmentName() throws {
    let id = UUID().uuidString
    for suffix in ["img","pdf"] { #expect(AttachmentStore.owns(id + "." + suffix)) }
    for name in ["photo.pdf", id + ".img.tmp", "dir/" + id + ".pdf", id + ".png"] {
        #expect(!AttachmentStore.owns(name))
    }
}
