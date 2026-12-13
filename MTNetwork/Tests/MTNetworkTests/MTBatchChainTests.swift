import XCTest
@testable import MTNetwork

final class MTBatchChainTests: XCTestCase {

    func testBatchRequestSucceedsWhenAllSucceed() {
        let batch = MTBatchRequest(requestArray: [FakeRequest(), FakeRequest()])
        let expectation = expectation(description: "batch")
        batch.startWithCompletionBlock(success: { _ in expectation.fulfill() },
                                       failure: { _ in XCTFail("不应该失败") })
        waitForExpectations(timeout: 2)
        XCTAssertNil(batch.failedRequest)
    }

    func testBatchRequestFailsAndStopsOthers() {
        let failed = FakeRequest()
        failed.shouldFail = true
        let batch = MTBatchRequest(requestArray: [failed, FakeRequest()])
        let expectation = expectation(description: "batch")
        batch.startWithCompletionBlock(success: { _ in XCTFail("不应该成功") },
                                       failure: { _ in expectation.fulfill() })
        waitForExpectations(timeout: 2)
        XCTAssertNotNil(batch.failedRequest)
    }

    func testChainRequestRunsInOrder() {
        let chain = MTChainRequest()
        let first = FakeRequest()
        let second = FakeRequest()
        var order: [String] = []
        chain.addRequest(first) { _, request in order.append("callback-\(type(of: request))") }
        chain.addRequest(second)

        let expectation = expectation(description: "chain")
        final class Delegate: MTChainRequestDelegate {
            var onFinish: (() -> Void)?
            func chainRequestFinished(_ chainRequest: MTChainRequest) { onFinish?() }
        }
        let delegate = Delegate()
        delegate.onFinish = { expectation.fulfill() }
        chain.delegate = delegate
        chain.start()
        waitForExpectations(timeout: 2)
        XCTAssertEqual(order.count, 1)
    }

    func testChainRequestStopsOnFailure() {
        let chain = MTChainRequest()
        let failed = FakeRequest()
        failed.shouldFail = true
        chain.addRequest(failed)
        chain.addRequest(FakeRequest())

        let expectation = expectation(description: "chain")
        final class Delegate: MTChainRequestDelegate {
            var onFail: (() -> Void)?
            func chainRequestFailed(_ chainRequest: MTChainRequest, failedBaseRequest request: MTBaseRequest) {
                onFail?()
            }
        }
        let delegate = Delegate()
        delegate.onFail = { expectation.fulfill() }
        chain.delegate = delegate
        chain.start()
        waitForExpectations(timeout: 2)
    }
}
