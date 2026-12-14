// El Totymetro: app nativa de Mac que muestra index.html en una ventana propia.
// El puente "totymetro" deja a la página pedir datos a Open-Meteo, mostrar notificaciones y poner un globo en el Dock.
import Cocoa
import WebKit
import UserNotifications

final class Recursos: NSObject, WKURLSchemeHandler {
    let raiz: URL
    init(raiz: URL) { self.raiz = raiz.standardizedFileURL }

    func webView(_ webView: WKWebView, start tarea: WKURLSchemeTask) {
        guard let url = tarea.request.url else { return }
        var ruta = url.path
        if ruta.isEmpty || ruta == "/" { ruta = "/index.html" }
        let archivo = raiz.appendingPathComponent(String(ruta.dropFirst())).standardizedFileURL
        guard archivo.path.hasPrefix(raiz.path + "/"), let datos = try? Data(contentsOf: archivo) else {
            tarea.didFailWithError(NSError(domain: "totymetro", code: 404)); return
        }
        let tipos = ["html": "text/html", "json": "application/json", "png": "image/png"]
        let tipo = tipos[archivo.pathExtension] ?? "application/octet-stream"
        let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                   headerFields: ["Content-Type": tipo + "; charset=utf-8", "Cache-Control": "no-store"])!
        tarea.didReceive(resp); tarea.didReceive(datos); tarea.didFinish()
    }
    func webView(_ webView: WKWebView, stop tarea: WKURLSchemeTask) {}
}

final class Puente: NSObject, WKScriptMessageHandler {
    weak var web: WKWebView?
    var avisosNativos = false

    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        guard let d = m.body as? [String: Any], let tipo = d["type"] as? String else { return }
        switch tipo {
        case "fetch":
            // Solo estas fuentes gratuitas y públicas: pronósticos y ensemble de Open-Meteo, satélite y rayos de la NOAA,
            // partes de aeropuertos (aviationweather.gov) y avisos de la DMH.
            let permitidos: Set<String> = ["api.open-meteo.com", "ensemble-api.open-meteo.com", "cdn.star.nesdis.noaa.gov",
                                           "aviationweather.gov", "www.meteorologia.gov.py"]
            guard let id = (d["id"] as? NSNumber)?.intValue, let s = d["url"] as? String, let url = URL(string: s),
                  url.scheme == "https", let host = url.host, permitidos.contains(host) else { return }
            let base64 = (d["as"] as? String) == "base64"
            var pedido = URLRequest(url: url)
            pedido.timeoutInterval = 40
            pedido.setValue("ElTotymetro/1.0 (app personal de clima)", forHTTPHeaderField: "User-Agent")
            URLSession.shared.dataTask(with: pedido) { datos, resp, error in
                let codigo = (resp as? HTTPURLResponse)?.statusCode ?? 0
                let ok = error == nil && codigo == 200 && datos != nil
                let texto = ok ? (base64 ? datos!.base64EncodedString() : String(decoding: datos!, as: UTF8.self))
                               : (error?.localizedDescription ?? "HTTP \(codigo)")
                DispatchQueue.main.async { self.responder(id, ok, texto) }
            }.resume()
        case "notify":
            if let cuerpo = d["body"] as? String { avisar(String(cuerpo.prefix(300))) }
        case "badge":
            let t = d["text"] as? String ?? ""
            NSApp.dockTile.badgeLabel = t.isEmpty ? nil : t
        case "save":
            // Flyers en PNG: van a Descargas/El Totymetro y se muestran en el Finder.
            guard let id = (d["id"] as? NSNumber)?.intValue, let lista = d["files"] as? [[String: Any]] else { return }
            let fm = FileManager.default
            let carpeta = fm.urls(for: .downloadsDirectory, in: .userDomainMask)[0].appendingPathComponent("El Totymetro")
            var guardados: [URL] = []
            do {
                try fm.createDirectory(at: carpeta, withIntermediateDirectories: true)
                for f in lista.prefix(8) {
                    guard let nombre = f["name"] as? String, let b64 = f["b64"] as? String,
                          let datos = Data(base64Encoded: b64), datos.count < 15_000_000,
                          datos.starts(with: [0x89, 0x50, 0x4E, 0x47]) else { continue }
                    let limpio = String(nombre.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_" }.prefix(80))
                    guard !limpio.isEmpty else { continue }
                    let destino = carpeta.appendingPathComponent(limpio + ".png")
                    try datos.write(to: destino, options: .atomic)
                    guardados.append(destino)
                }
                if !guardados.isEmpty { NSWorkspace.shared.activateFileViewerSelecting(guardados) }
                responder(id, !guardados.isEmpty, guardados.isEmpty ? "no se guardó nada" : carpeta.path)
            } catch {
                responder(id, false, error.localizedDescription)
            }
        default: break
        }
    }

