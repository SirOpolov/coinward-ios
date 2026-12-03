# Working in coinward-ios

Instructions for agents, not a README: keep this file as rules for working on the repo without breaking it. When a change affects it (new files, build, workflow, conventions), update it in the same commit.

SwiftUI iPhone app, Swift 5, iOS 26. The only dependency is the `GlassSkeleton` package (`project.yml`). Bundle id `de.siropolov.coinward`. "Space" in the UI is `Profile` in code.

## Rules
- The repo is public. Never write private, personal or unreleased information into code, comments, commits, the README or this file.
- In the app, README and release notes, describe only what the app does today. Make no promises or claims about privacy, accounts, data storage, cloud, servers, ads, pricing or upcoming features.
- Never add a license.

## Build and test
- Do not expect a local Swift or Xcode toolchain. CI (`.github/workflows/build.yml`, one `macos-26` job) is the build. Its `concurrency` group keeps it to one macOS runner at a time: runs queue, and a newer queued run replaces an older queued one.
- Edit `project.yml`, never the Xcode project: XcodeGen generates it (`*.xcodeproj` and `Coinward/Info.plist` are gitignored).
- Pull requests run the unit tests. Every push to main runs the unit tests, then builds `Coinward.ipa` and uploads it with its `version` as the run artifact `ipa`. Batch commits and push once.
- Never cancel a run (the README badge turns red). Never dispatch a run while a push run is going.
- After a push, watch it: `gh run list --limit 1`, `gh run watch <id> --exit-status`, on failure `gh run view <id> --log-failed`.
- For UI work, run `gh workflow run build.yml -f screenshots=true` (all tests, no release), download with `gh run download <id> -n screenshots` and check the light and dark screenshots before calling it done. `CoinwardUITests/ScreenshotTests.swift` uses `-demo YES`, `-demoEmpty YES` and `-demoScheme` (see `Coinward/Demo.swift`).
- Put new logic in free functions and add a test in `CoinwardTests/`. Tests use `@testable import Coinward`. Mark test classes that touch `Store` `@MainActor`.
- Never name a type `Coinward`. Never give a global helper the name of a `View` method (`colorScheme`, `tint`, ...): the view member wins inside views.

## Where code goes
- Language, `tr`, amounts (`formatCents`, `parseCents`, `typedAmount`, `completedAmount`, `amountText`, `currencySymbol`), `Shade`, `rgb`, `contrastRatio`, `isBlank` and `initials` come from `GlassCore`. Use them, never copy package code into the app. Generic changes belong in glass-skeleton, released as a new tag first. Files that use them `import GlassCore`.
- Field sealing (`seal`, `unseal`, `keychainKey`), password sealed files (`sealData`, `openSealed`, `isSealed`, `passwordKey`) and `StorageError` come from `GlassStorage`. Sealed backups keep the format name `backupFormat`, so older backups still open.
- The app shell comes from `GlassUI` and `GlassLock`: `CoinwardApp` applies `.glassApp(coinwardBrand)` (accent, language switch, window style, demo style) and `.appLock` (Face ID lock and privacy cover). Use `.glassBackground()` behind lists and forms, `.keyboardDismiss()`, `isShowing`, `SettingsLabel`, `canLock`, `lockName` and `authenticate(reason:)` from the package. SwiftUI files `import GlassUI`.
- Form pieces come from the package: `AmountField`, `AmountInput`, `ErrorText(messages(errors))`, `MenuTile` (`GlassUI`) and `MonthField` (`GlassCalendar`). Reports use `ReportPage` with `reportFooter()`, `ExportSheet`, `renderPNG` and `renderPDF` from `GlassExport`; the app's own report row is `AmountLine`.
- GlassUI extends `View`, `Color` and `Shade` for the whole module: never declare an app member with the name of one of those (`Color.card`, `Shade.color`, `keyboardDismiss`, ...). The app card colour is `Color.surface`.
- `Coinward/Models.swift`: Codable model structs and their pure mutations (`saveItem`, `saveMember`, `removeMember`, `upsert`, ...).
- `Coinward/Store.swift`: app state. The only code that talks to `ProfileStorage`.
- `Coinward/Storage.swift`: file storage and field sealing.
- `Coinward/Budget.swift`: month, year and carry math. `Coinward/Split.swift`: cost splits and transfers. Both pure.
- `Coinward/Providers.swift`: payment methods, links, IBAN, EPC QR.
- `Coinward/Backup.swift`, `Report.swift`, `Validation.swift`, `Ring.swift`, `Format.swift`, `Theme.swift`: as named.
- `Coinward/Views/`: one file per screen. Shared fields and small views in `Views/Fields.swift`.
- Navigation: `Views/StartView.swift` is the start menu and owns the only `NavigationStack`. Screens are pushed with `StartRoute`, account and space detail with `SettingsRoute`, months with their "YYYY-MM" string. Every `navigationDestination` sits on the start stack root, screens never get their own `NavigationStack` (sheets may).
- App icon: edit `Design/AppIcon.svg`, render `AppIcon.png` with `rsvg-convert -w 1024 -h 1024 -b "#0B0A0F"` and `Logo.imageset/Logo.png` at 480 px.

## Conventions
- Amounts are integer cents, months "YYYY-MM", days "YYYY-MM-DD".
- Views read `@Environment(Store.self)` and change data only through `store.update(profile.id) { ... }`. Views of a locked profile show `LockedBanner` and disable every edit.
- Keep exactly one personal space: never delete it, end it or lock it.
- Forms: validate in `Validation.swift`, disable Save while there are errors, show them in section footers.
- UI text is English in code. Add every new string to `Coinward/en.lproj/Localizable.strings` and its German translation to `Coinward/de.lproj/Localizable.strings`. Build strings in code with `tr(...)`, never `String(localized:)`.
- Keep persisted data backwards compatible: new fields are optional or decoded with `decodeIfPresent` and a default. Format changes bump `profileVersion` and add a step to `migrate`.
- A new record collection in `Profile` gets an optional `updatedAt`, conforms to `Stamped` and is added to `stamped` and `mergeProfile`.
- Seal new sensitive fields (bank, contact, identity) in `sealFields` or `sealAccount`. Keep backups password encrypted. Never put sensitive data in logs or `UserDefaults`.
- Colours: use the `Theme.swift` colours, one flat look following system light or dark. No gradients. Own views stay flat, controls from glass-skeleton keep their glass style.
- Accent: people may pick one (glass-skeleton swatches or any colour), so never assume it is dark or light. Filled buttons use `.prominentTint()` (text black or white by contrast), switches get `AccentToggleStyle` at the root in `CoinwardApp`. Text or symbols on an accent fill use `contrastForeground`.
- Update `README.md` when a user facing feature changes.

## Releases
CI cannot create tags (a tag ruleset blocks it), so releases are made locally with `gh` from a green push run. CI versions each build as the next patch after the latest `v*` tag; for a minor or major release, raise `MARKETING_VERSION` in `project.yml` before pushing. Release a run:
```
gh run download <id> -n ipa -D ipa
gh release create "v$(cat ipa/version)" ipa/Coinward.ipa --target <sha> --title "Coinward v$(cat ipa/version)" --generate-notes
rm -rf ipa
```
Never push tags by hand. Check with `gh release list --limit 1`.
