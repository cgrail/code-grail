# Development

You need these items only to build the app. The App Store version does not need them.

- Xcode 16 or later.
- Only to build the terminal library from source: Zig 0.17 and the Metal Toolchain. `scripts/get-ghostty.sh` installs them if they are missing.

To build and run the app:

1. Run `scripts/get-ghostty.sh` one time. It downloads libghostty, the terminal of Ghostty, to `Vendor/GhosttyKit`. If there is no download for your version of `scripts/build-ghostty.sh`, it builds the library from source. This takes some minutes.
2. Open `CodeGrail.xcodeproj` in Xcode.
3. Select the scheme `CodeGrail` and run it.

Or use `make`. **Commands** in Code Grail shows these as buttons:

- `make test` runs the tests with coverage.
- `make run` builds the app and starts it. An app that runs already stays open. Both use the same data, so quit the other one first if it has open editors.
- `make install` builds the app, quits Code Grail, replaces `/Applications/CodeGrail.app` and starts it. This ends the open terminals and stops the containers.
- `make dmg` builds the dmg of a release.
- `make release` builds the dmg and publishes it on GitHub.

The logic is in the Swift package `WorkspaceCore`. The app target only connects it to the views.

Run the tests with coverage:

```
cd WorkspaceCore
swift test --enable-code-coverage
```

After a push to `main`, GitHub runs only the workflows whose files changed:

- `build.yml` runs the tests and builds the app without a signature when the app, `WorkspaceCore` or the terminal library changes.
- `ghostty.yml` builds the terminal library when `scripts/build-ghostty.sh` changes, and publishes it as a GitHub release.
- `docs.yml` publishes the documentation when `docs` or `README.md` changes, and after each release.

`release.yml` runs only when you start it. See [Release](#release).
`retry.yml` starts a macOS job again if GitHub had no runner for it.

Xcode Cloud gets the terminal library with `scripts/get-ghostty.sh` too, in `ci_scripts/ci_post_clone.sh`.

Up to version 0.3, the app was named Worktree Workspace.
The first start of Code Grail moves its data: `~/Library/Application Support/WorktreeWorkspace` to `CodeGrail`, and the web view storage with the VS Code settings.
The app keeps the container names that start with `ww-`, so that it also stops the containers of the old app.

The app icon is drawn by `scripts/draw-icon.swift`. To change it, edit the script and run `scripts/make-icon.sh`. It writes all sizes to `CodeGrail/Assets.xcassets`.

The container image files are in `WorkspaceCore/Sources/WorkspaceCore/ImageFiles.swift`.
If you change them, increase `ImageFiles.version`. The app then builds a new image.

## Release

`scripts/make-dmg.sh build` builds the app and packs it into `DerivedData/CodeGrail.dmg`.
If the Mac has a Developer ID certificate, the script signs the app and Apple notarizes the dmg. A release needs this.

To set up your Mac one time:

1. In Xcode, open **Settings > Accounts > Manage Certificates**, click **+** and select **Developer ID Application**. Only the Account Holder of the team can do this.
2. In App Store Connect, open **Users and Access > Integrations** and make a team key for the App Store Connect API with the role **Developer**. Download the `.p8` file. You can download it only one time.
3. Save the key in the keychain: `xcrun notarytool store-credentials CodeGrail --key <file.p8> --key-id <key ID> --issuer <issuer ID>`

For the release on GitHub, export the certificate with its private key from Keychain Access as a `.p12` file. Then add these secrets in **Settings > Secrets and variables > Actions** of the repository:

- `DEVELOPER_ID_CERTIFICATE`: the output of `base64 -i <file.p12>`.
- `DEVELOPER_ID_PASSWORD`: the password of the `.p12` file.
- `NOTARY_KEY`: the content of the `.p8` file.
- `NOTARY_KEY_ID` and `NOTARY_ISSUER_ID`: the IDs of the key.

If Apple rejects the dmg, `xcrun notarytool log <submission ID> --keychain-profile CodeGrail` shows the reason.

To publish a version:

1. Commit and push to `main`.
2. On GitHub, open **Actions > Release** and click **Run workflow**. It runs `scripts/make-dmg.sh`, which builds the dmg and publishes it as the GitHub release `v<version>`.

To publish from your Mac, run `make release`. It runs the same script.

If the version in `Config/Version.xcconfig` is released already, the script first sets the next version, commits it and pushes it to `main`.
The next version is the newest one in `CHANGELOG.md`. If that one is released too, the script raises the middle number, like 0.3.0 to 0.4.0.

The download link in `README.md` and in the documentation always gives the newest release. Keep the file name `CodeGrail.dmg`.
After the release, the script starts `docs.yml`, so the documentation shows the new version next to **Download**.

### Updates in the app

The app installs new releases itself (`AppUpdate`). Only an app with the Developer ID signature looks for updates, so a build of `make run` or Xcode never does.
To try an update, set `MARKETING_VERSION` to a version before the newest release, run `scripts/make-dmg.sh build`, and install the app of the dmg. Then set the version back.

## Documentation

The documentation is a Docusaurus site in `docs`. The pages are in `docs/content`. The first page also shows the start of `README.md`.

```
cd docs
npm ci
npm start
```

`npm run build` writes the site to `docs/build` and fails on a broken link. After each push to `main` that changes it, GitHub publishes the site at <https://grails.de/code-grail/> (`.github/workflows/docs.yml`).
