---
sidebar_position: 1
sidebar_label: Get started
slug: /
---

<!-- README -->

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

## Update

The app looks for a new version on GitHub when it starts and every 6 hours, and downloads it in the background.
When the new version is ready, **Update and Restart** shows at the top right of the window.
Click it to install the version and start the app again. This ends the open terminals and stops the containers, like when you quit the app.

If your macOS user cannot change the folder of the app, the button does not show. Then install the new version by hand, like above.

## Where to go next

- [Workspace and overview](overview.md): the workspace folder, the first start, and **Overview**, **Git** and **GitHub**.
- [Projects and worktrees](projects.md): **Home**, the sidebar and new worktrees.
- [Containers, VMs and the Mac](sandbox.md): where your code runs, and what it can reach.
