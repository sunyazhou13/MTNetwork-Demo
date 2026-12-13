import SwiftUI

/// 单个使用示例卡片：代码 + 运行按钮 + 运行结果。
struct ExampleCard: View {

    let example: UsageExample

    @EnvironmentObject private var model: DemoViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(example.title)
                    .font(.headline)
                Spacer()
                Button {
                    Task { await model.run(example) }
                } label: {
                    if model.runningID == example.id {
                        ProgressView().controlSize(.mini)
                    } else {
                        Text("运行").font(.footnote.weight(.semibold))
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(model.runningID != nil)
            }

            Text(example.note)
                .font(.caption)
                .foregroundStyle(.secondary)

            CodeBlock(text: example.code)

            if let result = model.results[example.id] {
                VStack(alignment: .leading, spacing: 4) {
                    Text("运行结果")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(result)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.green)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}

/// 代码块。
struct CodeBlock: View {

    let text: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Text(text)
                .font(.system(size: 11, design: .monospaced))
                .textSelection(.enabled)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(.tertiarySystemFill))
        )
    }
}
