import Foundation
import CoreWLAN

/// Échantillonne en continu le lien WiFi connecté via CoreWLAN
/// et alimente le MotionDetector + l'état partagé.
final class RSSISampler {
    private let shared: SharedState
    private let detector: MotionDetector
    private let intervalUs: useconds_t
    private var running = true

    init(shared: SharedState, detector: MotionDetector, intervalMs: Int = 100) {
        self.shared = shared
        self.detector = detector
        self.intervalUs = useconds_t(intervalMs * 1000)
    }

    func stop() { running = false }

    func run() {
        guard let iface = CWWiFiClient.shared().interface() else {
            FileHandle.standardError.write(Data("Aucune interface WiFi (en0) trouvée.\n".utf8))
            return
        }
        while running {
            let rssi = iface.rssiValue()
            let noise = iface.noiseMeasurement()
            // rssi == 0 => valeur indisponible (WiFi coupé, p.ex. mode moniteur) : on saute.
            if rssi != 0 {
                let r = detector.add(rssi: rssi)
                shared.update { s in
                    s.rssi = rssi
                    s.noise = noise
                    s.presence = r.presence
                    s.activity = r.activity
                    s.baselineRssi = (r.baselineRssi * 10).rounded() / 10
                    s.baselineReady = r.calibrated
                }
            }
            usleep(intervalUs)
        }
    }
}
