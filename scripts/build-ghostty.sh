#!/bin/bash
# Builds libghostty (GhosttyKit.xcframework) from the Ghostty source for the terminal of the app.
# Needs Zig and the Metal Toolchain of Xcode:
#   brew install zig
#   xcodebuild -downloadComponent MetalToolchain
set -euo pipefail

version="v1.4.0"
root="$(cd "$(dirname "$0")/.." && pwd)"
source_dir="$root/Vendor/ghostty-src"
output="$root/Vendor/GhosttyKit/GhosttyKit.xcframework"

if [ ! -d "$source_dir/.git" ]; then
  git clone --depth 1 --branch "$version" https://github.com/ghostty-org/ghostty.git "$source_dir"
fi
git -C "$source_dir" fetch --depth 1 origin tag "$version"
git -C "$source_dir" checkout --quiet "$version"

# The app does not use the translations of Ghostty. Without them, the build does not need msgfmt.
(cd "$source_dir" && zig build -Doptimize=ReleaseFast -Demit-macos-app=false -Dxcframework-target=native -Di18n=false)

rm -rf "$output"
cp -R "$source_dir/macos/GhosttyKit.xcframework" "$output"
echo "Built $output"
