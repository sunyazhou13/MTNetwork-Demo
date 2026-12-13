//
//  MTSecurityPolicy.swift
//  MTNetwork
//

import Foundation
import Alamofire

/// SSL 校验模式，对应 AFNetworking 的 `AFSSLPinningMode`。
public enum MTSSLPinningMode {
    /// 不做固定，仅使用系统信任
    case none
    /// 固定证书
    case certificate
    /// 固定公钥
    case publicKey
}

/// SSL 校验策略。
public struct MTSecurityPolicy {

    /// 校验模式。
    public var mode: MTSSLPinningMode
    /// 被固定的证书。
    public var pinnedCertificates: [SecCertificate]
    /// 被固定的公钥。
    public var pinnedPublicKeys: [SecKey]

    public init(mode: MTSSLPinningMode = .none,
                pinnedCertificates: [SecCertificate] = [],
                pinnedPublicKeys: [SecKey] = []) {
        self.mode = mode
        self.pinnedCertificates = pinnedCertificates
        self.pinnedPublicKeys = pinnedPublicKeys
    }

    /// 生成 Alamofire 的 `ServerTrustManager`。
    public func makeTrustManager() -> ServerTrustManager {
        switch mode {
        case .none:
            // 不固定：使用系统默认信任评估
            return ServerTrustManager(allHostsMustBeEvaluated: false, evaluators: [:])
        case .certificate:
            let evaluator = PinnedCertificatesTrustEvaluator(certificates: pinnedCertificates)
            return MTTrustManager(evaluator: evaluator)
        case .publicKey:
            let evaluator = PublicKeysTrustEvaluator(keys: pinnedPublicKeys)
            return MTTrustManager(evaluator: evaluator)
        }
    }
}

/// 对所有 host 使用同一个评估器的信任管理器。
final class MTTrustManager: ServerTrustManager {
    private let evaluator: ServerTrustEvaluating

    init(evaluator: ServerTrustEvaluating) {
        self.evaluator = evaluator
        super.init(allHostsMustBeEvaluated: false, evaluators: [:])
    }

    override func serverTrustEvaluator(forHost host: String) throws -> ServerTrustEvaluating? {
        evaluator
    }
}
