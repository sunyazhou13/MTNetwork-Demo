import Foundation
import SwiftUI
import MTNetwork

@MainActor
final class DemoViewModel: ObservableObject {

    @Published var baseURL: String = "启动中…"
    @Published var results: [String: String] = [:]
    @Published var runningID: String?

    private var server: MockServer?
    private var hasStarted = false

    /// 全部使用示例。
    lazy var examples: [UsageExample] = [
        configureExample(),
        getExample(),
        jsonPostExample(),
        cacheExample(),
        batchExample(),
        chainExample(),
        accessoryExample(),
        filterExample(),
    ]

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        do {
            let server = try MockServer()
            self.server = server
            let url = "http://127.0.0.1:\(server.port)"
            MTNetwork.config.baseUrl = url
            baseURL = url
            // 自动跑一个示例，打开就能看到效果
            Task { await run(examples[1]) }
        } catch {
            baseURL = "启动失败"
        }
    }

    func run(_ example: UsageExample) async {
        guard runningID == nil else { return }
        runningID = example.id
        let output = await example.run()
        results[example.id] = output
        runningID = nil
    }

    func clearResults() {
        results.removeAll()
    }

    // MARK: - 示例

    private func configureExample() -> UsageExample {
        UsageExample(
            id: "configure",
            title: "1. 全局配置",
            note: "服务器地址、CDN、日志开关等全局项",
            code: """
            import MTNetwork

            MTNetwork.config.baseUrl = "https://api.example.com"
            MTNetwork.config.cdnUrl = "https://cdn.example.com"
            MTNetwork.config.debugLogEnabled = true

            // 改完底层配置后重建 Session
            MTNetwork.agent.resetSession()
            """,
            run: { [weak self] in
                guard let self = self else { return "" }
                return "当前 baseUrl：\(self.baseURL)\n（Demo 里指向内置 mock 服务）"
            }
        )
    }

    private func getExample() -> UsageExample {
        UsageExample(
            id: "get",
            title: "2. 普通 GET（async/await）",
            note: "继承 MTRequest 覆写请求信息，perform() 等待结果",
            code: """
            final class UserListRequest: MTRequest {
                override func requestMethod() -> MTRequestMethod { .get }
                override func requestURL() -> String { "/v1/users" }
                override func requestArgument() -> Any? { ["page": 1, "size": 20] }
            }

            let request = UserListRequest()
            let result = await request.perform()
            print(result.responseStatusCode)
            print(result.responseJSONObject ?? [:])
            """,
            run: { [weak self] in
                guard let self = self else { return "" }
                let result = await UserListRequest().perform()
                return "状态码 \(result.responseStatusCode)\n\(Self.compact(result.responseJSONObject))"
            }
        )
    }

    private func jsonPostExample() -> UsageExample {
        UsageExample(
            id: "post",
            title: "3. POST + JSON 请求体",
            note: "requestSerializerType() 返回 .json 时参数以 JSON 发送",
            code: """
            final class CreateUserRequest: MTBaseRequest {
                override func requestMethod() -> MTRequestMethod { .post }
                override func requestSerializerType() -> MTRequestSerializerType { .json }
                override func requestURL() -> String { "/v1/users" }
                override func requestArgument() -> Any? { ["name": "张三", "age": 18] }
            }

            let result = await CreateUserRequest().perform()
            """,
            run: { [weak self] in
                guard let self = self else { return "" }
                let result = await CreateUserRequest().perform()
                return "状态码 \(result.responseStatusCode)\n\(Self.compact(result.responseJSONObject))"
            }
        )
    }

    private func cacheExample() -> UsageExample {
        UsageExample(
            id: "cache",
            title: "4. 本地缓存",
            note: "有效期、版本号、敏感数据三个开关控制缓存失效",
            code: """
            final class FeedRequest: MTRequest {
                override func requestURL() -> String { "/v1/feed" }
                override func cacheTimeInSeconds() -> Int { 30 }    // 有效期，-1 表示不缓存
                override func cacheVersion() -> Int64 { 1 }         // 版本变了旧缓存立即失效
                override func cacheSensitiveData() -> Any? { nil }  // 敏感数据变了旧缓存失效
            }

            let first = await FeedRequest().perform()
            print(first.isDataFromCache())    // false：来自网络

            let second = await FeedRequest().perform()
            print(second.isDataFromCache())   // true：命中磁盘缓存
            """,
            run: { [weak self] in
                guard let self = self else { return "" }
                let first = FeedRequest()
                _ = await first.perform()
                let firstLine = "第一次来自网络：\(!first.isDataFromCache())"
                try? await Task.sleep(nanoseconds: 400_000_000)
                let second = FeedRequest()
                _ = await second.perform()
                return firstLine + "\n第二次来自缓存：\(second.isDataFromCache())"
            }
        )
    }

    private func batchExample() -> UsageExample {
        UsageExample(
            id: "batch",
            title: "5. 批量请求",
            note: "多个请求并发发出，任一失败立即中断其余",
            code: """
            let batch = MTBatchRequest(requestArray: [UserListRequest(), ProfileRequest()])
            await batch.perform()

            if let failed = batch.failedRequest {
                print("失败于", failed)
            }
            """,
            run: { [weak self] in
                guard let self = self else { return "" }
                let batch = MTBatchRequest(requestArray: [UserListRequest(), ProfileRequest()])
                _ = await batch.perform()
                return batch.failedRequest == nil ? "全部成功" : "失败于 \(batch.failedRequest!)"
            }
        )
    }

    private func chainExample() -> UsageExample {
        UsageExample(
            id: "chain",
            title: "6. 链式请求",
            note: "后一个请求在前一个成功之后才发出",
            code: """
            let chain = MTChainRequest()
            chain.addRequest(CreateUserRequest()) { chain, request in
                // 上一个请求成功后，在这里决定下一个发什么
                chain.addRequest(ProfileRequest())
            }

            await chain.perform()
            """,
            run: { [weak self] in
                guard let self = self else { return "" }
                let chain = MTChainRequest()
                chain.addRequest(CreateUserRequest()) { chain, _ in
                    chain.addRequest(ProfileRequest())
                }
                _ = await chain.perform()
                return "链中请求数 \(chain.requests.count)"
            }
        )
    }

    private func accessoryExample() -> UsageExample {
        UsageExample(
            id: "accessory",
            title: "7. 插件机制 + block 回调",
            note: "MTRequestAccessory 拦截请求生命周期",
            code: """
            final class LoadingAccessory: MTRequestAccessory {
                func requestWillStart(_ request: Any) { showHUD() }
                func requestWillStop(_ request: Any) { hideHUD() }
            }

            let request = ProfileRequest()
            request.addAccessory(LoadingAccessory())
            request.startWithCompletionBlock(success: { r in
                print(r.responseStatusCode)
            }, failure: { r in
                print(r.error!)
            })
            """,
            run: { [weak self] in
                guard let self = self else { return "" }
                let request = ProfileRequest()
                let accessory = LoggingAccessory()
                var events: [String] = []
                accessory.onEvent = { events.append($0) }
                request.addAccessory(accessory)
                await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                    request.startWithCompletionBlock(success: { r in
                        events.append("成功回调，状态码 \(r.responseStatusCode)")
                        continuation.resume()
                    }, failure: { r in
                        events.append("失败回调：\(String(describing: r.error))")
                        continuation.resume()
                    })
                }
                return events.joined(separator: "\n")
            }
        )
    }

    private func filterExample() -> UsageExample {
        UsageExample(
            id: "filter",
            title: "8. URL 过滤器",
            note: "统一改写请求 URL，例如加版本号",
            code: """
            final class VersionFilter: MTURLFilter {
                func filterURL(_ originURL: String, with request: MTBaseRequest) -> String {
                    originURL + "?v=2"
                }
            }

            MTNetwork.config.addURLFilter(VersionFilter())
            """,
            run: { [weak self] in
                guard let self = self else { return "" }
                MTNetwork.config.addURLFilter(DemoVersionFilter())
                defer { MTNetwork.config.clearURLFilters() }
                let url = MTNetworkAgent.shared.buildRequestURL(UserListRequest())
                return "加过滤器前：\(UserListRequest().requestURL())\n加过滤器后：\(url)"
            }
        )
    }

    static func compact(_ object: Any?) -> String {
        guard let object = object else { return "(nil)" }
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "\(object)" }
        return text
    }
}
