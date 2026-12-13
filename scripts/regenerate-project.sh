#!/bin/sh
# Git runs these hooks at the worktree root. Leave fresh worktrees alone.
[ -d Translator.xcodeproj ] && [ -f project.yml ] || exit 0

# Xcode tracks App/Sources automatically. XcodeGen lists test files individually.
if git diff --quiet "$1" "$2" -- project.yml &&
   git diff --quiet --no-renames --diff-filter=AD "$1" "$2" -- App/Tests; then
  exit 0
fi

# XcodeGen also writes the tracked Info.plist.
if ! git diff --quiet HEAD -- project.yml App/Sources/Info.plist; then
  echo "Local project or Info.plist edits. Run make xcodegen once they are saved." >&2
  exit 0
fi

PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
if ! command -v xcodegen >/dev/null; then
  echo "Translator needs XcodeGen. Run brew install xcodegen, then make xcodegen." >&2
  exit 0
fi

echo "Regenerating Translator.xcodeproj"
xcodegen generate --quiet || echo "Project generation failed. Retry with make xcodegen." >&2
