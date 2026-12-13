//
//  MTRequestFilter.swift
//  MTNetwork
//

import Foundation

/// URL 过滤器，对应 `YTKUrlFilterProtocol`。
public protocol MTURLFilter: AnyObject {
    /// 对请求 URL 进行改写。
    func filterURL(_ originURL: String, with request: MTBaseRequest) -> String
}

/// 缓存目录过滤器，对应 `YTKCacheDirPathFilterProtocol`。
public protocol MTCacheDirPathFilter: AnyObject {
    /// 对缓存目录路径进行改写。
    func filterCacheDirPath(_ originPath: String, with request: MTBaseRequest) -> String
}
