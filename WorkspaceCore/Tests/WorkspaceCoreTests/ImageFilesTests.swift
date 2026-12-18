import XCTest
@testable import WorkspaceCore

final class ImageFilesTests: XCTestCase {
    func testImageTagHasVersion() {
        XCTAssertEqual(ImageFiles.imageTag, "worktree-workspace:\(ImageFiles.version)")
    }

    func testFilesHaveNoIndentFromTheSwiftSource() {
        for (name, content) in ImageFiles.all {
            XCTAssertFalse(content.hasPrefix(" "), name)
        }
        XCTAssertTrue(ImageFiles.entrypoint.hasPrefix("#!/bin/bash"))
        XCTAssertTrue(ImageFiles.firewall.hasPrefix("#!/bin/bash"))
    }

    func testEntrypointDropsPrivilegesBeforeTheEditorStarts() {
        XCTAssertTrue(ImageFiles.entrypoint.contains("setpriv --reuid=dev"))
        XCTAssertTrue(ImageFiles.entrypoint.contains("--bounding-set=-all"))
        XCTAssertTrue(ImageFiles.entrypoint.contains("CLAUDE_CONFIG_DIR=/data/claude"))
    }

    func testAllowedHostsIncludeClaudeSignIn() {
        let hosts = ImageFiles.allowedHosts.split(separator: "\n").map(String.init)
        XCTAssertTrue(hosts.contains("api.anthropic.com"))
        XCTAssertTrue(hosts.contains("claude.ai"))
    }
}
