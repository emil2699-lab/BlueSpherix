import Foundation

enum NativeDiagnostics {
    static func run() {
        let wins = [sample(id: "a", net: 120), sample(id: "b", net: 80)]
        let losses = [sample(id: "c", net: -50)]
        let metrics = PerformanceMetrics.calculate(wins + losses)
        precondition(metrics.trades == 3)
        precondition(metrics.wins == 2)
        precondition(metrics.losses == 1)
        precondition(abs(metrics.net - 150) < 0.001)
        precondition(abs(metrics.winRate - 66.6667) < 0.01)
        precondition(abs(metrics.profitFactor - 4) < 0.001)

        let encoded = try! JSONEncoder.cacheEncoder.encode(PortfolioSnapshot(accounts: [], syncedAt: Date(timeIntervalSince1970: 1)))
        let decoded = try! JSONDecoder.cacheDecoder.decode(PortfolioSnapshot.self, from: encoded)
        precondition(decoded.accounts.isEmpty)
        precondition(BrokerDateParser.timestamp("03/01/2010 15:26") != nil)
        precondition(BrokerDateParser.day("03/01/2010") != nil)
        print("BlueSpherix: modelli, statistiche, date e cache nativa verificati.")
    }

    private static func sample(id: String, net: Double) -> ClosedTrade {
        ClosedTrade(id: id, accountID: 1, openTime: "03/01/2010 14:00", closeTime: "03/01/2010 15:00",
                    symbol: "EURUSD", action: "Buy", sizeType: "lots", size: 0.1,
                    openPrice: 1.1, closePrice: 1.11, takeProfit: 0, stopLoss: 0,
                    comment: "", pips: 10, profit: net, interest: 0, commission: 0)
    }
}
