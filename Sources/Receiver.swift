import Foundation
import Network
import CoreMedia

final class Receiver {
    var onSample: ((CMSampleBuffer) -> Void)?

    private var listener: NWListener?
    private let q = DispatchQueue(label: "net")
    private var buffer = Data()
    private var sps: [UInt8]?, pps: [UInt8]?
    private var fmt: CMVideoFormatDescription?

    func start() {
        listener = try? NWListener(using: .udp, on: 5000)
        listener?.newConnectionHandler = { [weak self] c in
            guard let self else { return }
            c.start(queue: self.q)
            self.receive(c)
        }
        listener?.start(queue: q)
    }

    private func receive(_ c: NWConnection) {
        c.receiveMessage { [weak self] data, _, _, err in
            if let d = data { Debug.shared.inc("pkts"); self?.feed(d) }
            if err == nil { self?.receive(c) }
        }
    }

    // Separa unidades NAL buscando 00 00 01
    private func feed(_ data: Data) {
        buffer.append(data)
        let b = [UInt8](buffer)
        var starts = [Int](); var i = 0
        while i + 2 < b.count {
            if b[i] == 0 && b[i+1] == 0 && b[i+2] == 1 { starts.append(i); i += 3 } else { i += 1 }
        }
        guard starts.count >= 2 else { return }
        for k in 0..<(starts.count - 1) {
            var end = starts[k+1]
            if b[end-1] == 0 { end -= 1 }
            handle(Array(b[(starts[k]+3)..<end]))
        }
        buffer = Data(b[starts.last!...])
    }

    private func handle(_ nal: [UInt8]) {
        guard let first = nal.first else { return }
        Debug.shared.inc("nal\(first & 0x1F)")
        switch first & 0x1F {
        case 7: sps = nal; makeFormat()
        case 8: pps = nal; makeFormat()
        case 1, 5: display(nal)
        default: break
        }
    }

    private func makeFormat() {
        guard let sps, let pps else { return }
        sps.withUnsafeBufferPointer { s in
            pps.withUnsafeBufferPointer { p in
                let ptrs = [s.baseAddress!, p.baseAddress!]
                let sizes = [sps.count, pps.count]
                var out: CMVideoFormatDescription?
                CMVideoFormatDescriptionCreateFromH264ParameterSets(
                    allocator: nil, parameterSetCount: 2,
                    parameterSetPointers: ptrs, parameterSetSizes: sizes,
                    nalUnitHeaderLength: 4, formatDescriptionOut: &out)
                fmt = out; Debug.shared.inc(out == nil ? "fmtFAIL" : "fmt")
            }
        }
    }

    // Annex B -> AVCC (4 bytes de largo)
    private func display(_ nal: [UInt8]) {
        guard let fmt else { return }
        var avcc = Data()
        var len = UInt32(nal.count).bigEndian
        avcc.append(Data(bytes: &len, count: 4))
        avcc.append(contentsOf: nal)

        var block: CMBlockBuffer?
        CMBlockBufferCreateWithMemoryBlock(
            allocator: nil, memoryBlock: nil, blockLength: avcc.count,
            blockAllocator: nil, customBlockSource: nil, offsetToData: 0,
            dataLength: avcc.count, flags: 0, blockBufferOut: &block)
        guard let block else { return }
        avcc.withUnsafeBytes {
            _ = CMBlockBufferReplaceDataBytes(
                with: $0.baseAddress!, blockBuffer: block,
                offsetIntoDestination: 0, dataLength: avcc.count)
        }

        var sb: CMSampleBuffer?
        CMSampleBufferCreateReady(
            allocator: nil, dataBuffer: block, formatDescription: fmt,
            sampleCount: 1, sampleTimingEntryCount: 0, sampleTimingArray: nil,
            sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sb)
        guard let sb else { return }
        Debug.shared.inc("sb"); onSample?(sb)
    }
}
