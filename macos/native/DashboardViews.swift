import Charts
import SwiftUI

struct OverviewView: View {
    @ObservedObject var store: DashboardStore
    private let columns = [GridItem(.adaptive(minimum: 205), spacing: 16)]

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SectionTitle(eyebrow: "BlueSpherix / Myfxbook", title: "La tua giornata.",
                         subtitle: "Tutti i conti, un’unica lettura operativa.")
            if store.snapshot.accounts.isEmpty {
                EmptyDataView(title: "Nessun conto disponibile",
                              message: "Verifica che il tuo account Myfxbook contenga almeno un sistema autorizzato.")
            } else {
                LazyVGrid(columns: columns, spacing: 16) {
                    MetricCard(title: "Balance", value: privateMoney(balance), detail: "\(accounts.count) conti collegati",
                               icon: "banknote", tint: BlueSpherixPalette.aqua)
                    MetricCard(title: "Equity", value: privateMoney(equity), detail: equityDetail,
                               icon: "waveform.path.ecg", signedValue: equity - balance, tint: BlueSpherixPalette.violet)
                    MetricCard(title: "Profitto", value: privateSignedMoney(profit), detail: "Risultato Myfxbook",
                               icon: "chart.line.uptrend.xyaxis", signedValue: profit, tint: BlueSpherixPalette.aqua)
                    MetricCard(title: "Drawdown", value: DisplayValue.percent(drawdown), detail: "Massimo dichiarato",
                               icon: "arrow.down.right", signedValue: -drawdown, tint: BlueSpherixPalette.red)
                }
                EquityChartCard(accounts: accounts, privacy: store.privacyEnabled)
                HStack(alignment: .top, spacing: 16) {
                    RecentTradesCard(store: store)
                    AccountPulseCard(store: store)
                }
            }
        }
    }

    private var accounts: [AccountData] { store.visibleAccounts }
    private var balance: Double { accounts.reduce(0) { $0 + $1.account.balance } }
    private var equity: Double { accounts.reduce(0) { $0 + $1.account.equity } }
    private var profit: Double { accounts.reduce(0) { $0 + $1.account.profit } }
    private var drawdown: Double { accounts.map(\.account.drawdown).max() ?? 0 }
    private var equityDetail: String { "Floating \(privateSignedMoney(equity - balance))" }
    private func privateMoney(_ value: Double) -> String { store.privacyEnabled ? "••••••" : DisplayValue.money(value, accounts: accounts) }
    private func privateSignedMoney(_ value: Double) -> String { store.privacyEnabled ? "••••••" : DisplayValue.signedMoney(value, accounts: accounts) }
}

private struct EquityChartCard: View {
    let accounts: [AccountData]
    let privacy: Bool
    private var points: [EquityPoint] { AnalyticsEngine.equitySeries(accounts) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Equity totale").font(.title3.weight(.semibold))
                    Text("Cronologia disponibile tramite Myfxbook").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if let last = points.last {
                    Text(privacy ? "••••••" : DisplayValue.money(last.equity, accounts: accounts))
                        .font(.title2.weight(.semibold))
                }
            }
            if points.count > 1 {
                Chart(points) { point in
                    AreaMark(x: .value("Data", point.date), yStart: .value("Base", chartFloor),
                             yEnd: .value("Equity", point.equity))
                        .foregroundStyle(LinearGradient(colors: [BlueSpherixPalette.aqua.opacity(0.25), .clear],
                                                        startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("Data", point.date), y: .value("Equity", point.equity))
                        .foregroundStyle(BlueSpherixPalette.aqua)
                        .lineStyle(StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                    LineMark(x: .value("Data", point.date), y: .value("Balance", point.balance))
                        .foregroundStyle(.secondary.opacity(0.68))
                        .lineStyle(StrokeStyle(lineWidth: 1.3, dash: [4, 4]))
                }
                .chartYAxis(privacy ? .hidden : .automatic)
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 6)) }
                .frame(height: 285)
            } else {
                ContentUnavailableView("Cronologia non disponibile", systemImage: "chart.xyaxis.line",
                                       description: Text("Myfxbook non ha restituito abbastanza punti giornalieri."))
                    .frame(height: 250)
            }
        }
        .padding(24)
        .glassSurface(radius: 38, tint: BlueSpherixPalette.aqua)
    }

    private var chartFloor: Double {
        guard let minimum = points.map(\.equity).min() else { return 0 }
        return minimum * 0.985
    }
}

