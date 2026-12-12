import Foundation
import Network

final class Debug {
    static let shared = Debug()
    private var conn: NWConnection?
    private var host = ""
    private let lock = NSLock()
    private var counts: [String: Int] = [:]
    private var last = ""
    private let timer = DispatchSource.makeTimerSource(queue: .global())

    private init() {
        timer.schedule(deadline: .now() + 1, repeating: 1)
        timer.setEventHandler { [weak self] in self?.flush() }
        timer.resume()
    }

    func inc(_ k: String) { lock.lock(); counts[k, default: 0] += 1; lock.unlock() }
    func note(_ s: String) { lock.lock(); last = s; lock.unlock() }

    private func flush() {
        let h = Settings.shared.pcIP
        if conn == nil || h != host {
            conn?.cancel()
            conn = NWConnection(host: NWEndpoint.Host(h), port: 5002, using: .udp)
            conn?.start(queue: .global())
            host = h
        }
        lock.lock()
        let line = counts.sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }.joined(separator: " ") + " | " + last
        lock.unlock()
        conn?.send(content: line.data(using: .utf8), completion: .idempotent)
    }
}
