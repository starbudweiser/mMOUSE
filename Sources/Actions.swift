// mMOUSE — exécution des actions : touches, bureaux, média, scripts. Les événements créés ici sont marqués pour ne pas être retraités.
import AppKit
import ApplicationServices

enum Actions {
    static let mark: Int64 = 0x6D4D4F55   // « mMOU »
    /// « Palier suivant » : la résolution est changée dans la souris par le module Logitech.
    nonisolated(unsafe) static var onNextDPI: (@Sendable () -> Void)?

    /// Essais : les événements sont remis ici au lieu d'être envoyés au Mac.
    nonisolated(unsafe) static var sink: (@Sendable (CGEvent) -> Void)?

    /// File des actions : touches, clics et scripts partent sans attendre le fil principal (occupé par l'interface), dans l'ordre.
    private static let queue = DispatchQueue(label: "mmouse.actions", qos: .userInteractive)
    static func enqueue(_ work: @escaping @Sendable () -> Void) { queue.async(execute: work) }
    /// Le Dock se commande depuis le fil principal ; tout le reste peut partir de la file.
    static func needsMainThread(_ kind: ActionKind) -> Bool {
        switch kind {
        case .missionControl, .appExpose, .showDesktop, .launchpad: return true
        default: return false
        }
    }
    static func runAsync(_ a: ButtonAction, at point: CGPoint) {
        if needsMainThread(a.kind) { DispatchQueue.main.async { run(a, at: point) } } else { enqueue { run(a, at: point) } }
    }

    static func post(_ e: CGEvent?) {
        guard let e else { return }
        e.setIntegerValueField(.eventSourceUserData, value: mark)
        if let sink { sink(e) } else { e.post(tap: .cghidEventTap) }
    }
    static func keyEvent(_ code: CGKeyCode, _ flags: CGEventFlags, down: Bool) {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
        e?.flags = flags; post(e)
    }
    static func key(_ code: CGKeyCode, _ flags: CGEventFlags) { for down in [true, false] { keyEvent(code, flags, down: down) } }

    static func media(_ type: Int32) {
        for down in [true, false] {
            let state = down ? 0xA : 0xB
            let data = Int((type << 16) | Int32(state << 8))
            let e = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                                       timestamp: 0, windowNumber: 0, context: nil, subtype: 8, data1: data, data2: -1)
            post(e?.cgEvent)
        }
    }
    private typealias DockSend = @convention(c) (CFString, Int32) -> Void
    private static let dockSend = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CoreDockSendNotification").map { unsafeBitCast($0, to: DockSend.self) }
    private static func dock(_ name: String) { dockSend?(name as CFString, 0) }
    /// Appui ou relâchement d'un bouton de souris (0 gauche, 1 droit, 2 et plus : les autres).
    static func button(_ n: Int, down: Bool, at point: CGPoint, flags: CGEventFlags = []) {
        let type: CGEventType = n == 0 ? (down ? .leftMouseDown : .leftMouseUp) : n == 1 ? (down ? .rightMouseDown : .rightMouseUp) : (down ? .otherMouseDown : .otherMouseUp)
        let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: n == 0 ? .left : n == 1 ? .right : .center)
        e?.setIntegerValueField(.mouseEventButtonNumber, value: Int64(n))
        if !flags.isEmpty { e?.flags = flags }
        post(e)
    }
    private static func click(_ n: Int, at point: CGPoint) { for down in [true, false] { button(n, down: down, at: point) } }

    private static let mouseButtons: [ActionKind: Int] = [.leftClick: 0, .rightClick: 1, .middleClick: 2]

    static func run(_ a: ButtonAction, at point: CGPoint) {
        let arrows: CGEventFlags = [.maskControl, .maskSecondaryFn, .maskNumericPad]
        switch a.kind {
        case .original, .none: break
        case .back: key(33, .maskCommand)                 // ⌘ [ (position physique)
        case .forward: key(30, .maskCommand)              // ⌘ ]
        case .missionControl: dock("com.apple.expose.awake")
        case .appExpose: dock("com.apple.expose.front.awake")
        case .showDesktop: dock("com.apple.showdesktop.awake")
        case .launchpad: dock("com.apple.launchpad.toggle")
        case .spaceLeft: key(123, arrows)
        case .spaceRight: key(124, arrows)
        case .playPause: media(16)
        case .nextTrack: media(17)
        case .previousTrack: media(18)
        case .volumeUp: media(0)
        case .volumeDown: media(1)
        case .mute: media(7)
        case .brightnessUp: media(2)
        case .brightnessDown: media(3)
        case .leftClick, .rightClick, .middleClick: click(mouseButtons[a.kind]!, at: point)
        case .keystroke: if let c = a.keyCode { key(CGKeyCode(c), CGEventFlags(rawValue: a.flags ?? 0)) }
        case .script: if let p = a.path { launch(script: p) }
        case .shortcut: if let name = a.path { start("/usr/bin/shortcuts", ["run", name]) }
        case .nextDPI: onNextDPI?()
        }
    }

    /// « Maintenu » : la touche ou le clic reste enfoncé tant que le bouton l'est ; le reste s'exécute une fois.
    static func hold(_ a: ButtonAction, down: Bool, at point: CGPoint) {
        if a.kind == .keystroke, let c = a.keyCode { keyEvent(CGKeyCode(c), CGEventFlags(rawValue: a.flags ?? 0), down: down) }
        else if let n = mouseButtons[a.kind] { button(n, down: down, at: point) }
        else if down { run(a, at: point) }
    }

    /// Cran de molette pendant qu'un bouton est maintenu (delta > 0 : vers le haut).
    static func wheel(_ gesture: WheelGesture, _ delta: Int, at point: CGPoint) {
        let up = delta > 0
        switch gesture {
        case .none: break
        case .volume: media(up ? 0 : 1)
        case .brightness: media(up ? 2 : 3)
        case .tabs: key(48, up ? [.maskControl, .maskShift] : .maskControl)
        case .zoom: key(up ? 24 : 27, .maskCommand)
        case .spaces: run(ButtonAction(kind: up ? .spaceLeft : .spaceRight), at: point)
        case .horizontal: scroll(0, Int32(delta.signum() * 60))
        }
    }

    static func scroll(_ v: Int32, _ h: Int32) {
        let e = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: v, wheel2: h, wheel3: 0)
        e?.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        post(e)
    }

    /// Script choisi par l'utilisateur : AppleScript, application, exécutable ou script shell.
    static func command(for path: String) -> (String, [String]) {
        switch (path as NSString).pathExtension.lowercased() {
        case "scpt", "scptd", "applescript": return ("/usr/bin/osascript", [path])
        case "app", "shortcut", "workflow": return ("/usr/bin/open", [path])
        default: return FileManager.default.isExecutableFile(atPath: path) ? (path, []) : ("/bin/zsh", [path])
        }
    }
    private static func launch(script path: String) { let c = command(for: path); start(c.0, c.1) }
    private static func start(_ path: String, _ args: [String]) {
        let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = args
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        try? p.run()
    }
}
