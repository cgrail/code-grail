# Code Grail

**[Download Code Grail for Mac](https://github.com/cgrail/code-grail/releases/latest/download/CodeGrail.dmg)** (`.dmg`, for Apple silicon and macOS 26 or later)

A Mac app for people who work on many git and GitHub projects at the same time.
Each project and each worktree gets its own VS Code, and that VS Code runs in its own Linux container.

- **Secure by default:** a container can only see its own worktree.
  An agent in one container cannot see the rest of your Mac or your other projects.
  If you know which hosts a project needs, you can also limit its network to them.
- **No Docker:** the app uses Apple's free `container` tool.
  You do not need Docker Desktop or a Docker license, and you do not need to start a Docker app first.
- **No new sign-in:** the app uses the GitHub CLI `gh` that you already use.
  Clone your repositories with it, and the app uses its sign-in to list, clone, fetch and push.
  You do not sign in to the app, and you do not need a separate GitHub token.
  To limit what the containers can push, you can save your own token. See **Push from the containers**.
- **Your editor and your agent:** open the project in VS Code with your favorite extensions, for example Claude Code or Codex.
  Or open a terminal in the container: Claude Code is already installed there.
- **Git and GitHub in one window:** see the changes and the git history of the worktree, and commit them.
  The GitHub page opens in the window and goes directly to the project, the branch or the pull request that you work on. A branch that is not on GitHub yet opens the project.
- **Always up to date:** the app fetches all projects when it starts, when it becomes active and every 5 minutes.
  The sidebar shows how many commits each branch is behind or ahead. One click, or a setting, moves the branches forward.
- **Worktrees in one click:** start a new branch for a feature, or check out a remote branch or a pull request.
  Each gets its own worktree and container, so you work on many branches at the same time.
- **One window for all projects:** you do not search with ⌘Tab through many VS Code windows, terminal windows and browser tabs with pull requests.
  Select a worktree in the sidebar, and its editor, terminal, history and GitHub page are there.

The sidebar on the left shows your projects and their worktrees. The right side shows VS Code, the terminal, the git history or the GitHub page of the selected worktree.

## Documentation

Read the [documentation](https://grails.de/code-grail/): how to start, all features and the settings.

## Development

To build, test and release the app, read [DEVELOPMENT.md](DEVELOPMENT.md).
