import CryptoKit
import Foundation

actor DesktopMyfxbookStore {
    private struct Connection {
        let credentials: MyfxCredentials
        let token: String
        let snapshot: PortfolioSnapshot
    }

    private let api: MyfxbookAPI
    private let identitySalt = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
    private var connection: Connection?
    private var updating = false

    init(api: MyfxbookAPI = MyfxbookAPI()) {
        self.api = api
    }

    func status() throws -> String { try response() }

    func signIn(email: String, password: String) async throws -> String {
        guard connection == nil, !updating else { return try response() }
        let candidate = MyfxCredentials(
            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
            password: password
        )
        guard !candidate.email.isEmpty, !candidate.password.isEmpty else {
            throw BlueSpherixError.missingCredentials
        }
        updating = true
        defer { updating = false }
        let token = try await api.login(candidate)
        do {
            let snapshot = try await api.synchronize(session: token, previous: nil)
            connection = Connection(credentials: candidate, token: token, snapshot: snapshot)
        } catch {
            Task { await api.logout(session: token) }
            throw error
        }
        return try response()
    }

    func synchronize() async throws -> String {
        guard let current = connection, !updating else { return try response() }
        updating = true
        defer { updating = false }
        var token = current.token
        let snapshot: PortfolioSnapshot
        do {
            snapshot = try await api.synchronize(session: token, previous: current.snapshot)
        } catch BlueSpherixError.sessionExpired {
            token = try await api.login(current.credentials)
            snapshot = try await api.synchronize(session: token, previous: current.snapshot)
        }
        connection = Connection(credentials: current.credentials, token: token, snapshot: snapshot)
        return try response()
    }

    func signOut() throws -> String {
        guard !updating else { throw BlueSpherixError.myfxbookBusy }
        if let token = connection?.token {
            connection = nil
            Task { await api.logout(session: token) }
        }
        return try response()
    }

    private func response() throws -> String {
        let snapshots = connection.map { current in
            current.snapshot.accounts.enumerated().compactMap { index, value in
                DesktopSnapshot(accountData: value, index: index, capturedAt: current.snapshot.syncedAt, salt: identitySalt)
            }
        } ?? []
        let value = DesktopMyfxbookResponse(
            available: true,
            signedIn: connection != nil,
            syncedAt: connection.map { Self.iso8601($0.snapshot.syncedAt) },
            snapshots: snapshots
        )
        let data = try JSONEncoder.desktop.encode(value)
        guard let text = String(data: data, encoding: .utf8) else { throw BlueSpherixError.invalidResponse }
        return text
    }

    fileprivate static func iso8601(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.string(from: date)
    }
}

private struct DesktopMyfxbookResponse: Encodable {
    let available: Bool
    let signedIn: Bool
    let syncedAt: String?
    let snapshots: [DesktopSnapshot]
}

private struct DesktopSnapshot: Encodable {
    let version = 1
    let provider = "myfxbook"
    let sourceId: String
    let account: String
    let currency: String
    let balance: Double
    let equity: Double
    let capturedAt: String
    let historyFrom: String
    let pipSizes: [String: Double]
    let deals: [DesktopDeal]
    let positions: [DesktopPosition]

