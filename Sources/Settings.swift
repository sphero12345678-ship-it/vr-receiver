import Foundation
import Combine

final class Settings: ObservableObject {
    static let shared = Settings()

    @Published var k1: Double {
        didSet { UserDefaults.standard.set(k1, forKey: "k1") }
    }
    @Published var k2: Double {
        didSet { UserDefaults.standard.set(k2, forKey: "k2") }
    }
    @Published var shift: Double {
        didSet { UserDefaults.standard.set(shift, forKey: "shift") }
    }
    @Published var zoom: Double {
        didSet { UserDefaults.standard.set(zoom, forKey: "zoom") }
    }
    @Published var sideBySide: Bool {
        didSet { UserDefaults.standard.set(sideBySide, forKey: "sideBySide") }
    }
    @Published var pcIP: String {
        didSet { UserDefaults.standard.set(pcIP, forKey: "pcIP") }
    }
    @Published var partyUntil: Date = .distantPast

    private init() {
        let defaults = UserDefaults.standard
        k1 = defaults.object(forKey: "k1") as? Double ?? 0
        k2 = defaults.object(forKey: "k2") as? Double ?? 0
        shift = defaults.object(forKey: "shift") as? Double ?? 0
        zoom = defaults.object(forKey: "zoom") as? Double ?? 1
        sideBySide = defaults.object(forKey: "sideBySide") as? Bool ?? false
        pcIP = defaults.string(forKey: "pcIP") ?? ""
    }

    func reset() {
        k1 = 0
        k2 = 0
        shift = 0
        zoom = 1
    }
}
