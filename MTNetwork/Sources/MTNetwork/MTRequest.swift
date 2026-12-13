//
//  MTRequest.swift
//  MTNetwork
//
//  带本地缓存的请求，对应 YTKNetwork 的 `YTKRequest`。
//

import Foundation

/// 缓存写入队列。
let MTCacheWriterQueue = DispatchQueue(label: "com.mtnetwork.cache.writing", qos: .background)

/// 带缓存的请求。
///
/// 缓存命中时不会发起网络请求，缓存过期、版本不匹配、敏感数据变化、App 版本变化都会导致重新请求。
open class MTRequest: MTBaseRequest {

    /// 是否忽略缓存。
    public var ignoreCache: Bool = false

    private var _dataFromCache = false
    private var cacheData: Data?
    private var cacheString: String?
    private var cacheJSON: Any?
    private var cacheXML: XMLParser?
    private var cacheMetadata: MTCacheMetadata?

    // MARK: - 子类覆写点

    /// 缓存有效期（秒）。小于 0 表示不缓存，默认 -1。
    open func cacheTimeInSeconds() -> Int { -1 }

    /// 缓存版本号，版本变化后旧缓存立即失效。
    open func cacheVersion() -> Int64 { 0 }

    /// 敏感数据，变化后旧缓存立即失效。
    open func cacheSensitiveData() -> Any? { nil }

    /// 是否异步写缓存。
    open func writeCacheAsynchronously() -> Bool { true }

    // MARK: - 响应信息

    /// 数据是否来自本地缓存。
    open func isDataFromCache() -> Bool { _dataFromCache }

    /// 数据来源。
    open var cacheType: MTCacheType {
        if _dataFromCache { return .disk }
        return error == nil ? .network : .none
    }

    open override var responseData: Data? { cacheData ?? super.responseData }
    open override var responseString: String? { cacheString ?? super.responseString }
    open override var responseObject: Any? { cacheJSON ?? cacheXML ?? cacheData ?? super.responseObject }
    open override var responseJSONObject: Any? { cacheJSON ?? super.responseJSONObject }

    // MARK: - 生命周期

    open override func start() {
        if ignoreCache {
            startWithoutCache()
            return
        }
        // 下载请求不参与缓存
        if resumableDownloadPath != nil {
            startWithoutCache()
            return
        }
        do {
            if try !loadCache() {
                startWithoutCache()
                return
            }
        } catch {
            MTLog.debug("load cache failed: \(error)")
            startWithoutCache()
            return
        }

        _dataFromCache = true
        DispatchQueue.main.async {
            self.requestCompletePreprocessor()
            self.requestCompleteFilter()
            self.delegate?.requestFinished(self)
            self.successCompletionBlock?(self)
            self.resumeContinuationIfNeeded()
            self.clearCompletionBlock()
        }
    }

    /// 跳过缓存发起请求。
    open func startWithoutCache() {
        clearCacheVariables()
        super.start()
    }

    // MARK: - 缓存读写

    /// 读取本地缓存。缓存不可用时抛出对应的 `MTRequestError`。
    @discardableResult
    open func loadCache() throws -> Bool {
        guard cacheTimeInSeconds() >= 0 else { throw MTRequestError.invalidCacheTime }
        guard loadCacheMetadata() else { throw MTRequestError.invalidMetadata }
        try validateCache()
        guard loadCacheData() else { throw MTRequestError.invalidCacheData }
        return true
    }

    /// 把响应数据写入缓存文件。
    open func saveResponseDataToCacheFile(_ data: Data?) {
        guard cacheTimeInSeconds() > 0, !isDataFromCache(), let data = data else { return }
        do {
            try data.write(to: URL(fileURLWithPath: cacheFilePath), options: .atomic)
            var metadata = MTCacheMetadata()
            metadata.version = cacheVersion()
            metadata.sensitiveDataString = cacheSensitiveData().map { String(describing: $0) }
            metadata.stringEncoding = UInt(MTUtils.stringEncoding(for: response).rawValue)
            metadata.creationDate = Date()
            metadata.appVersionString = MTUtils.appVersionString
            let encoded = try JSONEncoder().encode(metadata)
            try encoded.write(to: URL(fileURLWithPath: cacheMetadataFilePath), options: .atomic)
        } catch {
            MTLog.debug("save cache failed: \(error)")
        }
    }

