# BlueSpherix

BlueSpherix is a modern trading intelligence workspace designed around clear performance analysis, live risk awareness, and explainable insights. The dashboard includes an interactive demo and a separate workspace for MetaTrader 5 accounts.

Public preview: `https://emil2699-lab.github.io/BlueSpherix/`

## macOS

Download `BlueSpherix-macOS.zip` from [GitHub Releases](https://github.com/emil2699-lab/BlueSpherix/releases), extract it and move `BlueSpherix.app` to Applications. The native SwiftUI universal app supports Apple Silicon and Intel with macOS 15 or later. The download uses an ad hoc signature. macOS may ask you to allow the app on first launch in **System Settings → Privacy & Security**.

The macOS app connects directly to the official Myfxbook API and refreshes the account data every 15 minutes while it is open and whenever it returns to the foreground. Data updates do not require reinstalling the app; interface and executable updates remain manual through GitHub Releases. If the Mac is offline, BlueSpherix keeps the last encrypted snapshot.

The interface, charts, themes and glass renderer are native SwiftUI components; the release does not embed the web dashboard or a local server. Myfxbook credentials and the session are stored in the macOS Keychain, while the last portfolio snapshot is encrypted locally.

To build a universal archive from the source on a Mac with Xcode Command Line Tools, run `./macos/build.sh`. The archive appears at `dist/macos/BlueSpherix-macOS.zip`. The build script compiles both architectures, signs the bundle ad hoc and runs the native smoke test.

See the [macOS Myfxbook parity checklist](docs/macos-myfxbook-parity.md) for the exact implemented, partial and pending feature status.

## Development

Requirements: Node.js 24 and npm 11 or compatible versions.

```bash
npm install
npm run dev
```

Open `http://localhost:3000`. Production validation:

```bash
npm run lint
npm run build
npm run start
```

The demo uses a single account with de-identified closed trades from Notion. Regenerate its downloadable CSV with:

```bash
npm run data:csv
npm run data:check
```

The generated file is `public/data/demo-operations.csv`. Dashboard, Analytics, Operations, and Portfolio use the same trade history. Timestamps retain the original statement time. Balance, equity, and percentage returns use a USD 1,100 demo opening balance. The public dataset includes only trade fields and excludes account numbers, broker tickets, and notes.

## Current scope

- Responsive macOS/Safari-first dashboard
- Equity and balance timeline with period controls
- Risk Weather, performance metrics, open positions, insights, and Equity Story
- Dark visual system and installable web-app metadata
- Notion closed-trade demo history with a downloadable CSV
- Shared calculation layer used across all product sections
- Monthly performance reports with date, symbol, and direction filters, plus CSV, HTML, and print/PDF export
- Ten local trading calculators and demo calendar event export (ICS)

See the [Myfxbook feature comparison](docs/myfxbook-comparison.md) for implemented workflows and dependencies for live features.

## Visual language

- Negative financial results tint their entire containing surface red. The tint grows with severity, while positive results use aqua.
- Risk measures stay neutral until a threshold is breached, so risk and realized loss are not confused.

## MetaTrader 5

The local read-only connector syncs balances, equity, margin, open positions, pending orders and deal history. See the [Windows setup and browser instructions](docs/mt5-connection.md).
