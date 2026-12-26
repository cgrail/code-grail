import Foundation

/// The rules of `sandbox-exec` and the script that starts VS Code in the sandbox.
extension MacSandbox {
    /// All is forbidden except the listed operations. The last rule that matches an operation decides.
    /// Without the services for them, a program cannot open apps, control other apps, read the clipboard or the Keychain,
    /// start background jobs or use the `container` tool: each of these would run outside the sandbox.
    /// - Parameter counts: the number of the parameters `BLOCKED0…`, `PARENT0…`, `READ0…` and `WRITE0…`.
    static func profile(counts: [String: Int]) -> String {
        let paths = { (key: String, kind: String) in
            (0..<(counts[key] ?? 0)).map { "(\(kind) (param \"\(key)\($0)\"))" }.joined(separator: " ")
        }
        // A rule without a path would apply to all files.
        let rule = { (action: String, paths: String) in paths.isEmpty ? "" : "(\(action) \(paths))" }
        // A rule for `file-read*` does not change a rule for one of its operations, so each rule names them.
        let reads = "file-read-data file-read-xattr"
        let services = ["com.apple.system.opendirectoryd.libinfo", "com.apple.system.opendirectoryd.membership",
                        "com.apple.system.logger", "com.apple.logd", "com.apple.system.notification_center",
                        "com.apple.trustd", "com.apple.trustd.agent", "com.apple.SystemConfiguration.configd",
                        "com.apple.SystemConfiguration.DNSConfiguration", "com.apple.dnssd.service", "com.apple.FSEvents",
                        "com.apple.bsd.dirhelper",
                        // For HTTPS of VS Code. The Keychain stays closed, because the programs cannot read its file.
                        "com.apple.SecurityServer"].map { "(global-name \"\($0)\")" }.joined(separator: " ")
        return ["(version 1) (deny default)",
                "(allow process-exec process-fork sysctl-read system-info pseudo-tty ipc-posix-sem ipc-posix-shm system-socket)",
                "(allow process-info* signal (target same-sandbox))",
                "(allow mach-lookup \(services))",
                // The network is open. Sockets in the file system belong to other programs, like the SSH agent, except the one for DNS.
                "(allow network-outbound (remote ip)) (allow network-inbound network-bind (local ip))",
                "(allow network-outbound (literal \"/private/var/run/mDNSResponder\"))",
                "(allow file-read*)",
                rule("deny \(reads)", "(subpath \"/Users\") (subpath \"/Volumes\") (subpath \"/private/tmp\") "
                    + "(subpath \"/private/var/folders\") (subpath \"/opt/homebrew/var\") (subpath \"/usr/local/var\") " + paths("BLOCKED", "subpath")),
                // A program needs the names in the parent folders to find its own folder.
                rule("allow file-read-data", paths("PARENT", "literal")),
                rule("allow \(reads)", paths("READ", "subpath")),
                // The cache of the Xcode tools. Programs outside the sandbox trust it, so the sandbox cannot write it.
                "(allow \(reads) (regex #\"^/private/var/folders/[^/]+/[^/]+/T/xcrun_db$\"))",
                "(allow file-write* (literal \"/dev/null\") (literal \"/dev/zero\") (literal \"/dev/tty\") (literal \"/dev/ptmx\") (regex #\"^/dev/(ttys[0-9]+$|fd/)\"))",
                "(allow file-ioctl (regex #\"^/dev/(tty|ptmx|null)\"))",
                rule("allow \(reads) file-write* network-outbound network-bind", paths("WRITE", "subpath")),
                // A link in the place of the folder would open another folder at the next start.
                rule("deny file-write-unlink", paths("WRITE", "literal"))]
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// Runs in the sandbox, so a link that a program put into the data cannot reach a file of the user.
    /// `$1` is the data folder, `$2` the shared folder, `$3` the Claude folder of the user, `$4` the copy of its settings
    /// and `$5` the Claude folder of the containers and the sandboxes.
    /// Like in a container, the settings, skills and plugins of Claude Code on the Mac replace the ones of the sandbox.
    static let startScript = #"""
        umask 077
        data=$1 shared=$2 claude=$3 settings=$4 config=$5; shift 5
        mkdir -p "$data/home" "$data/server/data/Machine" "$shared/cli" "$shared/extensions" || exit 1
        [ -e "$data/server/extensions" ] || ln -s "$shared/extensions" "$data/server/extensions"
        if [ -f "$settings" ]; then cp "$settings" "$config/settings.json"; fi
        for name in skills plugins; do
          if [ -d "$claude/$name" ] && { [ -L "$config/$name" ] || [ ! -e "$config/$name" ]; }; then
            ln -sfn "$claude/$name" "$config/$name"
          fi
        done
        if [ -n "$GRAIL_SETTINGS" ]; then printf %s "$GRAIL_SETTINGS" > "$data/server/data/Machine/settings.json"; fi
        printf %s "$GRAIL_TOKEN" > "$data/token"
        printf %s "$GRAIL_GIT_TOKEN" > "$data/git-token"
        printf %s "$GRAIL_GIT_CONFIG" > "$data/gitconfig"
        unset GRAIL_SETTINGS GRAIL_TOKEN GRAIL_GIT_TOKEN GRAIL_GIT_CONFIG
        exec "$@"
        """#
}
