import ARKit
import Network

// Paquete de 40 bytes, little endian:
// seq(UInt32) + timestamp(Double) + px,py,pz + qx,qy,qz,qw (7 Float)
final class PoseSender: NSObject, ARSessionDelegate {
    private let session = ARSession()
    private let conn: NWConnection
    private var seq: UInt32 = 0

    init(host: String, port: UInt16 = 5001) {
        conn = NWConnection(host: NWEndpoint.Host(host),
                            port: NWEndpoint.Port(rawValue: port)!,
                            using: .udp)
        super.init()
        conn.start(queue: .global(qos: .userInteractive))
        session.delegate = self
        session.delegateQueue = .global(qos: .userInteractive)
    }

    func start() {
        session.run(ARWorldTrackingConfiguration())
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let t = frame.camera.transform
        let q = simd_quatf(t)
        let p = t.columns.3

        var d = Data()
        func put<T>(_ v: T) { var x = v; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }

        put(seq); seq &+= 1
        put(frame.timestamp)
        put(p.x); put(p.y); put(p.z)
        put(q.vector.x); put(q.vector.y); put(q.vector.z); put(q.vector.w)

        conn.send(content: d, completion: .idempotent)
    }
}
