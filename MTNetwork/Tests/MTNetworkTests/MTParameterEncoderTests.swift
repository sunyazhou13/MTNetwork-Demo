import XCTest
@testable import MTNetwork

final class MTParameterEncoderTests: XCTestCase {

    func testFormEncodeSortsKeys() {
        let encoded = MTParameterEncoder.formEncode(["b": 2, "a": 1], forQuery: true)
        XCTAssertEqual(encoded, "a=1&b=2")
    }

    func testFormEncodeNestedDictionary() {
        let encoded = MTParameterEncoder.formEncode(["user": ["name": "abc"]], forQuery: true)
        XCTAssertEqual(encoded, "user%5Bname%5D=abc")
    }

    func testFormEncodeArray() {
        let encoded = MTParameterEncoder.formEncode(["tag": ["a", "b"]], forQuery: true)
        XCTAssertEqual(encoded, "tag%5B%5D=a&tag%5B%5D=b")
    }

    func testPercentEncode() {
        XCTAssertEqual(MTParameterEncoder.percentEncode("a b"), "a%20b")
        XCTAssertEqual(MTParameterEncoder.percentEncode("a=b"), "a%3Db")
    }
}
