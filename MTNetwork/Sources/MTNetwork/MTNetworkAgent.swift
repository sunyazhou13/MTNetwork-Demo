//
//  MTNetworkAgent.swift
//  MTNetwork
//
//  请求调度器，对应 YTKNetwork 的 `YTKNetworkAgent`。
//

import Foundation
import Alamofire

/// 请求调度器。
public final class MTNetworkAgent {

    /// 全局单例。
    public static let shared = MTNetworkAgent()

    private struct Entry {
        let baseRequest: MTBaseRequest
        let alamofireRequest: Request
    }

    private var session: Session
    private let lock = NSLock()
    private var requestsRecord: [Int: Entry] = [:]
    private var batchRequests: [ObjectIdentifier: MTBatchRequest] = [:]
    private var chainRequests: [ObjectIdentifier: MTChainRequest] = [:]

    public init() {
        session = MTNetworkAgent.makeSession()
    }

    /// 重建 Session（修改了全局配置之后调用）。
    public func resetSession() {
        session = MTNetworkAgent.makeSession()
    }

    private static func makeSession() -> Session {
        let configuration = MTNetworkConfig.shared.sessionConfiguration ?? URLSessionConfiguration.default
        let trustManager = MTNetworkConfig.shared.securityPolicy?.makeTrustManager()
        return Session(configuration: configuration,
                       serverTrustManager: trustManager,
                       eventMonitors: [MTEventMonitor()])
    }

    // MARK: - URL

    /// 生成最终请求 URL。
    public func buildRequestURL(_ request: MTBaseRequest) -> String {
        var detailURL = request.requestURL()
        if let url = URL(string: detailURL), url.host != nil, url.scheme != nil {
            return detailURL
        }
        for filter in MTNetworkConfig.shared.urlFilters {
            detailURL = filter.filterURL(detailURL, with: request)
        }

        let baseURL: String
        if request.useCDN() {
            baseURL = request.cdnUrl().isEmpty ? MTNetworkConfig.shared.cdnUrl : request.cdnUrl()
        } else {
            baseURL = request.baseUrl().isEmpty ? MTNetworkConfig.shared.baseUrl : request.baseUrl()
        }

        guard !baseURL.isEmpty else { return detailURL }
        var base = baseURL
        if !base.hasSuffix("/") { base += "/" }
        guard let baseURLObject = URL(string: base),
              let fullURL = URL(string: detailURL, relativeTo: baseURLObject) else { return detailURL }
        return fullURL.absoluteString
    }

    // MARK: - 发送

    /// 发送请求。
    public func addRequest(_ request: MTBaseRequest) {
        let urlString = buildRequestURL(request)

        if let custom = request.buildCustomUrlRequest() {
            let dataRequest = session.request(custom)
            register(dataRequest, for: request)
            dataRequest.responseData { [weak self] response in
                self?.handle(dataResponse: response, for: request)
            }
            return
        }

        if let downloadPath = request.resumableDownloadPath {
            startDownload(request, urlString: urlString, downloadPath: downloadPath)
            return
        }

        if let bodyBlock = request.constructingBodyBlock {
            startMultipart(request, urlString: urlString, bodyBlock: bodyBlock)
            return
        }

        let dataRequest = session.request(makeURLRequest(request, urlString: urlString))
        register(dataRequest, for: request)
        if let progress = request.uploadProgressBlock {
            dataRequest.uploadProgress { progress($0) }
        }
        dataRequest.responseData { [weak self] response in
            self?.handle(dataResponse: response, for: request)
        }
    }

    /// 取消请求。
    public func cancelRequest(_ request: MTBaseRequest) {
        guard let task = request.requestTask else { return }
        if let downloadPath = request.resumableDownloadPath,
           let downloadRequest = alamofireRequest(for: request) as? DownloadRequest {
            downloadRequest.cancel(producingResumeData: true)
            if let resumeData = downloadRequest.resumeData,
               let tempURL = incompleteDownloadTempURL(for: downloadPath) {
                try? resumeData.write(to: tempURL, options: .atomic)
            }
        } else {
            task.cancel()
        }
        removeRequest(request)
        request.clearCompletionBlock()
    }

    /// 取消所有请求。
    public func cancelAllRequests() {
        lock.lock()
        let entries = Array(requestsRecord.values)
        lock.unlock()
        for entry in entries {
            entry.baseRequest.stop()
        }
    }

    // MARK: - 批量 / 链式请求登记

    /// 登记批量请求，保持强引用。
    public func addBatchRequest(_ request: MTBatchRequest) {
        lock.lock()
        batchRequests[ObjectIdentifier(request)] = request
        lock.unlock()
    }

    /// 移除批量请求。
    public func removeBatchRequest(_ request: MTBatchRequest) {
        lock.lock()
        batchRequests.removeValue(forKey: ObjectIdentifier(request))
        lock.unlock()
    }

    /// 登记链式请求，保持强引用。
    public func addChainRequest(_ request: MTChainRequest) {
        lock.lock()
        chainRequests[ObjectIdentifier(request)] = request
        lock.unlock()
    }

