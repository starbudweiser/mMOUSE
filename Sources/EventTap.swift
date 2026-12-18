// mMOUSE — interception (`CGEventTap`, sur un fil dédié) de la molette, des boutons et de ce que la souris envoie d'autre.
// Les touches ne sont lues que pendant une détection, tant que le dessin de la souris est à l'écran, ou si une touche
// envoyée par une souris est réaffectée ; seules celles dont l'expéditeur est une souris sont examinées. Le clic gauche
// n'est lu que si les doubles clics parasites sont filtrés, et n'est jamais réaffecté.
import AppKit
import ApplicationServices

/// Ce que le moteur doit savoir du Mac pour choisir le réglage.
struct Surroundings: Equatable {
    var app = ""                                        // appli au premier plan
    var screens: [(frame: CGRect, name: String)] = []
    var devices: [UInt64: String] = [:]                 // expéditeur → identifiant de la souris
    var fallback = ""                                   // souris à qui attribuer un clic anonyme
    static func == (a: Surroundings, b: Surroundings) -> Bool {
        a.app == b.app && a.devices == b.devices && a.fallback == b.fallback && a.screens.map(\.name) == b.screens.map(\.name) && a.screens.map(\.frame) == b.screens.map(\.frame)
    }
    func screen(at p: CGPoint) -> String { screens.first { $0.frame.contains(p) }?.name ?? "" }
}

final class EventTap: @unchecked Sendable {
    static let shared = EventTap()
    private let lock = NSRecursiveLock()
    private var config = Config()
    private var around = Surroundings()
    private var cache: [Profiles.Context: Profile] = [:]
    private var capturing = false                       // détection : les signaux sont appris, pas exécutés
    private var watching = false                        // dessin à l'écran : la commande actionnée s'y allume
    private var reporting = false                       // fenêtre visible : le journal reçoit les événements
    private var engaged = false                         // faux : rien n'est modifié (suspendu), la détection reste possible
    private var machine = Machine()
    private var origins: [String: (signal: Signal, device: String, flags: CGEventFlags, point: CGPoint)] = [:]
    private var lastActive = ""                         // dernière souris qui s'est manifestée
    private var released: [Int: Double] = [:]           // dernier relâchement de chaque bouton (doubles clics parasites)
    private var bounced = Set<Int>()
    private var swallowed = Set<String>()
    private var lastPan = 0.0, lastTurn = 0.0
    private var port: CFMachPort?
    private var loop: CFRunLoop?
    private var currentMask = CGEventMask(0)
    /// Journal du « Test en direct » ; appelé sur le fil principal.
    var onEvent: (@Sendable (LiveEvent) -> Void)?
    /// Signal appris pendant la détection (signal, souris) ; appelé sur le fil principal.
    var onLearn: (@Sendable (Signal, String) -> Void)?

    var running: Bool { lock.withLock { port != nil } }
    func update(_ c: Config, _ s: Surroundings, engaged on: Bool) {
        let released: [Effect] = lock.withLock {
            let changed = c != config || on != engaged
            // Appelé toutes les 3 s : le cache des réglages n'est vidé que si quelque chose a changé, pour que le premier clic
            // qui suit ne repaye pas le calcul.
            if changed || s != around { cache = [:] }
            config = c; around = s; engaged = on
            return changed ? machine.reset() : []
        }
        for case let .holdUp(a) in released { Actions.hold(a, down: false, at: .zero) }
    }
    func setCapturing(_ on: Bool) { lock.withLock { capturing = on } }
    /// Fenêtre visible : le journal et le dessin affichent ce que fait la souris. Sinon rien n'est envoyé au fil principal.
    func setReporting(_ on: Bool) { lock.withLock { reporting = on } }
    func setWatching(_ on: Bool) { lock.withLock { watching = on } }
    func active(device: String) { lock.withLock { lastActive = device } }

    static var trusted: Bool { AXIsProcessTrusted() }
    static func askTrust() {
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }

    private static let systemDefined = CGEventType(rawValue: 14)!

