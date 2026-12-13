//
//  MTBaseRequest.swift
//  MTNetwork
//
//  请求基类，对应 YTKNetwork 的 `YTKBaseRequest`。
//

import Foundation
import Alamofire

/// 请求基类。
///
/// 所有请求都需要继承本类，并覆写需要的方法。每个请求对应一个对象（命令模式），
/// 这样可以把公共逻辑（缓存、版本号、插件回调）收敛到基类中。
open class MTBaseRequest {

    // MARK: - 子类覆写点

    /// 请求方法，默认 GET。
    open func requestMethod() -> MTRequestMethod { .get }

    /// 请求路径（相对 `baseUrl()`），若返回的是完整 URL 则直接使用。
    open func requestURL() -> String { "" }

    /// 请求参数。
    open func requestArgument() -> Any? { nil }

    /// 自定义请求头。
    open func requestHeaderFieldValueDictionary() -> [String: String]? { nil }

    /// 用户名密码数组，第一个为用户名、最后一个为密码，用于 Basic 认证。
    open func requestAuthorizationHeaderFieldArray() -> [String]? { nil }

    /// 请求序列化类型。
    open func requestSerializerType() -> MTRequestSerializerType { .http }

    /// 响应序列化类型。
    open func responseSerializerType() -> MTResponseSerializerType { .json }

    /// 超时时间（秒）。
    open func requestTimeoutInterval() -> TimeInterval { MTNetworkConfig.shared.timeoutInterval }

    /// 请求级服务器地址，优先于全局配置。
    open func baseUrl() -> String { "" }

    /// 请求级 CDN 地址，优先于全局配置。
    open func cdnUrl() -> String { "" }

    /// 是否使用 CDN。
    open func useCDN() -> Bool { false }

    /// 是否允许蜂窝网络。
    open func allowsCellularAccess() -> Bool { true }

    /// JSON 校验规则，结构见 `MTUtils.validateJSON(_:withValidator:)`。
    open func jsonValidator() -> Any? { nil }

    /// 状态码校验，默认 200...299。
    open func statusCodeValidator() -> Bool { (200...299).contains(responseStatusCode) }

    /// 完全自定义的请求，配置后 `requestURL()` 等参数会被忽略。
    open func buildCustomUrlRequest() -> URLRequest? { nil }

    /// 参与缓存文件名计算的参数过滤器。
    open func cacheFileNameFilterForRequestArgument(_ argument: Any?) -> Any? { argument }

    /// 请求优先级。
    open func requestPriority() -> MTRequestPriority { .default }

    // MARK: - 回调与插件

    /// 业务标签。
    public var tag: Int = 0

    /// 业务附加信息。
    public var userInfo: [AnyHashable: Any]?

    /// 代理。
    public weak var delegate: MTRequestDelegate?

    /// 成功回调。
    public var successCompletionBlock: ((MTBaseRequest) -> Void)?

    /// 失败回调。
    public var failureCompletionBlock: ((MTBaseRequest) -> Void)?

    /// 请求插件列表。
    public var requestAccessories: [MTRequestAccessory]?

    /// multipart 表单构造闭包。
    public var constructingBodyBlock: ((MultipartFormData) -> Void)?

    /// 断点续传的目标路径。设置后该请求会走下载流程，且不参与缓存。
    public var resumableDownloadPath: String?

    /// 上传进度回调。
    public var uploadProgressBlock: ((Progress) -> Void)?

    /// 下载进度回调。
    public var downloadProgressBlock: ((Progress) -> Void)?

    // MARK: - 响应信息

    /// 底层任务。
    public var requestTask: URLSessionTask? { _requestTask }

    /// 当前请求。
    public var currentRequest: URLRequest? { _requestTask?.currentRequest }

    /// 原始请求。
    public var originalRequest: URLRequest? { _requestTask?.originalRequest }

    /// 原始响应。
    public var response: HTTPURLResponse? { _response }

    /// 响应状态码。
    public var responseStatusCode: Int { _response?.statusCode ?? 0 }

    /// 响应头。
    public var responseHeaders: [AnyHashable: Any]? { _response?.allHeaderFields }

    /// 响应数据。
    open var responseData: Data? { _responseData }

    /// 响应字符串。
    open var responseString: String? { _responseString }

    /// 响应对象。
    open var responseObject: Any? { _responseObject }

    /// JSON 响应对象。
    open var responseJSONObject: Any? { _responseJSONObject }

    /// 错误信息。
    public var error: Error? { _error }

    /// 是否已取消。
    public var isCancelled: Bool { _requestTask?.state == .canceling }

    /// 是否正在执行。
    public var isExecuting: Bool { _requestTask?.state == .running }