    /// 移除链式请求。
    public func removeChainRequest(_ request: MTChainRequest) {
        lock.lock()
        chainRequests.removeValue(forKey: ObjectIdentifier(request))
        lock.unlock()
    }

    // MARK: - 私有实现

    private func makeURLRequest(_ request: MTBaseRequest, urlString: String, encodeArguments: Bool = true) -> URLRequest {
        var urlRequest = URLRequest(url: URL(string: urlString) ?? URL(string: "https://mtnetwork.invalid")!)
        urlRequest.httpMethod = request.requestMethod().httpMethod.rawValue
        urlRequest.timeoutInterval = request.requestTimeoutInterval()
        urlRequest.allowsCellularAccess = request.allowsCellularAccess()

        if let headers = request.requestHeaderFieldValueDictionary() {
            for (key, value) in headers {
                urlRequest.setValue(value, forHTTPHeaderField: key)
            }
        }

        if let authorization = request.requestAuthorizationHeaderFieldArray(), authorization.count >= 2 {
            let username = authorization.first ?? ""
            let password = authorization.last ?? ""
            let token = Data("\(username):\(password)".utf8).base64EncodedString()
            urlRequest.setValue("Basic \(token)", forHTTPHeaderField: "Authorization")
        }

        if encodeArguments, let argument = request.requestArgument() {
            applyArgument(argument, to: &urlRequest, request: request)
        }

        return urlRequest
    }

    private func applyArgument(_ argument: Any, to urlRequest: inout URLRequest, request: MTBaseRequest) {
        let method = request.requestMethod()
        let isQuery = (method == .get || method == .head)

        switch request.requestSerializerType() {
        case .http:
            guard let parameters = argument as? [String: Any] else { return }
            let encoded = MTParameterEncoder.formEncode(parameters, forQuery: isQuery)
            guard !encoded.isEmpty else { return }
            if isQuery {
                appendQuery(encoded, to: &urlRequest)
            } else {
                urlRequest.httpBody = Data(encoded.utf8)
                urlRequest.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            }
        case .json:
            if isQuery {
                guard let parameters = argument as? [String: Any],
                      let data = try? JSONSerialization.data(withJSONObject: parameters, options: []),
                      let json = String(data: data, encoding: .utf8) else { return }
                appendQuery(json, to: &urlRequest)
            } else {
                guard let data = try? JSONSerialization.data(withJSONObject: argument, options: []) else { return }
                urlRequest.httpBody = data
                urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }
    }

    private func appendQuery(_ query: String, to urlRequest: inout URLRequest) {
        guard var urlString = urlRequest.url?.absoluteString else { return }
        urlString += (urlString.contains("?") ? "&" : "?") + query
        if let url = URL(string: urlString) {
            urlRequest.url = url
        }
    }

    private func startMultipart(_ request: MTBaseRequest, urlString: String, bodyBlock: (MultipartFormData) -> Void) {
        let formData = MultipartFormData()
        bodyBlock(formData)
        if let parameters = request.requestArgument() as? [String: Any] {
            for (key, value) in parameters {
                if let string = value as? String {
                    formData.append(Data(string.utf8), withName: key)
                } else if let data = value as? Data {
                    formData.append(data, withName: key)
                } else {
                    formData.append(Data(String(describing: value).utf8), withName: key)
                }
            }
        }
        let urlRequest = makeURLRequest(request, urlString: urlString, encodeArguments: false)
        let uploadRequest = session.upload(multipartFormData: formData, with: urlRequest)
        register(uploadRequest, for: request)
        if let progress = request.uploadProgressBlock {
            uploadRequest.uploadProgress { progress($0) }
        }
        uploadRequest.responseData { [weak self] response in
            self?.handle(dataResponse: response, for: request)
        }
    }

    private func startDownload(_ request: MTBaseRequest, urlString: String, downloadPath: String) {
        var urlRequest = makeURLRequest(request, urlString: urlString)
        urlRequest.httpMethod = "GET"

        let targetURL = resolveDownloadTarget(downloadPath, urlRequest: urlRequest)
        if FileManager.default.fileExists(atPath: targetURL.path) {
            try? FileManager.default.removeItem(at: targetURL)
        }

        let destination: DownloadRequest.Destination = { _, _ in (targetURL, .removePreviousFile) }
        var downloadRequest: DownloadRequest?
        if let tempURL = incompleteDownloadTempURL(for: downloadPath),
           let resumeData = try? Data(contentsOf: tempURL),
           MTUtils.validateResumeData(resumeData) {
            downloadRequest = session.download(resumingWith: resumeData, to: destination)
        }
        if downloadRequest == nil {
            downloadRequest = session.download(urlRequest, to: destination)
        }
        guard let downloadRequest = downloadRequest else { return }

        register(downloadRequest, for: request)
        if let progress = request.downloadProgressBlock {
            downloadRequest.downloadProgress { progress($0) }
        }
        downloadRequest.responseURL { [weak self] response in
            self?.handle(downloadResponse: response, for: request, downloadRequest: downloadRequest)
        }
    }

    private func resolveDownloadTarget(_ downloadPath: String, urlRequest: URLRequest) -> URL {
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: downloadPath, isDirectory: &isDirectory), isDirectory.boolValue {
            let fileName = urlRequest.url?.lastPathComponent ?? "download"
            return URL(fileURLWithPath: downloadPath).appendingPathComponent(fileName)
        }
        return URL(fileURLWithPath: downloadPath)
    }

