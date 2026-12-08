import SwiftUI

struct RootView: View {
    @ObservedObject var store: DashboardStore

    var body: some View {
        ZStack {
            BlueSpherixBackground()
            if store.isSignedIn {
                DashboardShell(store: store)
                    .transition(.opacity.combined(with: .scale(scale: 0.985)))
            } else {
                LoginView(store: store)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.32), value: store.isSignedIn)
        .alert("BlueSpherix", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }
}

private struct LoginView: View {
    @ObservedObject var store: DashboardStore
    @State private var email = ""
    @State private var password = ""
    @State private var hovering = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 26) {
                HStack(spacing: 12) {
                    Image(systemName: "circle.hexagongrid.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(BlueSpherixPalette.aqua)
                    Text("BlueSpherix")
                        .font(.title2.weight(.semibold))
                }
                Spacer()
                Text("Il tuo trading,\nfuori dal rumore.")
                    .font(.system(size: 52, weight: .semibold, design: .rounded))
                    .tracking(-2)
                Text("Un client macOS nativo per leggere, confrontare e comprendere tutti i tuoi conti Myfxbook.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 520, alignment: .leading)
                HStack(spacing: 24) {
                    Label("API ufficiale", systemImage: "checkmark.shield")
                    Label("Portachiavi", systemImage: "key")
                    Label("Cache cifrata", systemImage: "lock")
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(58)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Collega Myfxbook")
                        .font(.system(size: 29, weight: .semibold, design: .rounded))
                    Text("Accedi una volta. I dati si aggiorneranno automaticamente ogni 15 minuti mentre l’app è aperta.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Email").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    TextField("email@esempio.com", text: $email)
                        .textContentType(.username)
                        .textFieldStyle(.plain)
                        .padding(14)
                        .background(.black.opacity(0.055), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Password").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    SecureField("Password Myfxbook", text: $password)
                        .textContentType(.password)
                        .textFieldStyle(.plain)
                        .padding(14)
                        .background(.black.opacity(0.055), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        .onSubmit { connect() }
                }

                Button(action: connect) {
                    HStack {
                        if case .loading = store.syncState { ProgressView().controlSize(.small) }
                        Text("Accedi e sincronizza")
                        Spacer()
                        Image(systemName: "arrow.right")
                    }
                    .font(.headline)
                    .padding(.horizontal, 18)
                    .frame(height: 50)
                    .foregroundStyle(.white)
                    .background(BlueSpherixPalette.lightAqua, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(email.isEmpty || password.isEmpty || isLoading)
                .opacity(email.isEmpty || password.isEmpty ? 0.55 : 1)

                Text("Le credenziali vengono inviate esclusivamente a www.myfxbook.com tramite HTTPS e conservate nel Portachiavi del Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button("Apri la documentazione API ufficiale") {
                    openURL(URL(string: "https://www.myfxbook.com/api")!)
                }
                .buttonStyle(.link)
                .font(.caption)
            }
            .padding(38)
            .frame(width: 440)
            .glassSurface(radius: 42, interactive: false, tint: BlueSpherixPalette.aqua)
            .padding(.trailing, 58)
        }
        .padding(.vertical, 38)
    }

    private var isLoading: Bool {
        if case .loading = store.syncState { return true }
        return false
    }

    private func connect() {
        Task { await store.signIn(email: email, password: password) }
    }
}

private struct DashboardShell: View {
    @ObservedObject var store: DashboardStore

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(store: store)
                .frame(width: store.sidebarExpanded ? 230 : 74)
                .padding(.leading, 14)
                .padding(.vertical, 14)
            VStack(spacing: 0) {
                DashboardToolbar(store: store)
                    .padding(.horizontal, 26)
                    .padding(.top, 14)
                Divider().opacity(0.16).padding(.top, 12)
                ScrollView {
                    DashboardContent(store: store)
                        .padding(28)
                        .frame(maxWidth: 1480, alignment: .topLeading)
                }
                .scrollIndicators(.hidden)
            }
        }
    }
}

private struct Sidebar: View {
    @ObservedObject var store: DashboardStore
    @Namespace private var selection

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    store.setSidebarExpanded(!store.sidebarExpanded)
                } label: {
                    Image(systemName: store.sidebarExpanded ? "sidebar.left" : "circle.hexagongrid.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(BlueSpherixPalette.aqua)
                        .frame(width: 42, height: 42)
                }
                .buttonStyle(.plain)
                if store.sidebarExpanded {
                    Text("BlueSpherix")
                        .font(.headline)
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                    Spacer()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Divider().opacity(0.2)
            ForEach(DashboardSection.allCases) { section in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
                        store.selectedSection = section
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: section.systemImage)
                            .font(.system(size: 15, weight: .medium))
                            .frame(width: 34, height: 34)
                        if store.sidebarExpanded {
                            Text(section.title).font(.callout.weight(.medium))
                            Spacer()
                        }
                    }
                    .foregroundStyle(store.selectedSection == section ? .primary : .secondary)
                    .padding(.horizontal, 5)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .background {
                        if store.selectedSection == section {
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(BlueSpherixPalette.aqua.opacity(0.11))
                                .matchedGeometryEffect(id: "selection", in: selection)
                        }
                    }
                }
                .buttonStyle(.plain)
                .help(section.title)
            }
            Spacer()
            StatusBadge(state: store.syncState)
                .labelsHidden(!store.sidebarExpanded)
            Button(role: .destructive) { Task { await store.signOut() } } label: {
                HStack(spacing: 12) {
                    Image(systemName: "rectangle.portrait.and.arrow.right").frame(width: 34, height: 34)
                    if store.sidebarExpanded { Text("Disconnetti"); Spacer() }
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 5)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
        }
        .padding(11)
        .glassSurface(radius: store.sidebarExpanded ? 38 : 28, tint: BlueSpherixPalette.aqua)
        .animation(.spring(response: 0.44, dampingFraction: 0.84), value: store.sidebarExpanded)
    }
}

