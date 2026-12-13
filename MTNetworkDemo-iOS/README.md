# MTNetwork Demo (iOS)

MTNetwork 的 iOS 使用示例 App，SwiftUI 界面，双击 `MTNetworkDemo.xcodeproj` 即可打开运行。

## 它是什么

一份「怎么用这个库」的活文档：每一张卡片 = **一段用法代码** + **一个「运行」按钮** + **真实运行结果**。
点「运行」会真的发一次请求（打到 App 内置的 mock 服务），结果直接显示在卡片下方。

## 运行

1. 用 Xcode 打开 `MTNetworkDemo.xcodeproj`；
2. 选任意 iPhone 模拟器，⌘R。

工程通过本地包 `../MTNetwork` 依赖库本体，Alamofire 由 SPM 自动拉取。

> 依赖解析慢或失败？本工程与 `../MTNetwork` 都随包带了 `.swiftpm/configuration/mirrors.json`，
> 把 Alamofire 的 GitHub 地址指向 Gitee 官方镜像（全量 clone 从十几分钟降到 8 秒），
> tag 与官方仓库是同一个 commit，海外网络删掉该文件即可回到直连。详见 `../MTNetwork/README.md`。

## 八个示例

| # | 示例 | 演示的能力 |
|---|---|---|
| 1 | 全局配置 | `MTNetwork.config` / `MTNetwork.agent.resetSession()` |
| 2 | 普通 GET | `MTRequest` 覆写 + `await request.perform()` |
| 3 | POST + JSON | `requestSerializerType() == .json` |
| 4 | 本地缓存 | `cacheTimeInSeconds()` / `cacheVersion()` / `cacheSensitiveData()` |
| 5 | 批量请求 | `MTBatchRequest` |
| 6 | 链式请求 | `MTChainRequest.addRequest(_:callback:)` |
| 7 | 插件 + block 回调 | `MTRequestAccessory` / `startWithCompletionBlock` |
| 8 | URL 过滤器 | `MTURLFilter` |

## 内置 mock 服务

App 启动时会用 POSIX socket 起一个本地 HTTP 服务（随机端口），把收到的请求原样回显成 JSON，
所以不依赖外网也能演示；请求的真实 URL、查询参数、请求体、Content-Type 都能在结果里看到。

## 重新生成工程

工程由 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 的 `project.yml` 生成：

```bash
xcodegen generate
```
