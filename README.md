# BlueSpherix

BlueSpherix is a modern trading intelligence workspace designed around clear performance analysis, live risk awareness, and explainable insights. The dashboard includes an interactive demo and a separate workspace for MetaTrader 5 accounts.

Public preview: `https://emil2699-lab.github.io/BlueSpherix/`

## macOS

Download `BlueSpherix-macOS.zip` from [GitHub Releases](https://github.com/emil2699-lab/BlueSpherix/releases), extract it and move `BlueSpherix.app` to Applications. The universal macOS app supports Apple Silicon and Intel with macOS 15 or later. The download uses an ad hoc signature. macOS may ask you to allow the app on first launch in **System Settings → Privacy & Security**.

Enter your Myfxbook email and password on the app's sign-in page. The macOS app connects directly to the official Myfxbook API and refreshes account data every 15 minutes while it is open and whenever it returns to the foreground. Interface and executable updates remain manual through GitHub Releases. The last successful snapshot stays available in memory if the Mac goes offline during the session.

The app packages the BlueSpherix dashboard in a SwiftUI/WebKit shell and serves the bundled site on loopback. The app's local sign-in form passes credentials directly to the native bridge. Swift calls Myfxbook over HTTPS and holds credentials, the session token and snapshots in memory until sign-out or app exit. The app does not open the macOS Keychain. The dashboard receives de-identified account snapshots and keeps them out of its persistent browser archive.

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
