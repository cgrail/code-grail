import Foundation

public enum ContainerManagerError: Error, Equatable, LocalizedError {
    case notInstalled

    public var errorDescription: String? {
        switch self {
        case .notInstalled:
            return "Apple's container tool is not installed. Install the signed package from "
                + ContainerManager.downloadURL.absoluteString + ", then try again."
        }
    }
}

/// Controls editor containers with the `container` tool of Apple.
public actor ContainerManager {
    public static let tool = "container"
    /// The releases page with the signed installer package of the `container` tool.
    public static let downloadURL = URL(string: "https://github.com/apple/container/releases")!

    private let runner: CommandRunner
    private let buildFolder: URL
    private var prepared = false

    public init(runner: CommandRunner,
                buildFolder: URL = FileManager.default.temporaryDirectory.appendingPathComponent("worktree-workspace-image")) {
        self.runner = runner
        self.buildFolder = buildFolder
    }

    /// Starts the container system, builds the image when it is missing and creates the shared volumes.
    /// - Parameter userID: the uid of the Mac user. The `dev` user in the container gets the same uid.
    public func prepare(userID: UInt32) async throws {
        guard !prepared else { return }
        try await startSystem()
        let hasImage = try await imageExists()
        if !hasImage {
            try await buildImage(userID: userID)
        }
        for volume in ContainerSpec.SharedVolume.all {
            try await createVolumeIfMissing(volume)
        }
        prepared = true
    }

    /// Builds the image again, for example after the image files changed.
    public func rebuildImage(userID: UInt32) async throws {
        try await startSystem()
        try await buildImage(userID: userID)
    }

    /// Starts the editor container for the spec. A container with the same name is removed first.
    public func start(_ spec: ContainerSpec) async throws {
        _ = try await runner.run(Self.tool, ["delete", "--force", spec.containerName])
        try await createVolumeIfMissing(ContainerSpec.dataVolumeName(for: spec.target))
        try await runner.runChecked(Self.tool, spec.runArguments)
    }

    public func stop(containerName: String) async {
        _ = try? await runner.run(Self.tool, ["stop", containerName])
    }

    /// Stops all editor containers of this app, also those from an earlier app session.
    public func stopAll() async {
        guard let result = try? await runner.run(Self.tool, ["list", "--format", "json"]), result.succeeded else {
            return
        }
        for name in Self.editorContainerNames(inListOutput: result.output) {
            await stop(containerName: name)
        }
    }

    /// The last lines of the container output, to show why a start failed.
    public func logs(containerName: String) async -> String {
        guard let result = try? await runner.run(Self.tool, ["logs", containerName]) else { return "" }
        let lines = (result.output + result.errorOutput).split(separator: "\n").suffix(30)
        return lines.joined(separator: "\n")
    }

    /// Reads the git user name and email of the Mac user. Returns `nil` when one is missing.
    public func gitIdentity() async -> GitIdentity? {
        guard let name = try? await runner.run("git", ["config", "--global", "user.name"]),
              let email = try? await runner.run("git", ["config", "--global", "user.email"]),
              name.succeeded, email.succeeded else { return nil }
        let trimmedName = name.output.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedEmail = email.output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedEmail.isEmpty else { return nil }
        return GitIdentity(name: trimmedName, email: trimmedEmail)
    }

    /// Finds the names of editor containers in the JSON output of `container list`.
    static func editorContainerNames(inListOutput output: String) -> [String] {
        let pattern = #""id"\s*:\s*"(ww-[a-z0-9-]+)""#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(output.startIndex..., in: output)
        var names: [String] = []
        for match in regex.matches(in: output, range: range) {
            guard let nameRange = Range(match.range(at: 1), in: output) else { continue }
            let name = String(output[nameRange])
            if !name.hasSuffix("-data") && !names.contains(name) {
                names.append(name)
            }
        }
        return names
    }

    /// Starts the container services. The first start installs the default Linux kernel
    /// without a question, because the app has no terminal to answer it.
    private func startSystem() async throws {
        let arguments = ["system", "start", "--enable-kernel-install"]
        let result = try await runner.run(Self.tool, arguments)
        // `env` gives 127 when it cannot find the tool.
        if result.status == 127 { throw ContainerManagerError.notInstalled }
        guard result.succeeded else {
            throw CommandError(command: ([Self.tool] + arguments.prefix(2)).joined(separator: " "), result: result)
        }
    }

    private func imageExists() async throws -> Bool {
        let result = try await runner.runChecked(Self.tool, ["image", "list", "--format", "json"])
        return result.output.contains(ImageFiles.imageTag)
    }

    private func buildImage(userID: UInt32) async throws {
        try writeBuildFiles()
        try await runner.runChecked(Self.tool, ["build", "--tag", ImageFiles.imageTag,
                                                "--build-arg", "USER_UID=\(userID)",
                                                "--file", buildFolder.appendingPathComponent("Containerfile").path,
                                                buildFolder.path])
    }

    private func createVolumeIfMissing(_ name: String) async throws {
        let list = try await runner.runChecked(Self.tool, ["volume", "list", "--format", "json"])
        guard !list.output.contains("\"\(name)\"") else { return }
        try await runner.runChecked(Self.tool, ["volume", "create", name])
    }

    func writeBuildFiles() throws {
        let manager = FileManager.default
        try manager.createDirectory(at: buildFolder, withIntermediateDirectories: true)
        for (name, content) in ImageFiles.all {
            try content.write(to: buildFolder.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }
    }
}
