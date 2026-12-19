#!/bin/bash
# Draws the app icon and writes all sizes to the asset catalog of the app.
set -euo pipefail
cd "$(dirname "$0")/.."
set_dir=CodeGrail/Assets.xcassets/AppIcon.appiconset
mkdir -p "$set_dir"
master="$(mktemp -d)/icon.png"
swift scripts/draw-icon.swift "$master"
images=""
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    pixels=$((size * scale))
    name="icon_${size}x${size}@${scale}x.png"
    sips -z "$pixels" "$pixels" "$master" --out "$set_dir/$name" >/dev/null
    images="$images{\"idiom\":\"mac\",\"size\":\"${size}x${size}\",\"scale\":\"${scale}x\",\"filename\":\"$name\"},"
  done
done
printf '{"images":[%s],"info":{"author":"xcode","version":1}}\n' "${images%,}" > "$set_dir/Contents.json"
printf '{"info":{"author":"xcode","version":1}}\n' > CodeGrail/Assets.xcassets/Contents.json
