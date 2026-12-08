import AppKit
import Foundation
import SwiftUI
import UserNotifications

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: "Sistema"
        case .light: "Chiara"
        case .dark: "Scura"
        }
    }
}

@MainActor
final class DashboardStore: ObservableObject {
    @Published var snapshot = PortfolioSnapshot.empty
    @Published var selectedSection: DashboardSection = .overview
    @Published var selectedAccountID: Int64?
    @Published var syncState: SyncState = .signedOut
    @Published var isSignedIn = false
    @Published var privacyEnabled = false
    @Published var appearance: AppearanceMode = .system
    @Published var sidebarExpanded = true
    @Published var errorMessage: String?
    @Published var email = ""

    private let api = MyfxbookAPI()
    private let vault = KeychainVault.shared
    private let cache = SecureCache()
    private var credentials: MyfxCredentials?
    private var sessionToken: String?
    private var refreshTask: Task<Void, Never>?
    private var intervalTask: Task<Void, Never>?
    private var hasStarted = false
    private var initialTradeIDs: Set<String> = []

    static let syncInterval: TimeInterval = 15 * 60
    private static let credentialsKey = "myfxbook-credentials"
    private static let sessionKey = "myfxbook-session"

    var visibleAccounts: [AccountData] { snapshot.accountData(id: selectedAccountID) }
    var visibleClosedTrades: [ClosedTrade] { visibleAccounts.flatMap(\.closedTrades) }
    var visibleOpenTrades: [OpenTrade] { visibleAccounts.flatMap(\.openTrades) }
    var metrics: PerformanceMetrics { .calculate(visibleClosedTrades) }
    var selectedAccount: MyfxAccount? {
        guard let selectedAccountID else { return nil }
        return snapshot.accounts.first(where: { $0.account.id == selectedAccountID })?.account
    }

