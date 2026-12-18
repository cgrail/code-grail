import Foundation

/// The run state of a container, from `container inspect`.
public enum ContainerRunState: Equatable, Sendable {
    case running
    case stopped
    /// The container does not exist.
    case missing

    /// Reads the state from the JSON output of `container inspect`.
    /// Current versions of the tool write `status.state`. Older versions write `status` as text.
    /// Output that the app cannot read counts as running, so that the wait continues until the timeout.
    public static func parse(inspectOutput output: String) -> ContainerRunState {
        guard let data = output.data(using: .utf8),
              let items = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else {
            return .running
        }
        guard let item = items.first else { return .missing }
        let status = item["status"]
        let state = (status as? [String: Any])?["state"] as? String ?? status as? String
        return state == "stopped" ? .stopped : .running
    }
}
