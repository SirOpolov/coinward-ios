<p align="center">
  <img src="Coinward/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="128" height="128" alt="Coinward app icon">
</p>

<h1 align="center">coinward</h1>

<p align="center">
  <em>A personal finance planner for iPhone. Plan the month, track what you spend, keep what is left.</em>
</p>

<p align="center">
  <a href="https://github.com/SirOpolov/coinward-ios/releases/latest"><img src="https://img.shields.io/badge/download-latest-111111?style=flat-square" alt="Download"></a>
  <a href="https://github.com/SirOpolov/coinward-ios/actions/workflows/build.yml"><img src="https://github.com/SirOpolov/coinward-ios/actions/workflows/build.yml/badge.svg?branch=main&event=push" alt="CI"></a>
  <img src="https://img.shields.io/badge/platform-iOS%2026-111111?style=flat-square" alt="iOS 26">
  <a href="https://pay.msero.de"><img src="https://img.shields.io/badge/donate-PayPal-111111?style=flat-square&logo=paypal&logoColor=white" alt="Donate with PayPal"></a>
</p>

---

A small budget planner for iOS 26 built with SwiftUI, without third-party libraries.

- **Welcome tour.** Four short pages on the first start explain plans, expenses, the overview and shared costs. Open it again from Settings.
- **Start menu.** The ring of the current month and one button each for Overview, Plans, Expenses, Split, Spaces, Users and Settings. Every screen has a Back button.
- **Spaces.** One for yourself, your household, someone else's finances or a trip. Rename them, change the currency, switch at any time in Spaces.
- **Users.** Everyone in a space with a colour avatar, a monthly net income and extra incomes like a side job. Your own user is marked "You" and shows as "Name [username]" once your account has a username. Switch a user off to leave them out of the overview.
- **Monthly plans.** Income, fixed costs and savings as single entries, each with its own start month and optional end month. Tap add, type the amount, Save. They count in every month they run. With more than one user, each entry belongs to a user or is shared.
- **Expenses.** Tap the amount, type it and tap Add. Money out or money in, like a refund. Undo right after a typo. Below the input, the entries of a month sorted by date, amount or category. Switch to earlier or later months to edit or delete their entries. Recurring payments are listed and added below.
- **Amounts as you write them.** The keypad has a comma: 12 is 12,00, 12,5 is 12,50.
- **Category suggestions.** The categories you already use show up as you type, most used first. A name you used before fills in its category.
- **Payments.** One-time on any date or recurring every N months, with an optional last month and who paid. Edit or delete them anytime, a recurring payment also in a single month only.
- **Overview.** Opens on the current month. One ring shows fixed costs and expenses in two yellows, saved, the money that is left in green and what was overspent. Six tiles below show income, carried in, fixed costs, expenses, saved and left. Tap a month in the grid to see it at the top, or switch to the whole year. The choice stays when you leave the screen. With two or more users, a list shows what each user and the shared entries bring in and use.
- **Carry and overspend.** What earlier months left or overspent carries into the next month: it counts in the ring and shows as its own tile below.
- **Month payments.** Fixed costs from your plans and every expense and money in by day.
- **Split costs.** For trips and households: who paid what, shared equally or with custom shares to the cent, what everyone gets back or owes, and the fewest transfers to settle up. Add, edit and remove members right there. Removing a member deletes the costs they paid and their transfers and takes their share out of the rest, after a warning.
- **Settle up.** Payment methods per member: PayPal with the amount filled in, bank transfer with a GiroCode QR code (euro), Revolut, Wise, any payment link, or cash. Mark a transfer as paid once it is done. Money never goes through the app.
- **Personal space.** Every account has one personal space. It never ends, can't be deleted and counts your share of every other space: your part of shared costs and what you paid there show up in its ring and tiles. Switch it off per space.
- **Temporary spaces.** Give a trip a first and a last day and a spending limit. The overview shows what is left of the limit. After the last day the space is read-only until you unlock it.
- **Account.** Your name, username, contact and photo, plus a card with statistics you pick, like savings of all time or months in plus, to share as an image.
- **Export.** Export Statistics in the overview saves any month or year as PDF or PNG with its ring, numbers and payments, ready to share.
- **Backup.** All spaces and your account as one file, encrypted with a password you choose, to keep in Files or iCloud Drive. Importing adds new spaces and merges the others entry by entry: newer changes win and entries deleted in the backup are deleted here too.
- **Protected data.** Files are encrypted by iOS while the iPhone is locked, payment details, email and phone are encrypted once more inside them.
- **Face ID lock.** Optional lock with Face ID, Touch ID or the passcode. The app switcher never shows your amounts.
- **Euro and dollar.** Amounts are typed by hand, no conversion.
- **Your language.** English or German, switching instantly. The app follows the light or dark mode of the iPhone.

