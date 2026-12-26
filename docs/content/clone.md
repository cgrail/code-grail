---
sidebar_position: 4
---

# Clone projects

## Clone projects from GitHub

The app clones GitHub repositories with the GitHub CLI on the Mac. It uses the sign-in of the GitHub CLI.

1. Install the GitHub CLI with `brew install gh`.
2. Run `gh auth login` in Terminal.
3. Click **Add** at the top of the sidebar, then **Clone from GitHub…**.
4. Select the owner and the repository. The list does not show the repositories that are already projects in the workspace folder.
5. Set the options of the project, then click **Clone**:
   - **Sandbox**: **Container**, **macOS VM**, **Mac Sandbox** or **Mac**, for the main checkout and as the default for new worktrees.
   - **Start the container when you select a folder**, on by default. For a VM it is off by default.
   - **Memory** of each container or VM of the project. The default is **Memory** in **Containers** of **Settings**.
   - **Network Access**: **Full** is the default and allows all hosts. **Limited** turns on the firewall. Select it only if you know which hosts the project needs: installs, builds and tools can fail until you allow their hosts. The option does not show for the **Mac**, which has no firewall.
   - **Update Automatically**: after each fetch, the main checkout moves forward to its upstream branch when no file is changed. It is on by default.

   The app sets the options before it opens the project. Change them later in the **Overview** of each folder. **Default Sandbox for New Worktrees** on the page of the project changes the default.

The app clones the repository to `<workspace>/<repository name>`. The new project shows in the sidebar at once, with the progress in percent, and the app selects it.
**Clone from GitHub** shows in place of the content, with **Back** (⌘[) at the top.
While the clone runs, its page shows the progress and the time. Click **Show Log** to see all output of git. You can select another folder, or start another clone. No container starts before the clone is complete.
When the clone is complete, the project replaces it. If the clone is still selected, the app selects the main checkout.
If the clone fails, its row gets a red dot, and its page shows the error. **Try Again** starts it again, and **Remove from Sidebar** removes the row.
If a repository uses Git LFS and `git-lfs` is not installed, the clone stops with an error.
Click **Install Git LFS**: a terminal runs `brew install git-lfs` and then checks out the files of the clone.
The owner list shows your GitHub account and its organizations. Your account shows with the name of your profile, for example "Christian Grail (cgrail)".

## Clone from an address

1. Select **Home**.
2. Paste the address of the repository into **Clone a Repository**. These forms work:
   - A web address, like `https://github.com/ggml-org/llama.cpp` or `https://gitlab.com/group/name`, also without `https://`. `http://` and `git://` work too.
   - An SSH address, like `git@gitlab.com:group/name.git` or `ssh://git@example.org/name.git`.
   - `owner/name` for a repository on GitHub, like `ggml-org/llama.cpp`.
3. Click **Clone…**, set the options, then click **Clone**.

The address of a page in the repository works too on GitHub, GitLab, Bitbucket, Codeberg and SourceHut, and on other hosts if the name in the address ends with `.git`. The clone gets the default branch.
`https://git.kernel.org` gives the Linux kernel of Linus Torvalds. The start page of another git host is not a repository. Open the repository there and copy its address.
If the workspace folder has a clone of the repository, the app selects it. If another project has the same name, for example a fork, the new clone gets the folder `<owner>-<name>`. A name like `.github` loses the point at its start, because the app does not show hidden folders.
The app clones from GitHub with the GitHub CLI. From another host, it clones with git on the Mac and the sign-in that git has for the host. For a private repository on another host, use the SSH address. With an `https://` address, the clone works, but a later fetch does not, because it uses only the sign-in of the GitHub CLI.
Before the first clone from an SSH host, run `ssh git@<host>` one time in a terminal and accept its key. The key must not need a passphrase, or it must be in the SSH agent.

## Open a repository from github.com

The app opens the links of **Open with GitHub Desktop** on github.com, like `x-github-client://openRepo/https://github.com/owner/name?branch=main`.
If the workspace folder has a clone of the repository, the app selects the folder on the branch of the link, else the project.
If it has no clone, **Clone from GitHub** shows with only this repository and its options. Click **Clone** to clone it to `<workspace>/<repository name>`.
If GitHub Desktop is installed too, macOS sends the link to one of the two apps. To select the app, open **General** in **Settings** and set **Open with GitHub Desktop opens** in **Links from GitHub** to **Code Grail**. The list shows each app that can open the links, so you can select GitHub Desktop again.
