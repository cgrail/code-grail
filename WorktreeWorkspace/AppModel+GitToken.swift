import Foundation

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

    func removeGitToken() {
        GitTokenStore.delete()
        hasGitToken = GitTokenStore.load() != nil
    }
}
