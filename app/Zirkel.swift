import Cocoa
import WebKit

// Zirkel: eigenes Fenster um das eingebettete GeoGebra. Startet den lokalen Dienst (server.js) und zeigt dessen Seite.
final class AppDelegate: NSObject, NSApplicationDelegate, WKUIDelegate, WKNavigationDelegate, WKDownloadDelegate, WKScriptMessageHandler {
    var window: NSWindow!
    var web: WKWebView!
    var server: Process?
    var puffer = ""

    func applicationDidFinishLaunching(_ note: Notification) {
        baueMenue()
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1400, height: 900),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Zirkel"
        window.center()
        window.setFrameAutosaveName("ZirkelFenster")
        let cfg = WKWebViewConfiguration()
        cfg.preferences.javaScriptCanOpenWindowsAutomatically = true
        cfg.userContentController.add(self, name: "zirkel")
        web = WKWebView(frame: .zero, configuration: cfg)
        web.uiDelegate = self
        web.navigationDelegate = self
        window.contentView = web
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        starteDienst()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ note: Notification) { server?.terminate() }

    // Die Seite bittet beim Prüfungsmodus um Vollbild ("voll") und danach wieder um das normale Fenster ("fenster").
    func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let was = message.body as? String else { return }
        let voll = window.styleMask.contains(.fullScreen)
        if (was == "voll" && !voll) || (was == "fenster" && voll) { window.toggleFullScreen(nil) }
    }
    @objc func pruefung(_ sender: Any?) { web.evaluateJavaScript("pruefungUmschalten()", completionHandler: nil) }

    func meldung(_ text: String) {
        let html = "<meta charset='utf-8'><body style='font:16px -apple-system;padding:40px;color:#b3261e'>\(text)</body>"
        web.loadHTMLString(html, baseURL: nil)
    }

    func starteDienst() {
        let node = ["/usr/local/bin/node", "/opt/homebrew/bin/node", "/usr/bin/node"].first { FileManager.default.isExecutableFile(atPath: $0) }
        guard let node = node, let res = Bundle.main.resourcePath else {
            meldung("Node.js wurde nicht gefunden. Zirkel braucht Node.js, um die KI anzusprechen."); return
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: node)
        p.arguments = [res + "/server.js"]
        let aus = Pipe()
        p.standardOutput = aus
        p.standardError = FileHandle.nullDevice
        aus.fileHandleForReading.readabilityHandler = { [weak self] h in
            guard let s = String(data: h.availableData, encoding: .utf8), !s.isEmpty else { return }
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.puffer += s
                if let r = self.puffer.range(of: #"PORT (\d+)"#, options: .regularExpression) {
                    let port = self.puffer[r].dropFirst(5)
                    aus.fileHandleForReading.readabilityHandler = nil
                    if let url = URL(string: "http://127.0.0.1:\(port)/") { self.web.load(URLRequest(url: url)) }
                }
            }
        }
        do { try p.run(); server = p } catch { meldung("Der lokale Dienst konnte nicht gestartet werden.") }
    }

    func baueMenue() {
        let haupt = NSMenu()
        let appItem = NSMenuItem(); haupt.addItem(appItem)
        let app = NSMenu()
        app.addItem(withTitle: "Zirkel ausblenden", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(.separator())
        app.addItem(withTitle: "Zirkel beenden", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = app
        let editItem = NSMenuItem(); haupt.addItem(editItem)
        let edit = NSMenu(title: "Bearbeiten")
        edit.addItem(withTitle: "Ausschneiden", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Kopieren", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Einsetzen", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Alles auswählen", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        let vorItem = NSMenuItem(); haupt.addItem(vorItem)
        let vor = NSMenu(title: "Vorführung")
        let pm = vor.addItem(withTitle: "Prüfungsmodus starten / beenden", action: #selector(pruefung(_:)), keyEquivalent: "p")
        pm.keyEquivalentModifierMask = [.command, .shift]
        pm.target = self
        vorItem.submenu = vor
        let winItem = NSMenuItem(); haupt.addItem(winItem)
        let win = NSMenu(title: "Fenster")
        win.addItem(withTitle: "Im Dock ablegen", action: #selector(NSWindow.miniaturize(_:)), keyEquivalent: "m")
        win.addItem(withTitle: "Schließen", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        winItem.submenu = win
        NSApp.mainMenu = haupt
    }

    // Links in neuen Fenstern (Hilfe, geogebra.org) im normalen Browser öffnen.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url, url.scheme == "https" || url.scheme == "http" { NSWorkspace.shared.open(url) }
        return nil
    }
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let a = NSAlert(); a.messageText = message; a.runModal(); completionHandler()
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let a = NSAlert(); a.messageText = message; a.addButton(withTitle: "OK"); a.addButton(withTitle: "Abbrechen")
        completionHandler(a.runModal() == .alertFirstButtonReturn)
    }
    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        let a = NSAlert(); a.messageText = prompt; a.addButton(withTitle: "OK"); a.addButton(withTitle: "Abbrechen")
        let f = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24)); f.stringValue = defaultText ?? ""; a.accessoryView = f
        completionHandler(a.runModal() == .alertFirstButtonReturn ? f.stringValue : nil)
    }
    // Datei öffnen (GeoGebra: Öffnen).
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let p = NSOpenPanel(); p.allowsMultipleSelection = parameters.allowsMultipleSelection; p.canChooseDirectories = false
        completionHandler(p.runModal() == .OK ? p.urls : nil)
    }
    // Speichern und Exportieren: Downloads über einen Sichern-Dialog.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.shouldPerformDownload ? .download : .allow)
    }
    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(response.canShowMIMEType ? .allow : .download)
    }
    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { download.delegate = self }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { download.delegate = self }
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let p = NSSavePanel(); p.nameFieldStringValue = suggestedFilename
        if p.runModal() == .OK, let url = p.url {
            try? FileManager.default.removeItem(at: url)
            completionHandler(url)
        } else { completionHandler(nil) }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
