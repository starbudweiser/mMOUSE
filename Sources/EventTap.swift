// mMOUSE — interception (`CGEventTap`, sur un fil dédié) de la molette, des boutons et de ce que la souris envoie d'autre.
// Les touches ne sont lues que pendant une détection, tant que le dessin de la souris est à l'écran, ou si une touche
// envoyée par une souris est réaffectée ; seules celles dont l'expéditeur est une souris sont examinées. Le clic gauche n'est jamais intercepté.
import AppKit
import ApplicationServices

final class EventTap: @unchecked Sendable {
    static let shared = EventTap()
    private let lock = NSLock()
    private var profile = Profile()
    private var devices: [UInt64: String] = [:]         // expéditeur → identifiant de la souris
    private var capturing = false                       // détection : les signaux sont appris, pas exécutés
    private var watching = false                        // dessin à l'écran : la commande actionnée s'y allume
    private var swallowed = Set<String>()               // appuis avalés, dont le relâchement doit l'être aussi
    private var lastPan = Date.distantPast
    private var port: CFMachPort?
    private var loop: CFRunLoop?
    private var withKeys = false
    /// Journal du « Test en direct » ; appelé sur le fil principal.
    var onEvent: (@Sendable (LiveEvent) -> Void)?
    /// Signal appris pendant la détection (signal, souris) ; appelé sur le fil principal.
    var onLearn: (@Sendable (Signal, String) -> Void)?

    var running: Bool { lock.withLock { port != nil } }
    func update(_ p: Profile, devices d: [UInt64: String]) { lock.withLock { profile = p; devices = d } }
    func setCapturing(_ on: Bool) { lock.withLock { capturing = on } }
    func setWatching(_ on: Bool) { lock.withLock { watching = on } }
    private var wantsKeys: Bool { lock.withLock { capturing || watching || Signal.needsKeyboard(Array(profile.buttons.keys)) } }

    static var trusted: Bool { AXIsProcessTrusted() }
    static func askTrust() {
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }

    private static let systemDefined = CGEventType(rawValue: 14)!

