---
sidebar_position: 2
---

# Get started and overview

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
4. Version 0.2.0 is not notarized, so macOS blocks its first start. For this version, open **System Settings > Privacy & Security** and click **Open Anyway**.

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

## See the overview of a worktree

Switch to **Overview** at the top of the window, or press ⌘1. ⌘2 shows **VS Code**, ⌘3 the **Terminal**, ⌘4 **Git** and ⌘5 **GitHub**. The names at the top of the window show these shortcuts. **Views** in **Settings** changes the order. On the page of a project, ⌘1 shows **Overview** and ⌘2 **Git**: the number is the place of the name at the top of the window.

A folder in a macOS VM also has **VM** after **VS Code** (⌘3). The views after it move one number up. **Open Screen** in **VM** shows the desktop of the VM in Screen Sharing. The user and the password are `admin`.
The header is at the top. Below it, cards show the git history and the changed files, and then the container and the network.

The git history, the changed files and the button of the main branch show the state of the last time at once, also after a restart. The app reads the new state when you open **Overview**. The button works when the new state is there.

- The header shows the name, the branch and the folder. The arrow next to the folder shows it in the Finder.
- A row under the name has buttons in one style: an icon, a title and a line under it. **Fetch** fetches the project and counts the commits again. Its line shows the time of the last fetch, for example "Last fetched 3 min. ago", also of a fetch in the terminal. Next to it are **Push** and the button of the main branch.
- **Open on the Mac** in the same row opens the folder in an app on the Mac. Its menu shows only the apps that are installed:
  - **Xcode** shows when the folder has an Xcode workspace, an Xcode project or a `Package.swift` at its root.
  - **VS Code** opens the folder in the VS Code app.
  - **IntelliJ IDEA** opens the folder as a project, also with the Community Edition.
  - **Ghostty** opens the folder with the shell of your Ghostty settings. For fish, set `command` there.
  - **Terminal** shows when Ghostty is not installed. It starts fish, or your login shell if fish is not installed.

  These apps run outside the sandbox, also for a folder with a container or a VM.
- **Update Automatically** is at the top right. After each fetch, it moves the branch to the newest commits of the remote when no file is changed and the branch has no own commits. It is on by default.
- **Push** shows when the branch has commits that its upstream branch does not have, with a line like **3 commits not pushed** and a badge with the count. It pushes them with git on the Mac, without the hooks of the project. A branch without an upstream branch shows **The branch is not on the remote**: the push makes the branch of the same name on `origin`. **Git** shows the same button under the title **History**.
- **Git history** shows the last 5 commits on a time line, with their branches and tags. **Show All** switches to **Git**.
- **Commands** shows the 5 commands that you ran most in the terminal of this folder, for example `npm install` or `mvn clean install`. Click one to run it in the terminal of the folder, or press ⌥⌘1 to ⌥⌘5 for the button at that place (**File > Run …**). Each button shows its shortcut. Each button shows how often the command ran, like `npm start ×12`. The command that ran most comes first. In a shell on the Mac, a click runs a command of the project files at once if the folder runs on the Mac. It only types each other command.
  After them, **Commands** shows the commands of the project files, in the folder and in its direct subfolders:
  - `package.json`: `npm install`, `npm start`, `npm run dev`, `npm run test`, then the other scripts. With `packageManager` or a lock file of pnpm, Yarn or Bun, the commands use that tool. If a folder runs on the Mac and the Mac does not have the tool, the commands start with `npx`, like `npx pnpm install`. The `npx` of Node.js asks before it downloads the tool.
  - Python: the install into `.venv`, or with uv or Poetry, the start of `main.py`, `app.py` or `manage.py`, and the tests.
  - Maven and Gradle: install or build, run and test, with `mvnw` or `gradlew` if the project has it. The containers have no uv, Poetry or Bun of their own. **Tools** reads only the files at the root of the folder, so for a Maven, Gradle or Make project in a subfolder, select its tools there.
  - `Makefile`: `make`, then `make run`, `make start`, `make dev` and `make test` if the file has these targets, then the other targets. If the project has a `Kconfig` file but no `.config` yet, like the Linux kernel, `make defconfig` shows in place of `make`: it makes `.config` with the standard options. The app does not run `make` to find them, so targets from variables, patterns and included files do not show. Files that the makefile builds show only if `.PHONY` names them.
    To give a button a readable name, write it after `##` in the line of the target, like `test: ## Run the tests`. The button then shows **Run the tests**, and its tooltip shows `make test`. If a project describes targets like this, only these are buttons, and **More** has all commands.
  - Xcode: build and test of the shared schemes, for a folder in a VM or on the Mac.

  Commands that need an install or a build show only after it, also the ones that you ran before. The app looks for the result in the folder after each command in the terminal, and every 10 seconds:
  - `package.json` with dependencies: the scripts show when `node_modules` exists, or `.pnp.cjs` of Yarn. The packages of an npm or Yarn workspace can be in the root folder.
  - Python with `.venv`: start and test show when `.venv` exists. With uv or Poetry, they always show.
  - Maven and Gradle: run and test show when `target` or `build` exists. In a project with modules, they always show.

  With more than 10 of these commands, only the main ones are buttons. **More** at the right then shows all: the main commands of each tool on top, and the others in **Other Commands**. The bar at the bottom of the terminal has the same buttons and **More**. The card starts a new row when the buttons do not fit. The bar keeps one row that scrolls.
