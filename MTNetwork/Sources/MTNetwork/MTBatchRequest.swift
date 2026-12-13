//
//  MTBatchRequest.swift
//  MTNetwork
//
//  批量请求，对应 YTKNetwork 的 `YTKBatchRequest`。
//

import Foundation

/// 批量请求：多个请求并发发出，全部成功才算成功，任意一个失败立即中断其余请求。
public final class MTBatchRequest {

    /// 参与批量请求的请求列表。
    public let requestArray: [MTRequest]

    /// 代理。
    public weak var delegate: MTBatchRequestDelegate?

    /// 全部成功时回调。
    public var successCompletionBlock: ((MTBatchRequest) -> Void)?

    /// 存在失败项时回调。
    public var failureCompletionBlock: ((MTBatchRequest) -> Void)?

    /// 业务标签。
    public var tag: Int = 0

    /// 插件列表。
    public var requestAccessories: [MTRequestAccessory]?

    /// 第一个失败的请求。
    public private(set) var failedRequest: MTRequest?

    private var finishedCount = 0
    private var continuation: CheckedContinuation<MTBatchRequest, Never>?
    private var continuationResumed = false

    public init(requestArray: [MTRequest]) {
        self.requestArray = requestArray
    }

    // MARK: - 回调

    /// 设置成功 / 失败回调。
    public func setCompletionBlock(success: ((MTBatchRequest) -> Void)? = nil,
                                   failure: ((MTBatchRequest) -> Void)? = nil) {
        successCompletionBlock = success
        failureCompletionBlock = failure
    }

    /// 清空回调。
    public func clearCompletionBlock() {
        successCompletionBlock = nil
        failureCompletionBlock = nil
    }

    /// 添加插件。
    public func addAccessory(_ accessory: MTRequestAccessory) {
        if requestAccessories == nil { requestAccessories = [] }
        requestAccessories?.append(accessory)
    }

    // MARK: - 生命周期

    /// 开始批量请求。
    public func start() {
        guard finishedCount == 0 else {
            MTLog.debug("batch request has already started")
            return
        }
        failedRequest = nil
        MTNetworkAgent.shared.addBatchRequest(self)
        toggleAccessoriesWillStart()
        for request in requestArray {
            request.delegate = self
            request.clearCompletionBlock()
            request.start()
        }
    }

    /// 停止批量请求。
    public func stop() {
        toggleAccessoriesWillStop()
        delegate = nil
        clearRequest()
        toggleAccessoriesDidStop()
        MTNetworkAgent.shared.removeBatchRequest(self)
    }

    /// 设置回调并开始。
    @discardableResult
    public func startWithCompletionBlock(success: ((MTBatchRequest) -> Void)? = nil,
                                          failure: ((MTBatchRequest) -> Void)? = nil) -> MTBatchRequest {
        setCompletionBlock(success: success, failure: failure)
        start()
        return self
    }

    /// 开始并等待结果（async/await）。
    @discardableResult
    public func perform() async -> MTBatchRequest {
        await withCheckedContinuation { (continuation: CheckedContinuation<MTBatchRequest, Never>) in
            self.continuation = continuation
            self.start()
        }
    }

    /// 所有请求的数据是否都来自缓存。
    public func isDataFromCache() -> Bool {
        requestArray.allSatisfy { $0.isDataFromCache() }
    }

    private func clearRequest() {
        for request in requestArray { request.stop() }
        clearCompletionBlock()
    }

    private func resumeContinuationIfNeeded() {
        guard let continuation = continuation, !continuationResumed else { return }
        continuationResumed = true
        self.continuation = nil
        continuation.resume(returning: self)
    }

    private func toggleAccessoriesWillStart() {
        requestAccessories?.forEach { $0.requestWillStart(self) }
    }

    private func toggleAccessoriesWillStop() {
        requestAccessories?.forEach { $0.requestWillStop(self) }
    }

    private func toggleAccessoriesDidStop() {
        requestAccessories?.forEach { $0.requestDidStop(self) }
    }
}

extension MTBatchRequest: MTRequestDelegate {

    public func requestFinished(_ request: MTBaseRequest) {
        finishedCount += 1
        guard finishedCount == requestArray.count else { return }
        toggleAccessoriesWillStop()
        delegate?.batchRequestFinished(self)
        successCompletionBlock?(self)
        resumeContinuationIfNeeded()
        clearCompletionBlock()
        toggleAccessoriesDidStop()
        MTNetworkAgent.shared.removeBatchRequest(self)
    }

    public func requestFailed(_ request: MTBaseRequest) {
        failedRequest = request as? MTRequest
        toggleAccessoriesWillStop()
        for item in requestArray { item.stop() }
        delegate?.batchRequestFailed(self)
        failureCompletionBlock?(self)
        resumeContinuationIfNeeded()
        clearCompletionBlock()
        toggleAccessoriesDidStop()
        MTNetworkAgent.shared.removeBatchRequest(self)
    }
}
