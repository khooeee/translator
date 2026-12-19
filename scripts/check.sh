#!/bin/sh
# Checks what this branch touched with a Simulator build of the app, then
# checks that every phrase on screen is translated into all 30 languages.
# It never launches the app.
#
#   scripts/check.sh
#
# It also generates the gitignored Xcode project when it is missing or stale.
set -u
cd "$(git rev-parse --show-toplevel)" || exit 1
PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
logs=$(mktemp -d "${TMPDIR:-/tmp}/translator-check.XXXXXX")

# Runs one step quietly. On failure, prints the error lines and keeps the full log.
step() {
  name=$1
  shift
  log="$logs/$(echo "$name" | tr ' ' '-').log"
  started=$(date +%s)
  if "$@" >"$log" 2>&1; then
    echo "ok    $name ($(($(date +%s) - started))s)"
  else
    echo "FAIL  $name, full log: $log"
    grep -E "error|failed|FAILED" "$log" | head -30 | grep . || tail -20 "$log"
    exit 1
  fi
}

generateProject() {
  [ -d Translator.xcodeproj ] && [ ! project.yml -nt Translator.xcodeproj ] && return 0
  xcodegen generate --quiet
}

buildApp() {
  generateProject && xcodebuild -project Translator.xcodeproj -scheme Translator -configuration Debug \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath build/DerivedData-sim \
    CODE_SIGNING_ALLOWED=NO -quiet build
}

step "app Simulator build" buildApp
step "translations" scripts/check-translations.py build/DerivedData-sim
rm -rf "$logs"