- **Changed files** lists the files that are not committed, with their folder and their status, for example **Modified** or **Untracked**. It shows the first 8 files. **Review** switches to **Git**, where you can see the diffs and commit.
- **Container** shows the status of the container and its name. **Stop** stops the container and the programs in it, also while it starts. **Start** starts it again, and VS Code opens the same files. **Delete…** also deletes the data of the container: the open files, the layout and the terminal history of VS Code. Your folder stays, and the next **Start** makes a new container. Graphs show the CPU use and the memory use of the last minutes. When the programs use 90% or more of the memory, **Add 2 GB and Restart** gives each container and VM of the project 2 GB more and starts this one again. **Memory** under the graph sets the memory of each container and VM of the project, from the next start. **Today** shows the data that the container received and sent today. The app keeps this number in `~/Library/Application Support/CodeGrail/usage.json`, so it stays when the app or the container starts again. **Disk** shows the size of the container while it runs: its Linux system with the installed programs, and the data of VS Code. Your folder is not in it.
- **VM** shows the same for a macOS VM. **Delete…** deletes the VM with its disk, so the tools and files that are only in the VM are gone. The app reads the numbers in the VM through the guest agent of Tart. **Disk** shows the space that the disk of the VM uses on the Mac, and the size of the disk.
- **Network** shows the last 3 connections of the container and, in red, how many connections the firewall blocked. **Show All** switches to **Network**.

The button of the main branch in the header compares the branch with the default branch of `origin`, for example `origin/main`. Its line shows how many commits the branch is ahead and behind, for example "1 ahead, 3 behind". The arrow at its right opens a menu with all actions.
The app fetches first. Then:

- If the branch has no own commits, **Update to origin/main** moves it forward.
- If the branch has own commits, the button rebases on the main branch or merges it. The menu has both, and **Default** selects what the button does. The default is rebase.
- **Reset to origin/main…** in the menu does a hard reset. It always works, also when the branch is the same as the main branch: then it can still delete the ignored files. It asks first and lists the first 3 changed files. Then it moves the branch to the main branch and removes the changes, also new files. Own commits leave the branch. Pushed commits stay on the remote. **Reset** keeps the files that git ignores. **Reset and Delete Ignored Files** deletes them too, like `git clean -dxf`: for example `.env`, `node_modules` and build output.

A button that cannot run is dimmed. Hold the pointer over it to see why, for example "Commit the changes first, or reset them."
If a rebase or a merge stops on a conflict, the app undoes it and shows the error. Then rebase or merge in the terminal.

## See the git history

The history is in **Overview**, next to **Changed files**.
It shows the last 5 commits of the branch on a time line, with their branches and tags.
Git runs on the Mac, so the history shows also while the editor starts.

Click **Git** at the top of the window, **Show All** above the history, or **View > Show Git** (⌘4, or ⌘2 on the page of a project), to see the last 200 commits.
When files have changes that are not committed, **Git** shows their number, for example **Git (3)**. When the branch has commits that are not pushed, **Git** also shows their number, for example **Git (3) 1↑**. The numbers are orange.
**History** shows the commits on a time line. Type in **Filter messages** to show only the commits whose message has the text, or whose commit ID starts with it. While **Git** shows, ⌘F moves the keyboard focus to **Filter messages**. If the sidebar has the keyboard focus, ⌘F goes to **Filter** in the sidebar. Select a commit. When you scroll it out of view, a copy of it stays at the top or bottom of the list. Click the copy to scroll back to it.
Use the keyboard like in a Finder column view. Click a commit or a file first, then ↑ and ↓ select the commit or file above or below, → moves from **History** to **Changed files**, and ← moves back. → in **Changed files** moves into the diff: the arrow keys then scroll the diff up, down and to the side, and Esc moves back to **Changed files**. ↑ on the newest commit selects **Uncommitted changes**. The list with the keyboard focus shows its selection in color, the other list in gray. Click the short commit ID above the diff to copy the full ID.
Drag the line between **History**, **Changed files** and the diff to change their size. The app keeps the sizes.

