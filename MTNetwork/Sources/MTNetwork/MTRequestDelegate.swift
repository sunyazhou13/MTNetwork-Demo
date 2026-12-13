//
//  MTRequestDelegate.swift
//  MTNetwork
//

import Foundation

/// 单个请求的回调协议，对应 `YTKRequestDelegate`。
public protocol MTRequestDelegate: AnyObject {
    /// 请求成功。
    func requestFinished(_ request: MTBaseRequest)
    /// 请求失败。
    func requestFailed(_ request: MTBaseRequest)
}

public extension MTRequestDelegate {
    func requestFinished(_ request: MTBaseRequest) {}
    func requestFailed(_ request: MTBaseRequest) {}
}

/// 批量请求的回调协议，对应 `YTKBatchRequestDelegate`。
public protocol MTBatchRequestDelegate: AnyObject {
    /// 批量请求全部成功。
    func batchRequestFinished(_ batchRequest: MTBatchRequest)
    /// 批量请求存在失败项。
    func batchRequestFailed(_ batchRequest: MTBatchRequest)
}

public extension MTBatchRequestDelegate {
    func batchRequestFinished(_ batchRequest: MTBatchRequest) {}
    func batchRequestFailed(_ batchRequest: MTBatchRequest) {}
}

/// 链式请求的回调协议，对应 `YTKChainRequestDelegate`。
public protocol MTChainRequestDelegate: AnyObject {
    /// 链式请求全部成功。
    func chainRequestFinished(_ chainRequest: MTChainRequest)
    /// 链式请求中断，`failedBaseRequest` 是第一个失败的请求。
    func chainRequestFailed(_ chainRequest: MTChainRequest, failedBaseRequest request: MTBaseRequest)
}

public extension MTChainRequestDelegate {
    func chainRequestFinished(_ chainRequest: MTChainRequest) {}
    func chainRequestFailed(_ chainRequest: MTChainRequest, failedBaseRequest request: MTBaseRequest) {}
}
