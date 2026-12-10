import AppKit
import SwiftUI
import UniformTypeIdentifiers
import WebKit

@main
struct BlueSpherixApp: App {
    @StateObject private var dashboard = Dashboard()

    var body: some Scene {
        Window("BlueSpherix", id: "dashboard") {
            DashboardView(webView: dashboard.webView)
                .frame(minWidth: 620, minHeight: 480)
                .overlay {
                    if let error = dashboard.error {
                        ContentUnavailableView("BlueSpherix", systemImage: "exclamationmark.triangle",
                                               description: Text(error))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(.background)
                    }
                }
                .onAppear { dashboard.start() }
        }
        .defaultSize(width: 1440, height: 930)
        .commands {
            CommandGroup(after: .toolbar) {
                Button("Ricarica dashboard") { dashboard.webView.reload() }
                    .keyboardShortcut("r", modifiers: .command)
            }
        }
    }
}

private struct DashboardView: NSViewRepresentable {
    let webView: WKWebView

    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ view: WKWebView, context: Context) {}
}

@MainActor
private final class Dashboard: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    @Published private(set) var error: String?
    private let smokeTest = CommandLine.arguments.contains("--smoke-test")
    private var smokeStarted = false
    private var site: StaticSite?
    private let bridgeName = "blueSpherixDesktop"
    private lazy var myfxbook: DesktopMyfxbookStore = {
        let configuration = URLSessionConfiguration.ephemeral
        if smokeTest { configuration.protocolClasses = [MyfxbookSmokeProtocol.self] }
        return DesktopMyfxbookStore(api: MyfxbookAPI(configuration: configuration))
    }()
    private var selectedSnapshot: (id: String, url: URL)?
    private let maxSnapshotSize = 12 * 1024 * 1024

    private(set) lazy var webView: WKWebView = {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = smokeTest ? .nonPersistent() : .default()
        let controller = configuration.userContentController
        controller.addScriptMessageHandler(WeakMessageHandler(self), contentWorld: .page, name: bridgeName)
        controller.addUserScript(WKUserScript(source: Self.webBridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = self
        view.uiDelegate = self
        view.allowsBackForwardNavigationGestures = true
        view.underPageBackgroundColor = NSColor.windowBackgroundColor
        return view
    }()

    func start() {
        guard site == nil, error == nil else { return }
        guard let root = Bundle.main.resourceURL?.appendingPathComponent("Dashboard", isDirectory: true),
              FileManager.default.fileExists(atPath: root.appendingPathComponent("index.html").path) else {
            fail("La dashboard non è presente nella build.")
            return
        }
        do {
            let server = try StaticSite(root: root)
            site = server
            server.start { [weak self] in
                Task { @MainActor in self?.webView.load(URLRequest(url: StaticSite.url)) }
            } failed: { [weak self] error in
                Task { @MainActor in self?.fail("Impossibile avviare la dashboard locale. \(error.localizedDescription)") }
            }
        } catch {
            fail("Impossibile caricare la dashboard. \(error.localizedDescription)")
        }
    }

    func webView(_ view: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        let local = StaticSite.owns(url)
        if action.shouldPerformDownload && (local || url.scheme == "blob") {
            decisionHandler(.download)
        } else if local {
            let newWindow = action.targetFrame == nil
            decisionHandler(newWindow ? .cancel : .allow)
            if newWindow { view.load(action.request) }
        } else {
            decisionHandler(.cancel)
            if action.navigationType == .linkActivated, ["http", "https"].contains(url.scheme ?? "") {
                NSWorkspace.shared.open(url)
            }
        }
    }

    func webView(_ view: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        guard let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first else {
            completionHandler(nil)
            return
        }
        let filename = URL(fileURLWithPath: suggestedFilename).lastPathComponent
        let safeName = filename.isEmpty || filename.hasPrefix(".") ? "BlueSpherix-export" : filename
        let destination = folder.appendingPathComponent(safeName)
        if FileManager.default.fileExists(atPath: destination.path) {
            let stem = destination.deletingPathExtension().lastPathComponent
            let suffix = destination.pathExtension.isEmpty ? "" : ".\(destination.pathExtension)"
            completionHandler(folder.appendingPathComponent("\(stem)-\(UUID().uuidString.prefix(8))\(suffix)"))
        } else {
            completionHandler(destination)
        }
    }

    func webView(_ view: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        guard frame.isMainFrame, StaticSite.owns(frame.request.url) else { completionHandler(nil); return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.begin { response in completionHandler(response == .OK ? panel.urls : nil) }
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        guard message.frameInfo.isMainFrame, StaticSite.owns(message.frameInfo.request.url),
              let command = message.body as? [String: Any], let action = command["action"] as? String else {
            replyHandler(nil, "Richiesta non disponibile.")
            return
        }
        switch action {
        case "print":
            if let window = webView.window {
                let operation = webView.printOperation(with: NSPrintInfo.shared)
                operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
            }
            replyHandler(nil, nil)
        case "myfxbookStatus":
            replyFromMyfxbook(replyHandler) { try await self.myfxbook.status() }
        case "myfxbookSync":
            replyFromMyfxbook(replyHandler) { try await self.myfxbook.synchronize() }
        case "myfxbookSignOut":
            replyFromMyfxbook(replyHandler) { try await self.myfxbook.signOut() }
        case "myfxbookSignIn":
            guard let email = command["email"] as? String, let password = command["password"] as? String else {
                replyHandler(nil, BlueSpherixError.missingCredentials.localizedDescription)
                return
            }
            replyFromMyfxbook(replyHandler) {
                try await self.myfxbook.signIn(email: email, password: password)
            }
        case "selectSnapshot":
            let panel = NSOpenPanel()
            panel.title = "Segui file MT5"
            panel.allowedContentTypes = [.json]
            panel.begin { response in
                guard response == .OK, let url = panel.url else { replyHandler(NSNull(), nil); return }
                let id = UUID().uuidString
                self.selectedSnapshot = (id, url)
                replyHandler(["id": id, "name": url.lastPathComponent], nil)
            }
        case "readSnapshot":
            guard let selectedSnapshot, command["id"] as? String == selectedSnapshot.id else {
                replyHandler(nil, "Seleziona nuovamente il file MT5.")
                return
            }
            let revision = command["revision"] as? String
            let limit = maxSnapshotSize
            let url = selectedSnapshot.url
            Task.detached(priority: .utility) {
                do {
                    let result = try Self.readSnapshot(url, previousRevision: revision, limit: limit)
                    await MainActor.run { replyHandler(result, nil) }
                } catch {
                    let text = error.localizedDescription
                    await MainActor.run { replyHandler(nil, text) }
                }
            }
        default:
            replyHandler(nil, "Operazione non disponibile.")
        }
    }

    private func replyFromMyfxbook(_ replyHandler: @escaping (Any?, String?) -> Void,
                                   operation: @escaping () async throws -> String) {
        Task {
            do {
                let result = try await operation()
                await MainActor.run { replyHandler(result, nil) }
            } catch let error as BlueSpherixError {
                switch error {
                case .api:
                    replyHandler(nil, "Myfxbook non ha completato la richiesta. Riprova tra poco.")
                default:
                    replyHandler(nil, error.localizedDescription)
                }
            } catch {
                replyHandler(nil, "Connessione a Myfxbook non disponibile. Riprova tra poco.")
            }
        }
    }

    private nonisolated static func readSnapshot(_ url: URL, previousRevision: String?, limit: Int) throws -> [String: Any] {
        var file = url
        file.removeAllCachedResourceValues()
        let values = try file.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey])
        guard values.isRegularFile == true, let size = values.fileSize, size <= limit,
              let modified = values.contentModificationDate else { throw CocoaError(.fileReadUnknown) }
        let revision = "\(modified.timeIntervalSince1970):\(size)"
        if revision == previousRevision { return ["revision": revision] }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let data = try handle.read(upToCount: limit + 1), data.count <= limit,
              let content = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadCorruptFile) }
        return ["revision": revision, "modified": modified.timeIntervalSince1970 * 1000, "content": content]
    }

    func webView(_ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if (error as NSError).code != NSURLErrorCancelled { fail(error.localizedDescription) }
    }

    func webViewWebContentProcessDidTerminate(_ view: WKWebView) {
        if smokeTest { fail("Il processo WebKit si è chiuso.") }
        else { view.reload() }
    }

    func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
        guard smokeTest, !smokeStarted else { return }
        smokeStarted = true
        Task {
            do {
                _ = try await view.callAsyncJavaScript(Self.smokeScript, contentWorld: .page)
                print("BlueSpherix: accesso Myfxbook, WebKit, temi, navigazione e archivio locale verificati.")
                exit(EXIT_SUCCESS)
            } catch {
                fail(error.localizedDescription)
            }
        }
    }

    private func fail(_ description: String) {
        if smokeTest {
            fputs("BlueSpherix: \(description)\n", stderr)
            exit(EXIT_FAILURE)
        }
        error = description
    }

    private static let webBridge = """
    (() => {
      const send = message => window.webkit.messageHandlers.blueSpherixDesktop.postMessage(message);
      const decode = message => Promise.resolve(send(message)).then(value => {
        if (typeof value !== 'string') throw new Error('Risposta desktop non valida.');
        return JSON.parse(value);
      });
      window.print = () => { void send({ action: 'print' }); };
      window.blueSpherixDesktop = Object.freeze({
        myfxbook: Object.freeze({
          status: () => decode({ action: 'myfxbookStatus' }),
          signIn: (email, password) => decode({ action: 'myfxbookSignIn', email, password }),
          sync: () => decode({ action: 'myfxbookSync' }),
          signOut: () => decode({ action: 'myfxbookSignOut' })
        })
      });
      if (typeof window.showOpenFilePicker === 'function') return;
      window.showOpenFilePicker = async () => {
        if (!navigator.userActivation.isActive) throw new DOMException('Selezione non consentita.', 'NotAllowedError');
        const selected = await send({ action: 'selectSnapshot' });
        if (!selected) throw new DOMException('Selezione annullata.', 'AbortError');
        let file, revision;
        return [{ getFile: async () => {
          const snapshot = await send({ action: 'readSnapshot', id: selected.id, revision: revision ?? '' });
          if (snapshot.revision !== revision) {
            revision = snapshot.revision;
            file = new File([snapshot.content], selected.name, { type: 'application/json', lastModified: snapshot.modified });
          }
          return file;
        } }];
      };
    })();
    """

    private static let smokeScript = """
    const assert = (ok, message) => { if (!ok) throw new Error(message); };
    const wait = async (predicate, message) => {
      for (let attempts = 0; attempts < 100; attempts++) {
        if (predicate()) return;
        await new Promise(resolve => setTimeout(resolve, 100));
      }
      throw new Error(message);
    };
    assert(isSecureContext && typeof crypto.randomUUID === 'function', 'Secure context unavailable');
    assert(typeof blueSpherixDesktop?.myfxbook?.status === 'function', 'Myfxbook bridge unavailable');
    const myfxbook = await blueSpherixDesktop.myfxbook.status();
    assert(myfxbook.available && !myfxbook.signedIn && myfxbook.snapshots.length === 0, 'Expected a fresh signed-out session');
    await wait(() => document.querySelector('.myfxbook-login-form button:enabled'), 'Myfxbook form unavailable');
    const form = document.querySelector('.myfxbook-login-form');
    const email = document.getElementById('myfxbook-email');
    const password = document.getElementById('myfxbook-password');
    assert(email.type === 'email' && password.type === 'password', 'Missing login fields');
    email.value = 'smoke+mac@example.invalid';
    password.value = 'example-wrong';
    assert([...new FormData(form)].length === 0, 'Login fields must not be sent in a web form');
    form.requestSubmit();
    await wait(() => document.querySelector('.myfxbook-login-error')?.textContent.includes('rifiutato'), 'Rejected login error missing');
    assert(password.value === '' && !(await blueSpherixDesktop.myfxbook.status()).signedIn, 'Rejected login changed session state');
    password.value = 'example+&?';
    form.requestSubmit();
    await wait(() => !document.querySelector('.myfxbook-login-form'), 'Valid login did not open the dashboard');
    const connected = await blueSpherixDesktop.myfxbook.status();
    assert(connected.signedIn && connected.snapshots[0]?.account === 'Conto Myfxbook 1', 'Myfxbook account missing');
    assert(!JSON.stringify(connected).includes(email.value) && !JSON.stringify(connected).includes('smoke-session'), 'Credentials leaked in bridge response');
    assert(typeof showOpenFilePicker === 'function', 'MT5 file picker unavailable');
    assert(!!document.createElement('canvas').getContext('webgl2'), 'WebGL 2 unavailable');
    const ledger = await (await fetch('./api/v1/demo/accounts.json')).json();
    assert(ledger.simulatedOpeningBalance > 0 && ledger.accounts.length === 1, 'Invalid demo export');
    const toggle = document.querySelector('.theme-toggle');
    await wait(() => !!toggle && /^Attiva/.test(toggle.getAttribute('aria-label')), 'Theme control missing');
    const theme = document.documentElement.dataset.theme;
    await wait(() => { if (document.documentElement.dataset.theme !== theme) return true; toggle.click(); return false; }, 'React hydration failed');
    assert(localStorage.getItem('bluespherix-theme') !== theme, 'Theme preference not persisted');
    const stored = indexedDB.open('bluespherix-mt5', 1);
    await new Promise((resolve, reject) => { stored.onsuccess = resolve; stored.onerror = reject; });
    stored.result.close();
    location.hash = 'portfolio';
    await wait(() => document.querySelector('.portfolio-view .account-card')?.textContent.includes('Conto Myfxbook 1'), 'Myfxbook portfolio unavailable');
    location.hash = 'mt5';
    await wait(() => document.getElementById('myfxbook-connect'), 'Myfxbook settings unavailable');
    document.getElementById('myfxbook-connect').parentElement.querySelector('button').click();
    await wait(() => document.querySelector('.myfxbook-login-form'), 'Sign-out did not show the login page');
    assert(!(await blueSpherixDesktop.myfxbook.status()).signedIn, 'Sign-out retained the session');
    return true;
    """
}

