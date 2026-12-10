# BlueSpherix

BlueSpherix is a modern trading intelligence workspace designed around clear performance analysis, live risk awareness, and explainable insights. The dashboard includes an interactive demo and a separate workspace for MetaTrader 5 accounts.

Public preview: `https://emil2699-lab.github.io/BlueSpherix/`

## macOS

Download `BlueSpherix-macOS.zip` from [GitHub Releases](https://github.com/emil2699-lab/BlueSpherix/releases), extract it and move `BlueSpherix.app` to Applications. The universal macOS app supports Apple Silicon and Intel with macOS 15 or later. The download uses an ad hoc signature. macOS may ask you to allow the app on first launch in **System Settings → Privacy & Security**.

The macOS app connects directly to the official Myfxbook API and refreshes the account data every 15 minutes while it is open and whenever it returns to the foreground. Data updates do not require reinstalling the app; interface and executable updates remain manual through GitHub Releases. If the Mac is offline, BlueSpherix keeps the last encrypted snapshot.

The app packages the original BlueSpherix dashboard in a native SwiftUI/WebKit shell and serves that immutable bundle from a loopback-only origin. A native bridge performs Myfxbook authentication and synchronization. Email, password, session token, raw account identifiers and broker tickets never enter the web dashboard, IndexedDB, exports or logs. Credentials and session are stored in the macOS Keychain; the last portfolio snapshot is encrypted locally. The embedded site is restricted by a Content Security Policy and receives only de-identified account snapshots.

To build a universal archive from the source on a Mac with Xcode Command Line Tools, run `./macos/build.sh`. Use `./macos/build.sh --test` to launch the packaged app and run its WebKit smoke test. The archive appears at `dist/macos/BlueSpherix-macOS.zip`; the build compiles both architectures and signs the bundle ad hoc.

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

The public preview includes a frozen, de-identified demonstration ledger. It is not synchronized with Myfxbook and contains no credentials or private account identifiers. Validate it with:

```bash
npm run data:check
```

Dashboard, Analytics, Operations, and Portfolio use the same bundled demo history. Timestamps retain the original statement time. Balance, equity, and percentage returns use a USD 1,100 demo opening balance. No static CSV generated from a private external source is shipped in the site.

## Current scope

- Responsive macOS/Safari-first dashboard
- Equity and balance timeline with period controls
- Risk Weather, performance metrics, open positions, insights, and Equity Story
- Dark visual system and installable web-app metadata
- Frozen de-identified demonstration ledger, isolated from connected Myfxbook accounts
- Shared calculation layer used across all product sections
- Monthly performance reports with date, symbol, and direction filters, plus CSV, HTML, and print/PDF export
- Ten local trading calculators and demo calendar event export (ICS)

See the [Myfxbook feature comparison](docs/myfxbook-comparison.md) for implemented workflows and dependencies for live features.

## Visual language

- Negative financial results tint their entire containing surface red. The tint grows with severity, while positive results use aqua.
- Risk measures stay neutral until a threshold is breached, so risk and realized loss are not confused.

## MetaTrader 5

The local read-only connector syncs balances, equity, margin, open positions, pending orders and deal history. See the [Windows setup and browser instructions](docs/mt5-connection.md).
