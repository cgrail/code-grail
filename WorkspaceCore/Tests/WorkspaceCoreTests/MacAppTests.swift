import XCTest
@testable import WorkspaceCore

final class MacAppTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("it's " + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    func testOffersXcodeOnlyForAnXcodeProjectOrASwiftPackage() throws {
        XCTAssertEqual(MacApp.available(for: root.path) { _ in true }.map(\.title), ["VS Code", "IntelliJ IDEA", "Kiri", "Ghostty"])
        XCTAssertEqual(MacApp.xcode.url(for: root.path).path, root.path)

        try Data().write(to: root.appendingPathComponent("Package.swift"))
        XCTAssertEqual(MacApp.available(for: root.path) { _ in true }.map(\.title), ["Xcode", "VS Code", "IntelliJ IDEA", "Kiri", "Ghostty"])
        XCTAssertEqual(MacApp.xcode.url(for: root.path).lastPathComponent, "Package.swift")

        try FileManager.default.createDirectory(at: root.appendingPathComponent("App.xcodeproj"), withIntermediateDirectories: true)
        XCTAssertEqual(MacApp.xcode.url(for: root.path).lastPathComponent, "App.xcodeproj")
        XCTAssertEqual(MacApp.vsCode.url(for: root.path).path, root.path)
    }

    func testOffersTerminalOnlyWithoutGhostty() {
        let installed: Set = ["com.microsoft.VSCode", "com.apple.Terminal"]
        XCTAssertEqual(MacApp.available(for: root.path) { !installed.isDisjoint(with: $0.bundleIDs) }.map(\.title), ["VS Code", "Terminal"])
        XCTAssertEqual(MacApp.available(for: root.path) { $0 == .ghostty }, [.ghostty])
        XCTAssertFalse(MacApp.available(for: root.path) { $0 != .xcode }.contains(.xcode))
    }

    func testOffersTheCommunityEditionOfIntelliJ() {
        let apps = MacApp.available(for: root.path) { $0.bundleIDs.contains("com.jetbrains.intellij.ce") }
        XCTAssertEqual(apps, [.intelliJ])
        XCTAssertEqual(MacApp.intelliJ.url(for: root.path).path, root.path)
    }

    func testTheTerminalScriptStartsTheShellInTheFolderAndDeletesItself() throws {
        let shell = root.appendingPathComponent("shell")
        try "#!/bin/sh\npwd -P\necho \"$@\"\n".write(to: shell, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: shell.path)
        let script = root.appendingPathComponent("open.command")
        try MacApp.terminalScript(path: root.path, shell: shell.path).write(to: script, atomically: true, encoding: .utf8)

        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [script.path]
        process.standardOutput = output
        try process.run()
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()

        XCTAssertTrue(text.hasSuffix("/" + root.lastPathComponent + "\n-l\n"), text)
        XCTAssertFalse(FileManager.default.fileExists(atPath: script.path))
    }
}
