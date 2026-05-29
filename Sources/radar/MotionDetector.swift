import Foundation

/// Détecte mouvement/présence à partir de la variabilité du RSSI.
/// Idée : une personne qui bouge perturbe les trajets radio -> la déviation
/// absolue médiane (MAD) du RSSI augmente au-dessus de la ligne de base.
final class MotionDetector {
    private let shortWindow: Int       // nb d'échantillons pour la variabilité courante
    private let calibSamples: Int      // nb d'échantillons de calibration
    private let threshold: Double      // multiplicateur sur la MAD de base
    private let holdSeconds: Double    // maintien de l'état présence

    private var recent: [Int] = []     // fenêtre courte glissante
    private var calib: [Int] = []      // échantillons de calibration
    private var baselineMAD: Double = 0
    private var baselineMean: Double = 0
    private(set) var calibrated = false

    private var lastPresenceAt: Date = .distantPast

    init(shortWindow: Int = 15, calibSamples: Int = 50, threshold: Double = 2.5, holdSeconds: Double = 3.0) {
        self.shortWindow = shortWindow
        self.calibSamples = calibSamples
        self.threshold = threshold
        self.holdSeconds = holdSeconds
    }

    struct Result {
        let presence: Bool
        let activity: Int        // 0..100
        let baselineRssi: Double
        let calibrated: Bool
    }

    func add(rssi: Int) -> Result {
        // Phase de calibration.
        if !calibrated {
            calib.append(rssi)
            if calib.count >= calibSamples {
                baselineMean = mean(calib)
                baselineMAD = max(mad(calib), 0.5) // plancher pour éviter la division par ~0
                calibrated = true
            }
            return Result(presence: false, activity: 0, baselineRssi: mean(calib), calibrated: false)
        }

        recent.append(rssi)
        if recent.count > shortWindow { recent.removeFirst(recent.count - shortWindow) }

        let currentMAD = mad(recent)
        let ratio = currentMAD / baselineMAD

        // activité : ratio 1.0 -> 0, ratio >= threshold*1.6 -> 100
        let span = max(threshold * 1.6 - 1.0, 0.1)
        let activity = Int(max(0, min(100, (ratio - 1.0) / span * 100)))

        let now = Date()
        if ratio >= threshold { lastPresenceAt = now }
        let presence = now.timeIntervalSince(lastPresenceAt) < holdSeconds

        return Result(presence: presence, activity: activity, baselineRssi: baselineMean, calibrated: true)
    }

    private func mean(_ xs: [Int]) -> Double {
        xs.isEmpty ? 0 : Double(xs.reduce(0, +)) / Double(xs.count)
    }

    /// Déviation absolue médiane — robuste aux valeurs aberrantes.
    private func mad(_ xs: [Int]) -> Double {
        guard !xs.isEmpty else { return 0 }
        let m = median(xs.map(Double.init))
        let dev = xs.map { abs(Double($0) - m) }
        return median(dev)
    }

    private func median(_ xs: [Double]) -> Double {
        guard !xs.isEmpty else { return 0 }
        let s = xs.sorted()
        let n = s.count
        return n % 2 == 1 ? s[n/2] : (s[n/2 - 1] + s[n/2]) / 2
    }
}
