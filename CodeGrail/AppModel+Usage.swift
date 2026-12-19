import Foundation
import WorkspaceCore

extension AppModel {
    /// Reads the stats of all containers every 5 seconds, for the graphs and the data of the day.
    func watchUsage() {
        Task { [weak self] in
            while true {
                try? await Task.sleep(for: .seconds(5))
                guard let self else { return }
                guard let stats = await self.containers.stats() else { continue }
                let wasRunning = !self.usage.samples.isEmpty
                self.usage.record(stats, day: ContainerUsage.day(of: .now))
                // With no container running, nothing changes, so the file is not written again.
                if wasRunning || !stats.isEmpty { try? self.usage.save() }
            }
        }
    }
}
