import Foundation
import WorkspaceCore

/// The git token for pushes from the containers. The Keychain keeps it.
extension AppModel {
    func saveGitToken(_ token: String) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !GitTokenStore.save(trimmed) {
            errorMessage = "The Keychain did not save the git token."
        }
        hasGitToken = GitTokenStore.load() != nil
    }

    /// The saved token, else the token of the GitHub CLI sign-in for the git host.
    func gitToken() async -> String? {
        if let saved = GitTokenStore.load() { return saved }
        return await gitHub.signInToken(host: settings.gitHost.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// The git name and email of the Mac. The name of the GitHub profile wins,
    /// because in enterprise setups the git name is often only the login.
    func gitIdentity() async -> GitIdentity? {
        guard let identity = await containers.gitIdentity() else { return nil }
        let host = settings.gitHost.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let name = await gitHub.profileName(host: host) else { return identity }
        return GitIdentity(name: name, email: identity.email)
    }

    func removeGitToken() {
        GitTokenStore.delete()
        hasGitToken = GitTokenStore.load() != nil
    }
}
