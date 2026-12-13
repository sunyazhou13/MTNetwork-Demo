import Foundation

/// 一个使用示例：代码片段 + 说明 + 实际运行。
struct UsageExample: Identifiable {

    let id: String
    /// 标题
    let title: String
    /// 一句话说明
    let note: String
    /// 用法代码
    let code: String
    /// 真正执行的逻辑，返回可展示的结果
    let run: () async -> String
}