private struct RecentTradesCard: View {
    @ObservedObject var store: DashboardStore

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Text("Ultime operazioni").font(.title3.weight(.semibold))
                Spacer()
                Button("Vedi tutte") { store.selectedSection = .trades }.buttonStyle(.link)
            }
            if store.visibleClosedTrades.isEmpty {
                Text("Nessuna operazione chiusa restituita dall’API.").foregroundStyle(.secondary).padding(.vertical, 30)
            } else {
                ForEach(store.visibleClosedTrades.prefix(5)) { trade in
                    TradeCompactRow(trade: trade, accounts: store.visibleAccounts, privacy: store.privacyEnabled)
                    if trade.id != store.visibleClosedTrades.prefix(5).last?.id { Divider().opacity(0.2) }
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .glassSurface(radius: 34)
    }
}

private struct AccountPulseCard: View {
    @ObservedObject var store: DashboardStore

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Text("Conti").font(.title3.weight(.semibold))
                Spacer()
                Text("\(store.visibleAccounts.count)").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(store.visibleAccounts.prefix(5), id: \.account.id) { item in
                Button {
                    store.selectAccount(item.account.id)
                    store.selectedSection = .accounts
                } label: {
                    HStack(spacing: 11) {
                        Circle().fill(item.account.isDemo ? BlueSpherixPalette.violet : BlueSpherixPalette.aqua)
                            .frame(width: 8, height: 8)
                        VStack(alignment: .leading, spacing: 2) {
                            PrivacyText(value: item.account.name, hidden: store.privacyEnabled)
                                .font(.callout.weight(.medium))
                            Text(item.account.serverName).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Text(store.privacyEnabled ? "••••" : DisplayValue.percent(item.account.gain, signed: true))
                            .foregroundStyle(item.account.gain >= 0 ? BlueSpherixPalette.aqua : BlueSpherixPalette.red)
                    }
                    .padding(.vertical, 5)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(22)
        .frame(width: 340, alignment: .topLeading)
        .glassSurface(radius: 34)
    }
}

struct AccountsView: View {
    @ObservedObject var store: DashboardStore
    private let columns = [GridItem(.adaptive(minimum: 330), spacing: 18)]

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SectionTitle(eyebrow: "Portfolio", title: "Conti.", subtitle: "Ogni sistema Myfxbook, senza perdere il quadro generale.")
            LazyVGrid(columns: columns, spacing: 18) {
                ForEach(store.snapshot.accounts, id: \.account.id) { data in
                    AccountCard(data: data, selected: store.selectedAccountID == data.account.id,
                                privacy: store.privacyEnabled) {
                        store.selectAccount(data.account.id)
                    }
                }
            }
        }
    }
}

private struct AccountCard: View {
    @Environment(\.colorScheme) private var scheme
    let data: AccountData
    let selected: Bool
    let privacy: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        PrivacyText(value: data.account.name, hidden: privacy).font(.title3.weight(.semibold))
                        Text("\(data.account.isDemo ? "Demo" : "Reale") • \(data.account.serverName)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? BlueSpherixPalette.aqua : .secondary)
                }
                HStack(spacing: 22) {
                    AccountValue(label: "Balance", value: privacy ? "••••" : CurrencyFormatter.value(data.account.balance, currency: data.account.currency))
                    AccountValue(label: "Equity", value: privacy ? "••••" : CurrencyFormatter.value(data.account.equity, currency: data.account.currency))
                }
                HStack {
                    Label(DisplayValue.percent(data.account.gain, signed: true), systemImage: "chart.line.uptrend.xyaxis")
                        .foregroundStyle(BlueSpherixPalette.signed(data.account.gain, scheme: scheme))
                    Spacer()
                    Text("DD \(DisplayValue.percent(data.account.drawdown))").foregroundStyle(.secondary)
                }
                .font(.callout.weight(.medium))
                Divider().opacity(0.18)
                HStack {
                    Text("Aggiornato (data.account.lastUpdate)").font(.caption2).foregroundStyle(.secondary)
                    Spacer()
                    Text("\(data.closedTrades.count) trade memorizzati").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding(22)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassSurface(radius: 36, interactive: true, tint: selected ? BlueSpherixPalette.aqua : nil)
    }
}

