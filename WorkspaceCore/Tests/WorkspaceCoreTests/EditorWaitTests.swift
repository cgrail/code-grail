import XCTest
@testable import WorkspaceCore

final class EditorWaitTests: XCTestCase {
    private let stopped = #"[{"id":"ww-x","status":{"state":"stopped"}}]"#

    private func wait(_ runner: FakeRunner, answers: [Bool] = [false], timeout: TimeInterval = 60,
                      report: @escaping StartReport = { _ in }) async -> EditorWait {
        let answers = Answers(answers)
        return await ContainerManager(runner: runner).waitForEditor(Sample.spec, timeout: timeout, interval: 0,
                                                                    isReachable: { _ in answers.next() },
                                                                    report: report)
    }

    func testWaitReportsContainerOutputUntilTheEditorAnswers() async {
        let runner = FakeRunner()
        runner.on(["container", "logs"], output: "Firewall is active.\n")
        let (report, events) = eventRecorder()

        let result = await wait(runner, answers: [false, false, true], report: report)

        XCTAssertEqual(result, .reachable)
        XCTAssertEqual(events().first, .step(.editor))
        XCTAssertTrue(events().contains(.containerOutput("Firewall is active.")))
    }

    func testWaitReportsOnlyTheLastLines() async {
        let runner = FakeRunner()
        runner.on(["container", "logs"], output: (1...40).map { "line \($0)" }.joined(separator: "\n"))
        let (report, events) = eventRecorder()

        _ = await wait(runner, answers: [false, true], report: report)

        guard case .containerOutput(let output) = events().last else { return XCTFail("No container output") }
        XCTAssertTrue(output.hasPrefix("line 11\n"))
        XCTAssertTrue(output.hasSuffix("line 40"))
    }

    func testWaitShowsOutputAndBootLogOfAStoppedContainer() async {
        let runner = FakeRunner()
        runner.on(["container", "inspect"], output: stopped)
        runner.on(["container", "logs", "--boot"], output: "vminitd: started\n")
        runner.on(["container", "logs"], output: "ERROR: The firewall setup failed.\n")
        let (report, events) = eventRecorder()

        let result = await wait(runner, report: report)

        XCTAssertEqual(result, .stopped)
        XCTAssertEqual(events().last, .containerOutput(
            "ERROR: The firewall setup failed.\n\nBoot log of the container:\nvminitd: started"))
    }

    func testWaitSaysWhenAStoppedContainerWroteNothing() async {
        let runner = FakeRunner()
        runner.on(["container", "inspect"], output: stopped)
        let (report, events) = eventRecorder()

        _ = await wait(runner, report: report)

        XCTAssertEqual(events().last, .containerOutput("The container wrote no output."))
    }

    func testWaitStopsWhenTheContainerIsGone() async {
        let runner = FakeRunner()
        runner.on(["container", "inspect"], status: 1, errorOutput: "not found")
        let (report, events) = eventRecorder()

        let result = await wait(runner, report: report)

        XCTAssertEqual(result, .stopped)
        XCTAssertEqual(events().last, .containerOutput("The container is gone. The app could not read its output."))
    }

    func testWaitEndsAfterTheTimeout() async {
        let result = await wait(FakeRunner(), timeout: 0)
        XCTAssertEqual(result, .timedOut)
    }
    func testDownloadPageIsNotTheEditor() {
        let downloading = "The latest version of the Visual Studio Code Server is downloading, please wait a moment..."
        XCTAssertFalse(EditorWait.isEditorPage(status: 200, body: downloading))
        XCTAssertFalse(EditorWait.isEditorPage(status: 502, body: ""))
        XCTAssertTrue(EditorWait.isEditorPage(status: 200, body: "<!DOCTYPE html><html>workbench</html>"))
    }
}

final class ContainerRunStateTests: XCTestCase {
    func testReadsTheStateOfCurrentVersions() {
        XCTAssertEqual(ContainerRunState.parse(inspectOutput: #"[{"status":{"state":"stopped"}}]"#), .stopped)
    }

    func testReadsTheStateOfOlderVersions() {
        XCTAssertEqual(ContainerRunState.parse(inspectOutput: #"[{"status":"stopped"}]"#), .stopped)
    }

    func testOtherStatesCountAsRunning() {
        XCTAssertEqual(ContainerRunState.parse(inspectOutput: #"[{"status":{"state":"stopping"}}]"#), .running)
    }

    func testEmptyListMeansTheContainerIsMissing() {
        XCTAssertEqual(ContainerRunState.parse(inspectOutput: "[]"), .missing)
    }

    func testUnreadableOutputCountsAsRunning() {
        XCTAssertEqual(ContainerRunState.parse(inspectOutput: "not json"), .running)
    }
}

/// Gives the answers in order, then the last one again.
private final class Answers: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [Bool]

    init(_ values: [Bool]) { self.values = values }

    func next() -> Bool {
        lock.lock(); defer { lock.unlock() }
        return values.count > 1 ? values.removeFirst() : values[0]
    }
}