    /// Les événements à écouter d'après les réglages.
    private func mask() -> CGEventMask {
        let (all, capture, watch) = lock.withLock { (Profiles.every(config), capturing, watching) }
        var types: [CGEventType] = [.scrollWheel, .rightMouseDown, .rightMouseUp, .rightMouseDragged, .otherMouseDown, .otherMouseUp, .otherMouseDragged]
        let gestured = all.flatMap { p in Array(p.gestures.drag.keys) + Array(p.gestures.wheel.keys) + p.gestures.chords.flatMap { [$0.a, $0.b] } }
        if capture || watch || Signal.needsKeyboard(all.flatMap { Array($0.buttons.keys) } + gestured) { types += [.keyDown, .keyUp, Self.systemDefined] }
        if all.contains(where: \.comfort.debounce) { types += [.leftMouseDown, .leftMouseUp] }
        // Gestes sur une commande qui n'est pas un bouton : le déplacement arrive sans bouton enfoncé.
        if gestured.contains(where: { $0.contains("|") }) { types.append(.mouseMoved) }
        return types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
    }

    func start() {
        guard Self.trusted else { return }
        let mask = mask()
        if running { if mask == lock.withLock({ currentMask }) { return }; stop() }
        // Au plus tôt dans la chaîne, pour passer avant les raccourcis du système (⌃ flèches…) ; repli sur la session.
        let callback: CGEventTapCallBack = { _, type, event, _ in EventTap.shared.handle(type, event) }
        func create(_ at: CGEventTapLocation) -> CFMachPort? {
            CGEvent.tapCreate(tap: at, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask, callback: callback, userInfo: nil)
        }
        guard let p = create(.cghidEventTap) ?? create(.cgSessionEventTap) else { return }
        lock.withLock { port = p; currentMask = mask }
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
        let held: [Effect] = lock.withLock {
            if let p = port { CGEvent.tapEnable(tap: p, enable: false); CFMachPortInvalidate(p) }
            if let l = loop { CFRunLoopStop(l) }
            port = nil; loop = nil; swallowed.removeAll(); bounced.removeAll()
            return machine.reset()
        }
        for case let .holdUp(a) in held { Actions.hold(a, down: false, at: .zero) }
        SmoothScroll.shared.stop()
    }

