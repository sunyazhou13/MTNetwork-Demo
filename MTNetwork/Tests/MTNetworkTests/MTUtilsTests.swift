import XCTest
@testable import MTNetwork

final class MTUtilsTests: XCTestCase {

    func testMD5() {
        XCTAssertEqual(MTUtils.md5("hello"), "5d41402abc4b2a76b9719d911017c592")
        XCTAssertEqual(MTUtils.md5("MTNetwork").count, 32)
    }

    func testValidateJSONWithDictionaryValidator() {
        let json: [String: Any] = ["name": "abc", "age": 18, "tags": ["a", "b"]]
        let validator: [String: Any] = ["name": String.self, "age": Int.self, "tags": [String.self]]
        XCTAssertTrue(MTUtils.validateJSON(json, withValidator: validator))
    }

    func testValidateJSONRejectsWrongType() {
        let json: [String: Any] = ["name": 123]
        let validator: [String: Any] = ["name": String.self]
        XCTAssertFalse(MTUtils.validateJSON(json, withValidator: validator))
    }

    func testValidateJSONWithNSNullIsIgnored() {
        let json: [String: Any] = ["name": NSNull()]
        let validator: [String: Any] = ["name": String.self]
        XCTAssertTrue(MTUtils.validateJSON(json, withValidator: validator))
    }

    func testValidateJSONWithNestedDictionary() {
        let json: [String: Any] = ["user": ["id": 1, "name": "abc"]]
        let validator: [String: Any] = ["user": ["id": Int.self, "name": String.self]]
        XCTAssertTrue(MTUtils.validateJSON(json, withValidator: validator))
    }

    func testValidateResumeDataRejectsGarbage() {
        XCTAssertFalse(MTUtils.validateResumeData(nil))
        XCTAssertFalse(MTUtils.validateResumeData(Data([0x01, 0x02, 0x03])))
    }
}
