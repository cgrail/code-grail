#!/bin/bash
# Xcode Cloud runs this after the clone and before it resolves the packages.
# Git does not have GhosttyKit.xcframework, so get it here.
set -euo pipefail

"$(dirname "$0")/../scripts/get-ghostty.sh"
