# Checks

Run `make check` before you open or update a PR. It checks only what the branch touched: TranslatorCore's tests, a Simulator build of the app and the macOS autosave tests. It also generates the Xcode project when it is missing or stale. Pass `core`, `app`, `autosave` or `all` to `scripts/check.sh` to choose.

Don't launch the app, drive a Simulator or take screenshots unless the user asks or you are reproducing a reported bug. The user tries every change on their phone after checkout. When a picture is needed, take one with `scripts/shot-ios.sh`, which passes launch arguments to the app (see "The app in the Simulator" in `README.md`). Never build a throwaway UI-test project or harness to drive the app.

When you report the work, say which checks ran and that the change was not tried in a running app.
