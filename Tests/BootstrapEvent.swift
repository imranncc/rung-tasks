import Foundation
import Testing
@testable import RungCore

@Test func onlyFinishedImportsReleaseTheWait() {
    for inbound in [true, false] {
        for ok in [true, false] {
            for end in [Date?.some(.now), nil] {
                #expect(SyncProgress.acceptsImport(isImport: inbound, ended: end, success: ok)
                        == (inbound && ok && end != nil))
            }
        }
    }
}
