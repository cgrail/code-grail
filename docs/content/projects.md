---
sidebar_position: 3
---

# Projects and worktrees

A project without worktrees is one row in the sidebar. Select it to show the **Overview** of its folder, which also has **New Branch…**, **Check Out Branch…**, **Check Out Pull Request…**, **Branches** and **Pull Requests**. Click **…** in the row or right-click it to add a worktree or to delete the project.
A project with worktrees has its own row, above its main checkout and its worktrees.
A project of someone else shows its owner and its git host under the name, for example "Codeberg on codeberg.org". Your own projects are the GitHub repositories of your account and its organizations. **Home** reads them with the GitHub CLI. The app cannot know your accounts on other hosts, so the projects there always show the owner.
Drag the row of a project up or down to change the order of the projects. The app keeps the order. A new project comes last.
A number on the right of a folder shows its changed files that are not committed. A small wheel shows that its editor starts, and a red dot that it did not start.
Type in **Filter** at the top of the sidebar to show only the projects, folders and branches whose name has the text. Press Escape to show all again. Press ⌘F to move the keyboard focus to **Filter**.
Select the row of a project with worktrees to see its page: the worktrees and the last 5 commits of the main checkout.
The page looks like **Overview**. The header shows the folder, and under it **New Branch…**, **Check Out Branch…** and **Check Out Pull Request…**, which create a worktree. The arrow next to the folder shows it in the Finder. A link under the folder opens the repository of `origin` in the browser, on any git host. **Overview** of each folder has it too. For a project of someone else, the header also shows the first paragraph of its README file. Below the header, cards show the worktrees, the pull requests and the history. Click a worktree to show it.
**Show All** in the history card, a click on a commit, **Git** at the top of the window or ⌘2 show **Git** of the main checkout. **Git** is the same view as for a worktree. Click **Overview** at the top of the window to return to the page.
**Branches** on the page lists the local branches of the project, the newest commit first. Click a branch that a folder has checked out to show the folder. The other branches have a trash button that deletes the branch. Right-click one for **New Worktree**, which checks it out in a new worktree, **Reset to main…**, which moves the branch to the branch of the main checkout, and **Delete…**. Reset and delete ask first, because the commits that only this branch has get lost.
**Pull Requests** on the page lists the 3 newest open pull requests that no worktree has yet. **Load More** shows 10 more.
**Check Out** fetches a pull request to the branch `pr-<number>` and opens it in a new worktree.
A pull request has a worktree when a worktree is on its `pr-<number>` branch or on its own branch.
**Disk Space** on the page shows the space of the folders of the project and of the data of their containers, like on **Home**.
**Clean Up…** deletes the container data of the folders whose container does not run, and runs `git gc` in the project. VS Code then loses the open files, the layout and the terminal history of these folders. The files of the project stay. `git gc` packs the git objects and removes the objects that no branch uses. It runs on the Mac without the hooks of the project.
The page shows its lists and sizes of the last time at once, also after a restart, and reads the new ones when you open it. If GitHub does not answer, the last pull requests stay.
The project page starts no container.
Select the main checkout or a worktree to start VS Code and the terminal in its container.
The window title shows the selected project and, under it, the branch.

## Home

The app starts with **Home**. Home also shows when nothing else is selected. To go back to it, select **Home** at the top of the sidebar.
Home looks like **Overview**: a header, and cards below it. **Refresh** is at the top right.
The **Settings** set which cards show, and their order. The text below describes the standard order.

Home shows the lists and sizes of the last time at once, also after a restart. While it reads the new ones, **Refresh** shows **Refreshing…** with a small wheel. Then all lists change at the same time. **Live Map** follows some seconds later. Home reads its lists when it opens, after each fetch of all projects and every 2 minutes. **Disk Space** has its own wheel, because it takes longer. Its delete buttons work when the new sizes are there.

**Refresh** on Home fetches all projects. Then it moves each branch forward to its upstream branch when the branch has no own commits.
If changes that are not committed are in the way, the branch stays as it is.

