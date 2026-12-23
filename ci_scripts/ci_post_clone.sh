#!/bin/bash
# Xcode Cloud runs this after the clone and before it resolves the packages.
# Git does not have GhosttyKit.xcframework, so build it here. Xcode Cloud already has the Metal Toolchain.
set -euo pipefail

brew install zig
"$(dirname "$0")/../scripts/build-ghostty.sh"