    private static var now: Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e9 }

    func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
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
        case .leftMouseDown, .leftMouseUp: return left(type == .leftMouseDown, event)
        case .mouseMoved, .rightMouseDragged, .otherMouseDragged: return drag(type, event)
        default: return button(type, event)
        }
    }

    private func mouse(of event: CGEvent) -> String? {
        guard let id = SourceID.of(event) else { return nil }
        return lock.withLock {
            guard let device = around.devices[id] else { return nil }
            lastActive = device
            return device
        }
    }
    /// Un clic ne dit pas d'où il vient : la dernière souris qui s'est manifestée, sinon celle désignée par défaut.
    private func guess() -> String { lock.withLock { around.devices.values.contains(lastActive) ? lastActive : around.fallback } }

    private func profile(_ device: String, at point: CGPoint) -> Profile {
        lock.withLock {
            let x = Profiles.Context(device: device, app: around.app, screen: around.screen(at: point))
            if let p = cache[x] { return p }
            let p = Profiles.effective(config, x)
            cache[x] = p
            return p
        }
    }

    // MARK: Appuis

    /// Traite un appui : appris (détection), pris en charge (réglage) ou laissé passer. Vrai : l'événement est avalé.
    private func press(_ signal: Signal, _ sender: String, flags: CGEventFlags, at point: CGPoint) -> Bool {
        let (capture, on) = lock.withLock { (capturing, engaged) }
        if capture {
            // Un clic n'indique pas de quel appareil il vient (constaté sur macOS 27) : il est appris quand même.
            // Touches, molette et média d'un appareil inconnu restent intacts.
            guard !sender.isEmpty || signal.kind == .button else { return false }
            if let f = onLearn { DispatchQueue.main.async { f(signal, sender) } }
            // Un clic droit sans appareil connu peut venir du pavé tactile : appris, mais laissé passer.
            return !(sender.isEmpty && signal.code == 1)
        }
        let device = sender.isEmpty ? guess() : sender
        guard on else { report(.seen(signal)); return false }
        let key = signal.actionKey(device)
        let modifiers = signal.kind == .button ? flags.rawValue & Signal.modifierMask : 0
        let a = profile(device, at: point).assignment(key, modifiers: modifiers)
        report(a.neutral ? .control(signal, ButtonAction()) : .seen(signal))
        let result = lock.withLock { () -> (Bool, [Effect]) in
            origins[key] = (signal, device, flags, point)
            let r = machine.down(key, a)
            return (r.swallow, r.effects)
        }
        perform(result.1, key)
        return result.0
    }

    private func release(_ key: String) -> Bool {
        let r = lock.withLock { machine.up(key) }
        perform(r.effects, key)
        return r.swallow
    }

    private func perform(_ effects: [Effect], _ key: String) {
        for effect in effects {
            let origin = lock.withLock { origins[key] }
            let point = CGEvent(source: nil)?.location ?? origin?.point ?? .zero
            switch effect {
            case let .run(a):
                if let s = origin?.signal { report(.control(s, a)) }
                Actions.runAsync(a, at: point)
            case let .holdDown(a):
                if let s = origin?.signal { report(.control(s, a)) }
                Actions.hold(a, down: true, at: point)
            case let .holdUp(a): Actions.hold(a, down: false, at: point)
            case .click:
                if let o = origin { replay(o.signal, flags: o.flags, at: point, down: true); replay(o.signal, flags: o.flags, at: point, down: false) }
            case .press:
                if let o = origin { replay(o.signal, flags: o.flags, at: o.point, down: true) }
            case let .wheel(gesture, delta):
                // Une molette envoie une rafale : les actions qui changent de page attendent un peu.
                let now = Self.now
                let slow = gesture == .spaces || gesture == .tabs
                if slow, lock.withLock({ now - lastTurn < 0.25 }) { break }
                lock.withLock { lastTurn = now }
                Actions.enqueue { Actions.wheel(gesture, delta, at: point) }
            case let .scroll(dx, dy):
                let speed = origin.map { profile($0.device, at: $0.point).comfort.dragSpeed } ?? 1
                Actions.scroll(Int32((dy * speed).rounded()), Int32((dx * speed).rounded()))
                // Le pointeur reste où le bouton a été enfoncé.
                if let o = origin { CGWarpMouseCursorPosition(o.point); CGAssociateMouseAndMouseCursorPosition(1) }
            case let .later(id, token, delay):
                DispatchQueue.global(qos: .userInteractive).asyncAfter(deadline: .now() + delay) { [self] in
                    let effects = lock.withLock { machine.fire(id, token) }
                    perform(effects, id)
                }
            }
        }
    }

    /// Rend à l'appli ce que la souris avait envoyé.
    private func replay(_ s: Signal, flags: CGEventFlags, at point: CGPoint, down: Bool) {
        switch s.kind {
        case .button: Actions.button(s.code, down: down, at: point, flags: flags)
        case .key: Actions.keyEvent(CGKeyCode(s.code), CGEventFlags(rawValue: s.modifiers), down: down)
        case .media: if down { Actions.media(Int32(s.code)) }
        case .pan: if down { Actions.scroll(0, Int32(s.code * 40)) }
        case .consumer: break
        }
    }

    private func button(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        let n = Int(event.getIntegerValueField(.mouseEventButtonNumber))
        guard n > 0 else { return pass }
        let sender = mouse(of: event) ?? ""
        let down = type == .rightMouseDown || type == .otherMouseDown
        if bounce(n, down: down, device: sender, at: event.location) { return nil }
        let signal = Signal.button(n), id = "b\(n)"
        if down {
            guard press(signal, sender, flags: event.flags, at: event.location) else { return pass }
            lock.withLock { _ = swallowed.insert(id) }
            return nil
        }
        // Le relâchement suit le sort de l'appui, même si le réglage a changé entre-temps.
        let key = String(n)
        let known = lock.withLock { machine.phase(key) != nil }
        let swallow = release(key)
        let eaten = lock.withLock { swallowed.remove(id) != nil }
        return (known ? swallow : eaten) ? nil : pass
    }

    private func left(_ down: Bool, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        bounce(0, down: down, device: mouse(of: event) ?? "", at: event.location) ? nil : Unmanaged.passUnretained(event)
    }

    /// Vrai si l'événement vient d'un rebond du contact : appui trop proche du relâchement précédent.
    private func bounce(_ n: Int, down: Bool, device: String, at point: CGPoint) -> Bool {
        let c = profile(device.isEmpty ? guess() : device, at: point).comfort
        let now = Self.now
        return lock.withLock {
            if down {
                guard c.debounce, engaged, !capturing, let t = released[n], now - t < Double(c.debounceMs) / 1000 else { return false }
                bounced.insert(n)
                return true
            }
            released[n] = now
            return bounced.remove(n) != nil
        }
    }

    private func drag(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        guard lock.withLock({ machine.tracking }) else {
            // Bouton avalé sans geste : ses glissements ne doivent pas arriver seuls aux applis.
            if type != .mouseMoved {
                let n = Int(event.getIntegerValueField(.mouseEventButtonNumber))
                let key = String(n)
                if let phase = lock.withLock({ machine.phase(key) }), phase != .passthrough { return nil }
            }
            return pass
        }
        let dx = Double(event.getIntegerValueField(.mouseEventDeltaX)), dy = Double(event.getIntegerValueField(.mouseEventDeltaY))
        let result = lock.withLock { machine.move(dx, dy) }
        for (key, effect) in result.effects { perform([effect], key) }
        return result.swallow ? nil : pass
    }

    private func key(_ down: Bool, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        // Clavier : l'expéditeur n'est pas une souris, l'événement n'est pas examiné.
        guard let device = mouse(of: event) else { return pass }
        let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let id = "k\(device)\(code)"
        if down {
            if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 { return lock.withLock({ swallowed.contains(id) }) ? nil : pass }
            let signal = Signal.key(code, event.flags)
            guard press(signal, device, flags: event.flags, at: event.location) else { return pass }
            lock.withLock { _ = swallowed.insert(id) }
            return nil
        }
        // Au relâchement, les touches ⌘ ⌃ peuvent avoir déjà été lâchées : on retrouve la commande par sa touche.
        let key = lock.withLock { origins.first { $0.value.signal.kind == .key && $0.value.signal.code == code && $0.value.device == device && machine.phase($0.key) != nil }?.key }
        return finish(key, id) ? nil : pass
    }

    /// Relâchement d'une touche ou d'une commande média. Vrai : il est avalé comme l'appui l'a été.
    private func finish(_ key: String?, _ id: String) -> Bool {
        // Appui rendu à l'appli en cours de geste : son relâchement doit passer.
        let returned = lock.withLock { key.flatMap { machine.phase($0) } == .passthrough }
        if let key { _ = release(key) }
        return lock.withLock { swallowed.remove(id) != nil } && !returned
    }

    private func media(_ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        guard let device = mouse(of: event), let e = NSEvent(cgEvent: event), e.subtype.rawValue == 8 else { return pass }
        let code = (e.data1 & 0xFFFF0000) >> 16, state = (e.data1 & 0xFF00) >> 8
        let id = "m\(device)\(code)", signal = Signal(kind: .media, code: code)
        if state == 0xA {
            if e.data1 & 1 != 0 { return lock.withLock({ swallowed.contains(id) }) ? nil : pass }
            guard press(signal, device, flags: event.flags, at: event.location) else { return pass }
            lock.withLock { _ = swallowed.insert(id) }
            return nil
        }
        return finish(signal.actionKey(device), id) ? nil : pass
    }

    // MARK: Molette

    private func wheel(_ e: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(e)
        // Défilement continu (pavé tactile, Magic Mouse) : laissé tel quel.
        guard e.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 else { return pass }
        let v = Int(e.getIntegerValueField(.scrollWheelEventDeltaAxis1)), h = Int(e.getIntegerValueField(.scrollWheelEventDeltaAxis2))
        guard v != 0 || h != 0 else { return pass }
        let sender = mouse(of: e)
        let device = sender ?? guess()
        let (capture, on) = lock.withLock { (capturing, engaged) }
        let p = profile(device, at: e.location)
        // Bouton maintenu + molette.
        if on, !capture, v != 0 {
            if let r = lock.withLock({ machine.wheel(v) }) { perform([r.effect], r.id); return nil }
        }
        // Molette horizontale : une commande comme les autres si on l'a réaffectée.
        if v == 0, h != 0, let sender, capture || (on && p.buttons.keys.contains { $0.contains("|pan:") }) {
            let signal = Signal(kind: .pan, code: h > 0 ? 1 : -1)
            if capture { _ = press(signal, sender, flags: e.flags, at: e.location); return nil }
            let action = p.action(signal.actionKey(sender))
            if action.kind != .original {
                // Une action au plus tous les quarts de seconde.
                let now = Self.now
                if lock.withLock({ now - lastPan > 0.25 ? { lastPan = now; return true }() : false }) {
                    report(.control(signal, action))
                    let point = e.location
                    Actions.runAsync(action, at: point)
                }
                return nil
            }
        }
        if v == 0, h != 0, !capture, lock.withLock({ watching }), sender != nil { report(.seen(Signal(kind: .pan, code: h > 0 ? 1 : -1))) }
        guard on else { return pass }
        let s = p.scroll
        if Engine.scrollIsNeutral(s) { report(.scroll(v, h, pixels: false)); return pass }
        let f = e.flags
        let m = WheelModifiers(shift: f.contains(.maskShift), command: f.contains(.maskCommand), option: f.contains(.maskAlternate), control: f.contains(.maskControl))
        func cleared(_ clear: WheelModifier?) -> CGEventFlags {
            var flags = f
            if clear != nil { flags.subtract([.maskShift, .maskCommand, .maskAlternate, .maskControl]) }
            return flags
        }
        switch Engine.scroll(v: v, h: h, modifiers: m, settings: s) {
        case let .keep(rv, rh):
            Self.reverse(e, vertical: rv, horizontal: rh)
            let gv = v != 0 ? Engine.gain(s.vertical) : 1, gh = h != 0 ? Engine.gain(s.horizontal) : 1
            Self.amplify(e, vertical: gv, horizontal: gh)
            report(.scroll((rv ? -v : v) * gv, (rh ? -h : h) * gh, pixels: false))
            return pass
        case let .replace(nv, nh, pixels, clear):
            guard let n = CGEvent(scrollWheelEvent2Source: nil, units: pixels ? .pixel : .line, wheelCount: 2, wheel1: Int32(nv), wheel2: Int32(nh), wheel3: 0) else { return pass }
            n.flags = cleared(clear); n.location = e.location
            report(.scroll(nv, nh, pixels: pixels))
            Actions.post(n)
            return nil
        case let .smooth(sv, sh, clear):
            SmoothScroll.shared.add(v: sv, h: sh, settings: s, flags: cleared(clear))
            report(.scroll(Int(sv.rounded(.awayFromZero)), Int(sh.rounded(.awayFromZero)), pixels: false))
            return nil
        case let .zoom(direction):
            report(.zoom(direction))
            if direction != 0 { Actions.enqueue { Actions.key(direction > 0 ? 24 : 27, .maskCommand) } }   // ⌘ = / ⌘ -
            return nil
        }
    }

    /// Multiplie les crans d'un événement de molette, axe par axe (lignes, virgule fixe et points restent d'accord).
    static func amplify(_ e: CGEvent, vertical: Int, horizontal: Int) {
        func scale(_ line: CGEventField, _ fixed: CGEventField, _ point: CGEventField, _ k: Int) {
            guard k > 1 else { return }
            let l = e.getIntegerValueField(line), x = e.getDoubleValueField(fixed), p = e.getIntegerValueField(point)
            e.setIntegerValueField(line, value: l * Int64(k)); e.setDoubleValueField(fixed, value: x * Double(k)); e.setIntegerValueField(point, value: p * Int64(k))
        }
        scale(.scrollWheelEventDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventPointDeltaAxis1, vertical)
        scale(.scrollWheelEventDeltaAxis2, .scrollWheelEventFixedPtDeltaAxis2, .scrollWheelEventPointDeltaAxis2, horizontal)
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
        guard let f = onEvent, lock.withLock({ reporting }) else { return }
        DispatchQueue.main.async { f(e) }
    }
}

enum LiveEvent: Sendable {
    case control(Signal, ButtonAction)
    case seen(Signal)
    case scroll(Int, Int, pixels: Bool)
    case zoom(Int)
}
