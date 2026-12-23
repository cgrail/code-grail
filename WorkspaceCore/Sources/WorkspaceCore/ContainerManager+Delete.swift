import Foundation

extension ContainerManager {
    /// Deletes the containers with their data, and the VMs, of folders that are gone. Looks for both kinds,
    /// because a folder can have an old VM after a change to a container. The editors must not run.
    public func deleteSandboxes(of targets: [EditorTarget]) async throws {
        await TartVM(runner: runner).delete(names: targets.map(TartVM.name(for:)))
        // Without the tool or its service, there is nothing to delete now. **Disk Space** shows data that stays.
        guard let volumes = try? await runner.runChecked(Self.tool, ["volume", "list", "--format", "json"]).output else { return }
        let existing = targets.filter { volumes.contains("\"\(ContainerSpec.dataVolumeName(for: $0))\"") }
        for target in existing {
            // A crash of the app can leave the container, and then its volume cannot go.
            _ = try? await runner.run(Self.tool, ["delete", "--force", ContainerSpec.containerName(for: target)])
        }
        try await DiskUsage(runner: runner).deleteVolumes(named: existing.map(ContainerSpec.dataVolumeName))
    }
}
