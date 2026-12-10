import CryptoKit
import Foundation

actor MyfxbookAPI {
    static let officialAPI = URL(string: "https://www.myfxbook.com/api/")!

    private let session: URLSession

    init(configuration: URLSessionConfiguration = .ephemeral) {
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        configuration.httpAdditionalHeaders = [
            "Accept": "application/json",
            "User-Agent": "BlueSpherix-macOS/3.0"
        ]
        configuration.urlCredentialStorage = nil
        session = URLSession(configuration: configuration, delegate: MyfxbookRedirectPolicy(), delegateQueue: nil)
    }

    func login(_ credentials: MyfxCredentials) async throws -> String {
        let root: JSONMap
        do {
            root = try await request("login.json", query: [
                URLQueryItem(name: "email", value: credentials.email),
                URLQueryItem(name: "password", value: credentials.password)
            ])
        } catch BlueSpherixError.api(_) {
            throw BlueSpherixError.signInRejected
        }
        guard let session = root.string("session"), !session.isEmpty else {
            throw BlueSpherixError.invalidResponse
        }
        return session
    }

    func logout(session token: String) async {
        _ = try? await request("logout.json", query: [URLQueryItem(name: "session", value: token)])
    }

    func synchronize(session token: String, previous: PortfolioSnapshot?) async throws -> PortfolioSnapshot {
        let accountsRoot = try await authorizedRequest("get-my-accounts.json", session: token)
        let accountObjects = accountsRoot.array("accounts")
        let accounts = try accountObjects.map(parseAccount)

        var result: [AccountData] = []
        result.reserveCapacity(accounts.count)
        for account in accounts {
            let query = [
                URLQueryItem(name: "session", value: token),
                URLQueryItem(name: "id", value: String(account.id))
            ]
            async let historyRoot = request("get-history.json", query: query)
            async let openRoot = request("get-open-trades.json", query: query)
            async let dailyRoot = request("get-data-daily.json", query: query + dateRange(for: account))

            let (historyValue, openValue, dailyValue) = try await (historyRoot, openRoot, dailyRoot)
            try validateAuthorization(historyValue)
            try validateAuthorization(openValue)
            try validateAuthorization(dailyValue)

            let latestHistory = historyValue.array("history").map { parseClosedTrade($0, accountID: account.id) }
            let retained = previous?.accounts.first(where: { $0.account.id == account.id })?.closedTrades ?? []
            let mergedHistory = mergeTrades(retained, latestHistory)
            let openTrades = openValue.array("openTrades").map { parseOpenTrade($0, accountID: account.id) }
            let daily = flattenObjects(dailyValue.raw("dataDaily")).map { parseDailyPoint($0, accountID: account.id) }
            result.append(AccountData(account: account, closedTrades: mergedHistory, openTrades: openTrades, daily: daily))
        }

        return PortfolioSnapshot(accounts: result, syncedAt: Date())
    }

    private func authorizedRequest(_ endpoint: String, session token: String) async throws -> JSONMap {
        let root = try await request(endpoint, query: [URLQueryItem(name: "session", value: token)])
        try validateAuthorization(root)
        return root
    }

    private func validateAuthorization(_ root: JSONMap) throws {
        guard root.bool("error") == true else { return }
        let message = root.string("message") ?? "Errore Myfxbook."
        if message.localizedCaseInsensitiveContains("session") {
            throw BlueSpherixError.sessionExpired
        }
        throw BlueSpherixError.api(message)
    }

    private func request(_ endpoint: String, query: [URLQueryItem]) async throws -> JSONMap {
        guard var components = URLComponents(url: Self.officialAPI.appendingPathComponent(endpoint),
                                             resolvingAgainstBaseURL: false) else {
            throw BlueSpherixError.invalidResponse
        }
        components.queryItems = query
        if let encoded = components.percentEncodedQuery {
            components.percentEncodedQuery = encoded.replacingOccurrences(of: "+", with: "%2B")
        }
        guard let url = components.url else { throw BlueSpherixError.invalidResponse }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw BlueSpherixError.invalidResponse
        }
        let root = JSONMap(object)
        try validateAuthorization(root)
        return root
    }

    private func parseAccount(_ value: Any) throws -> MyfxAccount {
        let item = JSONMap(value)
        guard let id = item.int64("id") else { throw BlueSpherixError.invalidResponse }
        return MyfxAccount(
            id: id,
            name: item.string("name") ?? "Conto \(id)",
            description: item.string("description") ?? "",
            accountID: item.stringValue("accountId") ?? "",
            gain: item.double("gain"),
            absoluteGain: item.double("absGain"),
            daily: item.double("daily"),
            monthly: item.double("monthly"),
            withdrawals: item.double("withdrawals"),
            deposits: item.double("deposits"),
            interest: item.double("interest"),
            profit: item.double("profit"),
            balance: item.double("balance"),
            drawdown: item.double("drawdown"),
            equity: item.double("equity"),
            equityPercent: item.double("equityPercent"),
            isDemo: item.bool("demo") ?? false,
            lastUpdate: item.string("lastUpdateDate") ?? "",
            creationDate: item.string("creationDate") ?? "",
            firstTradeDate: item.string("firstTradeDate") ?? "",
            tracking: item.int("tracking"),
            views: item.int("views"),
            commission: item.double("commission"),
            currency: item.string("currency") ?? "USD",
            profitFactor: item.double("profitFactor"),
            pips: item.double("pips"),
            invitationURL: item.string("invitationUrl"),
            serverName: JSONMap(item.raw("server")).string("name") ?? ""
        )
    }

    private func parseClosedTrade(_ value: Any, accountID: Int64) -> ClosedTrade {
        let item = JSONMap(value)
        let sizing = JSONMap(item.raw("sizing"))
        let components = [
            String(accountID), item.string("openTime") ?? "", item.string("closeTime") ?? "",
            item.string("symbol") ?? "", item.string("action") ?? "", sizing.stringValue("value") ?? "",
            item.stringValue("openPrice") ?? "", item.stringValue("closePrice") ?? "",
            item.stringValue("profit") ?? "", item.stringValue("commission") ?? ""
        ]
        return ClosedTrade(
            id: stableID(components),
            accountID: accountID,
            openTime: item.string("openTime") ?? "",
            closeTime: item.string("closeTime") ?? "",
            symbol: item.string("symbol") ?? "—",
            action: item.string("action") ?? "—",
            sizeType: sizing.string("type") ?? "lots",
            size: sizing.double("value"),
            openPrice: item.double("openPrice"),
            closePrice: item.double("closePrice"),
            takeProfit: item.double("tp"),
            stopLoss: item.double("sl"),
            comment: item.string("comment") ?? "",
            pips: item.double("pips"),
            profit: item.double("profit"),
            interest: item.double("interest"),
            commission: item.double("commission")
        )
    }

    private func parseOpenTrade(_ value: Any, accountID: Int64) -> OpenTrade {
        let item = JSONMap(value)
        let sizing = JSONMap(item.raw("sizing"))
        let components = [String(accountID), item.string("openTime") ?? "", item.string("symbol") ?? "",
                          item.string("action") ?? "", sizing.stringValue("value") ?? "", String(item.int64("magic") ?? 0)]
        return OpenTrade(
            id: stableID(components),
            accountID: accountID,
            openTime: item.string("openTime") ?? "",
            symbol: item.string("symbol") ?? "—",
            action: item.string("action") ?? "—",
            sizeType: sizing.string("type") ?? "lots",
            size: sizing.double("value"),
            openPrice: item.double("openPrice"),
            takeProfit: item.double("tp"),
            stopLoss: item.double("sl"),
            comment: item.string("comment") ?? "",
            profit: item.double("profit"),
            pips: item.double("pips"),
            swap: item.double("swap"),
            magic: item.int64("magic") ?? 0
        )
    }

    private func parseDailyPoint(_ value: Any, accountID: Int64) -> DailyPoint {
        let item = JSONMap(value)
        return DailyPoint(
            accountID: accountID,
            date: item.string("date") ?? "",
            balance: item.double("balance"),
            pips: item.double("pips"),
            lots: item.double("lots"),
            floatingProfitLoss: item.double("floatingPL"),
            profit: item.double("profit"),
            growthEquity: item.double("growthEquity"),
            floatingPips: item.double("floatingPips")
        )
    }

    private func mergeTrades(_ old: [ClosedTrade], _ new: [ClosedTrade]) -> [ClosedTrade] {
        var values = Dictionary(uniqueKeysWithValues: old.map { ($0.id, $0) })
        for trade in new { values[trade.id] = trade }
        return values.values.sorted { lhs, rhs in
            if lhs.closeTime == rhs.closeTime { return lhs.id > rhs.id }
            return lhs.closeTime > rhs.closeTime
        }
    }

    private func dateRange(for account: MyfxAccount) -> [URLQueryItem] {
        let input = DateFormatter()
        input.locale = Locale(identifier: "en_US_POSIX")
        input.dateFormat = "MM/dd/yyyy HH:mm"
        let output = DateFormatter()
        output.locale = Locale(identifier: "en_US_POSIX")
        output.dateFormat = "yyyy-MM-dd"
        let start = input.date(from: account.firstTradeDate).map(output.string) ?? "2000-01-01"
        return [
            URLQueryItem(name: "start", value: start),
            URLQueryItem(name: "end", value: output.string(from: Date()))
        ]
    }

    private func flattenObjects(_ value: Any?) -> [Any] {
        guard let value else { return [] }
        if let object = value as? [String: Any] { return [object] }
        if let array = value as? [Any] { return array.flatMap(flattenObjects) }
        return []
    }

    private func stableID(_ components: [String]) -> String {
        let digest = SHA256.hash(data: Data(components.joined(separator: "|").utf8))
        return digest.prefix(12).map { String(format: "%02x", $0) }.joined()
    }
}

