import XCTest
@testable import WorkspaceCore

final class ContainerStatsTests: XCTestCase {
    func testReadsStatsOfTheContainer() async {
        let runner = FakeRunner()
        runner.on(["container", "stats", "--no-stream", "--format", "json", "ww-a"], output: """
        [{"cpuUtilization":0.25,"memoryLimitBytes":4294967296,"memoryUsageBytes":1195487232,\
        "networkRxBytes":1088247,"networkTxBytes":32685368,"numProcesses":93}]
        """)
        let stats = await ContainerManager(runner: runner).stats(containerName: "ww-a")
        XCTAssertEqual(stats, ContainerStats(cpu: 0.25, memoryBytes: 1_195_487_232, memoryLimitBytes: 4_294_967_296,
                                             receivedBytes: 1_088_247, sentBytes: 32_685_368))
    }

    func testStoppedContainerHasNoStats() async {
        let runner = FakeRunner()
        runner.on(["container", "stats"], status: 1, errorOutput: "not found")
        let stats = await ContainerManager(runner: runner).stats(containerName: "ww-a")
        XCTAssertNil(stats)
        XCTAssertNil(ContainerStats.parse("not json"))
    }
}