    private func incompleteDownloadTempURL(for downloadPath: String) -> URL? {
        guard !downloadPath.isEmpty else { return nil }
        let folder = NSTemporaryDirectory() + "/MTNetworkIncomplete"
        try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        return URL(fileURLWithPath: folder + "/" + MTUtils.md5(downloadPath))
    }

    private func register(_ request: Request, for baseRequest: MTBaseRequest) {
        baseRequest.setRequestTask(request.task)
        lock.lock()
        requestsRecord[request.task?.taskIdentifier ?? -1] = Entry(baseRequest: baseRequest, alamofireRequest: request)
        lock.unlock()
    }

    private func alamofireRequest(for baseRequest: MTBaseRequest) -> Request? {
        lock.lock()
        defer { lock.unlock() }
        return requestsRecord.values.first(where: { $0.baseRequest === baseRequest })?.alamofireRequest
    }

    private func removeRequest(_ baseRequest: MTBaseRequest) {
        lock.lock()
        requestsRecord = requestsRecord.filter { $0.value.baseRequest !== baseRequest }
        lock.unlock()
    }

    private func handle(dataResponse: AFDataResponse<Data>, for request: MTBaseRequest) {
        let httpResponse = dataResponse.response as? HTTPURLResponse
        request.setResponse(httpResponse)

        var serializationError: Error?
        if let data = dataResponse.data {
            request.setResponseData(data)
            request.setResponseString(String(data: data, encoding: MTUtils.stringEncoding(for: httpResponse)))
            request.setResponseObject(data)
            switch request.responseSerializerType() {
            case .http:
                break
            case .json:
                do {
                    let json = try JSONSerialization.jsonObject(with: data, options: [])
                    request.setResponseObject(json)
                    request.setResponseJSONObject(json)
                } catch {
                    serializationError = error
                }
            case .xmlParser:
                request.setResponseObject(XMLParser(data: data))
            }
        }

        if let error = dataResponse.error {
            fail(request, with: error)
            return
        }
        if let serializationError = serializationError {
            fail(request, with: serializationError)
            return
        }
        if let validationError = validate(request) {
            fail(request, with: validationError)
            return
        }
        succeed(request)
    }

    private func handle(downloadResponse: AFDownloadResponse<URL>,
                         for request: MTBaseRequest,
                         downloadRequest: DownloadRequest) {
        let httpResponse = downloadResponse.response as? HTTPURLResponse
        request.setResponse(httpResponse)

        if let fileURL = downloadResponse.value {
            request.setResponseObject(fileURL)
        }

        if let error = downloadResponse.error {
            // 保存断点续传数据
            if let downloadPath = request.resumableDownloadPath,
               let resumeData = downloadRequest.resumeData,
               let tempURL = incompleteDownloadTempURL(for: downloadPath) {
                try? resumeData.write(to: tempURL, options: .atomic)
            }
            // 下载失败时把已经下载的内容读出来并清理临时文件
            if let fileURL = downloadResponse.value,
               FileManager.default.fileExists(atPath: fileURL.path) {
                if let data = try? Data(contentsOf: fileURL) {
                    request.setResponseData(data)
                    request.setResponseString(String(data: data, encoding: MTUtils.stringEncoding(for: httpResponse)))
                }
                try? FileManager.default.removeItem(at: fileURL)
            }
            request.setResponseObject(nil)
            fail(request, with: error)
            return
        }

        succeed(request)
    }

    private func validate(_ request: MTBaseRequest) -> Error? {
        if !request.statusCodeValidator() {
            return MTRequestError.invalidStatusCode
        }
        if let json = request.responseJSONObject, let validator = request.jsonValidator() {
            if !MTUtils.validateJSON(json, withValidator: validator) {
                return MTRequestError.invalidJSONFormat
            }
        }
        return nil
    }

    private func succeed(_ request: MTBaseRequest) {
        request.requestCompletePreprocessor()
        DispatchQueue.main.async { [weak self] in
            request.completeSuccess()
            // 请求结束后从记录表移除，避免调度器一直持有请求对象
            self?.removeRequest(request)
        }
    }

    private func fail(_ request: MTBaseRequest, with error: Error) {
        request.setError(error)
        request.requestFailedPreprocessor()
        DispatchQueue.main.async { [weak self] in
            request.completeFailure()
            self?.removeRequest(request)
        }
    }
}

/// 网络指标监控。
final class MTEventMonitor: EventMonitor {
    let monitorId = "MTNetworkEventMonitor"

    func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
        MTNetworkConfig.shared.collectingMetricsBlock?(session, task, metrics)
    }
}
