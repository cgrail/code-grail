import XCTest
@testable import WorkspaceCore

final class ContainerStatsTests: XCTestCase {
    func testReadsStatsOfTheEditorContainers() async {
        let runner = FakeRunner()
        runner.on(["container", "stats", "--no-stream", "--format", "json"], output: """
        [{"cpuUtilization":0.25,"id":"ww-a","memoryLimitBytes":4294967296,"memoryUsageBytes":1195487232,\
        "networkRxBytes":1088247,"networkTxBytes":32685368,"numProcesses":93},
         {"cpuUtilization":0.1,"id":"buildkit","memoryLimitBytes":1,"memoryUsageBytes":1,"networkRxBytes":1,"networkTxBytes":1}]
        """)
        let stats = await ContainerManager(runner: runner).stats()
        XCTAssertEqual(stats, ["ww-a": ContainerStats(cpu: 0.25, memoryBytes: 1_195_487_232, memoryLimitBytes: 4_294_967_296,
                                                      receivedBytes: 1_088_247, sentBytes: 32_685_368)])
    }

    func testFailedStatsGiveNothing() async {
        let runner = FakeRunner()
        runner.on(["container", "stats"], status: 1, errorOutput: "the service does not run")
        let stats = await ContainerManager(runner: runner).stats()
        XCTAssertNil(stats)
        XCTAssertNil(ContainerStats.parse("not json"))
    }
}

final class ContainerUsageTests: XCTestCase {
    private func stats(received: Int64, sent: Int64 = 0, cpu: Double = 0) -> ContainerStats {
        ContainerStats(cpu: cpu, memoryBytes: 0, memoryLimitBytes: 0, receivedBytes: received, sentBytes: sent)
    }

    func testTodayAddsTheDataAlsoAcrossARestartOfTheContainer() {
        var usage = ContainerUsage()
        usage.record(["ww-a": stats(received: 100, sent: 10)], day: "2026-12-19")
        usage.record(["ww-a": stats(received: 150, sent: 30)], day: "2026-12-19")
        usage.record(["ww-a": stats(received: 40, sent: 5)], day: "2026-12-19")
        XCTAssertEqual(usage.today["ww-a"], ContainerUsage.Traffic(received: 190, sent: 35))
    }

    func testANewDayStartsAtZero() {
        var usage = ContainerUsage()
        usage.record(["ww-a": stats(received: 100)], day: "2026-12-19")
        usage.record(["ww-a": stats(received: 130)], day: "2026-12-20")
        XCTAssertEqual(usage.today["ww-a"], ContainerUsage.Traffic(received: 30, sent: 0))
    }

    func testAStoppedContainerStartsAgainAtZeroAndLosesItsSamples() {
        var usage = ContainerUsage()
        usage.record(["ww-a": stats(received: 100)], day: "2026-12-19")
        usage.record([:], day: "2026-12-19")
        XCTAssertNil(usage.samples["ww-a"])
        usage.record(["ww-a": stats(received: 120)], day: "2026-12-19")
        XCTAssertEqual(usage.today["ww-a"]?.received, 220)
    }

    func testKeepsTheNewestSamples() {
        var usage = ContainerUsage()
        for index in 0..<(ContainerUsage.sampleCount + 5) {
            usage.record(["ww-a": stats(received: 0, cpu: Double(index))], day: "2026-12-19")
        }
        XCTAssertEqual(usage.samples["ww-a"]?.count, ContainerUsage.sampleCount)
        XCTAssertEqual(usage.samples["ww-a"]?.last?.cpu, Double(ContainerUsage.sampleCount + 4))
    }

    func testSavesTheDataOfTheDayButNotTheSamples() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "/usage.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var usage = ContainerUsage()
        usage.record(["ww-a": stats(received: 100)], day: "2026-12-19")
        try usage.save(to: url)

        var loaded = ContainerUsage.load(from: url)
        XCTAssertEqual(loaded.today, usage.today)
        XCTAssertTrue(loaded.samples.isEmpty)
        // The saved counters keep a running container from counting its data twice.
        loaded.record(["ww-a": stats(received: 130)], day: "2026-12-19")
        XCTAssertEqual(loaded.today["ww-a"]?.received, 130)
        XCTAssertEqual(ContainerUsage.load(from: url.appendingPathExtension("missing")), ContainerUsage())
    }

    func testDayUsesTheCalendarOfTheMac() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        // 23:30 UTC is already the next day in Berlin.
        XCTAssertEqual(ContainerUsage.day(of: Date(timeIntervalSince1970: 1_797_723_000), calendar: calendar), "2026-12-20")
    }
}