## Install

Apple only runs signed apps. GitHub builds the app unsigned (`Coinward.ipa`), you sign it with an Apple ID while installing.

### 1. Download

1. Open the [latest release](https://github.com/SirOpolov/coinward-ios/releases/latest) (GitHub login required).
2. Download `Coinward.ipa`.

Messengers sometimes block `.ipa` files. Zip it before sending.

### 2. Sign and install

| | Free Apple ID | Paid developer account (99 €/year) |
|---|---|---|
| Lasts | 7 days | 1 year |
| iPhone must be connected to the computer | Yes | No, only the file goes back and forth |
| You need | iPhone and `.ipa` | `.ipa` and the iPhone's UDID |

**Sideloadly (Windows, macOS)**

1. Install [Sideloadly](https://sideloadly.io). On Windows also install iTunes and iCloud directly from Apple, not from the Microsoft Store.
2. Connect the iPhone by cable, unlock it, tap **Trust**.
3. Drag `Coinward.ipa` into the window, enter your Apple ID, **Start**.
4. Enter password and verification code, wait for **Done**.

**Developer account:** Add the iPhone's UDID at [developer.apple.com/account](https://developer.apple.com/account) → **Devices**, sign the `.ipa` with a profile that contains this iPhone and install the signed file with Sideloadly. Sideloadly shows the UDID in the device info, or iTunes does when you click **Serial Number** a few times in the summary.

**iloader (Linux)**

```sh
sudo pacman -S usbmuxd && sudo systemctl start usbmuxd
```

Then start [iloader](https://github.com/nab138/iloader) as an AppImage, sign in with your Apple ID and choose `Coinward.ipa` as a custom IPA. Use Sideloadly when in doubt.

### 3. Unlock once

1. **Settings → General → VPN & Device Management** → tap the developer app → **Trust**.
2. **Settings → Privacy & Security → Developer Mode** on. The switch only appears after installing. The iPhone restarts, then tap **Turn On**.

## Updates

> [!IMPORTANT]
> 1. **Never delete the app** without a backup (Settings, Backup). Spaces, plans and payments are gone with it.
> 2. **Always sign with the same Apple ID.** Another one installs a second app without your data.
> 3. **Install over the existing app.** Repeat steps 1 and 2, your data stays.

When the signature expires (7 days or 1 year) the app no longer opens, but your data is still there. Repeat step 2 with the same `.ipa` and the same Apple ID. A fixed weekly slot helps.

<details>
<summary>When something goes wrong</summary>

| Problem | Fix |
|---|---|
| App opens briefly and closes | Signature expired → repeat step 2. Or Developer Mode is off → step 3. |
| "Untrusted Developer" | Step 3, trust the developer. |
| "Developer Mode" switch missing | Install the app first, then look again. |
| Sideloadly does not see the iPhone | Unlock, tap **Trust**, try another cable, on Windows install iTunes from Apple. |
| Error about too many apps | A free Apple ID may only have 3 self-signed apps at the same time. Delete one. |
| Error about too many App IDs | Free Apple IDs may only register a few new apps per week. Wait a few days. |
| Data gone after reinstall | The app was deleted or signed with another Apple ID. Always install over it, always the same Apple ID. Import your last backup in Settings. |

</details>

## Support

Buy me a coffee:

<p align="center">
  <a href="https://pay.msero.de"><img src="https://img.shields.io/badge/Donate-PayPal-111111?style=for-the-badge&logo=paypal&logoColor=white" alt="Donate with PayPal"></a>
</p>
