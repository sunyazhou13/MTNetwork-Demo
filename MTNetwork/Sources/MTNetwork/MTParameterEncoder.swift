//
//  MTParameterEncoder.swift
//  MTNetwork
//

import Foundation

/// 参数编码，行为对齐 AFNetworking 的 `AFHTTPRequestSerializer` / `AFJSONRequestSerializer`。
enum MTParameterEncoder {

    /// 表单编码（`application/x-www-form-urlencoded`）。
    ///
    /// - Parameters:
    ///   - parameters: 参数字典。
    ///   - forQuery: 为 true 时生成 query string，否则生成 body。
    static func formEncode(_ parameters: [String: Any], forQuery: Bool) -> String {
        var parts: [String] = []
        for key in parameters.keys.sorted() {
            guard let value = parameters[key] else { continue }
            append(key: key, value: value, into: &parts)
        }
        return parts.joined(separator: "&")
    }

    /// JSON 编码，返回请求体。
    static func jsonBody(_ parameters: Any) throws -> Data {
        try JSONSerialization.data(withJSONObject: parameters, options: [])
    }

    private static func append(key: String, value: Any, into parts: inout [String]) {
        if let dictionary = value as? [String: Any] {
            for nestedKey in dictionary.keys.sorted() {
                guard let nestedValue = dictionary[nestedKey] else { continue }
                append(key: "\(key)[\(nestedKey)]", value: nestedValue, into: &parts)
            }
            return
        }
        if let array = value as? [Any] {
            for item in array {
                append(key: "\(key)[]", value: item, into: &parts)
            }
            return
        }
        if let data = value as? Data {
            parts.append("\(percentEncode(key))=\(percentEncode(String(data: data, encoding: .utf8) ?? ""))")
            return
        }
        parts.append("\(percentEncode(key))=\(percentEncode(String(describing: value)))")
    }

    /// 百分号编码。
    static func percentEncode(_ string: String) -> String {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return string.addingPercentEncoding(withAllowedCharacters: allowed) ?? string
    }
}
