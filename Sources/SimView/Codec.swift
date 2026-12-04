import VideoToolbox
import Foundation

extension Data {
    mutating func little<T: FixedWidthInteger>(_ n: T) {
        for i in 0..<MemoryLayout<T>.size { append(UInt8(truncatingIfNeeded: n >> (i*8))) }
    }
}
private let codecError = Phrase("Falló la codificación H.264.", "H.264 encoding failed.")
final class Encoder {
    typealias Consumer = (Data, UInt64, Bool, CMSampleBuffer) throws -> Void
    let session: VTCompressionSession
    let deliver: Consumer
    let onError: (String) -> Void
    // Keep a short bounded pipeline. Three frames gives VideoToolbox enough room
    // to sustain a 60 FPS source without allowing an unbounded latency queue.
    private let slots = DispatchSemaphore(value: 3)
    private let writer = DispatchQueue(label: "video.delivery")

    init(fps: Int, sink: @escaping Consumer, failure: @escaping (String) -> Void) throws {
        var vt: VTCompressionSession?
        let encoderSpec: [CFString: Any] = [
            kVTVideoEncoderSpecification_EnableHardwareAcceleratedVideoEncoder: true,
            kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true
        ]
        guard VTCompressionSessionCreate(allocator: nil, width: 1920, height: 1080, codecType: kCMVideoCodecType_H264,
            encoderSpecification: encoderSpec as CFDictionary, imageBufferAttributes: nil, compressedDataAllocator: nil, outputCallback: nil,
            refcon: nil, compressionSessionOut: &vt) == 0, let vt else { throw codecError }
        session = vt; deliver = sink; onError = failure
        let setup: [CFString: Any] = [kVTCompressionPropertyKey_ProfileLevel: kVTProfileLevel_H264_High_AutoLevel,
            kVTCompressionPropertyKey_MaxKeyFrameIntervalDuration: 1.0, kVTCompressionPropertyKey_RealTime: true,
            // 40 Mbit/s matches the high-quality profile used for the 1080p/100 Hz
            // goggles path. Static scenes will naturally report less on the wire.
            kVTCompressionPropertyKey_ExpectedFrameRate: fps, kVTCompressionPropertyKey_AverageBitRate: 40_000_000,
            kVTCompressionPropertyKey_AllowFrameReordering: false]
        guard VTSessionSetProperties(vt, propertyDictionary: setup as CFDictionary) == 0,
              VTCompressionSessionPrepareToEncodeFrames(vt) == 0 else { throw codecError }
    }
    deinit { VTCompressionSessionInvalidate(session) }
    func submit(_ image: CVPixelBuffer, pts: CMTime) {
        guard slots.wait(timeout: .now()) == .success else { return }
        let rc = VTCompressionSessionEncodeFrame(session, imageBuffer: image, presentationTimeStamp: pts, duration: .invalid,
            frameProperties: nil, infoFlagsOut: nil) { [self] status, _, sample in
            writer.async { [self] in
                defer { slots.signal() }
                if status != 0 { onError("encode"); return }
                guard let sample else { return }
                do {
                    let (au, sync) = try Self.accessUnit(sample)
                    let timestamp = DispatchTime.now().uptimeNanoseconds/1000
                    try deliver(au, timestamp, sync, sample)
                } catch { onError("output") }
            }
        }
        if rc != 0 { slots.signal(); onError("submit") }
    }
    private static func accessUnit(_ sample: CMSampleBuffer) throws -> (Data,Bool) {
        guard let format = sample.formatDescription, let block = sample.dataBuffer else { throw codecError }
        let sync = !(sample.attachmentsNotSync)
        var output = Data([0,0,1,9,0xf0]), number = 0, prefix: Int32 = 0
        guard CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, parameterSetIndex: 0, parameterSetPointerOut: nil,
            parameterSetSizeOut: nil, parameterSetCountOut: &number, nalUnitHeaderLengthOut: &prefix) == 0,
              (1...4).contains(prefix) else { throw codecError }
        if sync {
            for idx in 0..<number {
                var size = 0, p: UnsafePointer<UInt8>?
                guard CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, parameterSetIndex: idx, parameterSetPointerOut: &p,
                    parameterSetSizeOut: &size, parameterSetCountOut: nil, nalUnitHeaderLengthOut: nil) == 0, let p else { throw codecError }
                output.append(contentsOf: [0,0,0,1]); output.append(p,count:size)
            }
        }
        let video = try block.dataBytes()
        var cursor = video.startIndex
        while cursor < video.endIndex {
            guard video.endIndex-cursor >= Int(prefix) else { throw codecError }
            let size = video[cursor..<cursor+Int(prefix)].reduce(0) { ($0 << 8) | Int($1) }
            cursor += Int(prefix)
            guard size > 0, size <= video.endIndex-cursor else { throw codecError }
            output.append(contentsOf: [0,0,1]); output.append(video[cursor..<cursor+size]); cursor += size
        }
        return (output,sync)
    }
}
private extension CMSampleBuffer {
    var attachmentsNotSync: Bool {
        let info = CMSampleBufferGetSampleAttachmentsArray(self, createIfNecessary: false) as? [[String:Any]]
        return info?.first?[kCMSampleAttachmentKey_NotSync as String] as? Bool ?? false
    }
}
private extension CMBlockBuffer {
    func dataBytes() throws -> Data {
        var buffer = Data(count: CMBlockBufferGetDataLength(self))
        let count = buffer.count
        guard count > 0, buffer.withUnsafeMutableBytes({ p in
            CMBlockBufferCopyDataBytes(self, atOffset: 0, dataLength: count, destination: p.baseAddress!)
        }) == noErr else { throw codecError }
        return buffer
    }
}
