import SwiftUI

struct ContentView: View {

    @EnvironmentObject private var model: DemoViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 14) {
                    header
                    ForEach(model.examples) { example in
                        ExampleCard(example: example)
                    }
                    footer
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("MTNetwork 使用示例")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("清空") { model.clearResults() }
                        .font(.footnote)
                }
            }
        }
        .onAppear { model.start() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(model.baseURL == "启动中…" ? Color.orange : Color.green)
                    .frame(width: 8, height: 8)
                Text(model.baseURL)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Text("每个示例都可以点「运行」实际执行一遍。内置 mock 服务把请求原样回显，不依赖外网。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var footer: some View {
        Text("MTNetwork —— YTKNetwork 的 Swift 版本，底层 Alamofire，async/await 为主 + block 回调兼容。")
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
    }
}
