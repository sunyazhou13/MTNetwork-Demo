//
//  MTRequestEventAccessory.swift
//  MTNetwork
//
//  一次性启动接口，对应 YTKNetwork 的 `startWithWillStart:willStop:success:failure:didStop:`。
//

import Foundation

extension MTBaseRequest {

    /// 带生命周期回调的启动方式。
    @discardableResult
    public func startWithWillStart(_ willStart: ((MTBaseRequest) -> Void)? = nil,
                                   willStop: ((MTBaseRequest) -> Void)? = nil,
                                   success: ((MTBaseRequest) -> Void)? = nil,
                                   failure: ((MTBaseRequest) -> Void)? = nil,
                                   didStop: ((MTBaseRequest) -> Void)? = nil) -> MTBaseRequest {
        let accessory = MTRequestEventAccessory()
        accessory.willStartBlock = willStart.map { block in
            { (object: Any) in
                if let request = object as? MTBaseRequest { block(request) }
            }
        }
        accessory.willStopBlock = willStop.map { block in
            { (object: Any) in
                if let request = object as? MTBaseRequest { block(request) }
            }
        }
        accessory.didStopBlock = didStop.map { block in
            { (object: Any) in
                if let request = object as? MTBaseRequest { block(request) }
            }
        }
        addAccessory(accessory)
        return startWithCompletionBlock(success: success, failure: failure)
    }
}

extension MTBatchRequest {

    /// 带生命周期回调的启动方式。
    @discardableResult
    public func startWithWillStart(_ willStart: ((MTBatchRequest) -> Void)? = nil,
                                   willStop: ((MTBatchRequest) -> Void)? = nil,
                                   success: ((MTBatchRequest) -> Void)? = nil,
                                   failure: ((MTBatchRequest) -> Void)? = nil,
                                   didStop: ((MTBatchRequest) -> Void)? = nil) -> MTBatchRequest {
        let accessory = MTRequestEventAccessory()
        accessory.willStartBlock = willStart.map { block in
            { (object: Any) in
                if let batch = object as? MTBatchRequest { block(batch) }
            }
        }
        accessory.willStopBlock = willStop.map { block in
            { (object: Any) in
                if let batch = object as? MTBatchRequest { block(batch) }
            }
        }
        accessory.didStopBlock = didStop.map { block in
            { (object: Any) in
                if let batch = object as? MTBatchRequest { block(batch) }
            }
        }
        addAccessory(accessory)
        return startWithCompletionBlock(success: success, failure: failure)
    }
}
