import Foundation

enum DashboardSection: String, CaseIterable, Identifiable {
    case overview
    case accounts
    case analytics
    case trades
    case portfolio
    case risk
    case calendar
    case reports
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: "Oggi"
        case .accounts: "Conti"
        case .analytics: "Analisi"
        case .trades: "Operazioni"
        case .portfolio: "Portafoglio"
        case .risk: "Rischio"
        case .calendar: "Calendario"
        case .reports: "Report"
        case .settings: "Impostazioni"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: "square.grid.2x2"
        case .accounts: "wallet.bifold"
        case .analytics: "chart.xyaxis.line"
        case .trades: "arrow.left.arrow.right"
        case .portfolio: "square.stack.3d.up"
        case .risk: "shield.lefthalf.filled"
        case .calendar: "calendar"
        case .reports: "doc.text"
        case .settings: "gearshape"
        }
    }
}

struct MyfxCredentials: Codable, Equatable {
    var email: String
    var password: String
}

struct MyfxAccount: Codable, Identifiable, Hashable {
    let id: Int64
    let name: String
    let description: String
    let accountID: String
    let gain: Double
    let absoluteGain: Double
    let daily: Double
    let monthly: Double
    let withdrawals: Double
    let deposits: Double
    let interest: Double
    let profit: Double
    let balance: Double
    let drawdown: Double
    let equity: Double
    let equityPercent: Double
    let isDemo: Bool
    let lastUpdate: String
    let creationDate: String
    let firstTradeDate: String
    let tracking: Int
    let views: Int
    let commission: Double
    let currency: String
    let profitFactor: Double
    let pips: Double
    let invitationURL: String?
    let serverName: String

    var equityDelta: Double { equity - balance }
    var netDeposits: Double { deposits - withdrawals }
}

struct ClosedTrade: Codable, Identifiable, Hashable {
    let id: String
    let accountID: Int64
    let openTime: String
    let closeTime: String
    let symbol: String
    let action: String
    let sizeType: String
    let size: Double
    let openPrice: Double
    let closePrice: Double
    let takeProfit: Double
    let stopLoss: Double
    let comment: String
    let pips: Double
    let profit: Double
    let interest: Double
    let commission: Double

    var net: Double { profit + interest + commission }
    var isWin: Bool { net > 0 }
}

struct OpenTrade: Codable, Identifiable, Hashable {
    let id: String
    let accountID: Int64
    let openTime: String
    let symbol: String
    let action: String
    let sizeType: String
    let size: Double
    let openPrice: Double
    let takeProfit: Double
    let stopLoss: Double
    let comment: String
    let profit: Double
    let pips: Double
    let swap: Double
    let magic: Int64
}

struct DailyPoint: Codable, Identifiable, Hashable {
    var id: String { "\(accountID)-\(date)" }
    let accountID: Int64
    let date: String
    let balance: Double
    let pips: Double
    let lots: Double
    let floatingProfitLoss: Double
    let profit: Double
    let growthEquity: Double
    let floatingPips: Double
}

struct AccountData: Codable, Hashable {
    let account: MyfxAccount
    var closedTrades: [ClosedTrade]
    var openTrades: [OpenTrade]
    var daily: [DailyPoint]
}

struct PortfolioSnapshot: Codable {
    var accounts: [AccountData]
    var syncedAt: Date

    static let empty = PortfolioSnapshot(accounts: [], syncedAt: .distantPast)

    var closedTrades: [ClosedTrade] { accounts.flatMap(\.closedTrades) }
    var openTrades: [OpenTrade] { accounts.flatMap(\.openTrades) }
    var balance: Double { accounts.reduce(0) { $0 + $1.account.balance } }
    var equity: Double { accounts.reduce(0) { $0 + $1.account.equity } }
    var profit: Double { accounts.reduce(0) { $0 + $1.account.profit } }
    var deposits: Double { accounts.reduce(0) { $0 + $1.account.deposits } }

    func accountData(id: Int64?) -> [AccountData] {
        guard let id else { return accounts }
        return accounts.filter { $0.account.id == id }
    }
}

struct PerformanceMetrics {
    let trades: Int
    let wins: Int
    let losses: Int
    let net: Double
    let grossProfit: Double
    let grossLoss: Double
    let winRate: Double
    let profitFactor: Double
    let averageWin: Double
    let averageLoss: Double
    let expectancy: Double
    let bestTrade: Double
    let worstTrade: Double
    let lots: Double

    static func calculate(_ trades: [ClosedTrade]) -> PerformanceMetrics {
        let wins = trades.filter { $0.net > 0 }
        let losses = trades.filter { $0.net < 0 }
        let grossProfit = wins.reduce(0) { $0 + $1.net }
        let grossLoss = losses.reduce(0) { $0 + $1.net }
        let net = trades.reduce(0) { $0 + $1.net }
        let count = trades.count
        return PerformanceMetrics(
            trades: count,
            wins: wins.count,
            losses: losses.count,
            net: net,
            grossProfit: grossProfit,
            grossLoss: grossLoss,
            winRate: count == 0 ? 0 : Double(wins.count) / Double(count) * 100,
            profitFactor: grossLoss == 0 ? (grossProfit > 0 ? .infinity : 0) : grossProfit / abs(grossLoss),
            averageWin: wins.isEmpty ? 0 : grossProfit / Double(wins.count),
            averageLoss: losses.isEmpty ? 0 : grossLoss / Double(losses.count),
            expectancy: count == 0 ? 0 : net / Double(count),
            bestTrade: trades.map(\.net).max() ?? 0,
            worstTrade: trades.map(\.net).min() ?? 0,
            lots: trades.reduce(0) { $0 + $1.size }
        )
    }
}

enum SyncState: Equatable {
    case signedOut
    case loading(String)
    case ready
    case offline(String)
    case failed(String)

    var label: String {
        switch self {
        case .signedOut: "Non collegato"
        case .loading(let message): message
        case .ready: "Sincronizzato"
        case .offline: "Dati offline"
        case .failed: "Errore"
        }
    }
}

enum BlueSpherixError: LocalizedError {
    case invalidResponse
    case api(String)
    case missingCredentials
    case signInRejected
    case sessionExpired
    case myfxbookBusy
    case cacheUnavailable

    var errorDescription: String? {
        switch self {
        case .invalidResponse: "Myfxbook ha restituito una risposta non valida."
        case .api(let message): message
        case .missingCredentials: "Inserisci le credenziali Myfxbook."
        case .signInRejected: "Myfxbook ha rifiutato l’accesso. Controlla email e password."
        case .sessionExpired: "La sessione Myfxbook è scaduta."
        case .myfxbookBusy: "Aggiornamento Myfxbook in corso. Riprova tra poco."
        case .cacheUnavailable: "La cache locale protetta non è disponibile."
        }
    }
}
