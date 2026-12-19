Todo

- [x] add option in sidebar to delete project and add new branch or worktree or fetch pr/remote branch and create worktree
- [x] make setting up container more fancy. maybe add some animation. the terminal code should be visible in the background or on some side. but it should not be frightning and expandable to full screen. give the user a sense of what happens
- [x] on startup or first start check if all prerequistes are there and show directly what needs to be downloaded. don't let users first clone something and then tell them they have to download something
- [x] add ask claude a question which triggers claude cli and asks a question if for example something does not work
- [ ] use claude cli for git commits
- [x] allow pushing to git from container
- [x] add option to see network trace/http logs from container. what is he doing. which sites is the container contacting with what payload. maybe even show claude http requests to outside world. is that possible or ist that encrypted
- [x] improve startup/shutdown time
- [x] add git history as option/tab next to vscode/terminal
- [x] allow to auto update branch on the latest
- [x] the integrated terminal path/prompt should start with the current folder like :">". don't show a full path. it's not needed for containerized environments
- [x] split worktree/branch and git project. on git project show things like git history. only when selecting a container start vscode/terminal
- [x] is a warm start possible for the last 3-4 used projects so that i don't have to wait for boot up
- [ ] allow forwarding ports from container to host to test locally. could some format files/settings from dev container be reused?
- [ ] rename app to Code Grail
- [ ] add code grail icon
- [ ] auto update vs code and all extension in vs code. i don't want to need to restart or trigger updates automatically