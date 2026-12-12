import SwiftUI
import MetalKit

@main
struct VRApp: App {
    var body: some Scene {
        WindowGroup { MetalView().ignoresSafeArea().statusBarHidden() }
    }
}

final class Pipeline {
    let renderer = Renderer()
    let decoder = Decoder()
    let receiver = Receiver()
    let pose = PoseSender(host: "192.168.1.19")

    init() {
        decoder.onFrame = { [renderer] pb in renderer.submit(pb) }
        receiver.onSample = { [decoder] sb in decoder.decode(sb) }
        _ = Debug.shared; receiver.start()
        pose.start()
    }
}

struct MetalView: UIViewRepresentable {
    func makeCoordinator() -> Pipeline { Pipeline() }
    func makeUIView(context: Context) -> MTKView {
        UIApplication.shared.isIdleTimerDisabled = true
        let v = MTKView(frame: .zero, device: context.coordinator.renderer.device)
        v.colorPixelFormat = .bgra8Unorm
        v.preferredFramesPerSecond = 120
        v.delegate = context.coordinator.renderer
        return v
    }
    func updateUIView(_ uiView: MTKView, context: Context) {}
}
