// mMOUSE — démarrage : instance unique, mode service (`--service`, sans fenêtre), fenêtre, réduction en icône.
import AppKit
import Carbon.HIToolbox
import SwiftUI

final class MainWindow: NSWindow {
    var offscreen = false
    /// Interface agrandie : SwiftUI dessine à la densité voulue, sinon il étire l'image dessinée à 100 % (flou).
    override var backingScaleFactor: CGFloat { super.backingScaleFactor * WindowChrome.scale }
    override func miniaturize(_ sender: Any?) {
        if MainActor.assumeIsolated({ Model.shared.config.app.minimizeToTray }) { orderOut(sender) } else { super.miniaturize(sender) }
    }
    override func constrainFrameRect(_ r: NSRect, to screen: NSScreen?) -> NSRect { offscreen ? r : super.constrainFrameRect(r, to: screen) }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static var shared: AppDelegate?
    static let isService = CommandLine.arguments.contains("--service")
    static let forceWindow = CommandLine.arguments.contains("--window")
    static let isQuiet = CommandLine.arguments.contains("--quiet")     // essais : fenêtre derrière le travail, sans focus
    static let showNote = Notification.Name("fr.stephan.mmouse.show")
    static var isDev: Bool { (Bundle.main.bundleIdentifier ?? "").hasSuffix(".dev") }
    var window: MainWindow?
    private var signalSource: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ n: Notification) {
        Self.shared = self
        let me = Bundle.main.bundleIdentifier ?? ""
        if NSRunningApplication.runningApplications(withBundleIdentifier: me).contains(where: { $0.processIdentifier != getpid() && !$0.isTerminated }) {
            if !Self.isService { DistributedNotificationCenter.default().postNotificationName(Self.showNote, object: me, userInfo: nil, deliverImmediately: true); Thread.sleep(forTimeInterval: 0.3) }
            exit(0)
        }
        DistributedNotificationCenter.default().addObserver(forName: Self.showNote, object: me, queue: .main) { _ in MainActor.assumeIsolated { self.showMain() } }
        let model = Model.shared
        L.force(Config.load().app.language)
        Fonts.apply(Config.load().app.legibleFont)
        Socle.brand(Brand.name, color: Brand.pink)
        model.start()
        model.applyTheme()
        NSApp.mainMenu = mainMenu()
        Presence.shared.apply()
        HotKey.register()
        watchInput()
        // Arrêt par launchd ou à la fermeture de session : on rend d'abord la souris à macOS.
        signal(SIGTERM, SIG_IGN)
        signalSource = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        signalSource?.setEventHandler { NSApp.terminate(nil) }
        signalSource?.resume()
        UpdateEngine.shared.configure(repo: "mMOUSE", lang: { L.code }, brandName: Brand.name)
        UpdateEngine.shared.autoInstall = { MainActor.assumeIsolated { Model.shared.config.app.autoUpdate } }
        if !Self.isDev && !Self.isQuiet { UpdateEngine.shared.start() }
        if !Self.isService || Self.forceWindow || !model.config.app.setupDone { showMain() }
    }

    /// « Raccourci clavier » : écouté dans la fenêtre de l'appli seulement.
    private func watchInput() {
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { e in
            MainActor.assumeIsolated {
                let m = Model.shared
                // Taille de l'interface : ⌥ ou ⌘ avec + − 0. Pendant la saisie d'un texte, ⌥ garde son usage.
                if !m.recording, let step = Zoom.step(of: e), !(e.modifierFlags.contains(.option) && NSApp.keyWindow?.firstResponder is NSTextView) {
                    m.zoom(step)
                    return nil
                }
                guard m.recording else { return e }
                let receive = m.onRecord
                m.stopRecording()
                if e.keyCode == UInt16(kVK_Escape) { return nil }
                var flags = CGEventFlags(), text = ""
                for (mod, flag, symbol) in [(NSEvent.ModifierFlags.control, CGEventFlags.maskControl, "⌃ "), (.option, .maskAlternate, "⌥ "), (.shift, .maskShift, "⇧ "), (.command, .maskCommand, "⌘ ")] where e.modifierFlags.contains(mod) {
                    flags.insert(flag); text += symbol
                }
                let special: [UInt16: String] = [36: "↩", 48: "⇥", 49: "␣", 51: "⌫", 123: "←", 124: "→", 125: "↓", 126: "↑", 116: "⇞", 121: "⇟", 115: "↖", 119: "↘", 117: "⌦"]
                text += special[e.keyCode] ?? e.charactersIgnoringModifiers?.uppercased() ?? "?"
                if (123...126).contains(Int(e.keyCode)) { flags.formUnion([.maskSecondaryFn, .maskNumericPad]) }
                receive?(ButtonAction(kind: .keystroke, keyCode: Int(e.keyCode), flags: flags.rawValue, label: text))
                return nil
            }
        }
    }

    func makeWindow() -> MainWindow {
        let size = NSSize(width: 1200, height: 760)
        Model.shared.shownZoom = Zoom.fitting(Model.shared.config.app.zoom, in: Zoom.screenArea)
        let zoom = CGFloat(Model.shared.shownZoom)
        WindowChrome.scale = zoom
        let shown = NSSize(width: size.width * zoom, height: size.height * zoom)
        let w = MainWindow(contentRect: NSRect(origin: .zero, size: shown), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        w.title = Brand.name
        WindowChrome.apply(w)
        w.backgroundColor = NSColor(Socle.C.bg)
        w.isReleasedWhenClosed = false
        let host = NSHostingController(rootView: ZoomedRoot())
        host.sizingOptions = []
        w.contentViewController = host
        w.setContentSize(shown)
        w.contentMinSize = shown
        w.delegate = self
        return w
    }

    func showMain() {
        if window == nil { window = makeWindow(); window?.socleCenter() }
        Model.shared.refresh()
        if Self.isQuiet { window?.orderBack(nil) } else { NSApp.activate(ignoringOtherApps: true); window?.makeKeyAndOrderFront(nil) }
        DispatchQueue.main.async { self.placeButtons() }
    }
    func hideToTray() { window?.orderOut(nil) }

    /// Nouvelle taille d'interface : la fenêtre grandit ou rétrécit avec son contenu, coin haut gauche fixe.
    func applyZoom() {
        About.reset()
        guard let w = window, let view = w.contentView else { return }
        Model.shared.shownZoom = Zoom.fitting(Model.shared.config.app.zoom, in: w.screen?.visibleFrame.size ?? Zoom.screenArea)
        let zoom = CGFloat(Model.shared.shownZoom), ratio = zoom / WindowChrome.scale
        let smallest = NSSize(width: Zoom.base.width * zoom, height: Zoom.base.height * zoom)
        var size = NSSize(width: max(smallest.width, view.frame.width * ratio), height: max(smallest.height, view.frame.height * ratio))
        let area = w.screen?.visibleFrame
        if let area { size.width = min(size.width, max(smallest.width, area.width)); size.height = min(size.height, max(smallest.height, area.height)) }
        // Au pixel entier : une fraction de pixel suffit à brouiller le rendu.
        size = NSSize(width: size.width.rounded(), height: size.height.rounded())
        var corner = NSPoint(x: w.frame.minX, y: w.frame.maxY)
        WindowChrome.scale = zoom
        w.contentMinSize = smallest
        w.setContentSize(size)
        if let area {
            corner.x = max(area.minX, min(corner.x, area.maxX - size.width))
            corner.y = min(area.maxY, max(corner.y, area.minY + size.height))
        }
        w.setFrameTopLeftPoint(corner)
        placeButtons()
    }

    private func placeButtons() { if let w = window { WindowChrome.placeButtons(w) } }
    func windowDidResize(_ n: Notification) { placeButtons() }
    func windowDidBecomeKey(_ n: Notification) { placeButtons() }
    func windowDidResignKey(_ n: Notification) { placeButtons(); Model.shared.stopRecording(); Model.shared.setDetecting(false) }
    func windowDidExitFullScreen(_ n: Notification) { placeButtons() }
    func windowDidChangeOcclusionState(_ n: Notification) { Model.shared.windowShown = window?.occlusionState.contains(.visible) == true }
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if Model.shared.config.app.closeToTray { sender.orderOut(nil) } else { NSApp.terminate(nil) }
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows f: Bool) -> Bool { showMain(); return false }
    func applicationWillTerminate(_ n: Notification) { Model.shared.shutdown() }

    func mainMenu() -> NSMenu {
        let main = NSMenu()
        func submenu(_ title: String) -> NSMenu { let i = NSMenuItem(); main.addItem(i); let m = NSMenu(title: title); i.submenu = m; return m }
        func add(_ m: NSMenu, _ title: String, _ action: Selector, _ key: String, _ target: AnyObject? = nil) {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: key); i.target = target; m.addItem(i)
        }
        let app = submenu(Brand.name)
        add(app, L.t("menu.about"), #selector(showAbout), "", self)
        add(app, L.t("menu.settings"), #selector(showSettings), ",", self)
        add(app, L.t("upd.check"), #selector(checkUpdates), "", self)
        app.addItem(.separator())
        add(app, L.t("menu.hide"), #selector(NSApplication.hide(_:)), "h")
        add(app, L.t("menu.quit"), #selector(NSApplication.terminate(_:)), "q")
        let edit = submenu(L.t("menu.edit"))
        add(edit, L.t("menu.cut"), #selector(NSText.cut(_:)), "x"); add(edit, L.t("menu.copy"), #selector(NSText.copy(_:)), "c")
        add(edit, L.t("menu.paste"), #selector(NSText.paste(_:)), "v"); add(edit, L.t("menu.selectAll"), #selector(NSText.selectAll(_:)), "a")
        let view = submenu(L.t("menu.view"))
        for (key, title, action) in [("+", "menu.zoomIn", #selector(zoomIn)), ("-", "menu.zoomOut", #selector(zoomOut)), ("0", "menu.zoomReset", #selector(zoomReset))] {
            add(view, L.t(title), action, key, self)
            view.items.last?.keyEquivalentModifierMask = .option
        }
        let win = submenu(L.t("menu.window"))
        add(win, L.t("menu.minimize"), #selector(NSWindow.performMiniaturize(_:)), "m")
        add(win, L.t("menu.close"), #selector(NSWindow.performClose(_:)), "w")
        return main
    }
    @objc func zoomIn() { Model.shared.zoom(1) }
    @objc func zoomOut() { Model.shared.zoom(-1) }
    @objc func zoomReset() { Model.shared.zoom(0) }
    @objc func showAbout() { About.show() }
    @objc func showSettings() { Model.shared.showSettings = true; showMain() }
    @objc func checkUpdates() { UpdateEngine.shared.checkNow() }
}