    // MARK: - 内部状态

    var _requestTask: URLSessionTask?
    var _response: HTTPURLResponse?
    var _responseData: Data?
    var _responseString: String?
    var _responseObject: Any?
    var _responseJSONObject: Any?
    var _error: Error?

    private var continuation: CheckedContinuation<MTBaseRequest, Never>?
    private var continuationResumed = false

    // MARK: - 生命周期

    public init() {}

    /// 设置成功 / 失败回调。
    open func setCompletionBlock(success: ((MTBaseRequest) -> Void)? = nil,
                                 failure: ((MTBaseRequest) -> Void)? = nil) {
        successCompletionBlock = success
        failureCompletionBlock = failure
    }

    /// 清空回调，打破引用环。
    open func clearCompletionBlock() {
        successCompletionBlock = nil
        failureCompletionBlock = nil
        uploadProgressBlock = nil
    }

    /// 添加插件。
    open func addAccessory(_ accessory: MTRequestAccessory) {
        if requestAccessories == nil { requestAccessories = [] }
        requestAccessories?.append(accessory)
    }

    /// 发起请求。
    open func start() {
        toggleAccessoriesWillStart()
        MTNetworkAgent.shared.addRequest(self)
    }

    /// 取消请求。
    open func stop() {
        toggleAccessoriesWillStop()
        delegate = nil
        MTNetworkAgent.shared.cancelRequest(self)
        toggleAccessoriesDidStop()
    }

    /// 设置回调并发起请求。
    @discardableResult
    open func startWithCompletionBlock(success: ((MTBaseRequest) -> Void)? = nil,
                                        failure: ((MTBaseRequest) -> Void)? = nil) -> MTBaseRequest {
        setCompletionBlock(success: success, failure: failure)
        start()
        return self
    }

    /// 发起请求并等待结果（async/await 主路径）。
    ///
    /// 请求失败时不会抛出错误，结果保存在 `error` 属性中；需要抛错语义请使用
    /// `performThrowing()`。
    @discardableResult
    open func perform() async -> MTBaseRequest {
        await withCheckedContinuation { (continuation: CheckedContinuation<MTBaseRequest, Never>) in
            self.continuation = continuation
            self.start()
        }
    }

    /// 发起请求并等待结果，失败时抛出错误。
    @discardableResult
    open func performThrowing() async throws -> MTBaseRequest {
        let request = await perform()
        if let error = request.error { throw error }
        return request
    }

    // MARK: - 可覆写的钩子

    /// 请求成功后的预处理（写缓存等）。
    open func requestCompletePreprocessor() {}

    /// 请求成功后的过滤（可在回调前修改响应内容）。
    open func requestCompleteFilter() {}

    /// 请求失败后的预处理。
    open func requestFailedPreprocessor() {}

    /// 请求失败后的过滤。
    open func requestFailedFilter() {}

    // MARK: - 完成流程

    /// 请求成功收尾。
    func completeSuccess() {
        toggleAccessoriesWillStop()
        requestCompleteFilter()
        delegate?.requestFinished(self)
        successCompletionBlock?(self)
        resumeContinuationIfNeeded()
        clearCompletionBlock()
        toggleAccessoriesDidStop()
    }

    /// 请求失败收尾。
    func completeFailure() {
        toggleAccessoriesWillStop()
        requestFailedFilter()
        delegate?.requestFailed(self)
        failureCompletionBlock?(self)
        resumeContinuationIfNeeded()
        clearCompletionBlock()
        toggleAccessoriesDidStop()
    }

    /// 唤醒 async 调用方。
    func resumeContinuationIfNeeded() {
        guard let continuation = continuation, !continuationResumed else { return }
        continuationResumed = true
        self.continuation = nil
        continuation.resume(returning: self)
    }

    // MARK: - 插件回调

    func toggleAccessoriesWillStart() {
        requestAccessories?.forEach { $0.requestWillStart(self) }
    }

    func toggleAccessoriesWillStop() {
        requestAccessories?.forEach { $0.requestWillStop(self) }
    }

    func toggleAccessoriesDidStop() {
        requestAccessories?.forEach { $0.requestDidStop(self) }
    }

    // MARK: - 内部写入

    func setRequestTask(_ task: URLSessionTask?) { _requestTask = task }
    func setResponse(_ response: HTTPURLResponse?) { _response = response }
    func setResponseData(_ data: Data?) { _responseData = data }
    func setResponseString(_ string: String?) { _responseString = string }
    func setResponseObject(_ object: Any?) { _responseObject = object }
    func setResponseJSONObject(_ object: Any?) { _responseJSONObject = object }
    func setError(_ error: Error?) { _error = error }
}
