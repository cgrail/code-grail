import SwiftUI
import WorkspaceCore

/// The disk space of projects: their folders and the data of their containers.
/// A click on a project shows **Folder Sizes** of its main checkout. **Clean Up…** deletes the data of the containers that do not run, and runs `git gc` in the project.
/// With `showsUnused`, **Clean Up All…** does this for all projects and groups. More rows show the data of the groups and of folders that are gone, for example of removed worktrees,
/// and rows show the container images that no folder uses, the build cache and the macOS images that Tart downloaded for the VMs.
struct DiskSpaceCard: View {
    @Environment(AppModel.self) private var model
    let projects: [Project]
    var showsUnused = false
    /// `nil` until the first measurement ends. Until then, the card shows the last sizes without the clean up:
    /// a folder that was gone can be back.
    @State private var usage: WorkspaceDiskUsage?
    @State private var isLoading = false
    @State private var asksToDeleteImages = false
    @State private var asksToDeleteContainerImages = false
    @State private var asksToDeleteBuildCache = false
    @State private var reloads = 0
    /// The clean up that the confirmation dialog asks for.
    @State private var request: CleanUp?
    /// The rows whose clean up runs, by name.
    @State private var running: Set<String> = []

    /// `projects` is empty for the groups and the folders that are gone: then only their container data goes.
    private struct CleanUp {
        let name: String
        let projects: [Project]
        let volumes: [String]
        /// **Clean Up All…**: also deletes the container images that no folder uses.
        var isAll = false
    }

    private static let allName = "all projects and containers"
    private var groups: [EditorTarget] { model.snapshot?.groups ?? [] }
    private var runningPaths: Set<String> { Set(model.sessions.keys) }