private struct AccountValue: View {
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.headline).lineLimit(1).minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct AnalyticsView: View {
    @ObservedObject var store: DashboardStore
    private let columns = [GridItem(.adaptive(minimum: 190), spacing: 15)]

    var body: some View {
        let metrics = store.metrics
        VStack(alignment: .leading, spacing: 24) {
            SectionTitle(eyebrow: "Performance", title: "Analisi.", subtitle: "Qualità del vantaggio, distribuzione e coerenza operativa.")
            LazyVGrid(columns: columns, spacing: 15) {
                MetricCard(title: "Win rate", value: DisplayValue.percent(metrics.winRate), detail: "\(metrics.wins) vinte • \(metrics.losses) perse", icon: "scope")
                MetricCard(title: "Profit factor", value: metrics.profitFactor.isInfinite ? "∞" : metrics.profitFactor.formatted(.number.precision(.fractionLength(2))), detail: "Profitto lordo / perdita", icon: "divide", tint: BlueSpherixPalette.violet)
                MetricCard(title: "Expectancy", value: privateMoney(metrics.expectancy), detail: "Media netta per trade", icon: "target", signedValue: metrics.expectancy)
                MetricCard(title: "Volume", value: metrics.lots.formatted(.number.precision(.fractionLength(2))), detail: "Lotti osservati", icon: "chart.bar.xaxis", tint: BlueSpherixPalette.amber)
            }
            HStack(alignment: .top, spacing: 16) {
                SymbolPerformanceCard(store: store)
                DistributionCard(store: store)
            }
        }
    }

    private func privateMoney(_ value: Double) -> String {
        store.privacyEnabled ? "••••" : DisplayValue.signedMoney(value, accounts: store.visibleAccounts)
    }
}

private struct SymbolPerformanceCard: View {
    @ObservedObject var store: DashboardStore
    private var rows: [SymbolPerformance] { AnalyticsEngine.symbolPerformance(store.visibleClosedTrades) }
    private var maximum: Double { max(1, rows.map { abs($0.net) }.max() ?? 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Risultato per strumento").font(.title3.weight(.semibold))
            if rows.isEmpty { Text("Nessun dato").foregroundStyle(.secondary).frame(height: 180) }
            ForEach(rows.prefix(8)) { row in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(row.symbol).font(.callout.weight(.semibold))
                        Text("\(row.trades) trade • \(row.winRate.formatted(.number.precision(.fractionLength(0))))% win")
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Text(store.privacyEnabled ? "••••" : DisplayValue.signedMoney(row.net, accounts: store.visibleAccounts))
                            .font(.callout.weight(.medium))
                            .foregroundStyle(row.net >= 0 ? BlueSpherixPalette.aqua : BlueSpherixPalette.red)
                    }
                    GeometryReader { proxy in
                        Capsule().fill(.primary.opacity(0.05))
                            .overlay(alignment: .leading) {
                                Capsule().fill(row.net >= 0 ? BlueSpherixPalette.aqua : BlueSpherixPalette.red)
                                    .frame(width: max(4, proxy.size.width * abs(row.net) / maximum))
                            }
                    }.frame(height: 6)
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .glassSurface(radius: 34)
    }
}

private struct DistributionCard: View {
    @ObservedObject var store: DashboardStore
    private var metrics: PerformanceMetrics { store.metrics }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Distribuzione").font(.title3.weight(.semibold))
            RingProgress(value: metrics.winRate / 100, label: "Win rate", detail: DisplayValue.percent(metrics.winRate))
            Divider().opacity(0.2)
            StatisticRow(label: "Miglior trade", value: money(metrics.bestTrade), tone: metrics.bestTrade)
            StatisticRow(label: "Peggior trade", value: money(metrics.worstTrade), tone: metrics.worstTrade)
            StatisticRow(label: "Vincita media", value: money(metrics.averageWin), tone: metrics.averageWin)
            StatisticRow(label: "Perdita media", value: money(metrics.averageLoss), tone: metrics.averageLoss)
        }
        .padding(22)
        .frame(width: 340, alignment: .topLeading)
        .glassSurface(radius: 34)
    }

    private func money(_ value: Double) -> String {
        store.privacyEnabled ? "••••" : DisplayValue.signedMoney(value, accounts: store.visibleAccounts)
    }
}

private struct RingProgress: View {
    let value: Double
    let label: String
    let detail: String
    var body: some View {
        HStack(spacing: 18) {
            ZStack {
                Circle().stroke(.primary.opacity(0.07), lineWidth: 10)
                Circle().trim(from: 0, to: min(1, max(0, value))).stroke(BlueSpherixPalette.aqua,
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(-90))
            }.frame(width: 72, height: 72)
            VStack(alignment: .leading, spacing: 3) {
                Text(label).foregroundStyle(.secondary)
                Text(detail).font(.title2.weight(.semibold))
            }
        }
    }
}

