import Foundation

public struct CommandResult: Equatable, Sendable {
    public let status: Int32
    public let output: String
    public let errorOutput: String

    public init(status: Int32, output: String, errorOutput: String = "") {
        self.status = status
        self.output = output
        self.errorOutput = errorOutput
    }

    public var succeeded: Bool { status == 0 }
}

public struct CommandError: Error, Equatable, LocalizedError {
    public let command: String
    public let result: CommandResult

    public init(command: String, result: CommandResult) {
        self.command = command
        self.result = result
    }

    public var errorDescription: String? {
        let detail = result.errorOutput.isEmpty ? result.output : result.errorOutput
        let trimmed = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(command) failed with status \(result.status): \(trimmed)"
    }
}

/// Runs a command-line tool. The app uses a `Process` implementation; tests use a fake.
public protocol CommandRunner: Sendable {
    /// Runs `tool` (a name that is looked up in the search path) with `arguments`.
    func run(_ tool: String, _ arguments: [String]) async throws -> CommandResult
    /// Runs the command and gives its output and error output to `onOutput` while it runs.
    func run(_ tool: String, _ arguments: [String],
             onOutput: @escaping @Sendable (String) -> Void) async throws -> CommandResult
}

extension CommandRunner {
    /// Gives all output at the end. Runners that can read output while the command runs replace this.
    public func run(_ tool: String, _ arguments: [String],
                    onOutput: @escaping @Sendable (String) -> Void) async throws -> CommandResult {
        let result = try await run(tool, arguments)
        onOutput(result.output + result.errorOutput)
        return result
    }

    /// Runs the command and throws `CommandError` when the status is not 0.
    @discardableResult
    public func runChecked(_ tool: String, _ arguments: [String]) async throws -> CommandResult {
        let result = try await run(tool, arguments)
        guard result.succeeded else {
            throw CommandError(command: ([tool] + arguments.prefix(2)).joined(separator: " "), result: result)
        }
        return result
    }
}
