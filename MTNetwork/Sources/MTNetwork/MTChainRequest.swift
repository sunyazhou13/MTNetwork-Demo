//
//  MTChainRequest.swift
//  MTNetwork
//
//  链式请求，对应 YTKNetwork 的 `YTKChainRequest`。
//

import Foundation

/// 链式请求：后一个请求在前一个成功之后才会发出。
public final class MTChainRequest {

    /// 代理。
    public weak var delegate: MTChainRequestDelegate?

    /// 插件列表。
    public var requestAccessories: [MTRequestAccessory]?

    private var requestArray: [MTBaseRequest] = []
    private var requestCallbackArray: [(MTChainRequest, MTBaseRequest) -> Void] = []
    private var nextRequestIndex = 0
    private var continuation: CheckedContinuation<MTChainRequest, Never>?
    private var continuationResumed = false

    public init() {}

    /// 链中的请求列表。
    public var requests: [MTBaseRequest] { requestArray }

    /// 添加请求及其回调。回调在上一个请求成功后、当前请求发出前被调用。
    public func addRequest(_ request: MTBaseRequest,
                           callback: ((MTChainRequest, MTBaseRequest) -> Void)? = nil) {
        requestArray.append(request)
        requestCallbackArray.append(callback ?? { _, _ in })
    }

    /// 添加插件。
    public func addAccessory(_ accessory: MTRequestAccessory) {
        if requestAccessories == nil { requestAccessories = [] }
        requestAccessories?.append(accessory)
    }

    // MARK: - 生命周期

    /// 开始链式请求。
    public func start() {
        guard nextRequestIndex == 0 else {
            MTLog.debug("chain request has already started")
            return
        }
        guard !requestArray.isEmpty else {
            MTLog.debug("chain request array is empty")
            return
        }
        toggleAccessoriesWillStart()
        startNextRequest()
        MTNetworkAgent.shared.addChainRequest(self)
    }

    /// 停止链式请求。
    public func stop() {
        toggleAccessoriesWillStop()
        clearRequest()
        toggleAccessoriesDidStop()
        MTNetworkAgent.shared.removeChainRequest(self)
    }

    /// 开始并等待结果（async/await）。
    @discardableResult
    public func perform() async -> MTChainRequest {
        await withCheckedContinuation { (continuation: CheckedContinuation<MTChainRequest, Never>) in
            self.continuation = continuation
            self.start()
        }
    }

    @discardableResult
    private func startNextRequest() -> Bool {
        guard nextRequestIndex < requestArray.count else { return false }
        let request = requestArray[nextRequestIndex]
        nextRequestIndex += 1
        request.delegate = self
        request.clearCompletionBlock()
        request.start()
        return true
    }

    private func clearRequest() {
        let currentIndex = nextRequestIndex - 1
        if currentIndex >= 0, currentIndex < requestArray.count {
            requestArray[currentIndex].stop()
        }
        requestArray.removeAll()
        requestCallbackArray.removeAll()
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

extension MTChainRequest: MTRequestDelegate {

    public func requestFinished(_ request: MTBaseRequest) {
        let currentIndex = nextRequestIndex - 1
        if currentIndex >= 0, currentIndex < requestCallbackArray.count {
            requestCallbackArray[currentIndex](self, request)
        }
        guard !startNextRequest() else { return }
        toggleAccessoriesWillStop()
        delegate?.chainRequestFinished(self)
        resumeContinuationIfNeeded()
        toggleAccessoriesDidStop()
        MTNetworkAgent.shared.removeChainRequest(self)
    }

    public func requestFailed(_ request: MTBaseRequest) {
        toggleAccessoriesWillStop()
        delegate?.chainRequestFailed(self, failedBaseRequest: request)
        resumeContinuationIfNeeded()
        toggleAccessoriesDidStop()
        MTNetworkAgent.shared.removeChainRequest(self)
    }
}
