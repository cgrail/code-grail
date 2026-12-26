---
sidebar_position: 7
---

# Containers, VMs and the Mac

## What a container can do

| Item | Setting |
| --- | --- |
| Files | The worktree, and the `.git` folder of its project. A main checkout mounts only its own folder. |
| Claude Code setup | Read-only: `~/.claude/skills` and `~/.claude/plugins`. A copy of `~/.claude/settings.json`, with its `env` values. |
| Network | All hosts by default. With **Limited** in **Network Access**, only the hosts in `allowed-hosts.txt`, the hosts from **Network Access** of the project, and `github.com` when you are signed in with the GitHub CLI. |
| User | The editor and Claude Code run as the user `dev`, with no Linux capabilities. |
| Root file system | Read-only when this setting is on. |
| Resources | CPUs from the settings, memory of the project. |
| Forwarded ports | Only on `127.0.0.1` of the Mac. The firewall of the container lets in connections from the Mac only, not from other containers. Ports from 1024 up. |
| Editor port | Only on `127.0.0.1`. The app connects through port 47800, with a random token for each app start. |
| Workspace trust | Off. The container is the sandbox, so the editor has no restricted mode. |
| Git push | Over HTTPS to `github.com`, with the token of the GitHub CLI sign-in. The container has no SSH keys. |

Shared between all containers: the VS Code server download, the extensions and the Claude Code settings, sign-in and history.
They are in `~/Library/Application Support/CodeGrail/shared` on the Mac, so that several containers can use them at the same time.
A container can change the Claude Code settings of the other containers and of the Mac sandboxes.

The app runs git on the Mac only to list, add and remove worktrees, to fetch, update, rebase, merge and reset branches, and to commit or discard changes.
For these commands, the app turns off git hooks, because a container can change the hooks in the `.git` folder.

## Run a folder without a container

The **Sandbox** card in the **Overview** of a folder selects where VS Code and the terminal of the folder run: **Mac Sandbox**, **Container**, **macOS VM** or **Mac**. **New Worktree** has the same options for the new worktree. Each option shows how secure it is and its system. **Show More** below the options shows the disk, memory, overhead and start time of each option, and what it protects. A container is the most secure: it sees only its folder, its firewall can limit the hosts, and the tools that a project installs, like Python packages, Node runtimes or Java compilers, stay in it. On the **Mac**, agents can read, change and delete all your files.
**Start the container when you select a folder** at the top right of the card sets if the containers of the project start when you select a folder or when the app starts. It is on by default. For a VM, the switch is **Start the VM when you select a folder** and off by default, because a VM needs more memory and time. If it is off, a folder whose container or VM does not run shows **Overview**, which has **Start**. If you select **VS Code** or **Terminal**, they also show **Start**. **Terminal** with an open shell on the Mac shows the shell. While the container, the VM or VS Code on the Mac starts, and after a failed start, a folder also shows **Overview**. When the start ends, the app does not change the view that you look at. A message at the bottom says that the container is ready, and **Open VS Code** (or **Open Terminal**) there opens the view of the setting **Open projects in**. The message goes away after 8 seconds. A folder that already runs when you select it shows the view of the setting at once.
**Memory** in the **Container** or **VM** card, under the graph of the memory, sets the memory of each container and VM of the project. A project without its own value gets **Memory** in **Containers** of **Settings**. A container or VM gets the new value when it starts again.
Below the options, **Container Settings** or **VM Settings** shows the values, like the Linux system, the tools, the network and the ports. Click **Edit** to change them, and **Done** to show only the values again.

**Linux** in **Container Settings** selects the Linux system of the containers of the project: Debian 12 (the default), Debian 13, Ubuntu 24.04 LTS or Ubuntu 26.04 LTS. All of them have the same tools, like Node.js, git and Claude Code. The first start with a system builds its image, which takes some minutes. A change starts the containers of the project that run again. Your folders and the state of VS Code stay.

**Tools** in **Container Settings** selects the versions of Node.js, pnpm, Python, Java, Maven, Gradle and Make in the containers of the project. The app installs them in the image, so they are there when the container starts, also with the firewall. The first start with new versions builds an image, which takes about a minute. **Automatic**, the default, reads the version from the files of the folder:

