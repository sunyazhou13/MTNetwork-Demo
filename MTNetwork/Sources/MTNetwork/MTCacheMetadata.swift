//
//  MTCacheMetadata.swift
//  MTNetwork
//

import Foundation

/// 缓存元数据，保存到 `<缓存文件名>.metadata`。
///
/// 对应 YTKNetwork 的 `YTKCacheMetadata`（原为 `NSSecureCoding`，这里改用 `Codable`）。
struct MTCacheMetadata: Codable {

    /// 缓存版本号，对应 `cacheVersion()`。
    var version: Int64 = 0

    /// 敏感数据指纹，对应 `cacheSensitiveData()`。
    var sensitiveDataString: String?

    /// 缓存内容使用的字符串编码。
    var stringEncoding: UInt = String.Encoding.utf8.rawValue

    /// 缓存写入时间。
    var creationDate: Date = Date()

    /// 写入缓存时的 App 版本。
    var appVersionString: String?
}
