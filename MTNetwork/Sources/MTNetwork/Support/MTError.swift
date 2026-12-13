//
//  MTError.swift
//  MTNetwork
//

import Foundation

/// 错误域常量。
public enum MTErrorDomain {
    /// 缓存相关错误
    public static let cache = "com.mtnetwork.request.caching"
    /// 校验相关错误
    public static let validation = "com.mtnetwork.request.validation"
}

/// 请求相关错误，错误码与 YTKNetwork 保持一致。
public enum MTRequestError: Int, Error {
    /// 缓存已过期
    case expired = -1
    /// 缓存版本不匹配
    case versionMismatch = -2
    /// 缓存敏感数据不匹配
    case sensitiveDataMismatch = -3
    /// 缓存 App 版本不匹配
    case appVersionMismatch = -4
    /// 缓存时间非法
    case invalidCacheTime = -5
    /// 缓存元数据非法
    case invalidMetadata = -6
    /// 缓存数据非法
    case invalidCacheData = -7
    /// 状态码校验失败
    case invalidStatusCode = -8
    /// JSON 格式校验失败
    case invalidJSONFormat = -9
    /// 请求失败
    case requestFailed = -100
    /// 请求被取消
    case cancelled = -101

    /// 错误所属域。
    public var domain: String {
        switch self {
        case .expired, .versionMismatch, .sensitiveDataMismatch, .appVersionMismatch,
             .invalidCacheTime, .invalidMetadata, .invalidCacheData:
            return MTErrorDomain.cache
        case .invalidStatusCode, .invalidJSONFormat, .requestFailed, .cancelled:
            return MTErrorDomain.validation
        }
    }

    /// 错误码。
    public var code: Int { rawValue }

    /// 错误描述。
    public var localizedDescription: String {
        switch self {
        case .expired: return "Cache expired"
        case .versionMismatch: return "Cache version mismatch"
        case .sensitiveDataMismatch: return "Cache sensitive data mismatch"
        case .appVersionMismatch: return "Cache app version mismatch"
        case .invalidCacheTime: return "Invalid cache time"
        case .invalidMetadata: return "Invalid metadata. Cache may not exist"
        case .invalidCacheData: return "Invalid cache data"
        case .invalidStatusCode: return "Invalid status code"
        case .invalidJSONFormat: return "Invalid JSON format"
        case .requestFailed: return "Request failed"
        case .cancelled: return "Request cancelled"
        }
    }
}

extension MTRequestError: LocalizedError {
    public var errorDescription: String? { localizedDescription }
}

extension MTRequestError: CustomNSError {
    public var errorDomain: String { domain }
    public var errorCode: Int { code }
    public var errorUserInfo: [String: Any] { [NSLocalizedDescriptionKey: localizedDescription] }
}
