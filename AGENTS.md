"I'm here" (imin) is a native SwiftUI app for iOS 18+ using Swift 6 strict concurrency, with a Kotlin and Jetpack Compose port for Android.

- See [README.md](README.md) for platform status, build and test commands, and demo arguments.
- Record every notable change in [CHANGELOG.md](CHANGELOG.md) under `Unreleased`.
- See `ios/CLAUDE.md` for iOS rules. iOS app features live in `ios/ImHerePackage/`.
- See `android/AGENTS.md` for Android rules.
- Design spec (Vietnamese): `DESIGN.md`. UI/UX audit: `docs/audit/ui-ux-audit.md`.
- Open `ios/ImHere.xcworkspace` in Xcode. Tests: scheme `ImHere` (Swift Testing unit tests + an XCUITest accessibility audit).
- Debug launch arguments (DEBUG builds only): `-demoData YES -skyHour N -tab N -demoToday in|out`. Demo mode uses a temp store and never touches real data.

- Việc đã bàn nhưng chưa làm: `docs/BACKLOG.md`.
