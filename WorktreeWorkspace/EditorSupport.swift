import Foundation

/// Small system helpers for editor sessions: free ports, tokens and the wait for the editor.
enum EditorSupport {
    /// Asks the system for a free TCP port on 127.0.0.1.
    static func freePort() -> Int? {
        let socketHandle = socket(AF_INET, SOCK_STREAM, 0)
        guard socketHandle >= 0 else { return nil }
        defer { close(socketHandle) }

        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = 0
        address.sin_addr.s_addr = inet_addr("127.0.0.1")

        let bound = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(socketHandle, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bound == 0 else { return nil }

        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let named = withUnsafeMutablePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                getsockname(socketHandle, $0, &length)
            }
        }
        guard named == 0 else { return nil }
        return Int(UInt16(bigEndian: address.sin_port))
    }

    /// A random token for the connection between the web view and the editor.
    static func newToken() -> String {
        (0..<32).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined()
    }

    /// Waits until the editor answers. The first start downloads the VS Code server, so it can take minutes.
    static func waitUntilReachable(_ url: URL, timeout: TimeInterval = 300) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        var request = URLRequest(url: url)
        request.timeoutInterval = 3
        while Date() < deadline {
            if Task.isCancelled { return false }
            if let (_, response) = try? await URLSession.shared.data(for: request),
               let http = response as? HTTPURLResponse, http.statusCode < 500 {
                return true
            }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
        return false
    }
}