    init?(accountData: AccountData, index: Int, capturedAt date: Date, salt: Data) {
        let normalizedCurrency = accountData.account.currency.uppercased()
        guard accountData.account.balance.isFinite, accountData.account.equity.isFinite,
              normalizedCurrency.range(of: "^[A-Z]{3,12}$", options: .regularExpression) != nil else { return nil }
        var sourceSeed = salt
        sourceSeed.append(Data(String(accountData.account.id).utf8))
        sourceId = SHA256.hash(data: sourceSeed).map { String(format: "%02x", $0) }.joined()
        account = "Conto Myfxbook \(index + 1)"
        currency = normalizedCurrency
        balance = accountData.account.balance
        equity = accountData.account.equity

        var convertedDeals: [DesktopDeal] = []
        var convertedPips: [String: Double] = [:]
        var earliest: String?
        var latest = DesktopMyfxbookStore.iso8601(date)
        for trade in accountData.closedTrades {
            guard let opened = Self.timestamp(trade.openTime), let closed = Self.timestamp(trade.closeTime),
                  opened <= closed, let side = Self.side(trade.action), Self.validSymbol(trade.symbol),
                  Self.positive(trade.size), Self.finite(trade.openPrice, trade.closePrice, trade.profit,
                                                        trade.commission, trade.interest, trade.pips) else { continue }
            earliest = min(earliest ?? opened, opened)
            latest = max(latest, closed)
            let position = Self.numericID("position|\(trade.id)", salt: salt)
            convertedDeals.append(DesktopDeal(
                id: Self.numericID("entry|\(trade.id)", salt: salt), position: position, symbol: trade.symbol,
                entry: "in", side: side, time: opened, magic: "0", price: trade.openPrice,
                volume: trade.size, profit: 0, commission: 0, swap: 0, fee: 0
            ))
            convertedDeals.append(DesktopDeal(
                id: Self.numericID("exit|\(trade.id)", salt: salt), position: position, symbol: trade.symbol,
                entry: "out", side: side == "buy" ? "sell" : "buy", time: closed, magic: "0",
                price: trade.closePrice, volume: trade.size, profit: trade.profit,
                commission: trade.commission, swap: trade.interest, fee: 0
            ))
            let pip = abs(trade.pips) > 0 ? abs(trade.closePrice - trade.openPrice) / abs(trade.pips) : 0
            if pip.isFinite, pip > 0 { convertedPips[trade.symbol] = pip }
        }
        deals = convertedDeals
        pipSizes = convertedPips

        positions = accountData.openTrades.compactMap { trade in
            guard let side = Self.side(trade.action), Self.validSymbol(trade.symbol),
                  Self.positive(trade.size), Self.finite(trade.profit) else { return nil }
            if let opened = Self.timestamp(trade.openTime) {
                earliest = min(earliest ?? opened, opened)
                latest = max(latest, opened)
            }
            return DesktopPosition(
                id: Self.numericID("open|\(trade.id)", salt: salt), symbol: trade.symbol, side: side,
                magic: String(trade.magic), volume: trade.size, profit: trade.profit
            )
        }
        capturedAt = latest
        historyFrom = earliest ?? latest
    }

    private static func side(_ value: String) -> String? {
        let normalized = value.lowercased()
        if normalized.contains("buy") { return "buy" }
        if normalized.contains("sell") { return "sell" }
        return nil
    }

    private static func finite(_ values: Double...) -> Bool { values.allSatisfy(\.isFinite) }
    private static func positive(_ value: Double) -> Bool { value.isFinite && value > 0 }
    private static func validSymbol(_ value: String) -> Bool { !value.isEmpty && value.count <= 100 }

    private static func timestamp(_ value: String) -> String? {
        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: value) { return DesktopMyfxbookStore.iso8601(date) }
        for format in ["MM/dd/yyyy HH:mm", "MM/dd/yyyy HH:mm:ss", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm"] {
            let parser = DateFormatter()
            parser.locale = Locale(identifier: "en_US_POSIX")
            parser.calendar = Calendar(identifier: .gregorian)
            parser.timeZone = TimeZone(secondsFromGMT: 0)
            parser.dateFormat = format
            if let date = parser.date(from: value) { return DesktopMyfxbookStore.iso8601(date) }
        }
        return nil
    }

    private static func numericID(_ value: String, salt: Data) -> String {
        var source = salt
        source.append(Data(value.utf8))
        let digest = SHA256.hash(data: source)
        var number: UInt64 = 0
        for byte in digest.prefix(8) { number = (number << 8) | UInt64(byte) }
        return String(number % 9_000_000_000_000_000_000 + 1)
    }
}

private struct DesktopDeal: Encodable {
    let id: String
    let position: String
    let symbol: String
    let entry: String
    let side: String
    let time: String
    let magic: String
    let price: Double
    let volume: Double
    let profit: Double
    let commission: Double
    let swap: Double
    let fee: Double
}

private struct DesktopPosition: Encodable {
    let id: String
    let symbol: String
    let side: String
    let magic: String
    let volume: Double
    let profit: Double
}

private extension JSONEncoder {
    static var desktop: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }
}