private struct StatisticRow: View {
    @Environment(\.colorScheme) private var scheme
    let label: String
    let value: String
    var tone: Double? = nil
    var body: some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).fontWeight(.semibold)
                .foregroundStyle(tone.map { BlueSpherixPalette.signed($0, scheme: scheme) } ?? .primary)
        }.font(.callout)
    }
}

struct TradesView: View {
    @ObservedObject var store: DashboardStore
    @State private var mode = 0
    @State private var search = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SectionTitle(eyebrow: "Execution", title: "Operazioni.", subtitle: "Posizioni aperte e storico Myfxbook, senza dati ricostruiti.")
            HStack {
                Picker("Tipo", selection: $mode) {
                    Text("Chiuse (\(store.visibleClosedTrades.count))").tag(0)
                    Text("Aperte (\(store.visibleOpenTrades.count))").tag(1)
                }.pickerStyle(.segmented).frame(width: 300)
                Spacer()
                TextField("Cerca simbolo o direzione", text: $search)
                    .textFieldStyle(.roundedBorder).frame(width: 260)
            }
            if mode == 0 { closedTable } else { openTable }
            Text(mode == 0 ? "Nota: l’endpoint ufficiale Myfxbook restituisce le ultime 50 transazioni. BlueSpherix conserva localmente quelle già sincronizzate." : "Orari esposti nel fuso del broker, come restituiti da Myfxbook.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var filteredClosed: [ClosedTrade] {
        guard !search.isEmpty else { return store.visibleClosedTrades }
        return store.visibleClosedTrades.filter { $0.symbol.localizedCaseInsensitiveContains(search) || $0.action.localizedCaseInsensitiveContains(search) }
    }
    private var filteredOpen: [OpenTrade] {
        guard !search.isEmpty else { return store.visibleOpenTrades }
        return store.visibleOpenTrades.filter { $0.symbol.localizedCaseInsensitiveContains(search) || $0.action.localizedCaseInsensitiveContains(search) }
    }

    private var closedTable: some View {
        VStack(spacing: 0) {
            TradeHeader(labels: ["Strumento", "Direzione", "Apertura", "Chiusura", "Volume", "Pips", "Netto"])
            ForEach(filteredClosed) { trade in
                ClosedTradeRow(trade: trade, accounts: store.visibleAccounts, privacy: store.privacyEnabled)
                Divider().opacity(0.16)
            }
            if filteredClosed.isEmpty { EmptyDataView(title: "Nessuna operazione", message: "Non ci sono trade chiusi per questo filtro.").padding(30) }
        }
        .glassSurface(radius: 34)
    }

    private var openTable: some View {
        VStack(spacing: 0) {
            TradeHeader(labels: ["Strumento", "Direzione", "Apertura", "Prezzo", "Volume", "Pips", "P/L"])
            ForEach(filteredOpen) { trade in
                OpenTradeRow(trade: trade, accounts: store.visibleAccounts, privacy: store.privacyEnabled)
                Divider().opacity(0.16)
            }
            if filteredOpen.isEmpty { EmptyDataView(title: "Nessuna posizione aperta", message: "Myfxbook non segnala trade attivi.").padding(30) }
        }
        .glassSurface(radius: 34)
    }
}

private struct TradeHeader: View {
    let labels: [String]
    var body: some View {
        HStack(spacing: 12) {
            ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                Text(label.uppercased()).font(.caption2.weight(.semibold)).tracking(1).foregroundStyle(.secondary)
                    .frame(maxWidth: index == 2 || index == 3 ? 1.35 * 120 : 120, alignment: index > 4 ? .trailing : .leading)
            }
        }.padding(.horizontal, 20).padding(.vertical, 16)
    }
}

private struct ClosedTradeRow: View {
    @Environment(\.colorScheme) private var scheme
    let trade: ClosedTrade
    let accounts: [AccountData]
    let privacy: Bool
    var body: some View {
        HStack(spacing: 12) {
            Text(trade.symbol).fontWeight(.semibold).frame(maxWidth: 120, alignment: .leading)
            Text(trade.action).frame(maxWidth: 120, alignment: .leading)
            Text(trade.openTime).frame(maxWidth: 162, alignment: .leading)
            Text(trade.closeTime).frame(maxWidth: 162, alignment: .leading)
            Text("\(trade.size.formatted(.number.precision(.fractionLength(2)))) \(trade.sizeType)").frame(maxWidth: 120, alignment: .trailing)
            Text(trade.pips.formatted(.number.precision(.fractionLength(1)))).frame(maxWidth: 120, alignment: .trailing)
            Text(privacy ? "••••" : DisplayValue.signedMoney(trade.net, accounts: accounts))
                .foregroundStyle(BlueSpherixPalette.signed(trade.net, scheme: scheme)).fontWeight(.semibold)
                .frame(maxWidth: 120, alignment: .trailing)
        }
        .font(.callout).padding(.horizontal, 20).padding(.vertical, 14)
    }
}

