import XCTest
@testable import WorkspaceCore

/// These tests run the real `sandbox-exec` of macOS with folders in `/private/tmp`.
final class MacSandboxTests: XCTestCase {
    private let base = "/private/tmp/cg-test-" + UUID().uuidString.prefix(8)
    private var project: String { base + "/ws/app" }
    private var sandbox: MacSandbox { sandbox(project) }

    private func sandbox(_ path: String) -> MacSandbox {
        MacSandbox(target: EditorTarget(path: path, name: "app", branch: nil, kind: .mainCheckout, projectPath: path),
                   root: base + "/support/mac-sandbox", home: base + "/home", temporaryRoot: base)
    }

    override func setUpWithError() throws {
        for (path, text) in [("ws/app/a.txt", "project"), ("ws/other/a.txt", "other"), ("home/.ssh/id", "key"),
                             ("home/.local/bin/tool", "tool"), ("home/.claude/skills/s.md", "skill"),
                             ("support/claude-settings/settings.json", #"{"model":"m"}"#)] {
            let url = URL(fileURLWithPath: base + "/" + path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url)
        }
        try sandbox.prepare()
    }

    override func tearDown() { try? FileManager.default.removeItem(atPath: base) }

    /// Runs `words` with the environment and gives the status and the output.
    private func run(_ words: [String], environment: [String: String] = [:]) throws -> (status: Int32, output: String) {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: words[0])
        process.arguments = Array(words.dropFirst())
        process.environment = environment
        process.currentDirectoryURL = URL(fileURLWithPath: project)
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func inSandbox(_ script: String) throws -> (status: Int32, output: String) {
        try run(sandbox.command(["/bin/sh", "-c", script]))
    }

    func testAProgramSeesOnlyItsFolderAndTheTools() throws {
        XCTAssertEqual(try inSandbox("cat a.txt; /bin/pwd").output, "project" + project + "\n")
        XCTAssertEqual(try inSandbox("cat '\(base)/home/.local/bin/tool'").output, "tool")
        XCTAssertEqual(try inSandbox("echo new > b.txt && cat b.txt").output, "new\n")
        for path in ["ws/other/a.txt", "home/.ssh/id"] {
            XCTAssertNotEqual(try inSandbox("cat '\(base)/\(path)'").status, 0, path)
            XCTAssertNotEqual(try inSandbox("ln -sf '\(base)/\(path)' link; cat link").status, 0, "a link to \(path)")
            XCTAssertNotEqual(try inSandbox("echo x >> '\(base)/\(path)'").status, 0, path)
        }
        XCTAssertNotEqual(try inSandbox("echo x > '\(base)/home/.local/bin/tool'").status, 0, "the tools are read-only")
    }

    func testAProgramCannotPutALinkInThePlaceOfItsFolder() throws {
        XCTAssertNotEqual(try inSandbox("mv '\(project)' '\(project)2'").status, 0)
        XCTAssertNotEqual(try inSandbox("mv '\(sandbox.dataPath)' '\(project)/data'").status, 0)
        try FileManager.default.createSymbolicLink(atPath: base + "/ws/link", withDestinationPath: base + "/home")
        XCTAssertFalse(sandbox(base + "/ws/link").command([]).contains { $0.hasPrefix("WRITE") && $0.hasSuffix("/home") })
    }

    func testTheStartScriptWritesTheFilesOfTheServer() throws {
        let environment = sandbox.serverEnvironment(shell: "/bin/zsh", token: "secret-1", gitToken: "secret-2",
                                                    identity: GitIdentity(name: #"A "B""#, email: "a@b.c"), editorSettings: ["x": true])
        let words = sandbox.serverArguments(cli: "/bin/echo", port: 4000)
        XCTAssertEqual(try run(words, environment: environment).output,
                       "serve-web --host 127.0.0.1 --port 4000 --connection-token-file \(sandbox.dataPath)/token "
                       + "--accept-server-license-terms --server-base-path /\(sandbox.name) --server-data-dir \(sandbox.dataPath)/server\n")
        let text = { (path: String) in try String(contentsOfFile: path, encoding: .utf8) }
        XCTAssertEqual(try text(sandbox.dataPath + "/token"), "secret-1")
        XCTAssertEqual(try text(base + "/support/shared/claude/settings.json"), #"{"model":"m"}"#)
        XCTAssertEqual(try text(base + "/support/shared/claude/skills/s.md"), "skill")
        XCTAssertFalse(words.contains { $0.contains("secret-1") || $0.contains("secret-2") }, "each program can read the arguments")

        // git takes the author and the token of the sandbox.
        let git = { (script: String) in
            try self.run(self.sandbox.command(["/bin/sh", "-c", script]), environment: self.sandbox.environment(shell: "/bin/zsh")).output
        }
        XCTAssertEqual(try git("git config user.name"), "A \"B\"\n")
        XCTAssertTrue(try git("printf 'protocol=https\\nhost=github.com\\n\\n' | git credential fill").contains("password=secret-2"))
    }

    func testTheEditorSettingsOfTheUserStayAndALinkIsNotRead() throws {
        let merged = {
            try XCTUnwrap(self.sandbox.serverEnvironment(shell: "", token: "", gitToken: nil, identity: nil, editorSettings: ["x": true])["GRAIL_SETTINGS"])
        }
        let folder = sandbox.dataPath + "/server/data/Machine"
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try Data(#"{"mine":1}"#.utf8).write(to: URL(fileURLWithPath: folder + "/settings.json"))
        XCTAssertTrue(try merged().contains("mine"))
        try FileManager.default.moveItem(atPath: folder, toPath: base + "/home/Machine")
        try FileManager.default.createSymbolicLink(atPath: folder, withDestinationPath: base + "/home/Machine")
        XCTAssertFalse(try merged().contains("mine"))
    }

    func testUsesTheClaudeSignInOfTheContainers() throws {
        let folder = SharedFolders(root: base + "/support/shared").path(of: SharedFolders.claude)
        XCTAssertEqual(sandbox.environment(shell: "")["CLAUDE_CONFIG_DIR"], folder)
        XCTAssertEqual(try inSandbox("echo a > '\(folder)/b' && cat '\(folder)/b'").output, "a\n")
        XCTAssertNotEqual(try inSandbox("echo a > '\(base)/support/shared/b'").status, 0, "only the Claude folder is open")
        let write = { (name: String, text: String) in try Data(text.utf8).write(to: URL(fileURLWithPath: folder + "/" + name)) }
        XCTAssertFalse(sandbox.isClaudeSignedIn)
        try write(".claude.json", #"{"userID":"a"}"#)
        XCTAssertFalse(sandbox.isClaudeSignedIn, "Claude started, but nobody signed in")
        try write(".claude.json", #"{"oauthAccount":{}}"#)
        XCTAssertTrue(sandbox.isClaudeSignedIn)
        try write(".claude.json", "{}")
        try write(".credentials.json", "{}")
        XCTAssertTrue(sandbox.isClaudeSignedIn)
    }

    func testDeletesItsData() throws {
        try sandbox.deleteData()
        XCTAssertFalse(FileManager.default.fileExists(atPath: sandbox.dataPath))
        XCTAssertTrue(FileManager.default.fileExists(atPath: sandbox.sharedPath))
        XCTAssertTrue(FileManager.default.fileExists(atPath: project))
    }

    func testEachSandboxHasItsOwnWebStorage() {
        let url = { (name: String) in ContainerSpec.editorURL(port: 1, basePath: "/" + name, token: "t", folder: "/a") }
        XCTAssertNil(MacSandbox.storageID(for: url("ww-app-1")))
        XCTAssertNil(MacSandbox.storageID(for: url(LocalEditor.routeName)))
        XCTAssertEqual(MacSandbox.storageID(for: url("mac-a")), MacSandbox.storageID(name: "mac-a"))
        XCTAssertNotEqual(MacSandbox.storageID(for: url("mac-a")), MacSandbox.storageID(for: url("mac-b")))
        XCTAssertTrue(ContainerSpec.isContainer("ww-app-1"))
        XCTAssertFalse(ContainerSpec.isContainer(sandbox.name))
    }

    func testAFolderInASandboxOpensAShellInIt() throws {
        let profile = TerminalProfile.container.on(.macSandbox, macShells: ["/bin/zsh"])
        XCTAssertEqual(profile, .macSandbox(shell: "/bin/zsh"))
        XCTAssertEqual(profile.title, "zsh · Mac Sandbox")
        XCTAssertEqual(TerminalProfile(id: profile.id), profile)
        XCTAssertTrue(profile.isSandbox)
        let words = try shellWords(TerminalCommand.shell(profile, for: sandbox.target))
        XCTAssertEqual(Array(words.prefix(2)), ["/usr/bin/env", "-i"])
        XCTAssertTrue(words.contains("/usr/bin/sandbox-exec"))
        XCTAssertEqual(Array(words.suffix(2)), ["/bin/zsh", "-l"])
    }

    func testCdAloneGoesToTheFolderOnlyInASandbox() throws {
        XCTAssertTrue(try shellWords(sandbox.shellLine("/bin/zsh", start: [])).contains("GRAIL_MAC_SANDBOX=1"))
        let shell = URL(fileURLWithPath: base + "/shell"), home = base + "/home", script = "cd /usr; cd; pwd; cd ~; pwd; cd /usr/bin; cd ..; pwd"
        try TerminalCommand.writeShellFiles(to: shell)
        var shells = [["ZDOTDIR=\(shell.path)/zsh", "/bin/zsh", "-i", "-c", script],
                      ["/bin/bash", "--rcfile", shell.path + "/bashrc", "-i", "-c", script]]
        if let fish = ["/opt/homebrew/bin/fish", "/usr/local/bin/fish"].first(where: FileManager.default.isExecutableFile) {
            shells.append([fish, "-l", "--init-command", TerminalCommand.fishInit, "-c", script])
        }
        for words in shells {
            let start = ["/usr/bin/env", "HOME=" + home]
            XCTAssertEqual(try run(start + ["GRAIL_MAC_SANDBOX=1"] + words).output, "\(project)\n\(home)\n/usr\n", words.description)
            XCTAssertEqual(try run(start + words).output, "\(home)\n\(home)\n/usr\n", words.description)
        }
    }

    func testThePromptSaysSandboxAndThePathFromTheFolder() throws {
        let shell = URL(fileURLWithPath: base + "/shell"), home = base + "/home"
        try TerminalCommand.writeShellFiles(to: shell)
        try FileManager.default.createDirectory(atPath: project + "/a b", withIntermediateDirectories: true)
        let folders = ["cd", "cd 'a b'", "cd ~", "cd /usr/bin"]
        let prompts = { (words: [String], prompt: String, mark: [String]) in
            try self.run(["/usr/bin/env", "HOME=" + home, "TERM=dumb"] + mark + words
                         + [folders.map { $0 + "; " + prompt + "; echo" }.joined(separator: "; ")]).output
        }
        let mark = ["GRAIL_MAC_SANDBOX=1"], paths = ["app", "app/a b", "~", "/usr/bin"]

        let zsh = ["ZDOTDIR=\(shell.path)/zsh", "/bin/zsh", "-i", "-c"], zshPrompt = "__grail_prompt; print -rn -- \"$PS1|$psvar[1]\""
        XCTAssertEqual(try prompts(zsh, zshPrompt, mark), paths.map { "%F{yellow}sandbox%f %1v %# |\($0)\n" }.joined())
        XCTAssertEqual(try prompts(zsh, "PS1=mine; " + zshPrompt, mark), String(repeating: "mine|\n", count: 4), "a prompt of the user stays")
        XCTAssertFalse(try prompts(zsh, "print -rn -- $PS1", []).contains("sandbox"))

        let bash = ["/bin/bash", "--rcfile", shell.path + "/bashrc", "-i", "-c"]
        XCTAssertEqual(try prompts(bash, "__grail_path", mark), paths.map { $0 + "\n" }.joined())
        XCTAssertTrue(try prompts(bash, "echo \"$PS1\"", mark).contains(#"sandbox\[\e[0m\] $(__grail_path) \$ "#))
        XCTAssertFalse(try prompts(bash, "echo \"$PS1\"", []).contains("sandbox"))

        guard let fish = ["/opt/homebrew/bin/fish", "/usr/local/bin/fish"].first(where: FileManager.default.isExecutableFile) else { return }
        let start = [fish, "-l", "--init-command", TerminalCommand.fishInit, "-c"]
        XCTAssertEqual(try prompts(start, "prompt_pwd | string collect -N", mark).split(separator: "\n").map(String.init),
                       ["app", "app/a b", "~", "/u/bin"], "fish shortens a path outside the folder")
        XCTAssertTrue(try prompts(start, "fish_prompt", mark).contains("sandbox"))
        XCTAssertFalse(try prompts(start, "fish_prompt", []).contains("sandbox"))
    }

    func testTheSettingsSelectASandboxForAFolderOrAProject() {
        let worktree = Sample.worktree("a", project: "app"), project = Sample.project("app", worktrees: [worktree])
        var settings = AppSettings.defaults
        settings.setRuntime(.macSandbox, for: worktree)
        XCTAssertEqual(settings.runtime(worktree), .macSandbox)
        XCTAssertEqual(settings.runtime(project.mainCheckout), .container)
        settings.setStartsAutomatically(false, projectPath: project.path, runtime: .macSandbox)
        XCTAssertTrue(settings.startsAutomatically(worktree))
        settings.setRuntime(.macSandbox, projectPath: project.path)
        XCTAssertEqual(settings.runtime(project.mainCheckout), .macSandbox)
        XCTAssertEqual(FolderRuntime.allCases.filter(\.isOnMac), [.mac, .macSandbox])
        XCTAssertEqual(FolderRuntime.allCases.map(\.noun), ["Mac", "container", "VM", "Mac sandbox"])
    }
}
