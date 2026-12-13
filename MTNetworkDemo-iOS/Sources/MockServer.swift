import Foundation
#if canImport(Darwin)
import Darwin
#endif

enum DemoError: Error {
    case server(String)
}

/// 极简本地 HTTP 服务：把收到的请求回显成 JSON，让 Demo 不依赖外网。
final class MockServer {
    private var listenFD: Int32 = -1
    private let lock = NSLock()
    private var stopped = false

    let port: UInt16

    init() throws {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw DemoError.server("socket() failed") }

        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = 0
        address.sin_addr = in_addr(s_addr: INADDR_LOOPBACK.bigEndian)
        let bindResult = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0 else { throw DemoError.server("bind() failed") }
        listen(fd, 8)

        var actual = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &actual) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                getsockname(fd, $0, &length)
            }
        }

        listenFD = fd
        port = UInt16(bigEndian: actual.sin_port)

        Thread.detachNewThread { [weak self] in self?.acceptLoop() }
    }

    func stop() {
        lock.lock()
        stopped = true
        lock.unlock()
        close(listenFD)
    }

    private var isStopped: Bool {
        lock.lock()
        defer { lock.unlock() }
        return stopped
    }

    private func acceptLoop() {
        while !isStopped {
            let client = accept(listenFD, nil, nil)
            guard client >= 0 else { continue }
            respond(to: client)
            close(client)
        }
    }

    private func respond(to client: Int32) {
        let request = readRequest(client)
        let payload = makePayload(from: request)
        let response = "HTTP/1.1 200 OK\r\n"
            + "Content-Type: application/json; charset=utf-8\r\n"
            + "Content-Length: \(payload.utf8.count)\r\n"
            + "Connection: close\r\n\r\n"
            + payload
        _ = response.withCString { pointer in
            write(client, pointer, strlen(pointer))
        }
    }

    private func readRequest(_ client: Int32) -> String {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = buffer.withUnsafeMutableBytes { read(client, $0.baseAddress, 4096) }
            if count <= 0 { break }
            data.append(contentsOf: buffer[0..<count])
            let text = String(decoding: data, as: UTF8.self)
            guard let separator = text.range(of: "\r\n\r\n") else { continue }
            let header = String(text[..<separator.lowerBound])
            let body = String(text[separator.upperBound...])
            if body.utf8.count >= contentLength(in: header) { break }
        }
        return String(decoding: data, as: UTF8.self)
    }

    private func contentLength(in header: String) -> Int {
        for line in header.components(separatedBy: "\r\n") {
            let lower = line.lowercased()
            guard lower.hasPrefix("content-length:") else { continue }
            return Int(line.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)) ?? 0
        }
        return 0
    }

    private func makePayload(from raw: String) -> String {
        let lines = raw.components(separatedBy: "\r\n")
        let requestLine = lines.first ?? ""
        let parts = requestLine.split(separator: " ")
        let method = parts.count > 0 ? String(parts[0]) : ""
        let path = parts.count > 1 ? String(parts[1]) : ""

        var headers: [String: String] = [:]
        var body = ""
        if let separator = raw.range(of: "\r\n\r\n") {
            body = String(raw[separator.upperBound...])
            for line in raw[..<separator.lowerBound].components(separatedBy: "\r\n").dropFirst() {
                guard let colon = line.firstIndex(of: ":") else { continue }
                let name = String(line[..<colon]).trimmingCharacters(in: .whitespaces)
                let value = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                headers[name] = value
            }
        }

        var object: [String: Any] = [
            "method": method,
            "path": path,
            "body": body,
            "contentType": headers["Content-Type"] ?? "",
        ]
        object["authorization"] = headers["Authorization"] ?? ""
        let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        return String(data: data ?? Data("{}".utf8), encoding: .utf8) ?? "{}"
    }
}
