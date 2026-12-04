import XCTest
@testable import SimView

final class TelemetryTests: XCTestCase {
    func testRealIntervalAndPayloadRate() {
        let a = Counters(sent:30,bytes:500,received:25,dropped:0)
        let b = Counters(sent:150,bytes:2_000_500,received:141,dropped:4)
        let r = Reading(b,since:a,seconds:2)
        XCTAssertEqual(r.sent,60)
        XCTAssertEqual(r.received,58)
        XCTAssertEqual(r.mbps,8)
    }
    func testSentIsNotConfirmation() {
        let m=Meter()
        m.sent(4096)
        XCTAssertEqual(m.snapshot().received,0)
        XCTAssertNil(m.snapshot().receiverMS)
        m.confirmed(3.25,dropped:2)
        XCTAssertEqual(m.snapshot().received,1)
        XCTAssertEqual(m.snapshot().receiverMS,3.25)
        XCTAssertEqual(m.snapshot().dropped,2)
    }
}
