//
//  MTLog.swift
//  MTNetwork
//

import Foundation

/// 调试日志。只有在 DEBUG 构建且 `MTNetworkConfig.shared.debugLogEnabled` 为真时输出。
enum MTLog {
    static func debug(_ message: @autoclosure () -> String) {
        #if DEBUG
        if MTNetworkConfig.shared.debugLogEnabled {
            print("[MTNetwork] \(message())")
        }
        #endif
    }
}
