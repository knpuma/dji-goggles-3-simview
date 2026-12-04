import XCTest
@testable import SimView

final class TelemetryTests: XCTestCase {
    func testOnlyNewCurrentSessionReceiptsLightTheIndicator() {
        let proofs = PictureReceipts()
        XCTAssertFalse(proofs.accept(30,now:40))
        proofs.sent(30); XCTAssertTrue(proofs.accept(30,now:40))
        XCTAssertFalse(proofs.accept(30,now:50))
        proofs.sent(60); XCTAssertFalse(proofs.accept(60,now:4_000_060))
        XCTAssertFalse(PictureReceipts().accept(60,now:70))
        for i in 1...513 { proofs.sent(UInt64(i)) }
        XCTAssertFalse(proofs.accept(1,now:800))
        XCTAssertTrue(proofs.accept(513,now:800))
    }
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
