import Foundation
import WorkspaceCore

/// Runs command-line tools with `Process`. Apps started from the Finder get a short search path,
/// so this runner adds the usual install folders of `container` and Homebrew.
struct ProcessRunner: CommandRunner {
    static let searchPath = "/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"

    func run(_ tool: String, _ arguments: [String]) async throws -> CommandResult {
        try await runInBackground(tool, arguments, onOutput: nil)
    }

    func run(_ tool: String, _ arguments: [String],
             onOutput: @escaping @Sendable (String) -> Void) async throws -> CommandResult {
        try await runInBackground(tool, arguments, onOutput: onOutput)
    }

    private func runInBackground(_ tool: String, _ arguments: [String],
                                 onOutput: (@Sendable (String) -> Void)?) async throws -> CommandResult {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    continuation.resume(returning: try Self.runBlocking(tool, arguments, onOutput: onOutput))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func runBlocking(_ tool: String, _ arguments: [String],
                                    onOutput: (@Sendable (String) -> Void)?) throws -> CommandResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [tool] + arguments
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = searchPath
        process.environment = environment
        process.standardInput = FileHandle.nullDevice

        let output = Pipe()
        let errorOutput = Pipe()
        process.standardOutput = output
        process.standardError = errorOutput
        try process.run()

        // Read the error pipe on a second thread, so that a full pipe cannot block the process.
        var errorData = Data()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global().async {
            errorData = read(errorOutput.fileHandleForReading, onOutput: onOutput)
            group.leave()
        }
        let outputData = read(output.fileHandleForReading, onOutput: onOutput)
        group.wait()
        process.waitUntilExit()

        return CommandResult(status: process.terminationStatus,
                             output: String(decoding: outputData, as: UTF8.self),
                             errorOutput: String(decoding: errorData, as: UTF8.self))
    }

    /// Reads until the end. With `onOutput`, it gives each part of the output to it while the command runs.
    private static func read(_ handle: FileHandle, onOutput: (@Sendable (String) -> Void)?) -> Data {
        guard let onOutput else { return handle.readDataToEndOfFile() }
        var data = Data()
        while true {
            let chunk = handle.availableData
            if chunk.isEmpty { return data }
            data.append(chunk)
            onOutput(String(decoding: chunk, as: UTF8.self))
        }
    }
}
