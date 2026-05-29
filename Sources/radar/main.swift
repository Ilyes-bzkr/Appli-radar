import Foundation

// ---- Parsing des arguments --------------------------------------------------

func argValue(_ name: String, default def: String) -> String {
    let args = CommandLine.arguments
    if let i = args.firstIndex(of: name), i + 1 < args.count { return args[i + 1] }
    return def
}
func hasFlag(_ name: String) -> Bool { CommandLine.arguments.contains(name) }

if hasFlag("--help") || hasFlag("-h") {
    print("""
    Appli-radar — radar de présence WiFi (Mac)

    Usage: radar [options]
      --port <n>           Port HTTP (défaut 8787)
      --calib <n>          Échantillons de calibration (défaut 50, ~5s)
      --threshold <x>      Seuil de présence sur la MAD (défaut 2.5)
      --webroot <path>     Dossier des fichiers web (défaut ./web)
      --monitor            Active le mode moniteur (sudo, COUPE le WiFi)
      -h, --help           Cette aide

    Ouvre ensuite http://localhost:<port> dans ton navigateur.
    """)
    exit(0)
}

let port = UInt16(argValue("--port", default: "8787")) ?? 8787
let calib = Int(argValue("--calib", default: "50")) ?? 50
let threshold = Double(argValue("--threshold", default: "2.5")) ?? 2.5
let monitor = hasFlag("--monitor")

// Résolution du dossier web : --webroot, sinon ./web (CWD).
let cwd = FileManager.default.currentDirectoryPath
let webRoot: URL = {
    let custom = argValue("--webroot", default: "")
    if !custom.isEmpty { return URL(fileURLWithPath: custom) }
    return URL(fileURLWithPath: cwd).appendingPathComponent("web")
}()

if !FileManager.default.fileExists(atPath: webRoot.appendingPathComponent("index.html").path) {
    FileHandle.standardError.write(Data("⚠️  web/index.html introuvable sous \(webRoot.path). Lance depuis la racine du projet ou passe --webroot.\n".utf8))
}

// ---- Démarrage --------------------------------------------------------------

let shared = SharedState()
let detector = MotionDetector(shortWindow: 15, calibSamples: calib, threshold: threshold)
let sampler = RSSISampler(shared: shared, detector: detector, intervalMs: 100)

let server = HTTPServer(port: port, webRoot: webRoot, shared: shared)
do {
    try server.start()
} catch {
    FileHandle.standardError.write(Data("Impossible de démarrer le serveur HTTP sur le port \(port): \(error)\n".utf8))
    exit(1)
}

Thread.detachNewThread { sampler.run() }

if monitor {
    let sniffer = DeviceSniffer(shared: shared)
    Thread.detachNewThread { sniffer.run() }
}

print("""
╭───────────────────────────────────────────────╮
│  Appli-radar WiFi — http://localhost:\(port)
│  Calibration ~\(String(format: "%.0f", Double(calib) * 0.1))s : reste immobile au démarrage.
│  Détection de présence/mouvement par perturbation WiFi.\(monitor ? "\n│  Mode moniteur ACTIF (sudo, WiFi coupé)." : "")
│  Ctrl+C pour quitter.
╰───────────────────────────────────────────────╯
""")

dispatchMain()
