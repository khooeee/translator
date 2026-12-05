#!/bin/sh
# Checks what this branch touched: TranslatorCore's tests, a Simulator build
# of the app and the macOS autosave tests. It never launches the app.
#
#   scripts/check.sh                 parts changed since origin/main, plus uncommitted files
#   scripts/check.sh core app ...    just these (core, app, autosave or all)
#
# It also generates the gitignored Xcode project when it is missing or stale.
set -u
cd "$(git rev-parse --show-toplevel)" || exit 1
PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
logs=$(mktemp -d "${TMPDIR:-/tmp}/translator-check.XXXXXX")
failed=0

changedFiles() {
  base=$(git merge-base HEAD origin/main 2>/dev/null || echo HEAD)
  { git diff --name-only "$base"; git ls-files --others --exclude-standard; } | sort -u
}

touched() {
  changedFiles | grep -Eq "$1"
}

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
    failed=1
  fi
}

generateProject() {
  [ -d Translator.xcodeproj ] && [ ! project.yml -nt Translator.xcodeproj ] && return 0
  xcodegen generate --quiet
}

testCore() {
  swift test --package-path Packages/TranslatorCore
}

buildApp() {
  generateProject && xcodebuild -project Translator.xcodeproj -scheme Translator -configuration Debug \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath build/DerivedData-sim \
    CODE_SIGNING_ALLOWED=NO -quiet build
}

testAutosave() {
  generateProject && xcodebuild -project Translator.xcodeproj -scheme TranslatorAutosaveTests \
    -destination 'platform=macOS' -derivedDataPath build/DerivedData-tests -quiet test
}

core=no app=no autosave=no
if [ $# -eq 0 ]; then
  touched '^Packages/TranslatorCore/' && core=yes
  touched '^(App/Sources/|Packages/|project\.yml)' && app=yes
  touched '^(App/Tests/|App/Sources/Translation/|Packages/|project\.yml)' && autosave=yes
fi
for part in "$@"; do
  case $part in
    core) core=yes ;;
    app) app=yes ;;
    autosave) autosave=yes ;;
    all) core=yes app=yes autosave=yes ;;
    *) echo "Unknown part: $part (use core, app, autosave or all)" >&2; exit 2 ;;
  esac
done

if [ $core$app$autosave = nonono ]; then
  echo "No app code changed, so there is nothing to check."
  exit 0
fi
[ $core = yes ] && step "TranslatorCore tests" testCore
[ $app = yes ] && step "app Simulator build" buildApp
[ $autosave = yes ] && step "autosave tests" testAutosave
[ $failed = 0 ] && rm -rf "$logs"
exit $failed
