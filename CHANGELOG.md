# Changelog

## 0.2.0

- The app compiles. Before, the firewall script had an escape sequence that Swift does not accept.
- The image version is 2, so the app builds the image again.

## 0.1.0

- The sidebar shows the projects of a workspace folder and the git worktrees of each project.
- Each project or worktree opens in its own VS Code editor in an Apple container.
- Switching between editors keeps open files, terminals and scroll positions.
- Editor shortcuts such as Cmd+P and Cmd+W go to the editor.
- Containers see only their worktree and the `.git` folder of their project.
- A firewall allows only the hosts that Claude Code and VS Code need, plus hosts from the settings.
- Claude Code sign-in with a Claude plan is shared by all containers.
- New worktrees go to `worktrees/<project>-<branch>`. You can also remove worktrees.
- Links from the editor open in the default browser.
