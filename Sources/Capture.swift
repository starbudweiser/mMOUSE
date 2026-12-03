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
        c.app.legibleFont = ProcessInfo.processInfo.environment["MMOUSE_LEGIBLE"] != nil
        Fonts.apply(c.app.legibleFont)
        c.app.zoom = ProcessInfo.processInfo.environment["MMOUSE_ZOOM"].flatMap(Double.init) ?? 1
        m.config = c
        // `MMOUSE_SAVED=1` : réglages lus dans `MMOUSE_DATA` (une copie), pour vérifier l'écran avec ses propres souris.
        if ProcessInfo.processInfo.environment["MMOUSE_SAVED"] != nil { m.config = Config.load(); m.config.app.setupDone = true; m.config.app.theme = c.app.theme }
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
            let spots = [back: "bwd", forward: "fwd", full: "dpi", Signal(kind: .pan, code: 1): "wp"]
            m.config.layout = ["1234:0001": DeviceLayout(shape: "thumbrest", places: Dictionary(uniqueKeysWithValues: spots.map { ($0.key.id, Place(spot: $0.value, v: "side")) }))]
        }
        // `MMOUSE_MOUSE="nom annoncé"` : une seule souris de ce nom, pour voir le dessin que sa fiche choisit.
        if let name = ProcessInfo.processInfo.environment["MMOUSE_MOUSE"] {
            m.mice = [Mouse(name: name, connected: true)]; m.selection = name
            m.config.devices = [:]; m.config.layout = [:]
        }
        if let name = ProcessInfo.processInfo.environment["MMOUSE_SELECT"] { m.selection = m.mice.first { $0.name.contains(name) }?.name ?? m.selection }
        switch screen {
        case "buttons": m.tab = .buttons
        case "scroll": m.tab = .scroll
        case "pointer": m.tab = .pointer
        case "gestures": m.tab = .gestures
        case "logitech":
            m.mice = [Mouse(name: "Logitech LIFT", connected: true, battery: 80, vendorID: 0x046D, productID: 0xB031, transport: "Bluetooth Low Energy")]
            m.selection = "Logitech LIFT"
            m.logi = LogiBlocker.State()
            m.hardwareState["046D:B031"] = LogiMouseState(resolutions: stride(from: 400, through: 4000, by: 100).map { $0 }, dpi: 1600, hasWheel: true, canInvert: true, hiRes: true, controls: [0xFD, 0x53, 0x56], battery: 80)
            m.config.hardware["046D:B031"] = Hardware(controls: ["00FD": ButtonAction(kind: .nextDPI)])
            m.tab = .logitech
        case "app":
            m.config.apps = [AppProfile(app: "com.blackmagic-design.DaVinciResolve", name: "DaVinci Resolve", rules: Rules(vertical: ScrollAxis(mode: .lines, lines: 1), option: .zoom,
                                    buttons: ["3": ButtonAction(kind: .keystroke, label: "⌘ Z"), "4": ButtonAction(kind: .keystroke, label: "⇧ ⌘ Z")])),
                             AppProfile(app: "com.adobe.AfterEffects", name: "After Effects", rules: Rules(shift: .horizontal, command: .zoom, option: .precise)),
                             AppProfile(app: "com.apple.Safari", name: "Safari", rules: Rules(buttons: ["3": ButtonAction(kind: .back)]))]
            m.appSelection = m.config.apps[0].id
        case "smooth": m.config.general.scroll.vertical.mode = .smooth; m.tab = .scroll
        case "buttons2":
            m.config.general.buttons.merge(["2#long": ButtonAction(kind: .appExpose), "3#long": ButtonAction(kind: .spaceLeft), "4#double": ButtonAction(kind: .mute)]) { _, b in b }
            m.selected = .button(3); m.tab = .buttons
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
        // `MMOUSE_CLICKS="x,y;x,y>x2,y2"` : clics et glissements dans la fenêtre hors écran (repère de l'image), avant la capture.
        for gesture in (ProcessInfo.processInfo.environment["MMOUSE_CLICKS"] ?? "").split(separator: ";") { send(gesture.split(separator: ">"), to: window) }
        guard let frame = window.contentView?.superview, let rep = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { return 1 }
        frame.cacheDisplay(in: frame.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return 1 }
        do { try png.write(to: URL(fileURLWithPath: path)) } catch { return 1 }
        print("capture : \(path) \(Int(window.frame.width))×\(Int(window.frame.height))")
        return 0
    }

    private static func send(_ points: [Substring], to window: NSWindow) {
        let p = points.compactMap { part -> NSPoint? in
            let v = part.split(separator: ",").compactMap { Double($0) }
            return v.count == 2 ? NSPoint(x: v[0], y: window.frame.height - v[1]) : nil
        }
        guard let first = p.first, let last = p.last else { return }
        func event(_ type: NSEvent.EventType, _ at: NSPoint) {
            if let e = NSEvent.mouseEvent(with: type, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                          windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1) { window.sendEvent(e) }
            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        }
        event(.leftMouseDown, first)
        if p.count > 1 { for step in 1...4 { let t = Double(step) / 4; event(.leftMouseDragged, NSPoint(x: first.x + (last.x - first.x) * t, y: first.y + (last.y - first.y) * t)) } }
        event(.leftMouseUp, last)
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
    }
}