- **Live Map** shows what happened in the last 24 hours in one GitHub repository, as a git graph. The line at the left is the main branch, and each pull request has a line with its own color. The open pull requests are at the top. Below them are the 12 newest events: commits, and pull requests that someone started, merged or closed. Move the pointer over a row to see the text and the size of the change. The other pull requests then become pale. Click a row to open its page on GitHub. The menu at the top right selects the repository: your own repositories come first, then the ones with your star. It has up to 8 repositories. The app looks at your 50 repositories with the newest pushes and at your 100 newest stars. If nothing happened in the last 24 hours, the card does not show.
- **Projects on GitHub** lists the 3 projects with the newest pushes that you made, committed to or opened pull requests in, and that are not in the workspace folder. Archived projects do not show. **Clone…** shows **Clone from GitHub** with only this project, with its options. **Show More** shows 10 more, from the 50 repositories that the app reads. **Search…** opens **Clone from GitHub**, where you can search all your repositories and the ones of your organizations.
- **Clone a Repository** clones a repository from its address, also from another git host than GitHub. See [Clone from an address](clone.md#clone-from-an-address).
- Below, a card for each project shows the last 3 commits of its main branch. **Open** shows the page of the project, or the **Overview** of its only folder.
- Below the projects, **Recent Branches and Pull Requests** lists the 10 newest branches of `origin` and open pull requests of all projects, for example "2 hours ago". A branch shows the time of its last commit, because git does not keep the time when the branch was made. Click a pull request to open it in the browser. If there are no branches and no pull requests, the card does not show.
- **Disk Space** at the bottom shows, for each project, the space of its folders and of the data of its containers. **Clean Up…** works like on the page of the project. The row **Folders that are gone** shows the container data of folders that are not in the workspace anymore, for example of removed worktrees. The row **Groups** shows the container data of your groups. **Delete Container Data…** deletes the data of the containers in the row that do not run.
- **Clean Up All…** at the top right of **Disk Space** cleans up everything in one step, after a question. It runs `git gc` in all projects, and deletes the container data of all projects, groups and gone folders whose container does not run. It also deletes the container images without a folder. VS Code loses the open files, the layout and the terminal history of these folders. Your files, the container build cache and the macOS images stay. If a step fails, the other steps still run.
- The row **Container images without a folder** shows the images of the app that no folder in the workspace uses, for example of older versions of the app or of other **Tools**. **Delete…** deletes them. The image of a container that exists stays. If a folder needs a deleted image again, its next start builds it. Images share data, so a delete can free less than the size in the row.
- The row **Container build cache** shows the space of the builder of the `container` tool, the container `buildkit`. It keeps the cache of all container builds on the Mac, also of builds outside the app, and it can grow to many gigabytes. **Delete…** deletes the builder with its cache. Your containers and images stay. A build that runs at that time fails. The next build makes a new builder and takes longer.
- The row **macOS images** shows the space of the macOS images that Tart downloaded for the VMs. Tart keeps one copy of each image, and each VM is a copy-on-write clone of it, so all VMs of an image share one download. **Delete…** deletes the images. The VMs keep their disks, and the next new VM downloads its image again.

The app gets the pull requests and the GitHub projects with the GitHub CLI. If GitHub does not answer, for example offline, the page keeps the last ones. If the GitHub CLI was never signed in, the page shows only branches and commits.

## Add worktrees and delete projects

Click the `…` button in the row of a project, or right-click the row. **New Worktree** shows in place of the content, with **Back** (⌘[) at the top:

- **New Branch**: creates a branch from **Start from** in a new worktree. When a local or remote branch already has the name, pick it under **Existing Branch**.
- **Check Out Branch**: checks out a local or remote branch in a new worktree. The app fetches first, so new remote branches show in the list.
- **Check Out Pull Request**: fetches a GitHub pull request from `origin` to the branch `pr-<number>` and checks it out in a new worktree. The branch `pr-<number>` has no upstream branch, so **Update Branch** does not work for it. Select the pull request in the list of open pull requests, or enter its number. This item shows only when the project has an open pull request.
- **Delete Project**: stops the editors of the project and moves the project folder and its worktrees to the Trash. Then it deletes their containers, with the data, and their VMs. Files that are only in a container or VM do not go to the Trash. The row of the project shows the current step until all is done.

The same buttons are on the page of a project with worktrees, and in the **Overview** of the only folder of a project.

**Sandbox** in **New Worktree** selects where the new worktree runs: **Mac Sandbox**, **Container**, **macOS VM** or **Mac**. The tag **Default** marks the default of the project, which is selected first. Change it later in the **Sandbox** card in the **Overview** of the worktree. **Check Out** on the page of the project and **New Worktree** of a branch use the default.

To remove a worktree, right-click it and select **Remove Worktree…**. Git removes the folder and the branch stays. Delete the branch in **Branches** on the page of the project, or in the **Overview** of its only folder. If the worktree has changed files, the dialog shows their number, and **Remove Worktree and Changes** deletes them too.

## Fetch and update branches

The app fetches each project when it starts, when it becomes active, when you click **Refresh** on **Home** or **Fetch** in **Overview**, and every 5 minutes.
The fetch uses the sign-in of the GitHub CLI, so run `gh auth login` one time.

The sidebar shows the distance of each branch to its upstream branch:

- `↓3`: the branch is 3 commits behind.
- `↑1`: the branch has 1 commit that is not pushed.

To update a branch, right-click it and select **Update Branch**.
The app fetches, then moves the branch forward to its upstream branch.
If the branch has its own commits or changes that are in the way, git refuses and the app shows the error.

To update the branches without a click, turn on **Update branches after each fetch** in the settings.
After each fetch, the app then moves each branch forward that is behind and has no own commits.
If changes are in the way, the app tries again after the next fetch.

**Update Automatically** in the **Overview** of a folder is on by default. To stop the updates of one branch, clear it.
After each fetch, the app then moves the branch forward when no file of the folder is changed and the branch has no own commits.

## Open folders of different projects together

A group opens folders of different projects in one container, one VS Code window and one terminal. For example, Claude Code can then search an architecture project and the projects of its services together.

1. Click **Add** › **New Group…** at the top of the sidebar.
2. Type a name.
3. Select a folder or more of each project: the main checkout or a worktree.
4. Click **Create**.

The group shows under **Groups** at the end of the sidebar. Its folder is in `~/Library/Application Support/CodeGrail/groups` and has a link to each folder. A group has no **Git** and no **GitHub**: commit the changes in the folder of each project. The **Overview** of the group shows its folders. A click on a folder shows it. A group runs in a container, in a VM or on the Mac, like a folder. **Network Access…** in its **Sandbox** card sets the network rules of the group. To change the name or the folders of a group, click the pencil next to its name or **Edit** in **Folders** in its **Overview**, or right-click it and select **Edit Group…**. The group keeps its folder and its settings. If the editor of the group runs, it starts again with the new folders. To delete a group, right-click it and select **Delete Group…**. The app moves the folder of the group to the Trash. The folders of the projects stay.

## Open Quickly

Press ⌘G, or select **View > Open Quickly…**, to find a project, a folder or a file of all projects. The search shows in the middle of the window. The list starts with **Home**, **Terminal** and **Settings**: select one to go to that page.
Or type in **Search** at the right of the toolbar: the results show below the field. ↑ and ↓ select, ↩ opens. ↩ without a selection opens the first result.
Type parts of the name. Each word must match, in the name or in the folders of the file. ↑ and ↓ select, ↩ or a click opens, and Esc closes.
A project shows its page, and a folder shows its last view. A file opens in VS Code of its folder. If VS Code of the folder already runs, in a container or on the Mac, the file opens in it like `code file` in its terminal. Else VS Code loads with the file.
The list shows the projects and folders at once. When you start to type, git reads the files of all folders: the files of git and the new files that git does not ignore, up to 20,000 for each folder. Each key starts a new search and stops the one before.
Type `>` first to find an action, like **Show Home**, **Show Git**, **Refresh Projects**, **Clone from GitHub…**, **Check Out Branch…** or **Check Out Pull Request…**. The list shows only the actions that the selection can do.
⌘G stays with the app, also in VS Code and in the terminal.