private struct OpenTradeRow: View {
    @Environment(\.colorScheme) private var scheme
    let trade: OpenTrade
    let accounts: [AccountData]
    let privacy: Bool
    var body: some View {
        HStack(spacing: 12) {
            Text(trade.symbol).fontWeight(.semibold).frame(maxWidth: 120, alignment: .leading)
            Text(trade.action).frame(maxWidth: 120, alignment: .leading)
            Text(trade.openTime).frame(maxWidth: 162, alignment: .leading)
            Text(trade.openPrice.formatted(.number.precision(.fractionLength(5)))).frame(maxWidth: 162, alignment: .leading)
            Text("\(trade.size.formatted(.number.precision(.fractionLength(2)))) \(trade.sizeType)").frame(maxWidth: 120, alignment: .trailing)
            Text(trade.pips.formatted(.number.precision(.fractionLength(1)))).frame(maxWidth: 120, alignment: .trailing)
            Text(privacy ? "••••" : DisplayValue.signedMoney(trade.profit + trade.swap, accounts: accounts))
                .foregroundStyle(BlueSpherixPalette.signed(trade.profit + trade.swap, scheme: scheme)).fontWeight(.semibold)
                .frame(maxWidth: 120, alignment: .trailing)
        }
        .font(.callout).padding(.horizontal, 20).padding(.vertical, 14)
    }
}

private struct TradeCompactRow: View {
    @Environment(\.colorScheme) private var scheme
    let trade: ClosedTrade
    let accounts: [AccountData]
    let privacy: Bool
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(trade.symbol).font(.callout.weight(.semibold))
                Text("\(trade.action) • \(trade.closeTime)").font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Text(privacy ? "••••" : DisplayValue.signedMoney(trade.net, accounts: accounts))
                .font(.callout.weight(.semibold)).foregroundStyle(BlueSpherixPalette.signed(trade.net, scheme: scheme))
        }.padding(.vertical, 3)
    }
}

struct PortfolioView: View {
    @ObservedObject var store: DashboardStore

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SectionTitle(eyebrow: "Multi-account", title: "Portafoglio.", subtitle: "Confronta rendimento, rischio e capitale fra tutti i sistemi.")
            if store.snapshot.accounts.isEmpty {
                EmptyDataView(title: "Nessun conto", message: "Collega almeno un sistema Myfxbook.")
            } else {
                AccountComparisonChart(accounts: store.snapshot.accounts, privacy: store.privacyEnabled)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 16)], spacing: 16) {
                    ForEach(store.snapshot.accounts, id: \.account.id) { data in
                        VStack(alignment: .leading, spacing: 13) {
                            PrivacyText(value: data.account.name, hidden: store.privacyEnabled).font(.headline)
                            StatisticRow(label: "Rendimento", value: DisplayValue.percent(data.account.gain, signed: true), tone: data.account.gain)
                            StatisticRow(label: "Drawdown", value: DisplayValue.percent(data.account.drawdown), tone: -data.account.drawdown)
                            StatisticRow(label: "Profit factor", value: data.account.profitFactor.formatted(.number.precision(.fractionLength(2))))
                            StatisticRow(label: "Pips", value: data.account.pips.formatted(.number.precision(.fractionLength(1))), tone: data.account.pips)
                        }.padding(20).glassSurface(radius: 30, interactive: true)
                    }
                }
            }
        }
    }
}

private struct AccountComparisonChart: View {
    let accounts: [AccountData]
    let privacy: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Rendimento e drawdown").font(.title3.weight(.semibold))
            Chart(accounts, id: \.account.id) { data in
                BarMark(x: .value("Conto", privacy ? "Conto" : data.account.name), y: .value("Rendimento", data.account.gain))
                    .foregroundStyle(BlueSpherixPalette.aqua.gradient)
                    .position(by: .value("Metrica", "Rendimento"))
                BarMark(x: .value("Conto", privacy ? "Conto" : data.account.name), y: .value("Drawdown", -data.account.drawdown))
                    .foregroundStyle(BlueSpherixPalette.red.gradient)
                    .position(by: .value("Metrica", "Drawdown"))
            }
            .chartYAxis { AxisMarks() }
            .frame(height: 300)
        }
        .padding(22).glassSurface(radius: 36)
    }
}