- **Node.js**: `.nvmrc`, `.node-version`, or `volta` or `engines` in `package.json`. Without them, the containers have Node.js 22. The app also uses it when 22 is in the range of `engines`, like `>=18`.
- **pnpm**: `packageManager` in `package.json`. Without it, a `pnpm-lock.yaml` gives the version that fits the file, like pnpm 10.
- **Python**: `.python-version`, or `requires-python` in `pyproject.toml`. Without them, it is the Python of the Linux system.
- **Java**: `.java-version`, `.sdkmanrc`, `pom.xml` or `build.gradle`. The app installs Eclipse Temurin in the newest update of the major version. If `pom.xml` or `build.gradle` names no version, it is Java 21.
- **Maven** and **Gradle**: for a `pom.xml` without `mvnw` or a `build.gradle` without `gradlew`. It is Maven 3 and Gradle 9, or Gradle 8 with a Java before 17.
- **Make**: for a `Makefile`. It is `make` with a C and C++ compiler, `flex`, `bison`, `bc` and the files to build with OpenSSL and libelf, from the packages of the Linux system. The Linux kernel needs them. It needs about 0.3 GB.

Node.js 22 is in each container, also without a `package.json`, because the app and Claude Code need it.

The app reads the files when a container starts. To use a new version in a file, stop the container and start it again. If an image cannot install a version, the start fails, and the log shows the reason. Select another version then. A group has no version files of its own, so select its versions.

**Default Sandbox for New Worktrees** on the page of a project selects where the worktrees run that you add later. A project gets this page with its first worktree. Until then, select the sandbox in **New Worktree**. The folders that the project has now stay where they are. In the **Overview** of a folder, the tag **Default** marks the default of the project.
The **Overview** of a folder on the Mac then shows a warning in place of the graphs, and has no **Network** card.
An editor that runs or is selected starts again the other way.

- VS Code runs with `code serve-web` of the VS Code app on the Mac, in the window like before. One server serves all folders without a container.
  The app keeps its data in `~/Library/Application Support/CodeGrail/local-editor`. Its extensions and settings are not the ones of the containers.
- VS Code asks if you trust the folder, because no sandbox protects the Mac.
- When the app quits, or the last folder without a container stops, the app ends VS Code on the Mac with all its processes. When the app starts, it also ends the processes that a crash left.
- The terminal opens shells on the Mac in place of **fish · Container**. The terminal has no button and no menu item for a container terminal, and **New Container Terminal** (⌘T) is off.
- Without a container or a VM, the firewall, the network log, the forwarded ports and the usage graphs do not apply.

> **Warning:** Without a container, VS Code, its extensions, Claude Code and the scripts of the project run as your user on the Mac. They can read and change all your files and reach any host.

## Run a folder in a Mac sandbox

Select **Mac Sandbox** to run VS Code and the terminal on the Mac in the sandbox of macOS (`sandbox-exec`). It starts in seconds and uses the tools on your Mac. It is less secure than a container, because the programs share the system with your Mac.

| Item | In the sandbox |
| --- | --- |
| Files | The programs read and change the folder, and the `.git` folder of its project for a worktree. They cannot read your home folder, other projects, other disks, `/tmp` or the data of Homebrew services. They see only the names in the folders above the project. |
| Tools | Read-only: Homebrew, the tools of macOS and Xcode, and tools in your home folder, like `~/.local/bin`, `~/.nvm`, `~/.cargo/bin` and `~/.pyenv`. |
| Home folder | Each folder has its own home folder. Packages, caches and shell settings go there. Your own shell settings do not apply. In the terminal, `cd` alone goes to the folder of the project or worktree, and `cd ~` goes to this home folder. The prompt says `sandbox` and shows the path from the folder, like `sandbox my-app/src`. In zsh and bash, this applies only to the default prompt of macOS. |
| Claude Code | The skills, the plugins and a copy of `settings.json` of `~/.claude`, like in a container. The sandbox cannot use the sign-in of your Mac, but it shares the sign-in with the containers. If you did not sign in there, run `claude` in the terminal and sign in one time for all. A bar above the terminal reminds you until you sign in or close it. |
| Git push | Over HTTPS to `github.com`, with the token of the GitHub CLI sign-in. The sandbox has no SSH keys. |
| Network | All hosts, and the servers on your Mac, like a local database. There is no firewall and no network log. |
| Mac | The programs cannot open apps, control other apps, read the clipboard or the Keychain, start background jobs or use the `container` tool. |

