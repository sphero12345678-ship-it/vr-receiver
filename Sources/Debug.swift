import Foundation
import Network

final class Debug {
    static let shared = Debug()
    private let conn = NWConnection(host: NWEndpoint.Host("192.168.1.19"),
                                    port: NWEndpoint.Port(rawValue: 5002)!,
                                    using: .udp)
    private let lock = NSLock()
    private var counts: [String: Int] = [:]
    private var last = ""
    private let timer = DispatchSource.makeTimerSource(queue: .global())

    private init() {
        conn.start(queue: .global())
        timer.schedule(deadline: .now() + 1, repeating: 1)
        timer.setEventHandler { [weak self] in self?.flush() }
        timer.resume()
    }

    func inc(_ k: String) { lock.lock(); counts[k, default: 0] += 1; lock.unlock() }
    func note(_ s: String) { lock.lock(); last = s; lock.unlock() }

    private func flush() {
        lock.lock()
        let line = counts.sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }.joined(separator: " ") + " | " + last
        lock.unlock()
        conn.send(content: line.data(using: .utf8), completion: .idempotent)
    }
}
