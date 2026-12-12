import Foundation
import VideoToolbox
import CoreMedia

final class Decoder {
    private var session: VTDecompressionSession?
    var onFrame: ((CVPixelBuffer) -> Void)?

    private func makeSession(_ fmt: CMVideoFormatDescription) {
        if let s = session { VTDecompressionSessionInvalidate(s) }
        let attrs: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            kCVPixelBufferMetalCompatibilityKey: true
        ]
        var s: VTDecompressionSession?
        let st = VTDecompressionSessionCreate(
            allocator: nil, formatDescription: fmt, decoderSpecification: nil,
            imageBufferAttributes: attrs as CFDictionary,
            outputCallback: nil, decompressionSessionOut: &s)
        guard st == noErr, let s else { Debug.shared.note("VTcreate=\(st)"); return }
        VTSessionSetProperty(s, key: kVTDecompressionPropertyKey_RealTime, value: kCFBooleanTrue)
        session = s
    }

    func decode(_ sb: CMSampleBuffer) {
        guard let fmt = CMSampleBufferGetFormatDescription(sb) else { return }
        if session == nil || !VTDecompressionSessionCanAcceptFormatDescription(session!, formatDescription: fmt) {
            makeSession(fmt)
        }
        guard let session else { return }
        VTDecompressionSessionDecodeFrame(
            session, sampleBuffer: sb,
            flags: [._EnableAsynchronousDecompression],
            infoFlagsOut: nil
        ) { [weak self] status, _, image, _, _ in
            if status == noErr, let image { Debug.shared.inc("dec"); self?.onFrame?(image) } else { Debug.shared.note("dec=\(status)") }
        }
    }
}
