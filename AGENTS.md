# Checks

Run `make check` before you open or update a PR. It builds the app for the Simulator and generates the Xcode project when it is missing or stale.

Don't launch the app, drive a Simulator or take screenshots unless the user asks or you are reproducing a reported bug. The user tries every change on their phone after checkout. When a picture is needed, take one with `scripts/shot-ios.sh`, which passes launch arguments to the app (see "The app in the Simulator" in `README.md`). Never build a throwaway UI-test project or harness to drive the app.

When you report the work, say which checks ran and that the change was not tried in a running app.
