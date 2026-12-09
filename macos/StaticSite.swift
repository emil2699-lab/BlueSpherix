import Foundation
import Network

// A stable, trustworthy origin keeps WebKit storage, fetch and UUID APIs available.
// The server exposes only the immutable Next.js export bundled in the app.
final class StaticSite {
    private static let port: NWEndpoint.Port = 48765
    private static let authority = "127.0.0.1:\(port.rawValue)"
    static let url = URL(string: "http://\(authority)/")!

    private static let mimeTypes = [
        "html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8",
        "css": "text/css; charset=utf-8", "txt": "text/plain; charset=utf-8",
        "json": "application/json", "webmanifest": "application/manifest+json",
        "svg": "image/svg+xml", "png": "image/png", "ico": "image/x-icon",
        "jpg": "image/jpeg", "webp": "image/webp", "woff2": "font/woff2",
    ]
    private static let contentSecurityPolicy = [
        "default-src 'self'",
        "base-uri 'self'",
        "object-src 'none'",
        "frame-src 'none'",
        "frame-ancestors 'none'",
        "form-action 'self'",
        "script-src 'self' 'unsafe-inline'",
        "style-src 'self' 'unsafe-inline'",
        "img-src 'self' data: blob:",
        "font-src 'self' data:",
        "media-src 'self' blob:",
        "worker-src 'self' blob:",
        "manifest-src 'self'",
        "connect-src 'self' http://127.0.0.1:8765 https://api.frankfurter.dev https://www.bea.gov",
    ].joined(separator: "; ")

    private let root: URL
    private let listener: NWListener
    private let queue = DispatchQueue(label: "BlueSpherix.static-site")

    init(root: URL) throws {
        self.root = root.resolvingSymlinksInPath()
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: Self.port)
        listener = try NWListener(using: parameters)
    }

    static func owns(_ url: URL?) -> Bool {
        url?.scheme == "http" && url?.host == Self.url.host && url?.port == Int(port.rawValue)
    }

    func start(ready: @escaping () -> Void, failed: @escaping (NWError) -> Void) {
        listener.stateUpdateHandler = { state in
            switch state {
            case .ready: ready()
            case .waiting(let error), .failed(let error): failed(error)
            default: break
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else { connection.cancel(); return }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + 10) { connection.cancel() }
            receive(connection, header: Data())
        }
        listener.start(queue: queue)
    }

    private func receive(_ connection: NWConnection, header: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] chunk, _, complete, error in
            guard let self, let chunk, error == nil else { connection.cancel(); return }
            let bytes = header + chunk
            if let end = bytes.range(of: Data([13, 10, 13, 10])), end.lowerBound <= 32768 {
                self.respond(connection, header: String(decoding: bytes[..<end.lowerBound], as: UTF8.self))
            } else if complete || bytes.count > 32768 {
                self.send(connection, status: "400 Bad Request")
            } else {
                self.receive(connection, header: bytes)
            }
        }
    }

    private func respond(_ connection: NWConnection, header: String) {
        let lines = header.components(separatedBy: "\r\n")
        let request = lines[0].split(separator: " ")
        let hosts = lines.dropFirst().compactMap { line -> String? in
            let fields = line.split(separator: ":", maxSplits: 1)
            guard fields.count == 2, fields[0].lowercased() == "host" else { return nil }
            return fields[1].trimmingCharacters(in: .whitespaces)
        }
        guard request.count == 3, hosts == [Self.authority] else {
            send(connection, status: "400 Bad Request")
            return
        }
        let head = request[0] == "HEAD"
        guard head || request[0] == "GET" else {
            send(connection, status: "405 Method Not Allowed")
            return
        }
        let path = String(request[1].prefix(while: { $0 != "?" }))
        guard let file = resolve(path), let bytes = try? Data(contentsOf: file) else {
            send(connection, status: "404 Not Found")
            return
        }
        let type = Self.mimeTypes[file.pathExtension] ?? "application/octet-stream"
        send(connection, status: "200 OK", type: type, bytes: bytes, head: head,
             immutable: path.hasPrefix("/_next/static/"))
    }

    private func resolve(_ path: String) -> URL? {
        guard path.hasPrefix("/") else { return nil }
        var file = root
        for component in path.split(separator: "/") {
            guard let name = component.removingPercentEncoding, !name.hasPrefix("."),
                  !name.contains("/"), !name.contains("\\"),
                  !name.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { return nil }
            file.appendPathComponent(name)
        }
        if (try? file.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
            file.appendPathComponent("index.html")
        }
        file = file.resolvingSymlinksInPath()
        guard file.path.hasPrefix(root.path + "/"),
              (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { return nil }
        return file
    }

    private func send(_ connection: NWConnection, status: String, type: String = "text/plain",
                      bytes: Data = Data(), head: Bool = false, immutable: Bool = false) {
        let cache = immutable ? "public, max-age=31536000, immutable" : "no-cache"
        let headers = "HTTP/1.1 \(status)\r\nContent-Type: \(type)\r\nContent-Length: \(bytes.count)\r\n"
            + "Connection: close\r\nCache-Control: \(cache)\r\nX-Content-Type-Options: nosniff\r\n"
            + "Content-Security-Policy: \(Self.contentSecurityPolicy)\r\n"
            + "Cross-Origin-Resource-Policy: same-origin\r\nReferrer-Policy: no-referrer\r\n"
            + "Permissions-Policy: camera=(), geolocation=(), microphone=(), payment=(), usb=()\r\n"
            + "X-Frame-Options: DENY\r\n\r\n"
        var response = Data(headers.utf8)
        if !head { response.append(bytes) }
        connection.send(content: response, completion: .contentProcessed { _ in connection.cancel() })
    }
}