    func responder(_ id: Int, _ ok: Bool, _ texto: String) {
        guard let json = try? JSONSerialization.data(withJSONObject: [texto]) else { return }
        web?.evaluateJavaScript("window.__totyResp(\(id), \(ok), \(String(decoding: json, as: UTF8.self))[0])")
    }

    func avisar(_ cuerpo: String) {
        if avisosNativos {
            let c = UNMutableNotificationContent()
            c.title = "El Totymetro"; c.body = cuerpo; c.sound = .default
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
        } else {
            // Respaldo si macOS no deja notificar a la app: el texto va como argumento, nunca dentro del script.
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            p.arguments = ["-e", "on run argv", "-e", "display notification (item 1 of argv) with title \"El Totymetro\" sound name \"Glass\"", "-e", "end run", cuerpo]
            try? p.run()
        }
    }
}

final class App: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKUIDelegate, UNUserNotificationCenterDelegate {
    var ventana: NSWindow!
    var web: WKWebView!
    let puente = Puente()
    var actividad: NSObjectProtocol?

    func applicationDidFinishLaunching(_ n: Notification) {
        armarMenu()
        let raiz = Bundle.main.resourceURL!.appendingPathComponent("web")
        let conf = WKWebViewConfiguration()
        conf.setURLSchemeHandler(Recursos(raiz: raiz), forURLScheme: "totymetro")
        conf.userContentController.add(puente, name: "totymetro")
        conf.websiteDataStore = .default()

        web = WKWebView(frame: .zero, configuration: conf)
        web.navigationDelegate = self
        web.uiDelegate = self
        puente.web = web

        ventana = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1180, height: 860),
                           styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        ventana.title = "El Totymetro"
        ventana.minSize = NSSize(width: 420, height: 500)
        ventana.contentView = web
        ventana.center()
        ventana.setFrameAutosaveName("VentanaTotymetro")
        ventana.makeKeyAndOrderFront(nil)
        web.load(URLRequest(url: URL(string: "totymetro://app/index.html")!))

        // Que macOS no duerma la app mientras está abierta, así la revisión cada pocas horas sigue andando.
        actividad = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep], reason: "Revisar el pronóstico")

        let centro = UNUserNotificationCenter.current()
        centro.delegate = self
        centro.requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            DispatchQueue.main.async { self.puente.avisosNativos = ok }
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }

    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification,
                                withCompletionHandler h: @escaping (UNNotificationPresentationOptions) -> Void) {
        h([.banner, .sound])
    }

    // Los enlaces externos se abren en el navegador.
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = a.request.url, url.scheme == "http" || url.scheme == "https" {
            NSWorkspace.shared.open(url); decisionHandler(.cancel); return
        }
        decisionHandler(.allow)
    }
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
        if let url = a.request.url, url.scheme == "http" || url.scheme == "https" { NSWorkspace.shared.open(url) }
        return nil
    }

    @objc func recargar() { web.reload() }

    func armarMenu() {
        let barra = NSMenu()
        let app = NSMenuItem(); barra.addItem(app)
        let mApp = NSMenu()
        mApp.addItem(withTitle: "Acerca de El Totymetro", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        mApp.addItem(.separator())
        mApp.addItem(withTitle: "Ocultar El Totymetro", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        mApp.addItem(withTitle: "Salir de El Totymetro", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        app.submenu = mApp

        let edicion = NSMenuItem(); barra.addItem(edicion)
        let mEd = NSMenu(title: "Edición")
        mEd.addItem(withTitle: "Cortar", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        mEd.addItem(withTitle: "Copiar", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        mEd.addItem(withTitle: "Pegar", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        mEd.addItem(withTitle: "Seleccionar todo", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edicion.submenu = mEd

        let ver = NSMenuItem(); barra.addItem(ver)
        let mVer = NSMenu(title: "Ver")
        let r = mVer.addItem(withTitle: "Recargar", action: #selector(recargar), keyEquivalent: "r"); r.target = self
        ver.submenu = mVer

        let ventanaItem = NSMenuItem(); barra.addItem(ventanaItem)
        let mVen = NSMenu(title: "Ventana")
        mVen.addItem(withTitle: "Minimizar", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        mVen.addItem(withTitle: "Cerrar", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        ventanaItem.submenu = mVen
        NSApp.windowsMenu = mVen
        NSApp.mainMenu = barra
    }
}

let aplicacion = NSApplication.shared
let delegado = App()
aplicacion.delegate = delegado
aplicacion.setActivationPolicy(.regular)
aplicacion.run()