    var preferredColorScheme: ColorScheme? {
        switch appearance {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    func start() async {
        guard !hasStarted else { return }
        hasStarted = true
        privacyEnabled = UserDefaults.standard.bool(forKey: "privacyEnabled")
        sidebarExpanded = UserDefaults.standard.object(forKey: "sidebarExpanded") as? Bool ?? true
        appearance = AppearanceMode(rawValue: UserDefaults.standard.string(forKey: "appearance") ?? "system") ?? .system
        await loadCache()
        loadKeychain()
        if credentials != nil || sessionToken != nil {
            isSignedIn = true
            await refresh(force: true)
        }
        startInterval()
    }

    func signIn(email: String, password: String) async {
        let candidate = MyfxCredentials(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password)
        guard !candidate.email.isEmpty, !candidate.password.isEmpty else {
            errorMessage = BlueSpherixError.missingCredentials.localizedDescription
            return
        }
        syncState = .loading("Accesso a Myfxbook…")
        errorMessage = nil
        do {
            let token = try await api.login(candidate)
            credentials = candidate
            sessionToken = token
            self.email = candidate.email
            try vault.set(JSONEncoder().encode(candidate), account: Self.credentialsKey)
            try vault.set(Data(token.utf8), account: Self.sessionKey)
            isSignedIn = true
            NotificationManager.shared.requestAuthorization()
            try await synchronize(using: token, allowRelogin: false)
        } catch {
            syncState = .failed(error.localizedDescription)
            errorMessage = error.localizedDescription
            isSignedIn = false
        }
    }

    func refresh(force: Bool = false) async {
        guard isSignedIn, refreshTask == nil else { return }
        if !force, Date().timeIntervalSince(snapshot.syncedAt) < Self.syncInterval { return }
        refreshTask = Task { [weak self] in
            guard let self else { return }
            defer { self.refreshTask = nil }
            do {
                let token: String
                if let sessionToken = self.sessionToken {
                    token = sessionToken
                } else if let credentials = self.credentials {
                    token = try await self.api.login(credentials)
                    self.sessionToken = token
                    try self.vault.set(Data(token.utf8), account: Self.sessionKey)
                } else {
                    throw BlueSpherixError.missingCredentials
                }
                try await self.synchronize(using: token, allowRelogin: true)
            } catch {
                self.syncState = self.snapshot.accounts.isEmpty ? .failed(error.localizedDescription) : .offline(error.localizedDescription)
                self.errorMessage = error.localizedDescription
            }
        }
        await refreshTask?.value
    }

    func becameActive() async {
        await refresh(force: false)
    }

    func signOut() async {
        refreshTask?.cancel()
        if let sessionToken { await api.logout(session: sessionToken) }
        try? vault.remove(account: Self.credentialsKey)
        try? vault.remove(account: Self.sessionKey)
        try? await cache.clear()
        credentials = nil
        sessionToken = nil
        snapshot = .empty
        selectedAccountID = nil
        email = ""
        isSignedIn = false
        syncState = .signedOut
        errorMessage = nil
    }

    func selectAccount(_ id: Int64?) {
        selectedAccountID = id
    }

    func setAppearance(_ mode: AppearanceMode) {
        appearance = mode
        UserDefaults.standard.set(mode.rawValue, forKey: "appearance")
    }

    func setPrivacy(_ enabled: Bool) {
        privacyEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "privacyEnabled")
    }

    func setSidebarExpanded(_ expanded: Bool) {
        withAnimation(.spring(response: 0.44, dampingFraction: 0.82)) { sidebarExpanded = expanded }
        UserDefaults.standard.set(expanded, forKey: "sidebarExpanded")
    }

    private func synchronize(using token: String, allowRelogin: Bool) async throws {
        syncState = .loading("Aggiornamento dati…")
        errorMessage = nil
        do {
            let previous = snapshot.accounts.isEmpty ? nil : snapshot
            let updated = try await api.synchronize(session: token, previous: previous)
            let oldIDs = Set(snapshot.closedTrades.map(\.id))
            let added = updated.closedTrades.filter { !oldIDs.contains($0.id) }
            snapshot = updated
            initialTradeIDs.formUnion(updated.closedTrades.map(\.id))
            try await cache.save(updated)
            syncState = .ready
            if previous != nil, !added.isEmpty {
                let net = added.reduce(0) { $0 + $1.net }
                NotificationManager.shared.notify(
                    title: added.count == 1 ? "Nuova operazione chiusa" : "\(added.count) nuove operazioni",
                    body: "Risultato complessivo \(CurrencyFormatter.signed(net, currency: currencyFor(added.first?.accountID)))"
                )
            }
        } catch {
            let invalidSession = error.localizedDescription.localizedCaseInsensitiveContains("sessione")
            if allowRelogin, invalidSession, let credentials {
                let newToken = try await api.login(credentials)
                sessionToken = newToken
                try vault.set(Data(newToken.utf8), account: Self.sessionKey)
                try await synchronize(using: newToken, allowRelogin: false)
                return
            }
            throw error
        }
    }

    private func currencyFor(_ accountID: Int64?) -> String {
        snapshot.accounts.first(where: { $0.account.id == accountID })?.account.currency ?? "USD"
    }

    private func loadCache() async {
        do {
            if let cached = try await cache.load() {
                snapshot = cached
                initialTradeIDs = Set(cached.closedTrades.map(\.id))
            }
        } catch {
            try? await cache.clear()
        }
    }

    private func loadKeychain() {
        do {
            if let data = try vault.data(account: Self.credentialsKey) {
                credentials = try JSONDecoder().decode(MyfxCredentials.self, from: data)
                email = credentials?.email ?? ""
            }
            if let data = try vault.data(account: Self.sessionKey) {
                sessionToken = String(data: data, encoding: .utf8)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func startInterval() {
        intervalTask?.cancel()
        intervalTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.syncInterval))
                guard !Task.isCancelled else { return }
                await self?.refresh(force: true)
            }
        }
    }
}

final class NotificationManager {
    static let shared = NotificationManager()
    private init() {}

    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func notify(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}

enum CurrencyFormatter {
    static func value(_ amount: Double, currency: String) -> String {
        amount.formatted(.currency(code: currency).precision(.fractionLength(2)))
    }

    static func signed(_ amount: Double, currency: String) -> String {
        "\(amount > 0 ? "+" : "")\(value(amount, currency: currency))"
    }
}
