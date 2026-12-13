import XCTest
@testable import MTNetwork

/// 针对真实 HTTP 服务的集成测试。
///
/// 通过环境变量 `MTNETWORK_TEST_BASE_URL` 指定服务地址，未设置时跳过。
final class MTIntegrationTests: XCTestCase {

    private var cachePath: String = ""

    override func setUp() {
        super.setUp()
        cachePath = NSTemporaryDirectory() + "MTNetworkIntegration-\(UUID().uuidString)"
        MTNetworkConfig.shared.addCacheDirPathFilter(TemporaryCacheDirFilter(path: cachePath))
    }

    override func tearDown() {
        super.tearDown()
        MTNetworkConfig.shared.clearCacheDirPathFilters()
        MTNetworkConfig.shared.baseUrl = ""
        try? FileManager.default.removeItem(atPath: cachePath)
    }

    private func baseURL() throws -> URL {
        guard let raw = ProcessInfo.processInfo.environment["MTNETWORK_TEST_BASE_URL"] else {
            throw XCTSkip("未设置 MTNETWORK_TEST_BASE_URL，跳过集成测试")
        }
        return URL(string: raw)!
    }

    private func makeConfig() throws {
        MTNetworkConfig.shared.baseUrl = try baseURL().absoluteString
        MTNetworkConfig.shared.clearURLFilters()
    }

    func testGETRequest() async throws {
        try makeConfig()
        let request = IntegrationGetRequest()
        let result = await request.perform()
        XCTAssertNil(result.error)
        XCTAssertEqual(result.responseStatusCode, 200)
        let json = result.responseJSONObject as? [String: Any]
        XCTAssertEqual(json?["method"] as? String, "GET")
        XCTAssertTrue((json?["path"] as? String)?.contains("a=1") == true)
    }

    func testPOSTJSONRequest() async throws {
        try makeConfig()
        let request = IntegrationPostRequest()
        let result = await request.perform()
        XCTAssertNil(result.error)
        let json = result.responseJSONObject as? [String: Any]
        XCTAssertEqual(json?["method"] as? String, "POST")
        XCTAssertTrue((json?["body"] as? String)?.contains("\"name\"") == true)
    }

    func testCacheIsUsedOnSecondRequest() async throws {
        try makeConfig()
        let first = IntegrationCachedRequest()
        let firstResult = await first.perform()
        XCTAssertNil(firstResult.error)
        XCTAssertFalse(first.isDataFromCache())

        // 缓存写入是异步的，等它落盘
        try await Task.sleep(nanoseconds: 500_000_000)

        let second = IntegrationCachedRequest()
        let secondResult = await second.perform()
        XCTAssertNil(secondResult.error)
        XCTAssertTrue(second.isDataFromCache())
    }
}

final class IntegrationGetRequest: MTBaseRequest {
    override func requestMethod() -> MTRequestMethod { .get }
    override func requestURL() -> String { "/get" }
    override func requestArgument() -> Any? { ["a": 1] }
}

final class IntegrationPostRequest: MTBaseRequest {
    override func requestMethod() -> MTRequestMethod { .post }
    override func requestURL() -> String { "/post" }
    override func requestSerializerType() -> MTRequestSerializerType { .json }
    override func requestArgument() -> Any? { ["name": "abc"] }
}

final class IntegrationCachedRequest: MTRequest {
    override func requestMethod() -> MTRequestMethod { .get }
    override func requestURL() -> String { "/cached" }
    override func cacheTimeInSeconds() -> Int { 600 }
}
