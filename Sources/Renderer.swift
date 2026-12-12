import MetalKit
import CoreVideo

struct Uniforms {
    var k1: Float; var k2: Float; var sbs: Float; var aspect: Float
    var shift: Float; var zoom: Float; var party: Float; var time: Float
}

final class Renderer: NSObject, MTKViewDelegate {
    let device = MTLCreateSystemDefaultDevice()!
    private let queue: MTLCommandQueue
    private var pipeline: MTLRenderPipelineState!
    private var cache: CVMetalTextureCache!
    private let lock = NSLock()
    private var latest: CVPixelBuffer?

    override init() {
        queue = device.makeCommandQueue()!
        super.init()
        CVMetalTextureCacheCreate(nil, nil, device, nil, &cache)
        let lib = device.makeDefaultLibrary()!
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = lib.makeFunction(name: "vs")
        d.fragmentFunction = lib.makeFunction(name: "fs")
        d.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline = try! device.makeRenderPipelineState(descriptor: d)
    }

    func submit(_ pb: CVPixelBuffer) {
        lock.lock(); latest = pb; lock.unlock()
    }

    private func texture(_ pb: CVPixelBuffer, _ plane: Int, _ fmt: MTLPixelFormat) -> (CVMetalTexture, MTLTexture)? {
        var t: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(
            nil, cache, pb, nil, fmt,
            CVPixelBufferGetWidthOfPlane(pb, plane),
            CVPixelBufferGetHeightOfPlane(pb, plane), plane, &t)
        guard let t, let mt = CVMetalTextureGetTexture(t) else { return nil }
        return (t, mt)
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        Debug.shared.inc("draw")
        lock.lock(); let pb = latest; lock.unlock()
        guard let pb,
              let drawable = view.currentDrawable,
              let pass = view.currentRenderPassDescriptor,
              let (yRef, yTex) = texture(pb, 0, .r8Unorm),
              let (cRef, cTex) = texture(pb, 1, .rg8Unorm),
              let cmd = queue.makeCommandBuffer(),
              let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else { return }
        Debug.shared.inc("drawn")

        let s = Settings.shared
        let now = Date()
        let size = view.drawableSize
        var u = Uniforms(
            k1: Float(s.k1), k2: Float(s.k2),
            sbs: s.sideBySide ? 1 : 0,
            aspect: Float((size.width / 2) / size.height),
            shift: Float(s.shift), zoom: Float(s.zoom),
            party: now < s.partyUntil ? 1 : 0,
            time: Float(now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000)))

        enc.setRenderPipelineState(pipeline)
        enc.setFragmentTexture(yTex, index: 0)
        enc.setFragmentTexture(cTex, index: 1)
        enc.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()

        cmd.addCompletedHandler { _ in _ = (yRef, cRef) }
        cmd.present(drawable)
        cmd.commit()
    }
}
