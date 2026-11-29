# coinward

A personal finance planner for iPhone. Track income, spending and savings with monthly budget plans. All data stays on your phone.

Built with SwiftUI and SwiftData. No accounts, no cloud, no third-party libraries.

## Features

- Multiple profiles (personal, couple, trip)
- Monthly budget plans with income, spending and saving entries
- Quick expense tracking
- Recurring payments
- Year and month overview with donut chart
- EUR and USD, amounts in cents
- English and German
- Light and dark mode

## Install

The app is built unsigned. You sign it during install.

### Sideloadly (Windows, macOS)

1. Download the IPA from [Releases](https://github.com/SirOpolov/coinward/releases)
2. Open [Sideloadly](https://sideloadly.io), connect your iPhone
3. Drag the IPA into Sideloadly, sign in with your Apple ID
4. On your iPhone: Settings > General > VPN & Device Management, trust the developer

### Linux

Use [iloader](https://github.com/nicemicro/iloader) or similar.

A free Apple ID signs for 7 days. A paid developer account signs for 1 year.

### Updates

Always use the same Apple ID. Install over the existing app, never delete it first, or your data is lost.

## Develop

XcodeGen generates the Xcode project:

```
brew install xcodegen
xcodegen generate
open Coinward.xcodeproj
```

CI runs tests and builds an unsigned IPA on each push to main. A `v*` tag publishes a GitHub release.

```
git tag -a v1.0.0 -m "Initial release"
git push origin main v1.0.0
```

German strings: `Coinward/de.lproj/Localizable.strings`

## License

MIT
