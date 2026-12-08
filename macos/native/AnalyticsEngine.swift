import Foundation

struct EquityPoint: Identifiable {
    let id: String
    let date: Date
    let balance: Double
    let equity: Double
}

struct SymbolPerformance: Identifiable {
    var id: String { symbol }
    let symbol: String
    let net: Double
    let trades: Int
    let wins: Int
    var winRate: Double { trades == 0 ? 0 : Double(wins) / Double(trades) * 100 }
}

struct DayPerformance: Identifiable {
    var id: Date { date }
    let date: Date
    let net: Double
    let trades: Int
}

enum AnalyticsEngine {
    static func equitySeries(_ accounts: [AccountData]) -> [EquityPoint] {
        let grouped = Dictionary(grouping: accounts.flatMap(\.daily)) { $0.date }
        return grouped.compactMap { key, values in
            guard let date = BrokerDateParser.day(key) else { return nil }
            let balance = values.reduce(0) { $0 + $1.balance }
            let equity = values.reduce(0) { $0 + $1.balance + $1.floatingProfitLoss }
            return EquityPoint(id: key, date: date, balance: balance, equity: equity)
        }.sorted { $0.date < $1.date }
    }

    static func symbolPerformance(_ trades: [ClosedTrade]) -> [SymbolPerformance] {
        Dictionary(grouping: trades, by: \.symbol).map { symbol, values in
            SymbolPerformance(symbol: symbol, net: values.reduce(0) { $0 + $1.net },
                              trades: values.count, wins: values.filter(\.isWin).count)
        }.sorted { abs($0.net) > abs($1.net) }
    }

    static func dayPerformance(_ trades: [ClosedTrade]) -> [DayPerformance] {
        let valid = trades.compactMap { trade -> (Date, ClosedTrade)? in
            guard let date = BrokerDateParser.timestamp(trade.closeTime) else { return nil }
            return (Calendar.current.startOfDay(for: date), trade)
        }
        return Dictionary(grouping: valid, by: { $0.0 }).map { date, entries in
            DayPerformance(date: date, net: entries.reduce(0) { $0 + $1.1.net }, trades: entries.count)
        }.sorted { $0.date < $1.date }
    }

    static func calculatedDrawdown(_ points: [EquityPoint]) -> Double {
        var peak = -Double.infinity
        var maximum = 0.0
        for point in points {
            peak = max(peak, point.equity)
            guard peak > 0 else { continue }
            maximum = max(maximum, (peak - point.equity) / peak * 100)
        }
        return maximum
    }

    static func riskConcentration(_ openTrades: [OpenTrade]) -> [(String, Double)] {
        let grouped = Dictionary(grouping: openTrades, by: \.symbol)
        let total = max(0.0001, openTrades.reduce(0) { $0 + abs($1.size) })
        return grouped.map { symbol, values in
            (symbol, values.reduce(0) { $0 + abs($1.size) } / total * 100)
        }.sorted { $0.1 > $1.1 }
    }
}

enum BrokerDateParser {
    private static let timestampFormats = ["MM/dd/yyyy HH:mm:ss", "MM/dd/yyyy HH:mm", "yyyy-MM-dd'T'HH:mm:ssXXXXX"]

    static func timestamp(_ text: String) -> Date? {
        for format in timestampFormats {
            let parser = DateFormatter()
            parser.locale = Locale(identifier: "en_US_POSIX")
            parser.dateFormat = format
            if let date = parser.date(from: text) { return date }
        }
        return nil
    }

    static func day(_ text: String) -> Date? {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "MM/dd/yyyy"
        return parser.date(from: text)
    }
}

enum DisplayValue {
    static func currency(_ accounts: [AccountData]) -> String {
        let currencies = Set(accounts.map(\.account.currency))
        return currencies.count == 1 ? currencies.first ?? "USD" : "USD"
    }

    static func money(_ value: Double, accounts: [AccountData]) -> String {
        let currencies = Set(accounts.map(\.account.currency))
        guard currencies.count <= 1 else {
            return value.formatted(.number.precision(.fractionLength(2))) + " multi-valuta"
        }
        return CurrencyFormatter.value(value, currency: currencies.first ?? "USD")
    }

    static func signedMoney(_ value: Double, accounts: [AccountData]) -> String {
        let text = money(value, accounts: accounts)
        return value > 0 ? "+\(text)" : text
    }

    static func percent(_ value: Double, signed: Bool = false) -> String {
        let prefix = signed && value > 0 ? "+" : ""
        return "\(prefix)\(value.formatted(.number.precision(.fractionLength(2))))%"
    }
}
