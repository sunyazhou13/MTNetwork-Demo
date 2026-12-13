import Foundation
import XCTest
@testable import MTNetwork

/// 不发起真实网络请求的测试用请求。
final class FakeRequest: MTRequest {

    var shouldFail = false
    var fakeURL: String = "/fake"

    override func requestURL() -> String { fakeURL }

    override func start() {
        toggleAccessoriesWillStart()
        DispatchQueue.main.async {
            if self.shouldFail {
                self.setError(MTRequestError.requestFailed)
                self.completeFailure()
            } else {
                self.setResponse(HTTPURLResponse(url: URL(string: "https://mtnetwork.invalid/fake")!,
                                                 statusCode: 200,
                                                 httpVersion: "HTTP/1.1",
                                                 headerFields: nil))
                self.setResponseData(Data("{\"ok\":true}".utf8))
                self.setResponseString("{\"ok\":true}")
                self.setResponseObject(["ok": true])
                self.setResponseJSONObject(["ok": true])
                self.completeSuccess()
            }
        }
    }
}

/// 把缓存目录重定向到临时目录的过滤器。
final class TemporaryCacheDirFilter: MTCacheDirPathFilter {

    let path: String

    init(path: String) {
        self.path = path
    }

    func filterCacheDirPath(_ originPath: String, with request: MTBaseRequest) -> String {
        path
    }
}
