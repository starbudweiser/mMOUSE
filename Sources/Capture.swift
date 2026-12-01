// mMOUSE — essais : `--capture <écran> <dark|sand> <fichier.png>` dessine une fenêtre hors écran, sans focus ni effet système.
import AppKit
import SwiftUI

@MainActor
enum Capture {
    static func run(screen: String, theme: String, path: String) -> Int32 {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        let m = Model.shared
        m.preview = true
        var c = Config()
        c.app.setupDone = !screen.hasPrefix("wizard")
        c.app.theme = theme == "sand" ? .sand : .dark
        // Réglages d'exemple, ceux de la maquette.
        c.general.scroll.vertical.mode = .lines; c.general.scroll.vertical.reverse = true
        c.general.scroll.shift = .horizontal; c.general.scroll.command = .zoom
        c.general.pointer = PointerSettings(custom: true, disableAcceleration: true, speed: 1.4, sensitivity: 1600)
        c.general.buttons = ["2": ButtonAction(kind: .missionControl), "3": ButtonAction(kind: .back), "4": ButtonAction(kind: .forward)]
        m.config = c
        if let forced = ProcessInfo.processInfo.environment["MMOUSE_LANG"] { L.force(forced) }
        Socle.brand(Brand.name, color: Brand.pink)
        m.applyTheme()
        m.start()
        m.trusted = screen != "wizard"
        m.serviceInstalled = true
        m.log = [(Signal.button(3), "act.back"), (Signal.button(2), "act.missionControl")].map { LogLine(source: signalName($0.0), result: L.t($0.1)) }
        // `MMOUSE_DEMO=1` : souris fictives, pour les captures publiées.
        if ProcessInfo.processInfo.environment["MMOUSE_DEMO"] != nil {
            m.mice = [Mouse(name: "Wireless Mouse", connected: true, battery: 80, vendorID: 0x1234, productID: 0x0001, transport: "Bluetooth Low Energy"),
                      Mouse(name: "Ergonomic Mouse"), Mouse(name: "Travel Mouse")]
            m.selection = "Wireless Mouse"
            m.logi = LogiBlocker.State()
            // Une souris « apprise » : ses boutons latéraux envoient des touches.
            let back = Signal.key(124, .maskControl), forward = Signal.key(123, .maskControl), full = Signal.key(3, [.maskControl, .maskCommand])
            m.config.devices = ["1234:0001": [.button(2), back, forward, full, Signal(kind: .pan, code: 1)]]
            m.config.general.buttons = ["2": ButtonAction(kind: .missionControl), back.actionKey("1234:0001"): ButtonAction(kind: .back),
                                        forward.actionKey("1234:0001"): ButtonAction(kind: .forward)]
        }
        switch screen {
        case "buttons": m.tab = .buttons
        case "scroll": m.tab = .scroll
        case "pointer": m.tab = .pointer
        case "gestures": m.tab = .gestures
        case "settings": m.showSettings = true
        case "dialog": m.prompt = .block
        default: break
        }
        let window: NSWindow
        if screen == "about" { window = About.makeWindow() }
        else {
            let w = AppDelegate().makeWindow(); w.offscreen = true; w.delegate = nil; window = w
        }
        window.setFrameOrigin(NSPoint(x: -6000, y: 100))
        window.orderFrontRegardless()
        if screen != "about" { WindowChrome.placeButtons(window) }
        RunLoop.current.run(until: Date().addingTimeInterval(1.2))
        if screen != "about" { WindowChrome.placeButtons(window) }
        guard let frame = window.contentView?.superview, let rep = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { return 1 }
        frame.cacheDisplay(in: frame.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return 1 }
        do { try png.write(to: URL(fileURLWithPath: path)) } catch { return 1 }
        print("capture : \(path) \(Int(window.frame.width))×\(Int(window.frame.height))")
        return 0
    }
}
