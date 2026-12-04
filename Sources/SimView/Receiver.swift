import Foundation
import Darwin
import VideoToolbox

// Video-only client for an existing Eyepiece v1 endpoint on this Mac.
final class Receiver {
    let fd: Int32
    let meter: Meter
    private let receipts = PictureReceipts()
    static let offline = Phrase("El receptor de vídeo no responde en 127.0.0.1:42420. Revisa el enlace USB del receptor en la Guía de conexión.", "The video receiver is not responding at 127.0.0.1:42420. Check the receiver’s USB link in the Setup guide.")
    static let disconnected = Phrase("Se perdió la conexión con el receptor.", "The receiver disconnected.")
    init(port: UInt16 = 42420, fps: Int, meter: Meter) throws {
        self.meter = meter
        fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw Self.offline }
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, 4)
        setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &yes, 4)
        var limit = timeval(tv_sec: 3, tv_usec: 0)
        for opt in [SO_SNDTIMEO, SO_RCVTIMEO] {
            setsockopt(fd, SOL_SOCKET, opt, &limit, socklen_t(MemoryLayout<timeval>.size))
        }
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        let rc = withUnsafePointer(to: &addr) { p in
            p.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        guard rc == 0 else { throw Self.offline }
        var stream = Data()
        stream.little(UInt16(1920)); stream.little(UInt16(1080))
        stream.append(contentsOf: [0, UInt8(fps), 0, 0])
        try packet(4, stream)
        let deadline = ProcessInfo.processInfo.systemUptime + 4
        while ProcessInfo.processInfo.systemUptime < deadline {
            let (type, data) = try receive()
            if type == 0x85, data.count == 12, data.prefix(4) == Data([1,0,0,0]) {
                var unlimited = timeval(tv_sec: 0, tv_usec: 0)
                setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &unlimited, socklen_t(MemoryLayout<timeval>.size))
                return
            }
        }
        throw Self.offline
    }
    deinit { if fd >= 0 { close(fd) } }
    func stop() { shutdown(fd, SHUT_RDWR) }
    private func read(_ length: Int) throws -> Data {
        var d = Data(count: length)
        try d.withUnsafeMutableBytes { p in
            var n = 0
            while n < length {
                let r = recv(fd, p.baseAddress!.advanced(by: n), length-n, 0)
                if r < 0 && errno == EINTR { continue }
                guard r > 0 else { throw Self.disconnected }
                n += r
            }
        }
        return d
    }
    private func receive() throws -> (UInt8, Data) {
        let h = try read(8)
        let length = Int(h.le32(4))
        guard h[0] == 69, h[1] == 80, length <= 4 << 20 else { throw Self.disconnected }
        return (h[2], try read(length))
    }
    func monitor(failure: @escaping (Phrase) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            do {
                while true {
                    let (t, p) = try receive()
                    if t == 0x84 && p.count == 40 {
                        let start = p.le64(8), end = p.le64(16)
                        guard end > 0, end >= start,
                              receipts.accept(p.le64(0), now: DispatchTime.now().uptimeNanoseconds/1000) else { continue }
                        meter.confirmed(end >= start ? Double(end-start)/1000 : nil, dropped: Int(p.le32(36)))
                    }
                }
            } catch { failure(Self.disconnected) }
        }
    }
    func frame(_ bytes: Data, pts: UInt64, key: Bool) throws {
        var data = Data()
        data.little(pts); data.little(UInt32(0)); data.append(bytes)
        receipts.sent(pts)
        try packet(1, data, flags: key ? 1 : 0)
        meter.sent(bytes.count)
    }
    private func packet(_ type: UInt8, _ body: Data, flags: UInt8 = 0) throws {
        var data = Data([69, 80, type, flags])
        data.little(UInt32(body.count)); data.append(body)
        try data.withUnsafeBytes { p in
            var n = 0
            while n < p.count {
                let r = Darwin.send(fd, p.baseAddress!.advanced(by: n), p.count-n, 0)
                if r < 0 && errno == EINTR { continue }
                guard r > 0 else { throw Self.disconnected }
                n += r
            }
        }
    }
}
private extension Data {
    func le32(_ i: Int) -> UInt32 { withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: i, as: UInt32.self)) } }
    func le64(_ i: Int) -> UInt64 { withUnsafeBytes { UInt64(littleEndian: $0.loadUnaligned(fromByteOffset: i, as: UInt64.self)) } }
}

final class LocalDecoder {
    let meter: Meter
    private var decoder: VTDecompressionSession?
    init(_ meter: Meter) { self.meter = meter }
    deinit { if let decoder { VTDecompressionSessionInvalidate(decoder) } }
    func decode(_ sample: CMSampleBuffer, bytes: Int) throws {
        let error = Phrase("El Mac no pudo decodificar la señal de prueba.", "The Mac could not decode the test signal.")
        if decoder == nil {
            guard let format = sample.formatDescription,
                  VTDecompressionSessionCreate(allocator: nil, formatDescription: format, decoderSpecification: nil,
                    imageBufferAttributes: nil, outputCallback: nil, decompressionSessionOut: &decoder) == noErr else { throw error }
        }
        guard let decoder else { throw error }
        let now = ProcessInfo.processInfo.systemUptime
        let rc = VTDecompressionSessionDecodeFrame(decoder, sampleBuffer: sample, flags: [], infoFlagsOut: nil) { [meter] status, _, image, _, _ in
            if status == noErr && image != nil { meter.confirmed((ProcessInfo.processInfo.systemUptime-now)*1000) }
        }
        guard rc == noErr else { throw error }
        meter.sent(bytes)
    }
}
