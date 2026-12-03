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

A small budget planner for iOS 26 built with SwiftUI and [glass-skeleton](https://github.com/SirOpolov/glass-skeleton).

## Features

**🏠 Start menu**
- The ring of the current month and one button each for Overview, Plans, Expenses, Split, Spaces, Users and Settings.

**📊 Overview**
- One ring per month or year: fixed costs and expenses in two yellows, saved, what is left and what was overspent.
- Six tiles: income, carried in, fixed costs, expenses, saved, left. What earlier months left or overspent carries over.
- Month grid with future months greyed out, a breakdown by user and Export Statistics as PDF or PNG.

**🗓️ Plans and expenses**
- Income, fixed costs and savings with their own start and end month, shared or per user.
- Expenses and money in with today's date and you as payer, sorted by date, amount or category. Recurring payments every N months.
- Category suggestions from what you already use.

**👥 Spaces and users**
- Spaces for you, a household or a trip. One personal space that counts your share of all others.
- Trips with first and last day and a spending limit, read-only afterwards.
- Users with payment methods, each can be left out of the overview, the months and the exports. Mark yourself to count your share toward your personal space.

**💸 Split**
- Who paid what, equal or custom shares, and the fewest transfers to settle up.
- Pay with PayPal, bank transfer with GiroCode QR, Revolut, Wise, any link or cash.

**⚙️ Settings**
- Accent colour picker with swatches, a colour wheel and hex input. Account card with statistics to share, encrypted backups, Face ID lock, English and German, euro and dollar.

## Install

1. Download `Coinward.ipa` from the [latest release](https://github.com/SirOpolov/coinward-ios/releases/latest).
2. Sign and install it with [Sideloadly](https://sideloadly.io) (Windows, macOS) or [iloader](https://github.com/nab138/iloader) (Linux): connect the iPhone, tap **Trust**, drop in the `.ipa`, sign in with your Apple ID.
3. On the iPhone: **Settings → General → VPN & Device Management** → trust the developer, then turn on **Settings → Privacy & Security → Developer Mode**.

*A free Apple ID signature only lasts 7 days, a paid developer account (99 €/year) one year. Then sign the same `.ipa` again, your data stays.*

## Updates

> [!IMPORTANT]
> 1. **Never delete the app** without a backup (Settings, Backup). Spaces, plans and payments are gone with it.
> 2. **Always sign with the same Apple ID.** Another one installs a second app without your data.
> 3. **Install over the existing app.** Repeat steps 1 and 2 of Install, your data stays.

<details>
<summary>When something goes wrong</summary>

| Problem | Fix |
|---|---|
| App opens briefly and closes | Signature expired, sign again. Or Developer Mode is off. |
| "Untrusted Developer" | Trust the developer in VPN & Device Management. |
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