    open override func requestCompletePreprocessor() {
        super.requestCompletePreprocessor()
        let networkData = super.responseData
        if writeCacheAsynchronously() {
            // 这里必须强引用 self：请求对象可能在写盘完成前就被释放，
            // 弱引用会导致缓存静默丢失（与 YTKNetwork 的 block 强引用行为保持一致）
            MTCacheWriterQueue.async {
                self.saveResponseDataToCacheFile(networkData)
            }
        } else {
            saveResponseDataToCacheFile(networkData)
        }
    }

    private func validateCache() throws {
        guard let metadata = cacheMetadata else { throw MTRequestError.invalidMetadata }

        let duration = -metadata.creationDate.timeIntervalSinceNow
        if duration < 0 || duration > TimeInterval(cacheTimeInSeconds()) {
            throw MTRequestError.expired
        }

        if metadata.version != cacheVersion() {
            throw MTRequestError.versionMismatch
        }

        let currentSensitive = cacheSensitiveData().map { String(describing: $0) }
        if metadata.sensitiveDataString != currentSensitive {
            throw MTRequestError.sensitiveDataMismatch
        }

        if metadata.appVersionString != MTUtils.appVersionString {
            throw MTRequestError.appVersionMismatch
        }
    }

    private func loadCacheMetadata() -> Bool {
        let path = cacheMetadataFilePath
        guard FileManager.default.fileExists(atPath: path) else { return false }
        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: path))
            cacheMetadata = try JSONDecoder().decode(MTCacheMetadata.self, from: data)
            return true
        } catch {
            MTLog.debug("load cache metadata failed: \(error)")
            return false
        }
    }

    private func loadCacheData() -> Bool {
        let path = cacheFilePath
        guard FileManager.default.fileExists(atPath: path) else { return false }
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return false }
        cacheData = data
        let encoding = String.Encoding(rawValue: cacheMetadata?.stringEncoding ?? String.Encoding.utf8.rawValue)
        cacheString = String(data: data, encoding: encoding)
        switch responseSerializerType() {
        case .http:
            return true
        case .json:
            guard let json = try? JSONSerialization.jsonObject(with: data, options: []) else { return false }
            cacheJSON = json
            return true
        case .xmlParser:
            cacheXML = XMLParser(data: data)
            return true
        }
    }

    private func clearCacheVariables() {
        cacheData = nil
        cacheString = nil
        cacheJSON = nil
        cacheXML = nil
        cacheMetadata = nil
        _dataFromCache = false
    }

    // MARK: - 缓存路径

    /// 缓存根目录。
    open var cacheBasePath: String {
        let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first?.path
            ?? NSTemporaryDirectory()
        var path = library + "/MTNetworkCache"
        for filter in MTNetworkConfig.shared.cacheDirPathFilters {
            path = filter.filterCacheDirPath(path, with: self)
        }
        createDirectoryIfNeeded(path)
        return path
    }

    /// 缓存文件名（请求方法 + 主机 + 路径 + 参数 的 MD5）。
    open var cacheFileName: String {
        let argument = cacheFileNameFilterForRequestArgument(requestArgument())
        let info = "Method:\(requestMethod().rawValue) Host:\(MTNetworkConfig.shared.baseUrl) Url:\(requestURL()) Argument:\(MTUtils.stableDescription(argument))"
        return MTUtils.md5(info)
    }

    /// 缓存文件路径。
    open var cacheFilePath: String { cacheBasePath + "/" + cacheFileName }

    /// 缓存元数据路径。
    open var cacheMetadataFilePath: String { cacheBasePath + "/" + cacheFileName + ".metadata" }

    private func createDirectoryIfNeeded(_ path: String) {
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) {
            if !isDirectory.boolValue {
                try? FileManager.default.removeItem(atPath: path)
                createDirectoryIfNeeded(path)
            }
            return
        }
        do {
            try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
            MTUtils.addDoNotBackupAttribute(path: path)
        } catch {
            MTLog.debug("create cache directory failed: \(error)")
        }
    }
}
