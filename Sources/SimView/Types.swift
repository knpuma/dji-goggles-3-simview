import Foundation

struct Phrase: Error, Equatable {
    let es: String
    let en: String
    init(_ es: String, _ en: String) { self.es = es; self.en = en }
    func string(_ language: String) -> String { language == "en" ? en : es }
}

enum Mode {
    case desktop, pattern, local
}

struct Counters {
    var sent = 0, bytes = 0, received = 0, dropped = 0
    var receiverMS: Double?
    var confirmedAt: TimeInterval?
}
final class Meter: @unchecked Sendable {
    private let lock = NSLock()
    private var values = Counters()
    func sent(_ size: Int) { lock.withLock { values.sent += 1; values.bytes += size } }
    func confirmed(_ ms: Double?, dropped: Int? = nil) {
        lock.withLock {
            values.received += 1; values.receiverMS = ms
            values.confirmedAt = ProcessInfo.processInfo.systemUptime
            if let dropped { values.dropped = dropped }
        }
    }
    func snapshot() -> Counters { lock.withLock { values } }
}
// Every receiver session owns its own bounded set of outstanding video timestamps.
final class PictureReceipts {
    private let lock = NSLock()
    private var slots = Array<UInt64?>(repeating:nil,count:512), next = 0
    private var pending = Set<UInt64>()
    func sent(_ pts: UInt64) {
        lock.withLock {
            if let old = slots[next] { pending.remove(old) }
            slots[next] = pts; pending.insert(pts); next = (next+1)%slots.count
        }
    }
    func accept(_ pts: UInt64, now: UInt64) -> Bool {
        lock.withLock {
            guard pending.remove(pts) != nil, now >= pts else { return false }
            return now-pts < 4_000_000
        }
    }
}
struct Reading {
    var sent, received, mbps: Double
    static let zero = Self(sent: 0, received: 0, mbps: 0)
    init(sent: Double, received: Double, mbps: Double) {
        self.sent = sent; self.received = received; self.mbps = mbps
    }
    init(_ v: Counters, since prior: Counters, seconds: Double) {
        self.init(sent: Double(v.sent-prior.sent)/seconds,
                  received: Double(v.received-prior.received)/seconds,
                  mbps: Double(v.bytes-prior.bytes)*8/1_000_000/seconds)
    }
}
