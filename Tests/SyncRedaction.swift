import Foundation
import Testing
@testable import RungCore

import CloudKit

@Test func groupedCloudFailures() {
    let one = NSError(domain: CKErrorDomain, code: 12,
                      userInfo: [NSLocalizedDescriptionKey: "Private sample"])
    let two = NSError(domain: "wrapper", code: 3, userInfo: [NSUnderlyingErrorKey: one])
    let batch = NSError(domain: CKErrorDomain, code: 2,
                        userInfo: [CKPartialErrorsByItemIDKey: ["first": one, "second": two]])
    #expect(CloudSync.describe(batch) == "CloudKit 12 × 2")
}