    var body: some View {
        let shown = usage ?? model.home.disk
        VStack(alignment: .leading, spacing: 12) {
            CardHeader("Disk Space", systemImage: "internaldrive") {
                if isLoading && shown != nil || running.contains(Self.allName) { ProgressView().controlSize(.small) }
                if showsUnused {
                    Button("Clean Up All…") {
                        guard let usage else { return }
                        request = CleanUp(name: Self.allName, projects: projects,
                                          volumes: usage.deletableVolumes(of: projects, groups: groups, running: runningPaths), isAll: true)
                    }
                    .disabled(usage == nil || !running.isEmpty)
                    .help("Clean up all projects, and delete the data of all containers that do not run and the container images that no folder uses.")
                }
            }
            if let usage = shown {
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
                    GridRow {
                        Text("Project")
                        Text("Folders").gridColumnAlignment(.trailing)
                        Text("Container data").gridColumnAlignment(.trailing)
                    }
                    .foregroundStyle(.secondary)
                    ForEach(projects) { project in
                        let projectUsage = usage.projects[project.path]
                        let volumes = projectUsage?.deletableVolumes(of: project, running: runningPaths) ?? []
                        row(CleanUp(name: project.name, projects: [project], volumes: volumes),
                            folders: projectUsage?.folders, data: projectUsage?.volumesTotal)
                    }
                    if showsUnused, let groupData = usage.groups, !groupData.isEmpty {
                        row(CleanUp(name: "Groups", projects: [], volumes: usage.deletableVolumes(ofGroups: groups, running: runningPaths)),
                            folders: nil, data: groupData.values.reduce(0, +))
                    }
                    if showsUnused && !usage.unusedVolumes.isEmpty {
                        row(CleanUp(name: "Folders that are gone", projects: [], volumes: usage.unusedVolumes.keys.sorted()),
                            folders: nil, data: usage.unusedVolumes.values.reduce(0, +))
                    }
                    if showsUnused, let images = usage.unusedImages, !images.tags.isEmpty {
                        imagesRow("Container images without a folder (\(images.tags.count))", bytes: images.bytes, asks: $asksToDeleteContainerImages,
                                  help: "Delete the container images that no folder uses, like the ones of older versions of the app. Images share data, so this can free less.")
                    }
                    if showsUnused, let cacheBytes = usage.buildCacheBytes {
                        imagesRow("Container build cache", bytes: cacheBytes, asks: $asksToDeleteBuildCache,
                                  help: "Delete the builder of the container tool with its cache. The next build of an image makes a new one.")
                    }
                    if showsUnused, let imageBytes = usage.imageBytes, imageBytes > 0 {
                        // All VMs share one download of each image, so the images count once here.
                        imagesRow("macOS images", bytes: imageBytes, asks: $asksToDeleteImages,
                                  help: "Delete the macOS images that Tart downloaded. All VMs of an image share one download.")
                    }
                }
                .monospacedDigit()
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .card()
        .task(id: projects.map { "\($0.path) \($0.worktrees.count)" } + groups.map(\.path) + [String(model.snapshot == nil), String(reloads)]) {
            guard model.snapshot != nil else { return }
            isLoading = true
            var measured = await DiskUsage(runner: model.runner).usage(of: projects, groups: groups)
            if showsUnused {
                measured.imageBytes = await model.vms.imageCacheBytes()
                measured.buildCacheBytes = await DiskUsage(runner: model.runner).buildCacheBytes()
                measured.unusedImages = try? await model.containers.unusedImages(used: model.usedImages)
            }
            guard !Task.isCancelled else { return }
            usage = measured
            if showsUnused {
                model.home.disk = measured
            } else {
                model.home.disk?.projects.merge(measured.projects) { $1 }
            }
            isLoading = false
        }
        .confirmationDialog("Delete the macOS images?", isPresented: $asksToDeleteImages) {
            Button("Delete Images", role: .destructive) { deleteImages { try await model.vms.deleteImageCache() } }
        } message: {
            Text("The VMs keep their disks. The next new VM downloads its image again.")
        }
        .confirmationDialog("Delete the container images without a folder?", isPresented: $asksToDeleteContainerImages) {
            Button("Delete Images", role: .destructive) {
                deleteImages { try await model.containers.deleteUnusedImages(used: model.usedImages) }
            }
        } message: {
            Text("Your folders and the data of the containers stay. If a folder needs one of the images again, its next start builds it, which takes some minutes.")
        }
        .confirmationDialog("Delete the container build cache?", isPresented: $asksToDeleteBuildCache) {
            Button("Delete Build Cache", role: .destructive) { deleteImages { try await DiskUsage(runner: model.runner).deleteBuildCache() } }
        } message: {
            Text("Your folders, containers and images stay. The cache is for all container builds on this Mac, also outside the app. A build that runs now fails. The next build takes longer.")
        }
        .confirmationDialog(request.map(title) ?? "", isPresented: Binding(get: { request != nil }, set: { if !$0 { request = nil } })) {
            if let request {
                Button(request.isAll ? "Clean Up All" : request.projects.isEmpty ? "Delete Container Data" : "Clean Up", role: .destructive) { cleanUp(request) }
            }
        } message: {
            if let request { Text(message(request)) }
        }
    }

    private func row(_ cleanUp: CleanUp, folders: Int64?, data: Int64?) -> some View {
        GridRow {
            if let project = cleanUp.projects.first {
                Button { model.folderSizesPath = project.mainCheckout.path } label: {
                    HStack(spacing: 6) {
                        Text(cleanUp.name).fontWeight(.medium).lineLimit(1)
                        Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Show the folder sizes of \(project.name)")
            } else {
                Text(cleanUp.name).fontWeight(.medium).lineLimit(1)
            }
            Text(folders.map(Self.text) ?? "")
            Text(data.map(Self.text) ?? "")
            if running.contains(cleanUp.name) {
                ProgressView().controlSize(.small)
            } else {
                Button(cleanUp.projects.isEmpty ? "Delete Container Data…" : "Clean Up…") { request = cleanUp }
                    .disabled(usage == nil || running.contains(Self.allName) || cleanUp.projects.isEmpty && cleanUp.volumes.isEmpty)
                    .help(cleanUp.projects.isEmpty
                          ? "Delete the data of the containers of this row that do not run."
                          : "Delete the data of the containers that do not run, and pack the git objects of the project.")
            }
        }
    }

    private func imagesRow(_ name: String, bytes: Int64, asks: Binding<Bool>, help: String) -> some View {
        GridRow {
            Text(name).fontWeight(.medium).lineLimit(1)
            Text("")
            Text(Self.text(bytes))
            if running.contains("images") {
                ProgressView().controlSize(.small)
            } else {
                Button("Delete…") { asks.wrappedValue = true }
                    .disabled(usage == nil || running.contains(Self.allName))
                    .help(help)
            }
        }
    }

    private func deleteImages(_ delete: @escaping () async throws -> Void) {
        running.insert("images")
        Task {
            do {
                try await delete()
            } catch {
                model.errorMessage = error.localizedDescription
            }
            running.remove("images")
            reloads += 1
        }
    }

    private func title(_ cleanUp: CleanUp) -> String {
        cleanUp.projects.isEmpty ? "Delete the container data of \(cleanUp.volumes.count) folders?" : "Clean up \(cleanUp.name)?"
    }

    private func message(_ cleanUp: CleanUp) -> String {
        let data = "VS Code loses the open files, the layout and the terminal history of \(cleanUp.volumes.count) folders. The data of running containers stays."
        guard !cleanUp.projects.isEmpty else { return data }
        return "git gc packs the git objects and removes the objects that no branch uses. " + (cleanUp.volumes.isEmpty ? "" : data)
            + (cleanUp.isAll ? " The container images that no folder uses go too. Your files, the build cache and the macOS images stay." : "")
    }

    private func cleanUp(_ cleanUp: CleanUp) {
        running.insert(cleanUp.name)
        Task {
            do {
                try await DiskUsage(runner: model.runner).cleanUp(cleanUp.projects, volumes: cleanUp.volumes)
            } catch {
                model.errorMessage = error.localizedDescription
            }
            if cleanUp.isAll, usage?.unusedImages?.tags.isEmpty == false {
                do {
                    try await model.containers.deleteUnusedImages(used: model.usedImages)
                } catch {
                    model.errorMessage = error.localizedDescription
                }
            }
            // The volumes of the old sizes are gone, so the buttons wait for the new sizes.
            usage = nil
            running.remove(cleanUp.name)
            reloads += 1
        }
    }

    private static func text(_ bytes: Int64) -> String { bytes.formatted(.byteCount(style: .file)) }
}
