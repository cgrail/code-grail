import Foundation

/// Finds out if a new server of a container has a page for the browser, like a web app and not a database.
public enum ServerPage {
    /// The ports of `servers` that had no server in the last report, the lowest first, and only some of them,
    /// so that a program cannot fill the browser with tabs.
    /// Without a last report the app did not see the servers start, for example when the app started after them.
    public static func new(servers: Set<Int>, last: Set<Int>?) -> [Int] {
        guard let last else { return [] }
        return Array(servers.subtracting(last).sorted().prefix(ContainerPortReport.maxOpenRequests))
    }

    /// Asks the server on `port` of the Mac for its start page. A program in the container answers, so the app
    /// reads only the head of the answer and does not follow a redirect to another address.
    /// The time limit is long, because a development server can build the page first.
    public static func exists(port: Int, configuration: URLSessionConfiguration = .ephemeral) async -> Bool {
        guard let url = URL(string: "http://127.0.0.1:\(port)/") else { return false }
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.setValue("text/html", forHTTPHeaderField: "Accept")
        let session = URLSession(configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        guard let (_, response) = try? await session.bytes(for: request) else { return false }
        return (response as? HTTPURLResponse).map(isPage) ?? false
    }

    /// A page is HTML, or a redirect, for example to a sign-in.
    static func isPage(_ response: HTTPURLResponse) -> Bool {
        (300..<400).contains(response.statusCode) || response.mimeType == "text/html"
    }

    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest) async -> URLRequest? { nil }
    }
}

extension AppSettings {
    /// `true` opens the page of each new server in the containers of the project in the browser, without a question.
    public func opensServerPages(projectPath: String) -> Bool { projectsOpeningServerPages.contains(projectPath) }

    public mutating func setOpensServerPages(_ opens: Bool, projectPath: String) {
        Self.set(opens, path: projectPath, in: &projectsOpeningServerPages)
    }
}
