import ScreenCaptureKit
import Foundation
import CoreVideo

final class WindowCapture: NSObject, SCStreamDelegate, SCStreamOutput {
    private let codec: Encoder
    private let onEnd: (String) -> Void
    init(_ codec: Encoder, stopped: @escaping (String) -> Void) { self.codec = codec; onEnd = stopped }
    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, CMSampleBufferDataIsReady(sample), let surface = sample.imageBuffer,
              let states = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo:Any]],
              states.first?[.status] as? Int == SCFrameStatus.complete.rawValue else { return }
        codec.submit(surface, pts: CMSampleBufferGetPresentationTimeStamp(sample))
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
