import Foundation
import Network

/// Tiny HTTP server so physical buttons (Home Assistant, Stream Deck, Flic,
/// Apple Shortcuts, curl…) can latch and release the key.
///
///   POST /toggle | /latch | /release     header  X-Token: <token>
///   GET  /status                         header  X-Token: <token>
final class RemoteServer {
    static let shared = RemoteServer()
    private var listener: NWListener?
    private(set) var lastError: String?

    var isRunning: Bool { listener != nil }

    func start() {
        stop()
        guard let port = NWEndpoint.Port(rawValue: Settings.shared.remotePort) else { return }
        do {
            let l = try NWListener(using: .tcp, on: port)
            l.newConnectionHandler = { [weak self] c in
                c.start(queue: .main)
                self?.receive(c, Data())
            }
            l.stateUpdateHandler = { [weak self] state in
                if case let .failed(err) = state {
                    self?.lastError = "\(err)"
                    Log.info("remote server failed: \(err)")
                    self?.stop()
                }
            }
            l.start(queue: .main)
            listener = l
            lastError = nil
            Log.info("remote server listening on :\(port)")
        } catch {
            lastError = "\(error)"
            Log.info("remote server could not start: \(error)")
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    // MARK: HTTP

    private func receive(_ c: NWConnection, _ buf: Data) {
        if buf.count > 16_384 { return respond(c, 400, "too large") }
        if let text = String(data: buf, encoding: .utf8), text.contains("\r\n\r\n") {
            return handle(c, text)
        }
        c.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] d, _, done, err in
            if let d = d, !d.isEmpty { self?.receive(c, buf + d) }
            else if done || err != nil { c.cancel() }
        }
    }

    private func handle(_ c: NWConnection, _ text: String) {
        let head = text.components(separatedBy: "\r\n\r\n")[0].components(separatedBy: "\r\n")
        let parts = head[0].split(separator: " ")
        guard parts.count >= 2 else { return respond(c, 400, "bad request") }
        let method = String(parts[0])
        var path = String(parts[1])
        if let q = path.firstIndex(of: "?") { path = String(path[..<q]) }
        var token = ""
        for line in head.dropFirst() {
            if let i = line.firstIndex(of: ":"), line[..<i].lowercased() == "x-token" {
                token = line[line.index(after: i)...].trimmingCharacters(in: .whitespaces)
            }
        }
        guard constantTimeEqual(token, Settings.shared.token) else { return respond(c, 403, "forbidden") }

        let latch = KeyLatch.shared
        switch (method, path) {
        case ("GET", "/status"):
            respond(c, 200, latch.held ? "latched" : "released")
        case ("POST", "/toggle"):
            respond(c, 200, latch.toggle(reason: "remote"))
        case ("POST", "/latch"), ("POST", "/down"):
            respond(c, 200, latch.latch(reason: "remote"))
        case ("POST", "/release"), ("POST", "/up"):
            respond(c, 200, latch.release(reason: "remote"))
        default:
            respond(c, 404, "not found")
        }
    }

    private func respond(_ c: NWConnection, _ code: Int, _ body: String) {
        let reason = [200: "OK", 400: "Bad Request", 403: "Forbidden", 404: "Not Found"][code] ?? "OK"
        let resp = "HTTP/1.1 \(code) \(reason)\r\nContent-Type: text/plain\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n\(body)"
        c.send(content: resp.data(using: .utf8), completion: .contentProcessed { _ in c.cancel() })
    }

    private func constantTimeEqual(_ a: String, _ b: String) -> Bool {
        let x = Array(a.utf8), y = Array(b.utf8)
        guard !y.isEmpty, x.count == y.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<x.count { diff |= x[i] ^ y[i] }
        return diff == 0
    }

    /// This Mac's LAN IPv4 address, for showing in the menu and setup snippets.
    static func localIPAddress() -> String? {
        var addrs: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addrs) == 0, let first = addrs else { return nil }
        defer { freeifaddrs(addrs) }
        var best: String?
        for p in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let ifa = p.pointee
            guard ifa.ifa_addr.pointee.sa_family == UInt8(AF_INET) else { continue }
            let name = String(cString: ifa.ifa_name)
            guard name.hasPrefix("en") else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            getnameinfo(ifa.ifa_addr, socklen_t(ifa.ifa_addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST)
            let ip = String(cString: host)
            if name == "en0" { return ip }
            best = best ?? ip
        }
        return best
    }
}
