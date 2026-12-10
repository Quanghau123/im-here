"I'm here" is a native iOS app (SwiftUI, iOS 18+, Swift 6 strict concurrency). The Expo version was removed.

- Code, build and test rules: `ios/CLAUDE.md`. All feature code lives in `ios/ImHerePackage/`.
- Design spec (Vietnamese): `DESIGN.md`. UI/UX audit: `docs/audit/ui-ux-audit.md`.
- Open `ios/ImHere.xcworkspace` in Xcode. Tests: scheme `ImHere` (Swift Testing unit tests + an XCUITest accessibility audit).
- Debug launch arguments (DEBUG builds only): `-demoData YES -skyHour N -tab N -demoToday in|out`. Demo mode uses a temp store and never touches real data.

- Việc đã bàn nhưng chưa làm: `docs/BACKLOG.md`.
