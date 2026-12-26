---
sidebar_position: 8
---

# Claude

**Claude** at the bottom of the sidebar, below **Terminal** and above **Settings**, runs Claude Code on your Mac in the workspace folder. The switch at the top of the window selects how it shows:

- **Chat**: type a question and press Return. Claude Code answers in the same chat, and remembers the questions before. In the chat, Claude Code can read the files of the workspace and the logs of the app, but it cannot change files or run commands. Each chat is a tab with the first question as its name. **+** after the last tab starts a new chat. Claude does not know the questions of the other tabs.
- **Terminal**: Claude Code runs in the tab **Claude · Mac** of the workspace terminal, with all its tools. It asks before it changes something.

The app keeps the switch after a restart. Claude Code must be installed on the Mac. The page **Before You Start** can install it.

## Ask Claude about an error

If something does not work, click **Ask Claude…** on the failed start, or in an error message.
**Claude** opens with the problem and the path of the log: in **Chat** in a new tab, in **Terminal** in a new tab.
To ask without an error, select **Help > Ask Claude…**.

## Sign in to Claude Code with your Claude plan

You sign in one time. All containers and Mac sandboxes share the sign-in.

1. Open an editor.
2. Open a terminal in the editor and run `claude`.
3. Enter `/login` and select the Claude account login.
4. Open the link. It opens in your default browser.
5. Sign in, copy the code and paste it in the terminal.

The Claude Code extension then uses the same sign-in.
If the extension asks you to sign in again, reload the editor window.

## Your Claude Code settings, skills and plugins

Each container gets the Claude Code setup of your Mac when it starts:

- `~/.claude/settings.json`: the container copies it. Changes in the container stay until the next start.
- `~/.claude/skills` and `~/.claude/plugins`: the container mounts them read-only.

Install and update plugins on the Mac, then restart the editor.
If a plugin needs a host that the firewall blocks, add the host in **Network Access** of the project.

## Install the Claude Code extension

The extensions folder is shared by all containers.
Install the Claude Code extension one time from the Extensions view of any editor.