struct RiskView: View {
    @ObservedObject var store: DashboardStore
    private let columns = [GridItem(.adaptive(minimum: 210), spacing: 16)]

    var body: some View {
        let points = AnalyticsEngine.equitySeries(store.visibleAccounts)
        let computedDrawdown = AnalyticsEngine.calculatedDrawdown(points)
        let declaredDrawdown = store.visibleAccounts.map(\.account.drawdown).max() ?? 0
        let floating = store.visibleOpenTrades.reduce(0) { $0 + $1.profit + $1.swap }
        VStack(alignment: .leading, spacing: 24) {
            SectionTitle(eyebrow: "Protection", title: "Rischio.", subtitle: "Esposizione corrente, drawdown e concentrazione del portafoglio.")
            LazyVGrid(columns: columns, spacing: 16) {
                MetricCard(title: "Drawdown Myfxbook", value: DisplayValue.percent(declaredDrawdown), detail: "Valore del conto", icon: "arrow.down.to.line", signedValue: -declaredDrawdown, tint: BlueSpherixPalette.red)
                MetricCard(title: "Drawdown ricostruito", value: DisplayValue.percent(computedDrawdown), detail: "Dai punti giornalieri", icon: "waveform.path", signedValue: -computedDrawdown, tint: BlueSpherixPalette.amber)
                MetricCard(title: "Floating P/L", value: store.privacyEnabled ? "••••" : DisplayValue.signedMoney(floating, accounts: store.visibleAccounts), detail: "Posizioni aperte", icon: "water.waves", signedValue: floating)
                MetricCard(title: "Posizioni aperte", value: "\(store.visibleOpenTrades.count)", detail: "Su \(Set(store.visibleOpenTrades.map(\.symbol)).count) strumenti", icon: "bolt.horizontal.circle", tint: BlueSpherixPalette.violet)
            }
            HStack(alignment: .top, spacing: 16) {
                ExposureCard(store: store)
                RiskReadoutCard(store: store, drawdown: max(declaredDrawdown, computedDrawdown), floating: floating)
            }
        }
    }
}

private struct ExposureCard: View {
    @ObservedObject var store: DashboardStore
    private var rows: [(String, Double)] { AnalyticsEngine.riskConcentration(store.visibleOpenTrades) }
    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            Text("Concentrazione aperta").font(.title3.weight(.semibold))
            if rows.isEmpty { Text("Nessuna esposizione aperta.").foregroundStyle(.secondary).frame(height: 150) }
            ForEach(rows.prefix(10), id: \.0) { row in
                HStack {
                    Text(row.0).fontWeight(.medium)
                    GeometryReader { proxy in
                        Capsule().fill(.primary.opacity(0.06)).overlay(alignment: .leading) {
                            Capsule().fill(BlueSpherixPalette.violet.opacity(0.75)).frame(width: proxy.size.width * row.1 / 100)
                        }
                    }.frame(height: 7)
                    Text(DisplayValue.percent(row.1)).font(.caption).foregroundStyle(.secondary).frame(width: 58, alignment: .trailing)
                }
            }
        }.padding(22).frame(maxWidth: .infinity, alignment: .topLeading).glassSurface(radius: 34)
    }
}

private struct RiskReadoutCard: View {
    @ObservedObject var store: DashboardStore
    let drawdown: Double
    let floating: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Lettura operativa").font(.title3.weight(.semibold))
            RiskSignal(title: drawdown < 5 ? "Drawdown contenuto" : drawdown < 15 ? "Drawdown da monitorare" : "Drawdown elevato",
                       detail: "Il massimo osservato è \(DisplayValue.percent(drawdown)).",
                       color: drawdown < 5 ? BlueSpherixPalette.aqua : drawdown < 15 ? BlueSpherixPalette.amber : BlueSpherixPalette.red)
            RiskSignal(title: store.visibleOpenTrades.count <= 3 ? "Carico aperto leggero" : "Carico aperto distribuito",
                       detail: "\(store.visibleOpenTrades.count) posizioni attive.", color: BlueSpherixPalette.violet)
            RiskSignal(title: floating >= 0 ? "Floating positivo" : "Floating negativo",
                       detail: store.privacyEnabled ? "Valore protetto dalla privacy." : DisplayValue.signedMoney(floating, accounts: store.visibleAccounts),
                       color: floating >= 0 ? BlueSpherixPalette.aqua : BlueSpherixPalette.red)
            Text("Le indicazioni descrivono i dati e non costituiscono consulenza finanziaria.")
                .font(.caption2).foregroundStyle(.secondary)
        }.padding(22).frame(width: 370, alignment: .topLeading).glassSurface(radius: 34)
    }
}