- Each folder has its own VS Code server, and its own VS Code settings and layout. All Mac sandboxes share the VS Code download and the extensions. The data is in `~/Library/Application Support/CodeGrail/mac-sandbox`.
- The Mac sandboxes and the containers share the Claude Code settings, sign-in and history. A program in one of them can read the sign-in and change the Claude Code settings of the others.
- VS Code asks if you trust the folder.
- A program that uses a sandbox itself does not work, like a build with Xcode or `swift build`. For `swift build`, add `--disable-sandbox`. Use **macOS VM** for builds with Xcode.
- The tools of Xcode, like `git` and `cc`, can print `couldn't create cache file`. They work, because they only miss their cache.
- When the folder stops, its shells close. **Delete…** in the **Mac Sandbox** card deletes its home folder and the state of VS Code. Your folder stays.

## Run a folder in a macOS VM

Select **macOS VM** in the **Sandbox** card in the **Overview** of a folder, in **New Worktree** or as the default on the page of a project to use macOS VMs of [Tart](https://github.com/openai/tart), for example for Xcode builds.

- Each folder gets its own VM, with the name `cg-` and the name of the folder. The first start downloads the image of the project, and each new VM is a copy of it.
- Select the image in **macOS** of **VM Settings**, after a click on **Edit**: macOS 27 Golden Gate or macOS 26 Tahoe, each with Homebrew (some 34 or 27 GB) or with Xcode (some 70 GB). The default is macOS 27 Golden Gate with Homebrew. Select the edition with Xcode for builds of apps for Apple devices. The images without Homebrew are missing, because they have no guest agent of Tart, and the app needs it.
- A new image deletes the VMs of the project after you approve it, with the tools that you installed in them. Your folders stay. The VMs that ran start again from the new image.
- The VM gets the CPUs of the container settings and the memory of the project.
- The VM sees the folder at the same path as on the Mac. A worktree also sees the `.git` folder of its project. It sees no other files of the Mac.
- VS Code runs in the VM with `code serve-web`. The first start downloads the VS Code CLI into the VM.
- The terminal opens **zsh · VM** as the user `admin` in place of **fish · Container**. ⌘T opens it.
- **Firewall** in **VM Settings** is off by default. It is on when **Network Access** of the project is **Limited**, and turning it on selects **Limited**, also for the containers of the project. Turn it on only if you know which hosts the project needs. The VM then gets the host-only network of Tart (`--net-host`): it reaches only your Mac. A proxy in the app lets it reach only the hosts of **Network Access** of the project, like a container. The VM uses the proxy for the system and in its shells. The proxy runs on the Mac, so the agent in the VM cannot turn it off, also with sudo. A tool that does not use the proxy cannot reach the internet. The log of the editor shows the hosts that the firewall blocks. Add them in **Network Access…**, or with **Allow** in the bar over the terminal, if the project needs them.
- Turn off the firewall to let the VM reach any host and your local network. A VM that runs starts again, because Tart sets the network at the boot.
- The VM connects to the proxy in the app, so the firewall of your Mac must let incoming connections reach Code Grail. If it blocks them, for example with **Block all incoming connections**, the VM does not start, and the app shows **Allow in the Terminal**, **Firewall Settings**, **Turn Off the VM Firewall** and **Try Again**. **Allow in the Terminal** types `sudo socketfilterfw --setblockall off --add … --unblockapp …` for the app into the terminal of the workspace and asks for your password. A new build of the app can need this again.
- The VM has no git token and no Claude Code. Install the tools that you need in the terminal of the VM. They stay in the VM.
- When the editor stops, the app stops the VM. When the app quits, it stops all its VMs.
- macOS runs at most 2 macOS VMs at the same time.
- To delete a VM and its data, run `tart delete <name>` in a Mac terminal.

## Open servers of the container on the Mac

The Mac can reach servers in the container, for example a web app on port 3000. The app finds them itself.

1. Start the server in the container, for example `npm run dev`.
2. Within some seconds, the app forwards its port to the same port on the Mac.
3. Click **Ports** in the toolbar and select the port, or click its link next to **Port Forwarding** in the **Sandbox** card in **Overview**. The browser opens `http://localhost:<port>`.

When a server with a web page starts in the container of the selected folder, a toast at the bottom of the window offers **Open**. **Always Open** opens the page, and from then on the page of each new server in the containers of the project, also of folders that are not selected. To turn it off, click **Edit** in the **Sandbox** card, then **Network Access…**, and turn off **Open the page of a new server in the browser** in **Port Forwarding**. To find out if the server has a page, the app asks it one time for `/`. A database or a server that answers only with data gets no toast. Servers that run before the app starts get none too.

A relay in the container finds the servers of the user `dev` each second. VS Code and its extensions stay out.
The server can listen only on `localhost`: the relay makes it reachable on the address of the container.
When the server stops, the app stops the forward and the port on the Mac is free again.
**Ports** in the toolbar shows only when a server runs, and lists only ports with a server. A port that you added stays forwarded without a server. **Port Forwarding** then shows **No server** in place of the link.
If another program on the Mac uses the port, the app selects a free port. When the port is free again, the app moves the forward back to it. The **Ports** menu shows the port on the Mac.
A click on a link to a port that is not forwarded shows a bar with **Forward Port**. It adds the port to **Port Forwarding** of this container and opens the link.

The **Sandbox** card of a folder shows each port of the container and its port on the Mac, like `3000 → localhost:4000`. To change the ports, click **Edit** in the card, then **Network Access…**. **Port Forwarding** there is a table. Each row shows a port of the container and its port on the Mac. When a server runs, a click on the port on the Mac opens it in the browser. To forward a port also before a server listens on it, type the port of the container in the last row, and click **Add**. To use another port on the Mac, for example 4000 for port 3000 of the container, type it in the second field. The change applies without a restart, and only to this container. A row that you added has a trash button.

The ports in `forwardPorts` of `.devcontainer/devcontainer.json` stay forwarded too. Entries of other containers, such as `db:5432`, stay out.

A click on a link in a terminal opens it in the browser on the Mac. In a container terminal, a link to a server of the container, like `http://localhost:3000/`, opens with its port on the Mac. If no server listens on the port, a bar at the top tells you. The terminal opens only `http` and `https` links.

When a program in the container opens a page with `xdg-open`, like `vite --open`, the browser on the Mac opens it with the port on the Mac. A link in VS Code, and a page that a program in the terminal of VS Code opens, also get the port on the Mac: with the mapping 3000 to 4711, `http://localhost:3000` opens as `http://localhost:4711`.
The app opens only pages of servers in the container, like `http://localhost:3000`. It does not open other addresses, because a program in the container sends them.

## See the network connections of a container

Click **Show All** under the network connections in **Overview**, or select **View > Show Network** (⇧⌘N). To return to the view before, click **Back** at the top left or press ⌘[.
The list shows each address and port that the container connects to, and if the firewall allowed or blocked it.
The **Time** column shows when the container last connected, for example "5 minutes ago". The newest connections are at the top.
Each address shows the host name that the container looked up. A small DNS cache in the container logs these names.
**About** tells what a known host is, and if the container needs it.
An address shows without a name if the container connected without a DNS lookup.
For such an address, **About** shows the company that owns the network, for example Microsoft.
The app asks the public address registry at `rdap.org` for it, and sends only the address.
**Allow** adds a blocked host to **Network Access** of the project. For an address without a host name, it adds the address. The running containers and VMs of the project can reach the host at once.
**Block** removes a host of that list. The built-in hosts have no button.
You can also right-click a connection and select **Allow** or **Block**.
Blocked connections show a red **Blocked** icon in the first column.
After **Block**, the firewall uses the changed hosts when the editor starts again. Click **Restart Editor** above the list.
The container looks up the addresses of the allowed hosts at its start and uses them until the next start. If an allowed host does not answer any more, click **Restart Editor**.
The list does not show the content of the connections, because HTTPS encrypts it.
The firewall writes this log, so the list is empty when the firewall is off.
The container can write the same lines, so use the list to see what happens, not as proof.

## Push from the containers

Agents and the editor push from the container to `github.com` over HTTPS.
To set this up, run `gh auth login` one time and restart the open editors. The container gets the token of this sign-in.
Pushes to other git hosts do not work from a container.

The container changes SSH remote addresses such as `git@github.com:me/project.git` to HTTPS.
The firewall allows `github.com` when you are signed in.

**Warning:** The agent can read the token. The token of the GitHub CLI sign-in can usually write to all your repositories.
It can push to all branches of all repositories that the token can write to.
Protect important branches on GitHub, for example `main`.
