//
//  MTRequestAccessory.swift
//  MTNetwork
//

import Foundation

/// 请求插件机制，对应 YTKNetwork 的 `YTKRequestAccessory` 协议。
///
/// 三个方法都有默认空实现，只需要覆写关心的部分。
public protocol MTRequestAccessory: AnyObject {
    /// 请求即将开始。
    func requestWillStart(_ request: Any)
    /// 请求即将结束（成功或失败都会触发）。
    func requestWillStop(_ request: Any)
    /// 请求已经结束。
    func requestDidStop(_ request: Any)
}

public extension MTRequestAccessory {
    func requestWillStart(_ request: Any) {}
    func requestWillStop(_ request: Any) {}
    func requestDidStop(_ request: Any) {}
}

/// 闭包式插件，对应 YTKNetwork 的 `YTKRequestEventAccessory`。
///
/// 三个闭包都是一次性的：触发之后自动置空。
open class MTRequestEventAccessory: MTRequestAccessory {

    /// 请求开始时触发。
    public var willStartBlock: ((Any) -> Void)?
    /// 请求结束时触发。
    public var willStopBlock: ((Any) -> Void)?
    /// 请求彻底结束后触发。
    public var didStopBlock: ((Any) -> Void)?

    public init() {}

    public func requestWillStart(_ request: Any) {
        willStartBlock?(request)
        willStartBlock = nil
    }

    public func requestWillStop(_ request: Any) {
        willStopBlock?(request)
        willStopBlock = nil
    }

    public func requestDidStop(_ request: Any) {
        didStopBlock?(request)
        didStopBlock = nil
    }
}
