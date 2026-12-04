# BlueSpherix

BlueSpherix is a modern trading intelligence workspace designed around clear performance analysis, live risk awareness, and explainable insights. The dashboard includes an interactive demo and a separate workspace for MetaTrader 5 accounts.

Public preview: `https://emil2699-lab.github.io/BlueSpherix/`

## macOS

Download `BlueSpherix-macOS.zip` from [GitHub Releases](https://github.com/emil2699-lab/BlueSpherix/releases), extract it and move `BlueSpherix.app` to Applications. The universal app supports Apple Silicon and Intel with macOS 14.5 or later. The download uses an ad hoc signature. macOS may ask you to allow the app on first launch in **System Settings → Privacy & Security**.

The macOS app checks the public anonymized demo ledger when it opens and whenever it returns to the foreground. New closed trades update without reinstalling the app; interface and executable updates remain manual through GitHub Releases. If the Mac is offline, BlueSpherix keeps the last valid cached ledger and falls back to the data bundled with the app.

The app bundles the same dashboard, including its themes and glass renderer, and uses the system WebKit engine. The bundled dashboard and demo work offline. Live feeds still need access to their sources. Theme, journal and MT5 snapshots are stored in the app's local profile, independently of the browser. For MT5, use the snapshot importer, the file picker, or the updated local connector described in [the MT5 guide](docs/mt5-connection.md).

To build a universal archive from the source on a Mac with Xcode Command Line Tools and Node.js 24, run `npm ci` followed by `./macos/build.sh`. The archive appears at `dist/macos/BlueSpherix-macOS.zip`. Run `./macos/build.sh --test` to check the built app in WebKit before packaging.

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