private extension View {
    @ViewBuilder func labelsHidden(_ hidden: Bool) -> some View {
        if hidden { self.opacity(0).frame(height: 28).clipped() }
        else { self }
    }
}

private struct DashboardToolbar: View {
    @ObservedObject var store: DashboardStore

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(store.selectedSection.title).font(.headline)
                Text("Dati Myfxbook • aggiornamento ogni 15 minuti")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            accountPicker
            StatusBadge(state: store.syncState)
            Button { Task { await store.refresh(force: true) } } label: {
                Image(systemName: "arrow.clockwise")
                    .rotationEffect(isLoading ? .degrees(360) : .zero)
                    .animation(isLoading ? .linear(duration: 0.9).repeatForever(autoreverses: false) : .default,
                               value: isLoading)
            }
            .buttonStyle(.borderless)
            .help("Aggiorna ora")
            Button { store.setPrivacy(!store.privacyEnabled) } label: {
                Image(systemName: store.privacyEnabled ? "eye.slash" : "eye")
            }
            .buttonStyle(.borderless)
            .help("Modalità privacy")
            Menu {
                ForEach(AppearanceMode.allCases) { mode in
                    Button {
                        store.setAppearance(mode)
                    } label: {
                        Label(mode.title, systemImage: store.appearance == mode ? "checkmark" : "circle")
                    }
                }
            } label: {
                Image(systemName: "circle.lefthalf.filled")
            }
            .menuStyle(.borderlessButton)
            .frame(width: 28)
        }
        .controlSize(.large)
    }

    private var accountPicker: some View {
        Menu {
            Button("Tutti i conti") { store.selectAccount(nil) }
            Divider()
            ForEach(store.snapshot.accounts, id: \.account.id) { data in
                Button(data.account.name) { store.selectAccount(data.account.id) }
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "wallet.bifold")
                Text(store.selectedAccount?.name ?? "Tutti i conti").lineLimit(1)
                Image(systemName: "chevron.down").font(.caption2)
            }
            .font(.callout.weight(.medium))
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(.thinMaterial, in: Capsule())
        }
        .menuStyle(.borderlessButton)
        .frame(maxWidth: 220)
    }

    private var isLoading: Bool {
        if case .loading = store.syncState { return true }
        return false
    }
}

private struct DashboardContent: View {
    @ObservedObject var store: DashboardStore

    @ViewBuilder var body: some View {
        switch store.selectedSection {
        case .overview: OverviewView(store: store)
        case .accounts: AccountsView(store: store)
        case .analytics: AnalyticsView(store: store)
        case .trades: TradesView(store: store)
        case .portfolio: PortfolioView(store: store)
        case .risk: RiskView(store: store)
        case .calendar: TradingCalendarView(store: store)
        case .reports: ReportsView(store: store)
        case .settings: SettingsView(store: store)
        }
    }
}
