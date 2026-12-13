import Foundation
import MTNetwork

/// 用户列表，GET + query 参数。
final class UserListRequest: MTRequest {
    override func requestMethod() -> MTRequestMethod { .get }
    override func requestURL() -> String { "/v1/users" }
    override func requestArgument() -> Any? { ["page": 1, "size": 20] }
}

/// 信息流，带 30 秒本地缓存（用于演示缓存命中）。
final class FeedRequest: MTRequest {
    override func requestMethod() -> MTRequestMethod { .get }
    override func requestURL() -> String { "/v1/feed" }
    override func requestArgument() -> Any? { ["cursor": "0"] }
    override func cacheTimeInSeconds() -> Int { 30 }
}

/// 创建用户，POST + JSON 请求体。
final class CreateUserRequest: MTBaseRequest {
    override func requestMethod() -> MTRequestMethod { .post }
    override func requestURL() -> String { "/v1/users" }
    override func requestSerializerType() -> MTRequestSerializerType { .json }
    override func requestArgument() -> Any? { ["name": "张三", "age": 18] }
}

/// 用户资料，自定义请求头。
final class ProfileRequest: MTRequest {
    override func requestMethod() -> MTRequestMethod { .get }
    override func requestURL() -> String { "/v1/profile" }
    override func requestHeaderFieldValueDictionary() -> [String: String]? {
        ["X-Client": "MTNetworkDemo", "X-Version": "1.0"]
    }
}

/// 给 URL 追加版本号的过滤器。
final class DemoVersionFilter: MTURLFilter {
    func filterURL(_ originURL: String, with request: MTBaseRequest) -> String {
        originURL + "?v=2"
    }
}

/// 打印插件生命周期的插件。
final class LoggingAccessory: MTRequestAccessory {
    var onEvent: ((String) -> Void)?

    func requestWillStart(_ request: Any) { onEvent?("插件: 请求开始") }
    func requestWillStop(_ request: Any) { onEvent?("插件: 请求结束") }
}
