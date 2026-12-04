import ScreenCaptureKit
import Foundation
import CoreVideo
import CoreImage

// Keep preview rendering off the encoder's delivery queue. At most one surface
// is retained for preview and a busy renderer simply skips the next sample.
final class MonitorFrames {
    private let gate = DispatchSemaphore(value: 1)
    private let queue = DispatchQueue(label: "simview.monitor", qos: .utility)
    private let context = CIContext(options: [.cacheIntermediates: false])
    private var nextFrame = 0.0
    private let display: (CGImage) -> Void

    init(display: @escaping (CGImage) -> Void) { self.display = display }

    func offer(_ surface: CVPixelBuffer) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now >= nextFrame, gate.wait(timeout: .now()) == .success else { return }
        nextFrame = now + 0.125
        queue.async { [self] in
            defer { gate.signal() }
            let image = CIImage(cvPixelBuffer: surface)
            let scale = min(1, 960 / image.extent.width)
            let preview = image.transformed(by: .init(scaleX: scale, y: scale))
            if let frame = context.createCGImage(preview, from: preview.extent) { display(frame) }
        }
    }
}

final class WindowCapture: NSObject, SCStreamDelegate, SCStreamOutput {
    private let codec: Encoder
    private let onEnd: (String) -> Void
    private let monitor: MonitorFrames
    init(_ codec: Encoder, monitor: MonitorFrames, stopped: @escaping (String) -> Void) {
        self.codec = codec; self.monitor = monitor; onEnd = stopped
    }
    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, CMSampleBufferDataIsReady(sample), let surface = sample.imageBuffer,
              let states = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo:Any]],
              states.first?[.status] as? Int == SCFrameStatus.complete.rawValue else { return }
        codec.submit(surface, pts: CMSampleBufferGetPresentationTimeStamp(sample))
        monitor.offer(surface)
    }
    func stream(_ stream: SCStream, didStopWithError error: Error) { onEnd(error.localizedDescription) }
}

// Moving two-dimensional luminance ramp and chroma bars, generated in native NV12.
func pattern(_ tick: Int) throws -> CVPixelBuffer {
    let w = 1920, h = 1080
    var pixel: CVPixelBuffer?
    let attrs = [kCVPixelBufferIOSurfacePropertiesKey: [:] as NSDictionary] as CFDictionary
    guard CVPixelBufferCreate(nil,w,h,kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,attrs,&pixel) == 0, let pixel,
          CVPixelBufferLockBaseAddress(pixel, []) == 0 else {
        throw Phrase("Falló el patrón de vídeo.", "Video pattern generation failed.")
    }
    defer { CVPixelBufferUnlockBaseAddress(pixel, []) }
    let y = CVPixelBufferGetBaseAddressOfPlane(pixel,0)!, uv = CVPixelBufferGetBaseAddressOfPlane(pixel,1)!
    let ys = CVPixelBufferGetBytesPerRowOfPlane(pixel,0), cs = CVPixelBufferGetBytesPerRowOfPlane(pixel,1)
    let ramp = (0..<w*2).map { UInt8(35 + (($0/9+tick)%180)) }
    ramp.withUnsafeBytes { r in
        for row in 0..<h { memcpy(y.advanced(by: row*ys), r.baseAddress!.advanced(by: row/2), w) }
    }
    for x in stride(from: 0,to: w,by: 2) {
        uv.storeBytes(of: UInt8(74 + (x/240)*15), toByteOffset: x, as: UInt8.self)
        uv.storeBytes(of: UInt8(180 - (x/240)*12), toByteOffset: x+1, as: UInt8.self)
    }
    for row in 1..<h/2 { memcpy(uv.advanced(by: row*cs),uv,w) }
    return pixel
}
