import Foundation
import Security
import WorkspaceCore

/// Small system helpers for editor sessions: free ports, tokens and the check if the editor answers.
enum EditorSupport {
    /// `~/.claude` of the Mac, with the copy of its settings in
    /// `~/Library/Application Support/CodeGrail/claude-settings`.
    static func hostClaude() throws -> HostClaude {
        try HostClaude.prepare(claudeDir: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude"),
                               stagingDir: AppFolders.applicationSupport.appendingPathComponent("claude-settings"))
    }

    /// Tells if no program listens on `port` of 127.0.0.1.
    static func isFree(_ port: Int) -> Bool { bindable(port: port) != nil }

    /// Asks the system for a free TCP port on 127.0.0.1.
    static func freePort() -> Int? { bindable(port: 0) }

    /// Binds a socket to `port` of 127.0.0.1, 0 for any port, and returns the bound port, or `nil` when it is in use.
    private static func bindable(port: Int) -> Int? {
        let socketHandle = socket(AF_INET, SOCK_STREAM, 0)
        guard socketHandle >= 0 else { return nil }
        defer { close(socketHandle) }

        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = UInt16(port).bigEndian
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

    /// Tells if the editor answers at `url` and the VS Code server is ready.
    static func isReachable(_ url: URL) async -> Bool {
        var request = URLRequest(url: url)
        request.timeoutInterval = 3
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse else { return false }
        return EditorWait.isEditorPage(status: http.statusCode, body: String(decoding: data, as: UTF8.self))
    }
}

/// Keeps the git token for pushes from the containers in the Keychain of the Mac user.
enum GitTokenStore {
    static let service = "de.grails.CodeGrail.git-token"
    /// The service name up to version 0.3, when the app was named Worktree Workspace.
    static let oldService = "de.grails.WorktreeWorkspace.git-token"

    private static func query(_ service: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
    }

    private static var baseQuery: [String: Any] { query(service) }

    /// The saved token. A token of the old app name moves to the new name.
    static func load() -> String? {
        if let token = load(service: service) { return token }
        guard let old = load(service: oldService), save(old) else { return nil }
        SecItemDelete(query(oldService) as CFDictionary)
        return old
    }

    private static func load(service: String) -> String? {
        var query = query(service)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data, !data.isEmpty else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    /// Replaces the saved token. Returns `false` when the Keychain refuses it.
    static func save(_ token: String) -> Bool {
        delete()
        var attributes = baseQuery
        attributes[kSecValueData as String] = Data(token.utf8)
        return SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess
    }

    static func delete() {
        SecItemDelete(baseQuery as CFDictionary)
    }
}