private final class MyfxbookRedirectPolicy: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

private struct JSONMap {
    private let object: [String: Any]

    init(_ value: Any?) { object = value as? [String: Any] ?? [:] }

    func raw(_ key: String) -> Any? { object[key] }
    func array(_ key: String) -> [Any] { object[key] as? [Any] ?? [] }
    func string(_ key: String) -> String? { object[key] as? String }
    func stringValue(_ key: String) -> String? {
        guard let value = object[key] else { return nil }
        if let text = value as? String { return text }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }
    func double(_ key: String) -> Double {
        guard let value = object[key] else { return 0 }
        if let number = value as? NSNumber { return number.doubleValue }
        if let text = value as? String { return Double(text.replacingOccurrences(of: ",", with: "")) ?? 0 }
        return 0
    }
    func int(_ key: String) -> Int { Int(double(key)) }
    func int64(_ key: String) -> Int64? {
        guard let value = object[key] else { return nil }
        if let number = value as? NSNumber { return number.int64Value }
        if let text = value as? String { return Int64(text) }
        return nil
    }
    func bool(_ key: String) -> Bool? {
        guard let value = object[key] else { return nil }
        if let bool = value as? Bool { return bool }
        if let number = value as? NSNumber { return number.boolValue }
        if let text = value as? String { return ["true", "1", "yes"].contains(text.lowercased()) }
        return nil
    }
}
