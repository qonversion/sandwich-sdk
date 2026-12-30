import Foundation
import Qonversion
import XCTest
@testable import QonversionSandwich

final class RemoteConfigBridgeTests: XCTestCase {
  private func config(_ json: String?, key: String? = nil) throws -> Qonversion.RemoteConfig {
    // Use Foundation containers as returned by the Objective-C SDK. A Swift dictionary
    // literal does not exercise the same bridging of nested NSNull values.
    let config = Qonversion.RemoteConfig()
    if let json = json {
      let payload = try JSONSerialization.jsonObject(with: Data(json.utf8))
      config.setValue(payload, forKey: "payload")
    }
    let source = Qonversion.RemoteConfigurationSource()
    source.setValue("source", forKey: "identifier")
    source.setValue("Default", forKey: "name")
    source.setValue(key, forKey: "contextKey")
    config.setValue(source, forKey: "source")
    return config
  }

  private let json = """
    {"direct":null,"nested":{"a":null,"list":[null,{"k":null,"str":"null"},false,{},[]]}}
    """

  private func checkPayload(_ data: [String: Any]) throws {
    let encoded = try JSONSerialization.data(withJSONObject: data)
    let decoded = try XCTUnwrap(try JSONSerialization.jsonObject(with: encoded) as? NSDictionary)
    let payload = try XCTUnwrap(decoded["payload"] as? NSDictionary)
    let expected = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? NSDictionary)
    XCTAssertEqual(payload, expected)
    XCTAssertNil(payload["absent"])
  }

  func testSinglePreservesNestedNullsButOmitsAbsentMetadata() throws {
    let result = try config(json).toBridgeData()
    try checkPayload(result)
    XCTAssertNil(result["experiment"])
    let source = try XCTUnwrap(result["source"] as? [String: Any])
    XCTAssertEqual(source["id"] as? String, "source")
    XCTAssertNil(source["contextKey"])
  }

  func testListPreservesOrderAndDistinguishesEmptyFromMissingPayload() throws {
    let list = Qonversion.RemoteConfigList()
    list.remoteConfigs = try [config("{}", key: "first"), config(json, key: "second"), config(nil)]
    let result = list.toBridgeData()
    let rows = try XCTUnwrap(result["remoteConfigs"] as? [[String: Any]])
    XCTAssertEqual(rows.count, 3)
    guard rows.count == 3 else { return }
    XCTAssertEqual((rows[0]["payload"] as? NSDictionary)?.count, 0)
    try checkPayload(rows[1])
    XCTAssertEqual((rows[1]["source"] as? [String: Any])?["contextKey"] as? String, "second")
    XCTAssertNil(rows[2]["payload"])
    XCTAssertTrue(JSONSerialization.isValidJSONObject(result))
  }
}