Above the changed files, the selected commit shows its whole message: the subject, and up to 3 lines of the rest. Scroll to read more lines, or click the arrows next to them to show up to 20 lines. Click them again to show 3 lines.
**Uncommitted changes** stays above **History** as you scroll. It shows the number of files you have not committed, and the lines they add and remove. All lines of a new text file count as added.
Select a file in **Changed files**, to the right of **History**. Hold the pointer over its status icon to see what changed.
The diff opens in the third column. In a narrow window it appears below both lists.
You can also click a commit or a changed file in **Overview** to open its diff in **Git**.
**Unified** shows the old and new lines in one column. **Split** shows the old lines on the left and the new lines on the right.
The gear menu next to them has two options:

- **Wrap Lines**: long lines wrap. Turn it off to scroll long lines to the side. In **Split**, each side has its own scroll bars, and both sides scroll together.
- **Show Whitespace Changes**: turn it off to hide lines that changed only in spaces or tabs.

The app keeps your choices.

## Commit changes

If the worktree has changes that are not committed, click anywhere on **Uncommitted changes** above **History** in **Git**.
The form stays when you select a commit, so you keep the message that you typed.
Select a file to see its diff.
Type a message and click **Commit 13 Files** (⌘↩). The app stages all changes and new files, and commits them.

Under the title **History**, above the last commit, **Git** has **Fetch**. When the main branch has new commits, the card that updates the branch is next to it, for example **Update** with "3 behind origin/main". In a very narrow column, it is below **Fetch**. **Push** shows under them when the branch has commits to push. **Overview** always shows the button of the main branch, with **Reset** in its menu.
To push the branch after each commit, select **Push** next to the button. The button becomes **Commit and Push 13 Files**. The app keeps this setting for all folders. A folder without a branch does not show **Push**.
To take back all changes, click the trash button in the title of **Uncommitted changes** or of **Changed files**. **Discard All Changes…** asks first, then puts all files back to the last commit and deletes the new files that git does not know. The files that git ignores stay.
Right-click a file in **Changed files** to take back its changes. **Discard Changes…** asks first, then puts the file back to the last commit. A new file that git does not know is deleted and does not go to the Trash. For a new file, **Add to .gitignore** adds a line for the file to `.gitignore` in the worktree, and **Add All Files Named …** adds a line for the files with its name in all folders.
If the new files include common files that most projects do not commit, like `.DS_Store`, `node_modules/`, `target/` or `dist/`, a bar above **Changed files** shows a button for each. A click adds the line to `.gitignore`.
For a long message, click the arrows next to **Write with Claude**. The message field becomes large. Click the arrows again to make it small.
The commit has the same name and email as the commits in the container.
Git runs on the Mac without the git hooks of the project.

Click **Write with Claude** to get a message from Claude Code on the Mac.
Claude gets the diff and the names of the new files, but no tools.
It must be signed in on the Mac.
**Write with Claude, Commit and Push** (⇧⌘↩) does all steps with one click: Claude writes the message, then the app commits all changes and pushes the branch, without a question. If **Push** is off, the button is **Write with Claude and Commit**. It works only when the message field is empty. If the commit fails, the message stays in the field.

## See the GitHub page

Click **GitHub** at the top of the window, after **Git**, or select **View > Show GitHub** (⌘5).
The app shows the GitHub page of the worktree in the window:

- the pull request of the branch, also when it is merged or closed,
- for a branch `pr-<number>`, that pull request,
- else the page of the branch. The main branch always shows its branch page.

Sign in to GitHub in the page once. The app keeps the sign-in.
**Open in Browser** opens the current page in the default browser of the Mac.
If `origin` is not on GitHub, the tab shows **No GitHub Page**.

## See what uses the disk space

Click **Folder Sizes** in the **Overview** of a folder, for example to see how large `node_modules` is.
Or click the name of a project in **Disk Space**, on the page of the project or on **Home**. If the project has worktrees, **Folder** at the top right selects the main checkout or a worktree. This starts no container.
The list at the left shows the files and folders, the largest first. In the map, each of them is a rectangle, and its area shows its space on disk. Turn on **Show Subfolders** at the top right to also see all files and folders in the folders. The app keeps this setting. The six largest items have the same color in the list and in the map. The other items are gray.
Hold the pointer over the map to see the path and the size of a file or folder. Click a folder in the list or in the map to show its content. The path above the list goes back to a folder above.
The app measures the files each time you open **Folder Sizes**. The data of the container is not in it: see **Disk Space** on the page of the project.
To return to the page before, click **Back** at the top left or press ⌘[.
