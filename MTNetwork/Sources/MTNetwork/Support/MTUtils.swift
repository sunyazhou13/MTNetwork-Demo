//
//  MTUtils.swift
//  MTNetwork
//

import Foundation
import CryptoKit

/// 内部工具方法，移植自 YTKNetwork 的 `YTKNetworkUtils`。
enum MTUtils {

    /// 计算字符串的 MD5（十六进制小写）。
    static func md5(_ string: String) -> String {
        let digest = Insecure.MD5.hash(data: Data(string.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// 当前 App 的版本号（`CFBundleShortVersionString`）。
    static var appVersionString: String? {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
    }

    /// 根据响应头推断字符串编码。
    static func stringEncoding(for response: URLResponse?) -> String.Encoding {
        guard let name = response?.textEncodingName else { return .utf8 }
        let cfEncoding = CFStringConvertIANACharSetNameToEncoding(name as CFString)
        guard cfEncoding != kCFStringEncodingInvalidId else { return .utf8 }
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cfEncoding))
    }

    /// 标记目录不参与 iCloud 备份。
    static func addDoNotBackupAttribute(path: String) {
        var url = URL(fileURLWithPath: path)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        do {
            try url.setResourceValues(values)
        } catch {
            MTLog.debug("set do-not-backup attribute failed: \(error)")
        }
    }

    /// 校验断点续传数据是否可用。
    static func validateResumeData(_ data: Data?) -> Bool {
        guard let data = data, !data.isEmpty else { return false }
        let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        return plist is [String: Any]
    }

    /// 按规则校验 JSON，语义与 YTKNetwork 的 `+validateJSON:withValidator:` 一致。
    ///
    /// - Parameters:
    ///   - json: 待校验的 JSON 对象。
    ///   - validator: 规则。可以是 `[String: Any]`（字段 -> 规则）、`[Any]`（取首元素作为数组元素规则）
    ///     或 `Any.Type`（类型）。
    static func validateJSON(_ json: Any, withValidator validator: Any) -> Bool {
        if let dict = json as? [String: Any], let rules = validator as? [String: Any] {
            for (key, rule) in rules {
                guard let value = dict[key] else { continue }
                if value is [String: Any] || value is [Any] {
                    if !validateJSON(value, withValidator: rule) { return false }
                    continue
                }
                if value is NSNull { continue }
                if let expected = rule as? Any.Type {
                    if !matches(value, expected) { return false }
                }
            }
            return true
        }

        if let array = json as? [Any], let rules = validator as? [Any] {
            guard let rule = rules.first else { return true }
            for item in array {
                if !validateJSON(item, withValidator: rule) { return false }
            }
            return true
        }

        if let expected = validator as? Any.Type {
            return matches(json, expected)
        }

        return false
    }

    /// 生成与实例无关的稳定描述，用于计算缓存文件名。
    ///
    /// Swift `Dictionary` 的 `description` 顺序是不确定的，不同实例可能得到不同字符串，
    /// 会让缓存文件名每次都变。字典按 key 排序后展开，保证同一份参数永远得到同一个文件名。
    static func stableDescription(_ value: Any?) -> String {
        guard let value = value else { return "nil" }
        if let dictionary = value as? [String: Any] {
            let parts = dictionary.keys.sorted().map { key in
                "\(key): \(stableDescription(dictionary[key]))"
            }
            return "[" + parts.joined(separator: ", ") + "]"
        }
        if let array = value as? [Any] {
            return "[" + array.map { stableDescription($0) }.joined(separator: ", ") + "]"
        }
        return String(describing: value)
    }

    /// 判断值的类型是否符合期望类型，兼容 Swift 原生类型与 Foundation 类型的桥接。
    static func matches(_ value: Any, _ expected: Any.Type) -> Bool {
        let expectedName = String(describing: expected)
        if let expectedClass = NSClassFromString(expectedName), let object = value as? NSObject {
            return object.isKind(of: expectedClass)
        }
        let actualName = String(describing: type(of: value))
        if actualName == expectedName { return true }
        return actualName.hasSuffix("." + expectedName)
    }
}
