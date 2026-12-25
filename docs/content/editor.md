---
sidebar_position: 6
---

# VS Code and the terminal

At the top of the window, switch between **Overview**, **VS Code** and **Terminal**.
VS Code and the terminal run in the container of the selected project or worktree.

- The terminal is a Ghostty terminal. It uses your Ghostty settings from `~/.config/ghostty/config`, for example the font and the theme. If **Terminal colors** is **Same as the app**, the colors of the app **Theme** replace the colors of your settings.
- The terminal runs `fish` as the user `dev` in the folder of the worktree. `claude`, `git-lfs`, `vim`, `vi` and `wget` are installed.
- The prompt shows the name of the current folder and `@container`, for example `project1-main@container> `.
- `ls` runs as `ls -1hF`: one entry per line, sizes like `4.0K`, and `/` after folders. `command ls` runs the plain `ls`.
- When Claude Code in VS Code of a container or VM waits for you or is done with a task, the folder in the sidebar shows a bell, and **VS Code** at the top of the window shows a dot. They go away when you look at VS Code of the folder. Hooks in the managed settings of Claude Code tell the app: `/etc/claude-code/managed-settings.json` in the container, and `/Library/Application Support/ClaudeCode/managed-settings.json` in the VM. Your own Claude settings stay as they are. Folders on the Mac show no bell for VS Code.
- When a program in a terminal that you do not look at asks for you, its tab and its folder in the sidebar show a bell. For example, Claude Code asks a question, waits for a permission or is ready. The bell goes away when you click into the terminal. The terminal reacts to the notifications and the bell of the program. The container and the VM tell Claude Code that the terminal is Ghostty, like on the Mac, so that it sends its notifications.
- **Terminal tabs on the left** in the settings, or **Tabs on the Left** in the `…` menu of the tabs, shows the tabs in a column on the left. The buttons for new terminals are at the bottom of the column.
- When the firewall blocks a host while you look at the terminal of a container or VM, a bar at the top shows the host. **Allow** adds it to **Network Access** of the project, and the running containers and VMs of the project can reach it at once: run the command again. For more than one host, **Allow** is a menu with each host and all hosts. After **Close**, the bar does not show these hosts again until the container or VM restarts. It leaves out hosts for usage data and addresses without a host name: **Network** shows them for a container.
- The bar at the bottom of the terminal shows the commands that you ran most in this folder, like **Commands** in **Overview**. A click runs the command in the shell with the keyboard, or in a new tab. In a shell on the Mac, a click runs a command of the project files, like `make test`, at once if the folder runs on the Mac. It only types each other command: press Return to run it. A program in a terminal can make up a command, and a container can change the project files, so these cannot run on the Mac with one click.
- The app counts each command that succeeds in fish (in the container and on the Mac), in zsh (in a VM and on the Mac) and in bash (on the Mac). A command that you stop with Ctrl-C counts too, like `npm start`, because a server ends only so. A command in a subfolder gets its own button, like **ui: npm start** and **server: npm start**. A click goes to the subfolder first, from any folder of the shell. Commands outside the folder do not count. It skips commands like `cd`, `ls` and `git status`. For zsh and bash on the Mac, the app sets start files in `~/Library/Application Support/CodeGrail/shell`. They read the start files of the user first. Bash then starts as a shell that reads the start files of a login shell, not as a login shell. If bash does not put a command into its history, like a repeat with `HISTCONTROL=ignoredups`, the app does not count it. The counts are in `~/Library/Application Support/CodeGrail/commands.json`.
- The terminal stays open when you switch to VS Code or to another worktree.
- The terminal has tabs. Two buttons at the top right open a new tab: the box with a plus opens **fish · Container**, the laptop with a plus opens a shell on the Mac.
  The Mac button opens the default terminal if it is on the Mac, else the first shell. If fish is on the Mac, it comes first.
- **+** after the last tab opens a new tab with the default terminal, like in a browser. In a VM or on the Mac, a container terminal opens there.
- ⌘T (**File > New Container Terminal**) opens a new tab in the container. ⇧⌘T (**File > New Mac Terminal**) opens a new tab on the Mac, like the laptop button.
- **Default Terminal** in the `…` menu, or **Terminal** in the settings, selects the shell of the first tab of a worktree. The default is **fish · Container**.
- The `…` menu also opens the other shells on the Mac, like **zsh · Mac**.
- Click the split button or press ⌘D (**File > Split Terminal Right**) to open one more shell of the same kind to the right of the shell with the keyboard.
  Hold Shift on the split button, or press ⇧⌘D (**File > Split Terminal Down**), to open it below.
  **Split Right** and **Split Down** in the `…` menu split with an other shell. The shells of a split tab start with the same size. Drag a divider to change the sizes.
  In a split tab, each shell has a bar with its name and a close button.
- ⌘W in a terminal closes it: in a split tab only the shell with the keyboard, else the tab. Outside the terminal, ⌘W closes the window.
- In a Mac terminal, git ignores the hooks and the file monitor of the project, like the other git commands of the app.
  The container can write the `.git` folder, so its hooks must not run on the Mac.
- If a shell ends, it closes. A tab closes with its last shell. If no tab is open, the page shows **New Container Terminal** (or **New VM Terminal**), **New Mac Terminal** and the **Commands** of the folder. Click one to open a terminal.
- If the container stops, its shells close. The shells on the Mac stay open.
- The first time you select a project, a bar at the top asks if the app opens projects in VS Code or in the terminal. You can change this in the settings.

## The terminal of the workspace

**Terminal** at the bottom of the sidebar, above **Claude** and **Settings** (⌘,), opens shells on the Mac in the workspace folder. It has tabs and splits like the terminal of a folder. **Install with Homebrew** for Tart runs in a new tab of it, and **Claude** in **Terminal** too. The tab types the command into the shell on the Mac of the **Terminal** setting, fish if it is installed, so the shell stays when the command ends, and ↑ gives the command again.

## Editor settings and extensions

When no file is open, VS Code starts with a preview of the README of the folder. If the folder has no README, VS Code shows its welcome page.
If files were open the last time, VS Code opens these files again.

All editors share the VS Code settings, keybindings, turned-off extensions and layout.
The editor keeps them in the storage of the web view. They stay when you restart an editor or the app.
Installed extensions are shared by all containers.

The app opens all editors through one address: `http://127.0.0.1:47800/<container name>/`.
If another program uses port 47800, the editors do not start. Stop that program, or quit the second copy of the app.

## Updates of VS Code and the extensions

Each editor downloads new versions of the VS Code server and updates the extensions by itself.
A running editor uses them after a reload.
The app reloads an editor that was hidden for 15 minutes, one time until you select it again.
**Warning:** The reload also starts a Claude Code session in the VS Code panel again. Sessions in the terminal of the app keep running.
To get a new Claude Code version in the containers, click **Rebuild Image** in the settings.
