import XCTest
@testable import WorkspaceCore

final class IdleTrackerTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_000_000)

    private func minutes(_ count: Double) -> Date {
        start.addingTimeInterval(count * 60)
    }

    func testEditorIsIdleAfterTheLimit() {
        var tracker = IdleTracker()
        tracker.markUsed("/a", at: start)
        XCTAssertEqual(tracker.idlePaths(at: minutes(29.9), minutes: 30, selectedPath: nil), [])
        XCTAssertEqual(tracker.idlePaths(at: minutes(30), minutes: 30, selectedPath: nil), ["/a"])
    }

    func testSelectedEditorIsNeverIdle() {
        var tracker = IdleTracker()
        tracker.markUsed("/a", at: start)
        tracker.markUsed("/b", at: start)
        XCTAssertEqual(tracker.idlePaths(at: minutes(90), minutes: 30, selectedPath: "/a"), ["/b"])
    }

    func testNewUseRestartsTheTime() {
        var tracker = IdleTracker()
        tracker.markUsed("/a", at: start)
        tracker.markUsed("/a", at: minutes(20))
        XCTAssertEqual(tracker.idlePaths(at: minutes(40), minutes: 30, selectedPath: nil), [])
    }

    func testZeroMinutesTurnsTheIdleStopOff() {
        var tracker = IdleTracker()
        tracker.markUsed("/a", at: start)
        XCTAssertEqual(tracker.idlePaths(at: minutes(600), minutes: 0, selectedPath: nil), [])
    }

    func testForgottenAndNilPathsAreNotIdle() {
        var tracker = IdleTracker()
        tracker.markUsed(nil, at: start)
        tracker.markUsed("/b", at: start)
        tracker.markUsed("/a", at: start)
        tracker.forget("/b")
        XCTAssertEqual(tracker.idlePaths(at: minutes(60), minutes: 30, selectedPath: nil), ["/a"])
    }
}
