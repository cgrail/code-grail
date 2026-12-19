import XCTest
@testable import WorkspaceCore

final class ServerCacheTests: XCTestCase {
    func testRemovesOnlyOldBrokenServersAndUpdatesTheList() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString).path
        defer { try? fm.removeItem(atPath: folder) }
        for name in ["good", "broken", "downloading"] {
            try fm.createDirectory(atPath: folder + "/\(name)/out/vs", withIntermediateDirectories: true)
        }
        fm.createFile(atPath: folder + "/good/out/server-main.js", contents: Data())
        try fm.createDirectory(atPath: folder + "/.locks", withIntermediateDirectories: true)
        fm.createFile(atPath: folder + "/lru.json", contents: Data(#"["broken","good","downloading"]"#.utf8))
        let old = Date().addingTimeInterval(-3600)
        for path in ["/broken", "/broken/out", "/good", "/good/out"] {
            try fm.setAttributes([.modificationDate: old], ofItemAtPath: folder + path)
        }

        let removed = ServerCache.removeBroken(in: folder)

        XCTAssertEqual(removed, ["broken"])
        XCTAssertEqual(Set(try fm.contentsOfDirectory(atPath: folder)), [".locks", "good", "downloading", "lru.json"])
        let list = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: folder + "/lru.json"))) as? [String]
        XCTAssertEqual(list, ["good", "downloading"])
        XCTAssertEqual(ServerCache.removeBroken(in: folder + "/missing"), [])
    }
}
