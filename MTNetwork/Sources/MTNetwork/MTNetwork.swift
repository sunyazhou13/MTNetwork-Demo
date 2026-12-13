//
//  MTNetwork.swift
//  MTNetwork
//

import Foundation

/// MTNetwork 入口。
///
/// 对应 YTKNetwork 的全局单例配置入口（`YTKNetworkConfig` / `YTKNetworkAgent`）。
public enum MTNetwork {

    /// 全局配置。
    public static var config: MTNetworkConfig { .shared }

    /// 请求调度器。
    public static var agent: MTNetworkAgent { .shared }
}
