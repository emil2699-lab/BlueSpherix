import AppKit
import Darwin
import SwiftUI

@main
struct BlueSpherixNativeApp: App {
    @StateObject private var store = DashboardStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        if CommandLine.arguments.contains("--smoke-test") {
            NativeDiagnostics.run()
            Darwin.exit(EXIT_SUCCESS)
        }
    }

    var body: some Scene {
        Window("BlueSpherix", id: "dashboard") {
            RootView(store: store)
                .frame(minWidth: 1020, minHeight: 700)
                .preferredColorScheme(store.preferredColorScheme)
                .task { await store.start() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { Task { await store.becameActive() } }
                }
        }
        .defaultSize(width: 1480, height: 940)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(after: .toolbar) {
                Button("Aggiorna dati") { Task { await store.refresh(force: true) } }
                    .keyboardShortcut("r", modifiers: .command)
                    .disabled(!store.isSignedIn)
                Button(store.privacyEnabled ? "Disattiva privacy" : "Attiva privacy") {
                    store.setPrivacy(!store.privacyEnabled)
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])
                .disabled(!store.isSignedIn)
            }
        }
    }
}