private struct RiskSignal: View {
    let title: String
    let detail: String
    let color: Color
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle().fill(color).frame(width: 9, height: 9).padding(.top, 5)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.callout.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct TradingCalendarView: View {
    @ObservedObject var store: DashboardStore
    @State private var month = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date())) ?? Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SectionTitle(eyebrow: "Consistency", title: "Calendario.", subtitle: "Il risultato giornaliero delle operazioni chiuse.")
            HStack {
                Button { month = Calendar.current.date(byAdding: .month, value: -1, to: month) ?? month } label: { Image(systemName: "chevron.left") }
                Text(month.formatted(.dateTime.month(.wide).year())).font(.title3.weight(.semibold)).frame(minWidth: 190)
                Button { month = Calendar.current.date(byAdding: .month, value: 1, to: month) ?? month } label: { Image(systemName: "chevron.right") }
                Spacer()
                Text("Orari nel fuso del broker").font(.caption).foregroundStyle(.secondary)
            }.buttonStyle(.borderless)
            CalendarGrid(month: month, days: AnalyticsEngine.dayPerformance(store.visibleClosedTrades),
                         accounts: store.visibleAccounts, privacy: store.privacyEnabled)
        }
    }
}

private struct CalendarGrid: View {
    let month: Date
    let days: [DayPerformance]
    let accounts: [AccountData]
    let privacy: Bool
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 7)
    private let weekdaySymbols = Calendar.current.veryShortStandaloneWeekdaySymbols

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(weekdaySymbols, id: \.self) { Text($0.uppercased()).font(.caption2.weight(.semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity) }
            ForEach(Array(cells.enumerated()), id: \.offset) { _, date in
                if let date { DayCell(date: date, result: result(for: date), accounts: accounts, privacy: privacy) }
                else { Color.clear.frame(height: 104) }
            }
        }
        .padding(18).glassSurface(radius: 38)
    }

    private var cells: [Date?] {
        let calendar = Calendar.current
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let first = calendar.component(.weekday, from: interval.start)
        let prefix = Array<Date?>(repeating: nil, count: max(0, first - calendar.firstWeekday + 7) % 7)
        return prefix + range.compactMap { day in calendar.date(byAdding: .day, value: day - 1, to: interval.start) }.map(Optional.some)
    }

    private func result(for date: Date) -> DayPerformance? {
        days.first { Calendar.current.isDate($0.date, inSameDayAs: date) }
    }
}

private struct DayCell: View {
    @Environment(\.colorScheme) private var scheme
    let date: Date
    let result: DayPerformance?
    let accounts: [AccountData]
    let privacy: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(date.formatted(.dateTime.day())).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Spacer()
            if let result {
                Text(privacy ? "••••" : DisplayValue.signedMoney(result.net, accounts: accounts))
                    .font(.callout.weight(.semibold)).foregroundStyle(BlueSpherixPalette.signed(result.net, scheme: scheme))
                Text("\(result.trades) trade").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(12).frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
        .background(result.map { ($0.net >= 0 ? BlueSpherixPalette.aqua : BlueSpherixPalette.red).opacity(0.08) } ?? .clear,
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(.primary.opacity(0.06)))
    }
}

struct ReportsView: View {
    @ObservedObject var store: DashboardStore
    @State private var exportStatus: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SectionTitle(eyebrow: "Export", title: "Report.", subtitle: "Esporta un’istantanea leggibile o i dati tabellari filtrati.")
            HStack(spacing: 18) {
                ExportCard(icon: "doc.richtext", title: "Report PDF", detail: "Riepilogo, performance, rischio e conti con la grafica BlueSpherix.", button: "Esporta PDF") {
                    exportStatus = ReportExporter.exportPDF(snapshot: store.snapshot, accountID: store.selectedAccountID,
                                                            privacy: store.privacyEnabled)
                }
                ExportCard(icon: "tablecells", title: "Operazioni CSV", detail: "Storico chiuso disponibile, pronto per fogli di calcolo e analisi.", button: "Esporta CSV") {
                    exportStatus = ReportExporter.exportCSV(snapshot: store.snapshot, accountID: store.selectedAccountID,
                                                            privacy: store.privacyEnabled)
                }
            }
            if let exportStatus { Label(exportStatus, systemImage: "checkmark.circle.fill").foregroundStyle(BlueSpherixPalette.aqua) }
            VStack(alignment: .leading, spacing: 12) {
                Text("Contenuto del report").font(.title3.weight(.semibold))
                Label("Conti selezionati e stato della sincronizzazione", systemImage: "checkmark")
                Label("Balance, equity, rendimento e drawdown", systemImage: "checkmark")
                Label("Statistiche delle operazioni chiuse disponibili", systemImage: "checkmark")
                Label(store.privacyEnabled ? "Identificativi nascosti dalla modalità privacy" : "Identificativi inclusi perché la privacy è disattivata", systemImage: store.privacyEnabled ? "eye.slash" : "eye")
            }.padding(22).glassSurface(radius: 32)
        }
    }
}

