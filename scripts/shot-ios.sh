#!/bin/sh
# Takes one Simulator screenshot of the app, for when a visual check is asked
# for. It builds the app (incrementally, sharing scripts/check.sh's build),
# installs it, launches it and waits until the screen stops changing.
#
#   scripts/shot-ios.sh [-o out.png] [-d "iPhone 17 Pro"] [launch arguments...]
#
# Launch arguments go to the app; see "The app in the Simulator" in README.md.
set -eu
cd "$(git rev-parse --show-toplevel)"
PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
out=${TMPDIR:-/tmp}/translator-shot.png
device=${SHOT_DEVICE:-iPhone 17 Pro}
while getopts o:d: flag; do
  case $flag in
    o) out=$OPTARG ;;
    d) device=$OPTARG ;;
    *) sed -n '2,8p' "$0" >&2; exit 2 ;;
  esac
done
shift $((OPTIND - 1))

if ! scripts/check.sh app; then
  echo "The app build failed, so there is no screenshot." >&2
  exit 1
fi
app=build/DerivedData-sim/Build/Products/Debug-iphonesimulator/Translator.app
udid=$(xcrun simctl list devices available | grep -F "    $device (" | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
if [ -z "$udid" ]; then
  echo "No available simulator named \"$device\". Pick one from: xcrun simctl list devices available" >&2
  exit 1
fi

xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b >/dev/null
# A fixed clock and full bars keep screenshots comparable and stop the status bar changing.
xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl install "$udid" "$app"
bundle=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$app/Info.plist")
xcrun simctl launch --terminate-running-process "$udid" "$bundle" "$@" >/dev/null

# The app is ready when two screenshots a second apart match. Give up waiting after 30s
# (live captions may never settle) and keep the latest frame.
frames=$(mktemp -d "${TMPDIR:-/tmp}/translator-shot.XXXXXX")
xcrun simctl io "$udid" screenshot "$frames/a.png" >/dev/null 2>&1
settled=no
for _ in $(seq 30); do
  sleep 1
  xcrun simctl io "$udid" screenshot "$frames/b.png" >/dev/null 2>&1
  if cmp -s "$frames/a.png" "$frames/b.png"; then
    settled=yes
    break
  fi
  mv "$frames/b.png" "$frames/a.png"
done
mv "$frames/a.png" "$out"
rm -rf "$frames"
[ $settled = yes ] || echo "The screen was still changing after 30s; this is the latest frame." >&2
echo "$out"
