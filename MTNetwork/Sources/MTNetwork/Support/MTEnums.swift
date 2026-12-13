//
//  MTEnums.swift
//  MTNetwork
//
//  与 YTKNetwork 的 YTKRequestMethod / YTKRequestSerializerType /
//  YTKResponseSerializerType / YTKRequestPriority 一一对应。
//

import Foundation
import Alamofire

/// HTTP 请求方法。
public enum MTRequestMethod: Int {
    case get = 0
    case post
    case head
    case put
    case delete
    case patch

    /// 对应的 Alamofire `HTTPMethod`。
    public var httpMethod: HTTPMethod {
        switch self {
        case .get: return .get
        case .post: return .post
        case .head: return .head
        case .put: return .put
        case .delete: return .delete
        case .patch: return .patch
        }
    }
}

/// 请求序列化类型：`.http` 为表单编码，`.json` 为 JSON 编码。
public enum MTRequestSerializerType {
    case http
    case json
}

/// 响应序列化类型，决定 `responseObject` 的类型。
public enum MTResponseSerializerType {
    /// 原始 `Data`
    case http
    /// JSON 对象
    case json
    /// `XMLParser`
    case xmlParser
}

/// 请求优先级。
///
/// 注意：Alamofire 5.12 已经移除了 `Request.priority`，因此该值目前只作为业务标记透传，
/// 不会真正改变 `URLSessionTask` 的调度优先级。
public enum MTRequestPriority: Int {
    case low = -4
    case `default` = 0
    case high = 4
}

/// 响应数据来源。
public enum MTCacheType {
    /// 既不是缓存也不是网络（请求失败）
    case none
    /// 来自网络
    case network
    /// 来自磁盘缓存
    case disk
    /// 来自内存缓存
    case memory
}
