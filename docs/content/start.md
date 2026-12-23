---
sidebar_position: 2
---

# Get started

## Requirements

- A Mac with Apple silicon and macOS 26 or later.
- Git, with `user.name` and `user.email` set in the global git config.
  Commits in the containers use the name of your GitHub profile when the GitHub CLI is signed in, and else `user.name`.
- Optional: Apple's `container` tool, to run a project in a Linux container. Install it from <https://github.com/apple/container/releases>. The app works without it, for example with projects on the Mac or in a VM. When **Container** is selected and the tool is missing, the **Sandbox** card in the **Overview** of each folder, and the page in place of VS Code, show **Download the Container Tool**, **Check Again** and **Ask Claude…**. **Check Again** starts the containers that waited for the tool.
- Optional: the GitHub CLI `gh`, to clone projects from GitHub.
- Optional: the VS Code app, to run a folder without a container.
- Optional: Tart, to run a project in a macOS VM. Install it with `brew trust openai/tools; brew install openai/tools/tart`. **Before You Start** checks it. When **macOS VM** is selected and Tart is missing, the **Sandbox** card in the **Overview** of each folder, and the page in place of VS Code, show the same help: **Install with Homebrew**, **Tart Website**, **Check Again** and **Ask Claude…**. **Check Again** starts the VMs that waited for Tart.

When the app starts the first time, it checks these items and shows the missing ones on the page **Before You Start**.
Later starts show the page only when a required item is missing. **Install** runs the install in a terminal on the page. **Back** (⌘[) or **Continue** closes the page.
Click **Install** to install an item in a terminal, or **Download** to open its download page.
To check again, select **Code Grail > Check Requirements…**.

## Install

1. Download [CodeGrail.dmg](https://github.com/cgrail/code-grail/releases/latest/download/CodeGrail.dmg). Older versions are on the [releases page](https://github.com/cgrail/code-grail/releases).
2. Open the file and drag **CodeGrail** to **Applications**.
3. Start the app from **Applications**. macOS can refuse to run it from another folder.
4. macOS blocks the first start, because the app is not notarized. Open **System Settings > Privacy & Security** and click **Open Anyway**.

## Workspace layout

Select one workspace folder. To select another folder later, open **Code Grail > Settings…** and click **General**. The app expects this layout:

```
workspace/
  project1/                  main checkout with the .git folder
  project2/                  main checkout with the .git folder
  worktrees/
    project1-main            worktree of project1, branch main
    project1-feature1        worktree of project1, branch feature1
    project2-feature2        worktree of project2, branch feature2
```

- Every folder in the workspace folder that has a `.git` folder is a project.
- If you select a project folder, the app uses its parent folder as the workspace folder.
- The app lists the worktrees that git knows for each project.
- New worktrees go to `worktrees/<project>-<branch>`. A `/` in the branch name becomes `-`.

## Start

1. Start Code Grail.
2. Select the workspace folder.
3. Select the main checkout of a project or a worktree.

The first start takes some minutes.
The app installs the default Linux kernel of the `container` tool, builds the container image, and the container downloads the VS Code server once.
If the `container` tool is not installed, the editor area shows a link to its download page.

While an editor starts, the editor area shows all steps of the start, the time since the start and the last line of output.
A small Ghostty terminal under the steps shows the output of the commands and of the container while they run.
Click **Make Log Large** to show the log in the full editor area. Click **Make Log Small** to show the steps again.
Click **Copy Log** to copy it, for example for a bug report.
If a start fails, the log stays open. If the container stopped, the log shows its output and its boot log.
