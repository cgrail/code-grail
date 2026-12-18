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

    func removeGitToken() {
        GitTokenStore.delete()
        hasGitToken = GitTokenStore.load() != nil
    }
}
