import XCTest
@testable import MTNetwork

final class MTCacheTests: XCTestCase {

    private var tempPath: String = ""

    override func setUp() {
        super.setUp()
        tempPath = NSTemporaryDirectory() + "MTNetworkCacheTests-\(UUID().uuidString)"
        MTNetworkConfig.shared.addCacheDirPathFilter(TemporaryCacheDirFilter(path: tempPath))
    }

    override func tearDown() {
        super.tearDown()
        MTNetworkConfig.shared.clearCacheDirPathFilters()
        try? FileManager.default.removeItem(atPath: tempPath)
    }

    func testCacheFileNameIsStableAcrossInstances() {
        // 缓存文件名必须与实例无关：Swift Dictionary 的 description 顺序不稳定，
        // 如果直接用它算 MD5，每次都会算出不同的文件名
        let first = CachedTestRequest()
        let second = CachedTestRequest()
        XCTAssertEqual(first.cacheFileName, second.cacheFileName)
        XCTAssertEqual(first.cacheFilePath, second.cacheFilePath)
        XCTAssertEqual(first.cacheMetadataFilePath, second.cacheMetadataFilePath)
    }

    func testCacheDataAndMetadataUseSameFileName() {
        let request = CachedTestRequest()
        XCTAssertEqual(request.cacheMetadataFilePath, request.cacheFilePath + ".metadata")
    }

    func testCacheRoundTrip() throws {
        let request = CachedTestRequest()
        request.setResponse(HTTPURLResponse(url: URL(string: "https://mtnetwork.invalid/x")!,
                                         statusCode: 200,
                                         httpVersion: "HTTP/1.1",
                                         headerFields: nil))
        request.saveResponseDataToCacheFile(Data("{\"name\":\"abc\"}".utf8))

        XCTAssertTrue(FileManager.default.fileExists(atPath: request.cacheFilePath))
        XCTAssertTrue(FileManager.default.fileExists(atPath: request.cacheMetadataFilePath))

        let reader = CachedTestRequest()
        XCTAssertTrue(try reader.loadCache())
        XCTAssertEqual(reader.responseString, "{\"name\":\"abc\"}")
        XCTAssertEqual((reader.responseJSONObject as? [String: Any])?["name"] as? String, "abc")
    }

    func testLoadCacheFailsWithoutMetadata() {
        let request = CachedTestRequest()
        XCTAssertThrowsError(try request.loadCache()) { error in
            XCTAssertEqual((error as? MTRequestError)?.code, MTRequestError.invalidMetadata.code)
        }
    }

    func testLoadCacheFailsWithInvalidCacheTime() {
        let request = NoCacheTestRequest()
        XCTAssertThrowsError(try request.loadCache()) { error in
            XCTAssertEqual((error as? MTRequestError)?.code, MTRequestError.invalidCacheTime.code)
        }
    }

    func testCacheVersionMismatchInvalidatesCache() throws {
        let request = CachedTestRequest()
        request.saveResponseDataToCacheFile(Data("{\"name\":\"abc\"}".utf8))

        let other = CachedTestRequest()
        other.cacheVersionOverride = 99
        XCTAssertThrowsError(try other.loadCache()) { error in
            XCTAssertEqual((error as? MTRequestError)?.code, MTRequestError.versionMismatch.code)
        }
    }

    func testCacheSensitiveDataMismatchInvalidatesCache() throws {
        let request = CachedTestRequest()
        request.saveResponseDataToCacheFile(Data("{\"name\":\"abc\"}".utf8))

        let other = CachedTestRequest()
        other.sensitiveDataOverride = "user-2"
        XCTAssertThrowsError(try other.loadCache()) { error in
            XCTAssertEqual((error as? MTRequestError)?.code, MTRequestError.sensitiveDataMismatch.code)
        }
    }
}

/// 带缓存的测试请求。
final class CachedTestRequest: MTRequest {
    var cacheVersionOverride: Int64?
    var sensitiveDataOverride: String?

    override func requestURL() -> String { "/cached" }
    override func cacheTimeInSeconds() -> Int { 3600 }
    override func cacheVersion() -> Int64 { cacheVersionOverride ?? 1 }
    override func cacheSensitiveData() -> Any? { sensitiveDataOverride }
}

/// 不缓存的测试请求。
final class NoCacheTestRequest: MTRequest {
    override func requestURL() -> String { "/nocache" }
    override func cacheTimeInSeconds() -> Int { -1 }
}