private struct ExportCard: View {
    let icon: String
    let title: String
    let detail: String
    let button: String
    let action: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: icon).font(.system(size: 30)).foregroundStyle(BlueSpherixPalette.aqua)
            Text(title).font(.title2.weight(.semibold))
            Text(detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button(button, action: action).buttonStyle(.borderedProminent).tint(BlueSpherixPalette.lightAqua)
        }.padding(24).frame(maxWidth: .infinity, minHeight: 250, alignment: .leading).glassSurface(radius: 38, interactive: true)
    }
}

struct SettingsView: View {
    @ObservedObject var store: DashboardStore

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SectionTitle(eyebrow: "BlueSpherix", title: "Impostazioni.", subtitle: "Connessione, privacy e comportamento dell’app nativa.")
            SettingsGroup(title: "Sincronizzazione") {
                SettingRow(icon: "arrow.triangle.2.circlepath", title: "Aggiornamento automatico", detail: "Ogni 15 minuti, soltanto mentre l’app è aperta") {
                    StatusBadge(state: store.syncState)
                }
                Divider().opacity(0.18)
                SettingRow(icon: "clock", title: "Ultima sincronizzazione", detail: store.snapshot.syncedAt == .distantPast ? "Mai" : store.snapshot.syncedAt.formatted(date: .abbreviated, time: .standard)) {
                    Button("Aggiorna ora") { Task { await store.refresh(force: true) } }
                }
                Divider().opacity(0.18)
                SettingRow(icon: "server.rack", title: "Fonte", detail: "API ufficiale Myfxbook • nessun dato Notion o manuale") { EmptyView() }
            }
            SettingsGroup(title: "Aspetto e privacy") {
                SettingRow(icon: "circle.lefthalf.filled", title: "Tema", detail: "Grafica BlueSpherix nativa") {
                    Picker("Tema", selection: Binding(get: { store.appearance }, set: store.setAppearance)) {
                        ForEach(AppearanceMode.allCases) { Text($0.title).tag($0) }
                    }.labelsHidden().frame(width: 130)
                }
                Divider().opacity(0.18)
                SettingRow(icon: "eye.slash", title: "Modalità privacy", detail: "Nasconde nomi, identificativi e importi") {
                    Toggle("", isOn: Binding(get: { store.privacyEnabled }, set: store.setPrivacy)).labelsHidden()
                }
            }
            SettingsGroup(title: "Account") {
                SettingRow(icon: "person.crop.circle", title: store.privacyEnabled ? "••••••" : store.email, detail: "Credenziali protette nel Portachiavi macOS") {
                    Button("Disconnetti", role: .destructive) { Task { await store.signOut() } }
                }
                Divider().opacity(0.18)
                Text("Myfxbook limita l’endpoint dello storico alle ultime 50 transazioni. BlueSpherix conserva in modo cifrato le operazioni già viste, ma non inventa eventi mancanti.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct SettingsGroup<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title.uppercased()).font(.caption.weight(.semibold)).tracking(1.7).foregroundStyle(.secondary)
            content
        }.padding(22).glassSurface(radius: 34)
    }
}

private struct SettingRow<Trailing: View>: View {
    let icon: String
    let title: String
    let detail: String
    let trailing: Trailing

    init(icon: String, title: String, detail: String, @ViewBuilder trailing: () -> Trailing) {
        self.icon = icon
        self.title = title
        self.detail = detail
        self.trailing = trailing()
    }
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon).foregroundStyle(BlueSpherixPalette.aqua).frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.callout.weight(.medium))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            trailing
        }
    }
}

private struct EmptyDataView: View {
    let title: String
    let message: String
    var body: some View {
        ContentUnavailableView(title, systemImage: "waveform.path.ecg", description: Text(message))
            .frame(maxWidth: .infinity, minHeight: 260)
            .glassSurface(radius: 38)
    }
}
