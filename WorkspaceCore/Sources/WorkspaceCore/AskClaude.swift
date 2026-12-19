import Foundation

/// Asks Claude Code on the Mac for help with a problem of the app.
public enum AskClaude {
    /// Adds the folder of the native installer of Claude Code to the search path when `claude` is not found.
    static let findClaude = #"command -v claude >/dev/null || PATH="$HOME/.local/bin:$PATH""#

    /// The first question to Claude: what the app is, the problem and where the log is.
    public static func prompt(problem: String?, logPath: String?) -> String {
        var lines = [
            "I use the Mac app Worktree Workspace. It runs VS Code and Claude Code for each git worktree "
                + "in a Linux container with Apple's `container` tool. Git runs on the Mac.",
        ]
        if let problem, !problem.isEmpty {
            lines.append("This does not work:\n" + problem)
        } else {
            lines.append("Something does not work. Ask me what it is.")
        }
        if let logPath {
            lines.append("The full log is in " + logPath + ".")
        }
        lines.append("Find the cause and tell me how to fix it. Ask before you change something.")
        return lines.joined(separator: "\n\n")
    }

    /// A terminal command that starts Claude Code on the Mac with `prompt`.
    public static func command(prompt: String) -> String {
        TerminalCommand.onMac(findClaude + "; " + TerminalCommand.line(["claude", prompt]))
    }
}
