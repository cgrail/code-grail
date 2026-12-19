import Foundation

/// The VS Code servers that `code serve-web` downloads to the shared folder `vscode-cli/serve-web`.
public enum ServerCache {
    /// Removes the server folders without `out/server-main.js`. A container that stops while the server
    /// downloads leaves such a folder, and `serve-web` then fails at each start until the folder is gone.
    /// A folder that changed in the last `minutes` stays, because another container can still download it.
    /// - Returns: the names of the removed folders.
    @discardableResult
    public static func removeBroken(in folder: String, now: Date = Date(), minutes: Double = 10,
                                    fileManager: FileManager = .default) -> [String] {
        let names = (try? fileManager.contentsOfDirectory(atPath: folder))?.filter { !$0.hasPrefix(".") } ?? []
        let broken = names.filter { name in
            let path = folder + "/" + name
            var isFolder: ObjCBool = false
            guard fileManager.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue,
                  !fileManager.fileExists(atPath: path + "/out/server-main.js") else { return false }
            return now.timeIntervalSince(lastChange(of: path, fileManager: fileManager)) >= minutes * 60
        }
        let removed = broken.filter { (try? fileManager.removeItem(atPath: folder + "/" + $0)) != nil }
        guard !removed.isEmpty else { return [] }
        // serve-web starts the first server of this list.
        let lru = folder + "/lru.json"
        if let data = fileManager.contents(atPath: lru),
           let list = try? JSONSerialization.jsonObject(with: data) as? [String],
           let updated = try? JSONSerialization.data(withJSONObject: list.filter { !removed.contains($0) }) {
            fileManager.createFile(atPath: lru, contents: updated)
        }
        return removed
    }

    /// The newest change of the folder and its direct subfolders: they change while a download unpacks.
    static func lastChange(of path: String, fileManager: FileManager) -> Date {
        let children = (try? fileManager.contentsOfDirectory(atPath: path)) ?? []
        return ([path] + children.map { path + "/" + $0 })
            .compactMap { (try? fileManager.attributesOfItem(atPath: $0))?[.modificationDate] as? Date }
            .max() ?? .distantPast
    }
}
