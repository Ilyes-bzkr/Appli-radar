import Foundation
import Network

/// Serveur HTTP minimal (GET seulement) basé sur NWListener.
/// Sert les fichiers statiques de `webRoot` et expose GET /state -> JSON.
final class HTTPServer {
    private let port: NWEndpoint.Port
    private let webRoot: URL
    private let shared: SharedState
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "http.server")

    init(port: UInt16, webRoot: URL, shared: SharedState) {
        self.port = NWEndpoint.Port(rawValue: port)!
        self.webRoot = webRoot
        self.shared = shared
    }

    func start() throws {
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        let l = try NWListener(using: params, on: port)
        l.newConnectionHandler = { [weak self] conn in
            self?.handle(conn)
        }
        l.start(queue: queue)
        listener = l
    }

    private func handle(_ conn: NWConnection) {
        conn.start(queue: queue)
        conn.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, _, _ in
            guard let self = self, let data = data,
                  let request = String(data: data, encoding: .utf8) else {
                conn.cancel(); return
            }
            let path = self.parsePath(request)
            let (status, contentType, body) = self.route(path)
            self.respond(conn, status: status, contentType: contentType, body: body)
        }
    }

    private func parsePath(_ request: String) -> String {
        guard let firstLine = request.split(separator: "\r\n").first else { return "/" }
        let parts = firstLine.split(separator: " ")
        guard parts.count >= 2 else { return "/" }
        var path = String(parts[1])
        if let q = path.firstIndex(of: "?") { path = String(path[..<q]) }
        return path
    }

    private func route(_ path: String) -> (Int, String, Data) {
        if path == "/state" {
            return (200, "application/json; charset=utf-8", shared.snapshot().jsonData())
        }
        var rel = path == "/" ? "index.html" : String(path.dropFirst())
        rel = rel.replacingOccurrences(of: "..", with: "") // anti path-traversal
        let fileURL = webRoot.appendingPathComponent(rel)
        if let data = try? Data(contentsOf: fileURL) {
            return (200, mime(for: fileURL.pathExtension), data)
        }
        return (404, "text/plain; charset=utf-8", Data("404 Not Found".utf8))
    }

    private func mime(for ext: String) -> String {
        switch ext.lowercased() {
        case "html": return "text/html; charset=utf-8"
        case "js": return "application/javascript; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "svg": return "image/svg+xml"
        default: return "application/octet-stream"
        }
    }

    private func respond(_ conn: NWConnection, status: Int, contentType: String, body: Data) {
        let reason = status == 200 ? "OK" : (status == 404 ? "Not Found" : "Error")
        var header = "HTTP/1.1 \(status) \(reason)\r\n"
        header += "Content-Type: \(contentType)\r\n"
        header += "Content-Length: \(body.count)\r\n"
        header += "Access-Control-Allow-Origin: *\r\n"
        header += "Cache-Control: no-store\r\n"
        header += "Connection: close\r\n\r\n"
        var out = Data(header.utf8)
        out.append(body)
        conn.send(content: out, completion: .contentProcessed { _ in
            conn.cancel()
        })
    }
}
