#!/bin/bash
# Gets GhosttyKit.xcframework for the terminal of the app.
# Downloads the library that .github/workflows/ghostty.yml published for this version of build-ghostty.sh.
# If there is none, builds it from source.
#   scripts/get-ghostty.sh tag    prints only the name of the release
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
tag="ghosttykit-$(shasum -a 256 "$root/scripts/build-ghostty.sh" | cut -c1-12)"
if [ "${1:-}" = tag ]; then echo "$tag"; exit; fi

output="$root/Vendor/GhosttyKit/GhosttyKit.xcframework"
url="https://github.com/cgrail/code-grail/releases/download/$tag/GhosttyKit.xcframework.zip"
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT

# With --retry, the curl of macOS exits with 0 also for a 404, so the unzip decides.
if curl -fsSL --retry 3 -o "$temp/kit.zip" "$url" && ditto -x -k "$temp/kit.zip" "$temp" \
  && [ -f "$temp/GhosttyKit.xcframework/Info.plist" ]; then
  rm -rf "$output"
  mv "$temp/GhosttyKit.xcframework" "$output"
  echo "Downloaded $output"
else
  echo "No download of $tag. Building it from source."
  command -v zig >/dev/null || brew install zig
  xcrun metal --version >/dev/null 2>&1 || xcodebuild -downloadComponent MetalToolchain
  "$root/scripts/build-ghostty.sh"
fi
