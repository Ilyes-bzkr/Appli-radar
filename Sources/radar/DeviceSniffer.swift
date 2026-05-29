import Foundation

/// (Optionnel) Compte les appareils clients proches en mode moniteur via tcpdump.
/// AVERTISSEMENTS : nécessite sudo, COUPE temporairement la connexion WiFi,
/// et la randomisation MAC limite la fiabilité du comptage.
final class DeviceSniffer {
    private let shared: SharedState
    private let interface: String
    private let windowSeconds: Double
    private var running = true

    init(shared: SharedState, interface: String = "en0", windowSeconds: Double = 20.0) {
        self.shared = shared
        self.interface = interface
        self.windowSeconds = windowSeconds
    }

    func stop() { running = false }

    func run() {
        FileHandle.standardError.write(Data("""
        [--monitor] Mode moniteur activé : tcpdump va capturer les trames 802.11.
                    Cela peut COUPER ta connexion WiFi et nécessite sudo.
                    Fenêtre glissante de \(Int(windowSeconds))s, randomisation MAC = comptage approximatif.\n
        """.utf8))
        shared.update { $0.monitorMode = true }

        while running {
            let macs = captureMACs(duration: 5.0)
            // Estimation : on garde le nombre de MAC distinctes vues sur la dernière capture.
            shared.update { $0.sniffedDevices = macs.count }
        }
    }

    /// Lance tcpdump en mode moniteur quelques secondes et renvoie les MAC sources distinctes.
    private func captureMACs(duration: Double) -> Set<String> {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        // -I = mode moniteur, -e = entêtes lien (adresses), -c limite, -l ligne par ligne
        proc.arguments = ["tcpdump", "-I", "-i", interface, "-e", "-s", "256", "-c", "400"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()

        do { try proc.run() } catch {
            FileHandle.standardError.write(Data("tcpdump introuvable ou non autorisé : \(error)\n".utf8))
            return []
        }

        // Stoppe après `duration` si tcpdump n'a pas atteint la limite -c.
        DispatchQueue.global().asyncAfter(deadline: .now() + duration) {
            if proc.isRunning { proc.terminate() }
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        let text = String(data: data, encoding: .utf8) ?? ""
        return extractMACs(from: text)
    }

    private func extractMACs(from text: String) -> Set<String> {
        let pattern = "([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        var macs = Set<String>()
        for line in text.split(separator: "\n") {
            let s = String(line)
            let range = NSRange(s.startIndex..., in: s)
            regex.enumerateMatches(in: s, range: range) { m, _, _ in
                guard let m = m, let r = Range(m.range, in: s) else { return }
                let mac = s[r].lowercased()
                // Ignore broadcast/multicast (bit de groupe sur le 1er octet).
                if mac == "ff:ff:ff:ff:ff:ff" { return }
                if let firstOctet = UInt8(mac.prefix(2), radix: 16), firstOctet & 0x01 == 1 { return }
                macs.insert(mac)
            }
        }
        return macs
    }
}
