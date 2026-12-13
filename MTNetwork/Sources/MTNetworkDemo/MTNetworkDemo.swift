//
//  MTNetworkDemo.swift
//  MTNetworkDemo
//
//  一个自包含的演示程序：内置本地 mock 服务，演示 MTNetwork 的全部主要用法。
//
//  运行：swift run MTNetworkDemo
//

import Foundation
#if canImport(Darwin)
import Darwin
#endif
import MTNetwork

// MARK: - 本地 mock 服务

enum DemoError: Error {
    case server(String)
}

/// 极简 HTTP 服务，把收到的请求原样回显成 JSON，避免演示依赖外部网络。
final class MockServer {
    private var listenFD: Int32 = -1
    private let lock = NSLock()
    private var stopped = false

    /// 实际监听的端口。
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

        // 成员全部初始化完成后再使用 self
        listenFD = fd
        port = UInt16(bigEndian: actual.sin_port)

        Thread.detachNewThread { [weak self] in self?.acceptLoop() }
    }

    /// 停止服务。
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

// MARK: - 演示用的请求

/// 用户列表，带 30 秒本地缓存。
final class UserListRequest: MTRequest {
    override func requestMethod() -> MTRequestMethod { .get }
    override func requestURL() -> String { "/v1/users" }
    override func requestArgument() -> Any? { ["page": 1, "size": 20] }
    override func cacheTimeInSeconds() -> Int { 30 }
    override func cacheVersion() -> Int64 { 1 }
}

/// 创建用户，JSON 请求体。
final class CreateUserRequest: MTBaseRequest {
    override func requestMethod() -> MTRequestMethod { .post }
    override func requestURL() -> String { "/v1/users" }
    override func requestSerializerType() -> MTRequestSerializerType { .json }
    override func requestArgument() -> Any? { ["name": "张三", "age": 18] }
}

/// 信息流，带 30 秒缓存（独立接口，用于演示缓存命中）。
final class FeedRequest: MTRequest {
    override func requestMethod() -> MTRequestMethod { .get }
    override func requestURL() -> String { "/v1/feed" }
    override func requestArgument() -> Any? { ["cursor": "0"] }
    override func cacheTimeInSeconds() -> Int { 30 }
}

/// 用户资料，带自定义请求头。
final class ProfileRequest: MTRequest {
    override func requestMethod() -> MTRequestMethod { .get }
    override func requestURL() -> String { "/v1/profile" }
    override func requestHeaderFieldValueDictionary() -> [String: String]? {
        ["X-Client": "MTNetworkDemo", "X-Version": "1.0"]
    }
}

/// 打印插件生命周期的插件。
final class LoggingAccessory: MTRequestAccessory {
    func requestWillStart(_ request: Any) {
        print("      ↪︎ 插件: 请求开始")
    }
    func requestWillStop(_ request: Any) {
        print("      ↪︎ 插件: 请求结束")
    }
}

// MARK: - 演示

@main
struct MTNetworkDemo {

    static func main() async {
        let server: MockServer
        do {
            server = try MockServer()
        } catch {
            print("mock 服务启动失败：\(error)")
            return
        }
        defer { server.stop() }

        // 演示期间把缓存写到临时目录，不污染系统的 Library
        let cachePath = NSTemporaryDirectory() + "MTNetworkDemoCache"
        MTNetwork.config.addCacheDirPathFilter(DemoCacheDirFilter(path: cachePath))
        defer { try? FileManager.default.removeItem(atPath: cachePath) }

        MTNetwork.config.baseUrl = "http://127.0.0.1:\(server.port)"

        print("""
        ╔══════════════════════════════════════════════════════════════╗
        ║                    MTNetwork Demo                           ║
        ╚══════════════════════════════════════════════════════════════╝
        """)
        print("mock 服务: http://127.0.0.1:\(server.port)")
        print("Alamofire 底层 + async/await 主路径 + block 回调兼容\n")

        await demoSimpleGet()
        await demoJSONPost()
        await demoCache()
        await demoBatch()
        await demoChain()
        await demoCallbackStyle()

        print("\n全部演示结束 ✅")
    }

    // 1. 普通 GET
    static func demoSimpleGet() async {
        section("1. 普通 GET（async/await）")
        let request = UserListRequest()
        let result = await request.perform()
        print("      状态码: \(result.responseStatusCode)")
        print("      响应:   \(compactJSON(result.responseJSONObject))")
    }

    // 2. POST JSON
    static func demoJSONPost() async {
        section("2. POST + JSON 请求体")
        let result = await CreateUserRequest().perform()
        print("      响应:   \(compactJSON(result.responseJSONObject))")
    }

    // 3. 缓存
    static func demoCache() async {
        section("3. 本地缓存（30 秒有效）")
        let first = FeedRequest()
        _ = await first.perform()
        print("      第一次请求来自网络: \(!first.isDataFromCache())")

        // 缓存是异步落盘的，等一下再发第二次
        try? await Task.sleep(nanoseconds: 300_000_000)
        let second = FeedRequest()
        _ = await second.perform()
        print("      第二次请求来自缓存: \(second.isDataFromCache())")
    }

    // 4. 批量请求
    static func demoBatch() async {
        section("4. 批量请求")
        let batch = MTBatchRequest(requestArray: [UserListRequest(), ProfileRequest()])
        _ = await batch.perform()
        print("      失败项: \(batch.failedRequest == nil ? "无" : "\(batch.failedRequest!)")")
    }

    // 5. 链式请求
    static func demoChain() async {
        section("5. 链式请求")
        let chain = MTChainRequest()
        chain.addRequest(CreateUserRequest()) { _, request in
            print("      链式回调：上一步返回 \(compactJSON(request.responseJSONObject))")
            chain.addRequest(ProfileRequest())
        }
        _ = await chain.perform()
        print("      链中请求数: \(chain.requests.count)")
    }

    // 6. block 回调 + 插件
    static func demoCallbackStyle() async {
        section("6. block 回调 + 插件机制")
        let request = ProfileRequest()
        request.addAccessory(LoggingAccessory())
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            request.startWithCompletionBlock(success: { request in
                print("      成功回调，状态码 \(request.responseStatusCode)")
                continuation.resume()
            }, failure: { request in
                print("      失败回调: \(String(describing: request.error))")
                continuation.resume()
            })
        }
    }

    static func section(_ title: String) {
        print("\n── \(title) ──")
    }

    static func compactJSON(_ object: Any?) -> String {
        guard let object = object else { return "(nil)" }
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "\(object)" }
        return text
    }
}

/// 把缓存目录重定向到临时目录。
final class DemoCacheDirFilter: MTCacheDirPathFilter {
    let path: String
    init(path: String) { self.path = path }
    func filterCacheDirPath(_ originPath: String, with request: MTBaseRequest) -> String { path }
}
