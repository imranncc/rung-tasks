import Testing
import Foundation
@testable import RungCore

@Test func triggerRoundTripsRFC5545() {
    #expect(Trigger(rfc5545: "TRIGGER:-PT2880M")?.minutesBefore == 2880)
    #expect(Trigger(rfc5545: "TRIGGER:PT0S")?.minutesBefore == 0)
    #expect(Trigger(rfc5545: "-P1DT12H")?.minutesBefore == 2160)
    #expect(Trigger(rfc5545: "-PT1H30M")?.minutesBefore == 90)
    #expect(Trigger(minutesBefore: 1080).rfc5545 == "TRIGGER:-PT1080M")
    #expect(Trigger(minutesBefore: 0).rfc5545 == "TRIGGER:PT0S")
}

@Test func labelsMatchTickTickWording() {
    #expect(Trigger(minutesBefore: 0).label    == "On time")
    #expect(Trigger(minutesBefore: 60).label   == "1 hour early")
    #expect(Trigger(minutesBefore: 720).label  == "12 hours early")
    #expect(Trigger(minutesBefore: 1080).label == "18 hours early")
    #expect(Trigger(minutesBefore: 1440).label == "1 day early")
    #expect(Trigger(minutesBefore: 2880).label == "2 days early")
}
