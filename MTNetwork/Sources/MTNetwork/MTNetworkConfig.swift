//
//  MTNetworkConfig.swift
//  MTNetwork
//

import Foundation

/// 全局配置，对应 YTKNetwork 的 `YTKNetworkConfig`。
public final class MTNetworkConfig {

    /// 全局单例。
    public static let shared = MTNetworkConfig()

    /// 主服务器地址。
    public var baseUrl: String = ""

    /// CDN 地址，请求 `useCDN()` 为 true 时使用。
    public var cdnUrl: String = ""

    /// SSL 校验策略。
    public var securityPolicy: MTSecurityPolicy?

    /// 是否输出调试日志。
    public var debugLogEnabled: Bool = false

    /// 自定义 `URLSessionConfiguration`。
    public var sessionConfiguration: URLSessionConfiguration?

    /// 默认超时时间（秒），单请求可通过 `requestTimeoutInterval()` 覆盖。
    public var timeoutInterval: TimeInterval = 60

    /// 收集网络指标的回调，对应 YTKNetwork 的 `collectingMetricsBlock`。
    public var collectingMetricsBlock: ((URLSession, URLSessionTask, URLSessionTaskMetrics) -> Void)?

    private var _urlFilters: [MTURLFilter] = []
    private var _cacheDirPathFilters: [MTCacheDirPathFilter] = []

    public init() {}

    /// 当前生效的 URL 过滤器。
    public var urlFilters: [MTURLFilter] { _urlFilters }

    /// 当前生效的缓存目录过滤器。
    public var cacheDirPathFilters: [MTCacheDirPathFilter] { _cacheDirPathFilters }

    /// 添加 URL 过滤器。
    public func addURLFilter(_ filter: MTURLFilter) {
        _urlFilters.append(filter)
    }

    /// 清空 URL 过滤器。
    public func clearURLFilters() {
        _urlFilters.removeAll()
    }

    /// 添加缓存目录过滤器。
    public func addCacheDirPathFilter(_ filter: MTCacheDirPathFilter) {
        _cacheDirPathFilters.append(filter)
    }

    /// 清空缓存目录过滤器。
    public func clearCacheDirPathFilters() {
        _cacheDirPathFilters.removeAll()
    }
}
