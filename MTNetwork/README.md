# MTNetwork

MTNetwork 是 [YTKNetwork](https://github.com/kanyun-inc/YTKNetwork)（猿题库 iOS 网络库）的 Swift 版本，
底层从 AFNetworking 换成 [Alamofire](https://github.com/Alamofire/Alamofire)。

设计目标：**API 形态与行为尽量与 YTKNetwork 一一对应**，迁移老代码基本只需要把 `YTK` 换成 `MT`；
同时提供 async/await 作为主路径，并保留 block 回调以兼容 YTKNetwork 的使用习惯。

## 依赖与网络（重要）

库依赖 Alamofire 5.12.2（MIT）。`Package.swift` 里保留的是官方地址：

```swift
.package(url: "https://github.com/Alamofire/Alamofire.git", .upToNextMinor(from: "5.12.2"))
```

但仓库里随包提供了一份 SPM 镜像配置 `.swiftpm/configuration/mirrors.json`，把 GitHub 指到 Gitee 官方镜像：

```json
{
  "object": [{
    "mirror": "https://gitee.com/mirrors/Alamofire.git",
    "original": "https://github.com/Alamofire/Alamofire.git"
  }],
  "version": 1
}
```

**为什么需要它**：SwiftPM 解析依赖时必须做**全量（非浅）clone**。Alamofire 全量历史有 2 万多个对象，
在直连 GitHub 受限、或走 GitHub 代理（约 30 KB/s）的网络里，全量 clone 要十几分钟，
Xcode 的 "Resolve Package Graph" 就会直接超时失败（就是你看到的「依赖包一直更新失败」）。

实测对比（同一台机器）：

| 源 | `ls-remote` | 全量 clone |
|---|---|---|
| GitHub 直连 | 连接被拒 | 失败 |
| GitHub 代理（gh-proxy） | 34 s | 十几分钟 |
| **Gitee 官方镜像** | **1 s** | **8 s** |

Gitee 镜像的 `5.12.2` tag 与官方仓库是**同一个 commit**（`bda9ed57d72988a3a2ada33d824583541f86eac6`），
`Package.resolved` 里记录的仍然是官方 GitHub 地址 —— 海外网络直接删掉这个 `mirrors.json` 即可回到直连。

## 安装

### Swift Package Manager

```swift
.package(url: "https://github.com/<your-org>/MTNetwork.git", from: "1.0.0")
```

```swift
.target(name: "YourApp", dependencies: [
    .product(name: "MTNetwork", package: "MTNetwork")
])
```

最低系统版本：iOS 13 / macOS 10.15 / tvOS 13 / watchOS 6（Alamofire 5.12 的要求）。

## 与 YTKNetwork 的对应关系

| YTKNetwork (ObjC) | MTNetwork (Swift) |
|---|---|
| `YTKBaseRequest` | `MTBaseRequest` |
| `YTKRequest`（带缓存） | `MTRequest` |
| `YTKNetworkAgent` | `MTNetworkAgent` |
| `YTKNetworkConfig` | `MTNetworkConfig` |
| `YTKBatchRequest` / Agent | `MTBatchRequest` |
| `YTKChainRequest` / Agent | `MTChainRequest` |
| `YTKRequestEventAccessory` | `MTRequestEventAccessory` |
| `YTKRequestAccessory`（协议） | `MTRequestAccessory`（协议） |
| `YTKRequestDelegate` | `MTRequestDelegate` |
| `YTKBatchRequestDelegate` | `MTBatchRequestDelegate` |
| `YTKChainRequestDelegate` | `MTChainRequestDelegate` |
| `YTKUrlFilterProtocol` | `MTURLFilter` |
| `YTKCacheDirPathFilterProtocol` | `MTCacheDirPathFilter` |
| `YTKRequestMethod` 等枚举 | `MTRequestMethod` 等枚举 |
| `YTKRequestCacheError` / `YTKRequestValidationError` | `MTRequestError` |

## 快速开始

### 1. 全局配置

```swift
import MTNetwork

MTNetwork.config.baseUrl = "https://api.example.com"
MTNetwork.config.debugLogEnabled = true
```

修改了 `sessionConfiguration`、`securityPolicy` 等底层配置后，重建一次 Session：

```swift
MTNetwork.agent.resetSession()
```

### 2. 定义请求

```swift
final class UserListRequest: MTRequest {
    override func requestMethod() -> MTRequestMethod { .get }
    override func requestURL() -> String { "/v1/users" }
    override func requestArgument() -> Any? { ["page": 1] }
}
```

### 3. 发起请求

async/await（推荐）：

```swift
let request = UserListRequest()
let result = await request.perform()

if let error = result.error {
    print("失败：\(error)")
} else {
    print("成功：\(String(describing: result.responseObject))")
}
```

需要抛错语义时用 `performThrowing()`：

```swift
let result = try await UserListRequest().performThrowing()
```

block 回调（与 YTKNetwork 一致）：

```swift
UserListRequest().startWithCompletionBlock(success: { request in
    print("成功：\(String(describing: request.responseObject))")
}, failure: { request in
    print("失败：\(String(describing: request.error))")
})
```

代理回调：

```swift
final class ViewModel: NSObject, MTRequestDelegate {
    func requestFinished(_ request: MTBaseRequest) { }
    func requestFailed(_ request: MTBaseRequest) { }
}
```

### Demo

仓库里带了两个自包含的演示，内置本地 mock 服务（不依赖外网），依次演示
普通 GET、JSON POST、本地缓存命中、批量请求、链式请求、插件 + block 回调。

**iOS App（Xcode 工程）**：双击 `MTNetworkDemo-iOS/MTNetworkDemo.xcodeproj` 即可运行，SwiftUI 界面，
底部六个按钮对应六种用法。

**命令行**：

```bash
swift run MTNetworkDemo
```

```
── 1. 普通 GET（async/await） ──
      状态码: 200
      响应:   {"method":"GET","path":"/v1/users?page=1&size=20", ...}

── 2. POST + JSON 请求体 ──
      响应:   {"method":"POST","body":"{\"name\":\"张三\",\"age\":18}", ...}

── 3. 本地缓存（30 秒有效） ──
      第一次请求来自网络: true
      第二次请求来自缓存: true

── 4. 批量请求 ──
      失败项: 无

── 5. 链式请求 ──
      链式回调：上一步返回 {...}
      链中请求数: 2

── 6. block 回调 + 插件机制 ──
      ↪︎ 插件: 请求开始
      ↪︎ 插件: 请求结束
      成功回调，状态码 200
```

### 4. 可覆写的方法

| 方法 | 默认值 | 说明 |
|---|---|---|
| `requestMethod()` | `.get` | HTTP 方法 |
| `requestURL()` | `""` | 请求路径，或完整 URL |
| `requestArgument()` | `nil` | 请求参数 |
| `requestHeaderFieldValueDictionary()` | `nil` | 自定义请求头 |
| `requestAuthorizationHeaderFieldArray()` | `nil` | Basic 认证的用户名密码 |
| `requestSerializerType()` | `.http` | `.http` 表单 / `.json` JSON |
| `responseSerializerType()` | `.json` | `.http` / `.json` / `.xmlParser` |
| `requestTimeoutInterval()` | 全局 60 秒 | 超时时间 |
| `baseUrl()` / `cdnUrl()` | `""` | 请求级地址，优先于全局配置 |
| `useCDN()` | `false` | 是否走 CDN |
| `allowsCellularAccess()` | `true` | 是否允许蜂窝网络 |
| `statusCodeValidator()` | `200...299` | 状态码校验 |
| `jsonValidator()` | `nil` | JSON 结构校验 |
| `buildCustomUrlRequest()` | `nil` | 完全自定义请求 |
| `cacheFileNameFilterForRequestArgument(_:)` | 原参数 | 参与缓存文件名的参数 |

## 缓存

缓存能力与 YTKNetwork 一致，由 `MTRequest` 的四个覆写点控制：

```swift
final class FeedRequest: MTRequest {
    override func cacheTimeInSeconds() -> Int { 60 * 10 }   // 有效期，-1 表示不缓存
    override func cacheVersion() -> Int64 { 3 }              // 版本号，变了旧缓存立即失效
    override func cacheSensitiveData() -> Any? { currentUserID }  // 敏感数据，变了旧缓存立即失效
}
```

- 缓存命中时不会发起网络请求，响应直接从磁盘读取；
- 过期、版本不匹配、敏感数据不匹配、App 版本变化，都会导致缓存失效并重新请求；
- `ignoreCache = true` 可以跳过缓存；
- `isDataFromCache()` 判断当前响应是否来自缓存；
- 缓存目录默认是 `Library/MTNetworkCache`，可以用 `MTCacheDirPathFilter` 改写；
- 缓存文件名是 `MD5(方法 + 主机 + 路径 + 参数)`，元数据存在同名 `.metadata` 文件里。

```swift
MTNetwork.config.addCacheDirPathFilter(MyCacheDirFilter())
```

## 批量请求

```swift
let batch = MTBatchRequest(requestArray: [UserListRequest(), ProfileRequest()])
await batch.perform()
if let failed = batch.failedRequest {
    print("失败于：\(failed)")
}
```

语义与 YTKNetwork 一致：全部成功才算成功；任意一个失败会立刻中断其余请求。

## 链式请求

```swift
let chain = MTChainRequest()
chain.addRequest(LoginRequest()) { chain, request in
    // 上一个请求成功后回调，可以决定接下来发什么
    if (request.responseObject as? [String: Any])?["token"] != nil {
        chain.addRequest(UserListRequest())
    }
}
await chain.perform()
```

## 插件机制

```swift
final class LoadingAccessory: MTRequestAccessory {
    func requestWillStart(_ request: Any) { showHUD() }
    func requestWillStop(_ request: Any) { hideHUD() }
}

let request = UserListRequest()
request.addAccessory(LoadingAccessory())
request.start()
```

也可以用闭包式插件：

```swift
request.startWithWillStart({ _ in showHUD() },
                       willStop: { _ in hideHUD() },
                       success: { _ in },
                       failure: { _ in })
```

## URL 过滤器

```swift
final class VersionFilter: MTURLFilter {
    func filterURL(_ originURL: String, with request: MTBaseRequest) -> String {
        originURL + "?v=2"
    }
}

MTNetwork.config.addURLFilter(VersionFilter())
```

## SSL 固定

```swift
MTNetwork.config.securityPolicy = MTSecurityPolicy(
    mode: .certificate,
    pinnedCertificates: certificates
)
MTNetwork.agent.resetSession()
```

支持 `.none`（系统信任）、`.certificate`（固定证书）、`.publicKey`（固定公钥）三种模式。

## 断点续传

```swift
let request = FileRequest()
request.resumableDownloadPath = NSTemporaryDirectory() + "big.zip"
request.downloadProgressBlock = { progress in print(progress.fractionCompleted) }
request.start()
```

取消下载时会保存续传数据，下次同一个 `resumableDownloadPath` 自动续传。

## 与 YTKNetwork 的差异

1. **底层换成 Alamofire**：没有 `AFHTTPSessionManager`，因此 `sessionConfiguration` 之外
   `AFSecurityPolicy` 的能力由 `MTSecurityPolicy` + `ServerTrustManager` 提供。
2. **请求优先级失效**：Alamofire 5.12 移除了 `Request.priority`，`MTRequestPriority` 保留为业务标记，
   不会真正改变 `URLSessionTask` 的调度优先级。
3. **缓存命中不触发 `willStart`**：这一点与 YTKNetwork 保持一致（YTKNetwork 的缓存分支不会调用 `super.start()`）。
4. **参数百分号编码**：表单参数中的 `[`、`]` 会被编码成 `%5B`、`%5D`，与 AFNetworking 的行为一致。
5. **JSON 序列化 + GET**：和 AFNetworking 一样，参数以 JSON 原文拼在 query 后面。
6. **新增**：`MTRequest.cacheType`、`MTRequest.perform()` / `performThrowing()`、
   `MTBatchRequest.perform()`、`MTChainRequest.perform()`、`MTRequestError`。

## 从 ObjC 移植时踩到的两个坑

写 demo 的时候实测出来的两个 Swift 特有问题，已在代码里修掉，这里记一笔：

1. **Swift `Dictionary` 的 `description` 顺序不稳定**，两个内容相同的字典实例可能打印出不同字符串。
   YTKNetwork 用 `参数描述` 参与缓存文件名的 MD5，直接照搬会导致缓存文件名每次都变，
   数据文件和元数据文件被写成两个不同的名字。MTNetwork 改用 `MTUtils.stableDescription(_:)`（字典按 key 排序）。
2. **异步写缓存必须强引用 `self`**。请求对象可能在写盘完成前就被释放，
   用 `[weak self]` 会让缓存静默丢失。MTNetwork 与 YTKNetwork 一致地强引用捕获。

## 目录结构

```
Sources/MTNetworkDemo/          可运行的演示程序（内置 mock 服务）
Sources/MTNetwork/
├── MTBaseRequest.swift          请求基类
├── MTRequest.swift              带缓存的请求
├── MTNetworkAgent.swift         请求调度器
├── MTNetworkConfig.swift        全局配置
├── MTBatchRequest.swift         批量请求
├── MTChainRequest.swift         链式请求
├── MTRequestAccessory.swift     插件机制
├── MTRequestDelegate.swift      回调协议
├── MTRequestFilter.swift        URL / 缓存目录过滤器
├── MTRequestEventAccessory.swift 一次性生命周期回调
├── MTSecurityPolicy.swift       SSL 固定
├── MTParameterEncoder.swift     参数编码
├── MTCacheMetadata.swift        缓存元数据
└── Support/                     枚举、错误、工具、日志
```

## 测试

```bash
swift test
```

集成测试需要本地 HTTP 服务，仓库里带了一个回显服务 `../Fixtures/server.py`，
通过环境变量指定地址，未设置时自动跳过：

```bash
python3 ../Fixtures/server.py 8765 &
MTNETWORK_TEST_BASE_URL=http://127.0.0.1:8765 swift test --filter MTIntegrationTests
```

## License

MIT
