import SwiftUI
import MetalKit
import Combine

@main
struct VRApp: App {
    var body: some Scene {
        WindowGroup { RootView().ignoresSafeArea().statusBarHidden() }
    }
}

final class Pipeline: ObservableObject {
    let renderer = Renderer()
    let decoder = Decoder()
    let receiver = Receiver()
    let pose = PoseSender(host: Settings.shared.pcIP)
    private var bag = Set<AnyCancellable>()

    init() {
        decoder.onFrame = { [renderer] pb in renderer.submit(pb) }
        receiver.onSample = { [decoder] sb in decoder.decode(sb) }
        _ = Debug.shared
        receiver.start()
        pose.start()

        Settings.shared.$pcIP
            .dropFirst()
            .removeDuplicates()
            .debounce(for: .seconds(0.7), scheduler: DispatchQueue.main)
            .sink { [pose] ip in pose.setHost(ip) }
            .store(in: &bag)
    }
}

struct RootView: View {
    @StateObject private var p = Pipeline()
    @ObservedObject private var s = Settings.shared
    @State private var showSettings = false
    @State private var bim = false

    var body: some View {
        ZStack {
            MetalView(renderer: p.renderer).ignoresSafeArea()

            if bim {
                HStack(spacing: 0) {
                    ForEach(0..<2, id: \.self) { _ in
                        Text("BIM BIM\nBAM BAM")
                            .font(.system(size: 34, weight: .black, design: .rounded))
                            .multilineTextAlignment(.center)
                            .foregroundColor(.white)
                            .shadow(color: .pink, radius: 8)
                            .frame(maxWidth: .infinity)
                    }
                }
                .transition(.scale)
                .allowsHitTesting(false)
            }

            VStack {
                HStack {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundColor(.white)
                            .padding(10)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .opacity(0.35)
                    Spacer()
                }
                Spacer()
            }
            .padding(8)
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { showSettings = true }
        .sheet(isPresented: $showSettings) {
            SettingsView(s: s, onBim: bimbimbambam)
        }
    }

    private func bimbimbambam() {
        s.partyUntil = Date().addingTimeInterval(3)
        withAnimation(.spring()) { bim = true }

        let light = UIImpactFeedbackGenerator(style: .light)
        let heavy = UIImpactFeedbackGenerator(style: .heavy)
        light.prepare(); heavy.prepare()
        let beats: [(Double, UIImpactFeedbackGenerator)] = [
            (0.0, light), (0.25, light), (0.5, heavy), (0.75, heavy),
            (1.25, light), (1.5, light), (1.75, heavy), (2.0, heavy)
        ]
        for (t, g) in beats {
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { g.impactOccurred() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            withAnimation { bim = false }
        }
    }
}

struct MetalView: UIViewRepresentable {
    let renderer: Renderer

    func makeUIView(context: Context) -> MTKView {
        UIApplication.shared.isIdleTimerDisabled = true
        let v = MTKView(frame: .zero, device: renderer.device)
        v.colorPixelFormat = .bgra8Unorm
        v.preferredFramesPerSecond = 120
        v.delegate = renderer
        return v
    }
    func updateUIView(_ uiView: MTKView, context: Context) {}
}
