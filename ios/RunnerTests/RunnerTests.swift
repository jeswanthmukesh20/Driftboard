import XCTest
import AppIntents
@testable import Runner

class RunnerTests: XCTestCase {
  @available(iOS 16.0, *)
  func testShortcutActionsRecordSelectedApp() async throws {
    let db = UserDefaults.standard
    let owner = UUID().uuidString
    let prior = db.string(forKey: "drift.shortcuts.owner")
    defer {
      ShortcutStore.detach(owner)
      for suffix in [".apps", ".clock"] {
        db.removeObject(forKey: "drift.shortcuts." + owner + suffix)
      }
      if let prior { db.set(prior, forKey: "drift.shortcuts.owner") }
    }
    ShortcutStore.configure(owner, names: ["Clock"])
    let options = try await TrackedQuery().suggestedEntities()
    let clock = try XCTUnwrap(options.first)
    XCTAssertEqual(clock.name, "Clock")
    let start = StartDriftboardSession()
    start.app = clock
    _ = try await start.perform()
    XCTAssertEqual(ShortcutStore.snapshot(owner)["active"] as? String, "Clock")
    try await Task.sleep(nanoseconds: 3_100_000_000)
    let end = EndDriftboardSession()
    end.app = clock
    _ = try await end.perform()
    let state = ShortcutStore.snapshot(owner)
    let days = try XCTUnwrap(state["days"] as? [String:Int])
    let seconds = days.values.reduce(0,+)
    XCTAssertGreaterThanOrEqual(seconds, 2)
    XCTAssertNil(state["active"])
    print("DRIFT_SHORTCUT Clock recorded \(seconds) seconds")
    _ = try await end.perform()
    XCTAssertEqual(ShortcutStore.snapshot(owner)["days"] as? [String:Int], days)
  }
}
