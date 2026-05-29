import Foundation

/// État instantané partagé entre le cœur Swift et l'UI web.
/// Le Mac n'expose qu'une mesure : la force du signal WiFi (RSSI). On en déduit
/// uniquement un MOUVEMENT / une PRÉSENCE proche — pas de position ni de murs.
struct RadarState: Codable {
    var presence: Bool = false
    var activity: Int = 0            // 0..100 (intensité du mouvement détecté)
    var rssi: Int = 0                // dBm du lien connecté
    var noise: Int = 0               // dBm
    var baselineRssi: Double = 0
    var baselineReady: Bool = false  // calibration terminée ?
    var sniffedDevices: Int = 0      // (optionnel, mode --monitor)
    var monitorMode: Bool = false
    var updatedAt: String = ""       // ISO8601

    func jsonData() -> Data {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? enc.encode(self)) ?? Data("{}".utf8)
    }
}

/// Conteneur thread-safe pour l'état partagé.
final class SharedState: @unchecked Sendable {
    private let lock = NSLock()
    private var state = RadarState()

    func update(_ mutate: (inout RadarState) -> Void) {
        lock.lock()
        mutate(&state)
        state.updatedAt = ISO8601DateFormatter().string(from: Date())
        lock.unlock()
    }

    func snapshot() -> RadarState {
        lock.lock(); defer { lock.unlock() }
        return state
    }
}
