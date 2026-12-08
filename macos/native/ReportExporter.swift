import AppKit
import Foundation
import UniformTypeIdentifiers

@MainActor
enum ReportExporter {
    static func exportCSV(snapshot: PortfolioSnapshot, accountID: Int64?, privacy: Bool) -> String {
        let accounts = snapshot.accountData(id: accountID)
        let accountByID = Dictionary(uniqueKeysWithValues: accounts.map { ($0.account.id, $0.account) })
        var rows = [[
            "account", "symbol", "action", "open_time", "close_time", "size", "size_type",
            "open_price", "close_price", "pips", "profit", "interest", "commission", "net"
        ]]
        for trade in accounts.flatMap(\.closedTrades) {
            let account = accountByID[trade.accountID]
            rows.append([
                privacy ? "Conto" : account?.name ?? "Conto",
                trade.symbol, trade.action, trade.openTime, trade.closeTime,
                decimal(trade.size), trade.sizeType, decimal(trade.openPrice), decimal(trade.closePrice),
                decimal(trade.pips), decimal(trade.profit), decimal(trade.interest), decimal(trade.commission), decimal(trade.net)
            ])
        }
        let content = rows.map { $0.map(csvField).joined(separator: ",") }.joined(separator: "\n") + "\n"
        guard let data = content.data(using: .utf8) else { return "Impossibile generare il CSV." }
        return save(data: data, suggestedName: "BlueSpherix-operazioni.csv", type: .commaSeparatedText)
    }

    static func exportPDF(snapshot: PortfolioSnapshot, accountID: Int64?, privacy: Bool) -> String {
        let accounts = snapshot.accountData(id: accountID)
        let trades = accounts.flatMap(\.closedTrades)
        let metrics = PerformanceMetrics.calculate(trades)
        let currency = Set(accounts.map(\.account.currency)).count == 1 ? accounts.first?.account.currency ?? "USD" : "multi-valuta"
        var lines: [String] = [
            "BLUESPHERIX",
            "Riepilogo trading da Myfxbook",
            "",
            "Generato: \(Date().formatted(date: .long, time: .shortened))",
            "Ultima sincronizzazione: \(snapshot.syncedAt.formatted(date: .long, time: .standard))",
            "Conti: \(accounts.count)",
            "Valuta: \(currency)",
            "",
            "PANORAMICA"
        ]
        for data in accounts {
            let name = privacy ? "Conto privato" : data.account.name
            let balance = privacy ? "••••" : CurrencyFormatter.value(data.account.balance, currency: data.account.currency)
            let equity = privacy ? "••••" : CurrencyFormatter.value(data.account.equity, currency: data.account.currency)
            lines.append("\(name) — Balance \(balance), Equity \(equity), Gain \(DisplayValue.percent(data.account.gain, signed: true)), DD \(DisplayValue.percent(data.account.drawdown))")
        }
        lines += [
            "",
            "PERFORMANCE DISPONIBILE",
            "Operazioni chiuse: \(metrics.trades)",
            "Win rate: \(DisplayValue.percent(metrics.winRate))",
            "Profit factor: \(metrics.profitFactor.isInfinite ? "∞" : metrics.profitFactor.formatted(.number.precision(.fractionLength(2))))",
            "Netto: \(privacy ? "••••" : DisplayValue.signedMoney(metrics.net, accounts: accounts))",
            "Expectancy: \(privacy ? "••••" : DisplayValue.signedMoney(metrics.expectancy, accounts: accounts))",
            "",
            "ULTIME OPERAZIONI"
        ]
        for trade in trades.prefix(20) {
            let result = privacy ? "••••" : DisplayValue.signedMoney(trade.net, accounts: accounts)
            lines.append("\(trade.closeTime)  \(trade.symbol)  \(trade.action)  \(trade.size) \(trade.sizeType)  \(result)")
        }
        lines += ["", "Fonte: API ufficiale Myfxbook. Gli orari sono nel fuso del broker.",
                  "Questo report descrive dati storici e non costituisce consulenza finanziaria."]

        let view = NSTextView(frame: NSRect(x: 0, y: 0, width: 595, height: 842))
        view.drawsBackground = true
        view.backgroundColor = NSColor(red: 0.96, green: 0.98, blue: 0.975, alpha: 1)
        view.textContainerInset = NSSize(width: 42, height: 42)
        view.string = lines.joined(separator: "\n")
        let range = NSRange(location: 0, length: view.string.utf16.count)
        view.textStorage?.addAttributes([
            .font: NSFont.monospacedSystemFont(ofSize: 11.5, weight: .regular),
            .foregroundColor: NSColor(red: 0.09, green: 0.15, blue: 0.18, alpha: 1),
            .paragraphStyle: paragraphStyle()
        ], range: range)
        if let titleRange = view.string.range(of: "BLUESPHERIX") {
            view.textStorage?.addAttributes([.font: NSFont.systemFont(ofSize: 22, weight: .bold),
                                             .foregroundColor: NSColor(red: 0.03, green: 0.5, blue: 0.46, alpha: 1)],
                                            range: NSRange(titleRange, in: view.string))
        }
        let data = view.dataWithPDF(inside: view.bounds)
        return save(data: data, suggestedName: "BlueSpherix-report.pdf", type: .pdf)
    }

    private static func save(data: Data, suggestedName: String, type: UTType) -> String {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = suggestedName
        panel.allowedContentTypes = [type]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return "Esportazione annullata." }
        do {
            try data.write(to: url, options: .atomic)
            return "Salvato in \(url.lastPathComponent)."
        } catch {
            return "Esportazione non riuscita: \(error.localizedDescription)"
        }
    }

    private static func csvField(_ value: String) -> String {
        "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
    }

    private static func decimal(_ value: Double) -> String {
        value.formatted(.number.locale(Locale(identifier: "en_US_POSIX")).grouping(.never).precision(.fractionLength(0...8)))
    }

    private static func paragraphStyle() -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 4
        style.paragraphSpacing = 2
        return style
    }
}
