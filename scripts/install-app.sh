#!/bin/bash
# Builds the app, quits Code Grail, replaces /Applications/CodeGrail.app and starts it.
set -euo pipefail
cd "$(dirname "$0")/.."

id=de.grails.CodeGrail
app=/Applications/CodeGrail.app
new=/Applications/.CodeGrail.new.app
old=/Applications/.CodeGrail.old.app
log="$PWD/DerivedData/install.log"

if [ "${1:-}" != replace ]; then
  scripts/build-app.sh Release
  # The copy is on the same disk, so the replacement is only a rename.
  rm -rf "$new"
  ditto DerivedData/Build/Products/Release/CodeGrail.app "$new"
  codesign --verify --deep --strict "$new"
  echo "Code Grail quits now and starts again. Log: $log"
  # This script can run in a terminal of Code Grail, which ends with the app. So the rest runs on its own.
  nohup "$PWD/scripts/install-app.sh" replace >"$log" 2>&1 </dev/null &
  exit
fi

# Asks each running copy to quit like ⌘Q, so it stops its containers. Prints how many still run after one minute.
running="$(osascript -l JavaScript - "$id" <<'JS'
ObjC.import('AppKit')
function run([id]) {
  const apps = () => $.NSRunningApplication.runningApplicationsWithBundleIdentifier(id)
  const first = apps()
  for (let i = 0; i < first.count; i++) first.objectAtIndex(i).terminate
  for (let i = 0; i < 120 && apps().count > 0; i++) $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.5))
  return apps().count
}
JS
)"
if [ "$running" != 0 ]; then
  echo "Code Grail did not quit, so the installed version stays."
  rm -rf "$new"
  exit 1
fi

rm -rf "$old"
if [ -e "$app" ]; then mv "$app" "$old"; fi
if ! mv "$new" "$app"; then
  if [ -e "$old" ]; then mv "$old" "$app"; fi
  exit 1
fi
rm -rf "$old"
open "$app"
echo "Installed $app"