// This protocol is installed only by --smoke-test and never connects to Myfxbook.
private final class MyfxbookSmokeProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, url.host == "www.myfxbook.com",
              let query = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let body: String
        if url.lastPathComponent == "login.json" {
            let email = query.queryItems?.first(where: { $0.name == "email" })?.value
            let password = query.queryItems?.first(where: { $0.name == "password" })?.value
            let encodedPlus = query.percentEncodedQuery?.contains("%2B") == true
            body = email == "smoke+mac@example.invalid" && password == "example+&?" && encodedPlus
                ? #"{"error":false,"session":"smoke-session"}"#
                : #"{"error":true,"message":"Invalid credentials"}"#
        } else if query.queryItems?.first(where: { $0.name == "session" })?.value != "smoke-session" {
            body = #"{"error":true,"message":"Invalid session"}"#
        } else if url.lastPathComponent == "get-my-accounts.json" {
            body = #"{"error":false,"accounts":[{"id":42,"currency":"USD","balance":1200,"equity":1200}]}"#
        } else {
            body = #"{"error":false}"#
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@MainActor
private final class WeakMessageHandler: NSObject, WKScriptMessageHandlerWithReply {
    private weak var dashboard: Dashboard?

    init(_ dashboard: Dashboard) { self.dashboard = dashboard }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        guard let dashboard else { replyHandler(nil, "Finestra non disponibile."); return }
        dashboard.userContentController(controller, didReceive: message, replyHandler: replyHandler)
    }
}
