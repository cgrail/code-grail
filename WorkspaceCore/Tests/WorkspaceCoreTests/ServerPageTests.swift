import Network
import XCTest
@testable import WorkspaceCore

final class ServerPageTests: XCTestCase {
    func testOnlyServersThatTheAppSawStartAreNew() {
        XCTAssertEqual(ServerPage.new(servers: [3000], last: nil), [])
        XCTAssertEqual(ServerPage.new(servers: [3000, 5173], last: [3000]), [5173])
        XCTAssertEqual(ServerPage.new(servers: [], last: [3000]), [])
        XCTAssertEqual(ServerPage.new(servers: [5, 4, 3, 2, 1], last: []), [1, 2, 3])
    }

    func testOnlyAPageIsForTheBrowser() async throws {
        let page = try await answer("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: 0\r\n\r\n")
        XCTAssertTrue(page)
        let api = try await answer("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}")
        XCTAssertFalse(api)
        let database = try await answer("no web server\n")
        XCTAssertFalse(database)
    }

    func testARedirectIsAPageAndTheAppDoesNotFollowIt() async throws {
        // Port 1 has no server, so the answer would be `false` if the app followed the redirect.
        let redirect = try await answer("HTTP/1.1 302 Found\r\nLocation: http://127.0.0.1:1/\r\nContent-Length: 0\r\n\r\n")
        XCTAssertTrue(redirect)
    }

    func testAProjectOpensItsPages() throws {
        var settings = AppSettings.defaults
        XCTAssertFalse(settings.opensServerPages(projectPath: "/a"))
        settings.setOpensServerPages(true, projectPath: "/a")
        let saved = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertTrue(saved.opensServerPages(projectPath: "/a"))
        XCTAssertFalse(saved.opensServerPages(projectPath: "/b"))
        settings.setOpensServerPages(false, projectPath: "/a")
        XCTAssertFalse(settings.opensServerPages(projectPath: "/a"))
    }

    /// What the app says about a server that gives `text` as its answer.
    private func answer(_ text: String) async throws -> Bool {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: parameters)
        defer { listener.cancel() }
        let ready = expectation(description: "The server listens")
        listener.stateUpdateHandler = { if case .ready = $0 { ready.fulfill() } }
        listener.newConnectionHandler = { connection in
            connection.start(queue: .global())
            connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { _, _, _, _ in
                connection.send(content: Data(text.utf8), contentContext: .finalMessage, isComplete: true, completion: .idempotent)
            }
        }
        listener.start(queue: .global())
        await fulfillment(of: [ready], timeout: 5)
        return await ServerPage.exists(port: Int(try XCTUnwrap(listener.port).rawValue))
    }
}
