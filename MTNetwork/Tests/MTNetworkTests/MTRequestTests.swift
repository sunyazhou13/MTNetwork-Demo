import XCTest
@testable import MTNetwork

final class MTRequestTests: XCTestCase {

    override func tearDown() {
        super.tearDown()
        MTNetworkConfig.shared.baseUrl = ""
        MTNetworkConfig.shared.clearURLFilters()
        MTNetworkAgent.shared.resetSession()
    }

    func testBuildRequestURLUsesBaseURL() {
        MTNetworkConfig.shared.baseUrl = "https://api.example.com"
        let request = FakeRequest()
        request.fakeURL = "/v1/user"
        XCTAssertEqual(MTNetworkAgent.shared.buildRequestURL(request), "https://api.example.com/v1/user")
    }

    func testBuildRequestURLKeepsAbsoluteURL() {
        let request = FakeRequest()
        request.fakeURL = "https://other.example.com/x"
        XCTAssertEqual(MTNetworkAgent.shared.buildRequestURL(request), "https://other.example.com/x")
    }

    func testURLFilterIsApplied() {
        MTNetworkConfig.shared.baseUrl = "https://api.example.com"
        final class PrefixFilter: MTURLFilter {
            func filterURL(_ originURL: String, with request: MTBaseRequest) -> String {
                "/v2" + originURL
            }
        }
        MTNetworkConfig.shared.addURLFilter(PrefixFilter())
        let request = FakeRequest()
        request.fakeURL = "/user"
        XCTAssertEqual(MTNetworkAgent.shared.buildRequestURL(request), "https://api.example.com/v2/user")
    }

    func testAccessoryCallbacksFireInOrder() {
        final class Recorder: MTRequestAccessory {
            var events: [String] = []
            func requestWillStart(_ request: Any) { events.append("willStart") }
            func requestWillStop(_ request: Any) { events.append("willStop") }
            func requestDidStop(_ request: Any) { events.append("didStop") }
        }
        let request = FakeRequest()
        let recorder = Recorder()
        request.addAccessory(recorder)
        request.start()
        let expectation = expectation(description: "finished")
        request.successCompletionBlock = { _ in expectation.fulfill() }
        waitForExpectations(timeout: 2)
        XCTAssertEqual(recorder.events, ["willStart", "willStop", "didStop"])
    }

    func testAsyncPerformReturnsRequest() async {
        let request = FakeRequest()
        let result = await request.perform()
        XCTAssertNotNil(result.responseObject)
        XCTAssertNil(result.error)
    }

    func testAsyncPerformThrowsError() async {
        let request = FakeRequest()
        request.shouldFail = true
        do {
            _ = try await request.performThrowing()
            XCTFail("应该抛出错误")
        } catch {
            XCTAssertNotNil(error)
        }
    }
}
