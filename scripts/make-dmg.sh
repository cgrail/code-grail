#!/bin/bash
# Builds the app and packs it into DerivedData/CodeGrail.dmg, next to a link to Applications.
# macOS can refuse to run a downloaded app outside Applications, so users drag it there.
#   scripts/make-dmg.sh          also publishes it as the GitHub release v<version>. If this version is
#                                released already, it first sets, commits and pushes the next version.
#   scripts/make-dmg.sh build    builds only the dmg
set -euo pipefail
cd "$(dirname "$0")/.."

mode="${1:-upload}"
case "$mode" in
  build) ;;
  upload)
    # The release tag must point to the code of the app.
    if [ -n "$(git status --porcelain)" ]; then echo "Commit your changes before the upload." >&2; exit 1; fi
    commit="$(git rev-parse HEAD)"
    git fetch --quiet origin main
    if ! git merge-base --is-ancestor "$commit" origin/main; then echo "Push to main before the upload." >&2; exit 1; fi

    config=Config/Version.xcconfig
    tags="$(git ls-remote --tags origin)"
    is_released() { grep -q "refs/tags/v$1\$" <<<"$tags"; }
    version="$(sed -n 's/^MARKETING_VERSION = //p' "$config")"
    if is_released "$version"; then
      if [ "$commit" != "$(git rev-parse origin/main)" ]; then echo "Pull main before the upload." >&2; exit 1; fi
      # The changelog names the next version. If that one is released too, raise the middle number.
      next="$(sed -n 's/^## \([0-9.]*\)$/\1/p' CHANGELOG.md | head -1)"
      if [ -z "$next" ] || is_released "$next"; then
        IFS=. read -r major minor _ <<<"$version"
        next="$major.$((minor + 1)).0"
      fi
      build="$(sed -n 's/^CURRENT_PROJECT_VERSION = //p' "$config")"
      sed -i '' -e "s/^MARKETING_VERSION = .*/MARKETING_VERSION = $next/" \
        -e "s/^CURRENT_PROJECT_VERSION = .*/CURRENT_PROJECT_VERSION = $((build + 1))/" "$config"
      git commit --quiet -m "Set the version to $next" -- "$config"
      git push --quiet origin HEAD:main
      commit="$(git rev-parse HEAD)"
      echo "Version $version is released already. The new version is $next."
    fi
    ;;
  *) echo "Usage: scripts/make-dmg.sh [build]" >&2; exit 1 ;;
esac

[ -d Vendor/GhosttyKit/GhosttyKit.xcframework ] || scripts/get-ghostty.sh

# There is no Developer ID certificate, so the app gets an ad-hoc signature.
# Without the base entitlements, other programs cannot attach a debugger to the app.
xcodebuild build -quiet -project CodeGrail.xcodeproj -scheme CodeGrail -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath DerivedData ARCHS=arm64 \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO

app=DerivedData/Build/Products/Release/CodeGrail.app
codesign --verify --deep --strict "$app"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
# No version in the name: the documentation links to releases/latest/download/CodeGrail.dmg.
dmg=DerivedData/CodeGrail.dmg

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
cp -R "$app" "$stage/"
ln -s /Applications "$stage/Applications"
rm -f "$dmg"
diskutil image create from --format UDZO --volumeName "Code Grail" "$stage" "$dmg" >/dev/null
echo "Built $dmg, version $version"

if [ "$mode" = upload ]; then
  # This fails if the release exists, so it never replaces a published version.
  gh release create "v$version" "$dmg" --target "$commit" --title "Code Grail $version" --notes \
"Open the dmg and drag CodeGrail to Applications. Start it from there.
macOS blocks the first start, because the app is not notarized. Open **System Settings > Privacy & Security** and click **Open Anyway**.

[Changelog](https://github.com/cgrail/code-grail/blob/v$version/CHANGELOG.md)"
fi