    func start() {
        guard Self.trusted else { return }
        let keys = wantsKeys
        if running { if keys == lock.withLock({ withKeys }) { return }; stop() }
        var types: [CGEventType] = [.scrollWheel, .rightMouseDown, .rightMouseUp, .rightMouseDragged, .otherMouseDown, .otherMouseUp, .otherMouseDragged]
        if keys { types += [.keyDown, .keyUp, Self.systemDefined] }
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        // Au plus tôt dans la chaîne, pour passer avant les raccourcis du système (⌃ flèches…) ; repli sur la session.
        let callback: CGEventTapCallBack = { _, type, event, _ in EventTap.shared.handle(type, event) }
        func create(_ at: CGEventTapLocation) -> CFMachPort? {
            CGEvent.tapCreate(tap: at, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask, callback: callback, userInfo: nil)
        }
        guard let p = create(.cghidEventTap) ?? create(.cgSessionEventTap) else { return }
        lock.withLock { port = p; withKeys = keys }
        let ready = DispatchSemaphore(value: 0)
        let thread = Thread {
            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, p, 0)
            self.lock.withLock { self.loop = CFRunLoopGetCurrent() }
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: p, enable: true)
            ready.signal()
            CFRunLoopRun()
        }
        thread.qualityOfService = .userInteractive
        thread.start()
        ready.wait()
    }

    func stop() {
        lock.withLock {
            if let p = port { CGEvent.tapEnable(tap: p, enable: false); CFMachPortInvalidate(p) }
            if let l = loop { CFRunLoopStop(l) }
            port = nil; loop = nil; swallowed.removeAll()
        }
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let p = lock.withLock({ port }), Self.trusted { CGEvent.tapEnable(tap: p, enable: true) }
            return pass
        }
        if event.getIntegerValueField(.eventSourceUserData) == Actions.mark { return pass }
        switch type {
        case .scrollWheel: return wheel(event)
        case .keyDown, .keyUp: return key(type == .keyDown, event)
        case Self.systemDefined: return media(event)
        default: return button(type, event)
        }
    }

    private func mouse(of event: CGEvent) -> String? {
        guard let id = SourceID.of(event) else { return nil }
        return lock.withLock { devices[id] }
    }

    /// Traite un signal appuyé : appris (détection), remplacé (action choisie) ou laissé passer.
    private func press(_ signal: Signal, _ device: String, at point: CGPoint, repeated: Bool = false) -> Bool {
        let (p, capture) = lock.withLock { (profile, capturing) }
        if capture {
            // Un clic n'indique pas de quel appareil il vient (constaté sur macOS 27) : il est appris quand même.
            // Touches, molette et média d'un appareil inconnu restent intacts.
            guard !device.isEmpty || signal.kind == .button else { return false }
            if !repeated, let f = onLearn { DispatchQueue.main.async { f(signal, device) } }
            // Un clic droit sans appareil connu peut venir du pavé tactile : appris, mais laissé passer.
            return !(device.isEmpty && signal.code == 1)
        }
        let a = p.action(signal.actionKey(device))
        if !repeated { report(.control(signal, a)) }
        guard a.kind != .original else { return false }
        if !repeated { DispatchQueue.main.async { Actions.run(a, at: point) } }
        return true
    }

    private func button(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        let n = Int(event.getIntegerValueField(.mouseEventButtonNumber))
        guard n > 0 else { return pass }
        let id = "b\(n)"
        if type == .rightMouseDown || type == .otherMouseDown {
            guard press(.button(n), mouse(of: event) ?? "", at: event.location) else { return pass }
            lock.withLock { _ = swallowed.insert(id) }
            return nil
        }
        // Relâchement et glissement suivent le sort de l'appui, même si le réglage a changé entre-temps.
        let up = type == .rightMouseUp || type == .otherMouseUp
        let eaten = lock.withLock { up ? swallowed.remove(id) != nil : swallowed.contains(id) }
        return eaten ? nil : pass
    }

    private func key(_ down: Bool, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        // Clavier : l'expéditeur n'est pas une souris, l'événement n'est pas examiné.
        guard let device = mouse(of: event) else { return pass }
        let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let id = "k\(device)\(code)"
        if down {
            let repeated = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            guard press(.key(code, event.flags), device, at: event.location, repeated: repeated) else { return pass }
            lock.withLock { _ = swallowed.insert(id) }
            return nil
        }
        return lock.withLock({ swallowed.remove(id) != nil }) ? nil : pass
    }

    private func media(_ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        guard let device = mouse(of: event), let e = NSEvent(cgEvent: event), e.subtype.rawValue == 8 else { return pass }
        let code = (e.data1 & 0xFFFF0000) >> 16, state = (e.data1 & 0xFF00) >> 8
        let id = "m\(device)\(code)"
        if state == 0xA {
            guard press(Signal(kind: .media, code: code), device, at: event.location, repeated: e.data1 & 1 != 0) else { return pass }
            lock.withLock { _ = swallowed.insert(id) }
            return nil
        }
        return lock.withLock({ swallowed.remove(id) != nil }) ? nil : pass
    }

    private func wheel(_ e: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(e)
        // Défilement continu (pavé tactile, Magic Mouse) : laissé tel quel.
        guard e.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 else { return pass }
        let v = Int(e.getIntegerValueField(.scrollWheelEventDeltaAxis1)), h = Int(e.getIntegerValueField(.scrollWheelEventDeltaAxis2))
        guard v != 0 || h != 0 else { return pass }
        let (p, capture) = lock.withLock { (profile, capturing) }
        // Molette horizontale : une commande comme les autres si on l'a réaffectée.
        if v == 0, h != 0, capture || p.buttons.keys.contains(where: { $0.contains("|pan:") }), let device = mouse(of: e) {
            let signal = Signal(kind: .pan, code: h > 0 ? 1 : -1)
            if capture { _ = press(signal, device, at: e.location); return nil }
            if p.action(signal.actionKey(device)).kind != .original {
                // Une molette envoie une rafale : une action au plus tous les quarts de seconde.
                let now = Date()
                if lock.withLock({ now.timeIntervalSince(lastPan) > 0.25 ? { lastPan = now; return true }() : false }) { _ = press(signal, device, at: e.location) }
                return nil
            }
        }
        if v == 0, h != 0, !capture, lock.withLock({ watching }), mouse(of: e) != nil { report(.seen(Signal(kind: .pan, code: h > 0 ? 1 : -1))) }
        let s = p.scroll
        if Engine.scrollIsNeutral(s) { report(.scroll(v, h, pixels: false)); return pass }
        let f = e.flags
        let m = WheelModifiers(shift: f.contains(.maskShift), command: f.contains(.maskCommand), option: f.contains(.maskAlternate), control: f.contains(.maskControl))
        switch Engine.scroll(v: v, h: h, modifiers: m, settings: s) {
        case let .keep(rv, rh):
            Self.reverse(e, vertical: rv, horizontal: rh)
            report(.scroll(rv ? -v : v, rh ? -h : h, pixels: false))
            return pass
        case let .replace(nv, nh, pixels, clear):
            guard let n = CGEvent(scrollWheelEvent2Source: nil, units: pixels ? .pixel : .line, wheelCount: 2, wheel1: Int32(nv), wheel2: Int32(nh), wheel3: 0) else { return pass }
            var flags = f
            if clear != nil { flags.subtract([.maskShift, .maskCommand, .maskAlternate, .maskControl]) }
            n.flags = flags; n.location = e.location
            report(.scroll(nv, nh, pixels: pixels))
            Actions.post(n)
            return nil
        case let .zoom(direction):
            report(.zoom(direction))
            if direction != 0 { DispatchQueue.main.async { Actions.key(direction > 0 ? 24 : 27, .maskCommand) } }   // ⌘ = / ⌘ -
            return nil
        }
    }

    static func reverse(_ e: CGEvent, vertical: Bool, horizontal: Bool) {
        func flip(_ line: CGEventField, _ fixed: CGEventField, _ point: CGEventField) {
            let l = e.getIntegerValueField(line), x = e.getDoubleValueField(fixed), p = e.getIntegerValueField(point)
            // Le champ « lignes » d'abord : l'écrire recalcule les deux autres.
            e.setIntegerValueField(line, value: -l); e.setDoubleValueField(fixed, value: -x); e.setIntegerValueField(point, value: -p)
        }
        if vertical { flip(.scrollWheelEventDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventPointDeltaAxis1) }
        if horizontal { flip(.scrollWheelEventDeltaAxis2, .scrollWheelEventFixedPtDeltaAxis2, .scrollWheelEventPointDeltaAxis2) }
    }

    private func report(_ e: LiveEvent) {
        guard let f = onEvent else { return }
        DispatchQueue.main.async { f(e) }
    }
}

enum LiveEvent: Sendable {
    case control(Signal, ButtonAction)
    case seen(Signal)
    case scroll(Int, Int, pixels: Bool)
    case zoom(Int)
}
