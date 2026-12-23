#!/bin/bash
# Builds the app into DerivedData/Build/Products/<configuration>.
#   scripts/build-app.sh Debug|Release
set -euo pipefail
cd "$(dirname "$0")/.."

[ -d Vendor/GhosttyKit/GhosttyKit.xcframework ] || scripts/get-ghostty.sh
xcodebuild build -quiet -project CodeGrail.xcodeproj -scheme CodeGrail -configuration "$1" \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath DerivedData
