// mMOUSE — ce que devient un appui : court, long, double, maintenu, glissé, combiné, molette. Calcul pur (testé par `--selftest`).
import Foundation

/// Tout ce qui est réglé sur un bouton.
struct Assignment: Equatable {
    var short = ButtonAction()
    var long: ButtonAction? = nil
    var double: ButtonAction? = nil
    var hold: ButtonAction? = nil
    var drag: [Direction: ButtonAction] = [:]
    var wheel = WheelGesture.none
    var chords: [String: ButtonAction] = [:]           // autre bouton → action
    var dragScroll = false
    var distance = 50

    /// Vrai s'il faut attendre la suite avant de savoir ce que veut l'appui.
    var waits: Bool { long != nil || double != nil || !drag.isEmpty || wheel != .none || !chords.isEmpty || dragScroll }
    var neutral: Bool { !waits && hold == nil && short.kind == .original }
}

extension Profile {
    func assignment(_ key: String, modifiers: UInt64 = 0) -> Assignment {
        // Avec ⇧ ⌘ ⌥ ⌃ enfoncées : le réglage prévu pour ces touches, sinon le réglage simple.
        func find(_ t: Trigger) -> ButtonAction? {
            let a = (modifiers != 0 ? assigned(key, t, modifiers: modifiers) : nil) ?? assigned(key, t)
            return a?.kind == .original ? nil : a
        }
        var out = Assignment()
        out.short = find(.short) ?? ButtonAction()
        out.long = find(.long); out.double = find(.double); out.hold = find(.hold)
        for d in Direction.allCases { if let a = gestures.drag[key]?[d.rawValue], a.kind != .original, a.kind != .none { out.drag[d] = a } }
        out.distance = gestures.distance
        out.wheel = gestures.wheel[key] ?? .none
        for c in gestures.chords where c.action.kind != .none && c.action.kind != .original {
            if c.a == key { out.chords[c.b] = c.action } else if c.b == key { out.chords[c.a] = c.action }
        }
        out.dragScroll = comfort.dragScroll && key == String(comfort.dragButton)
        return out
    }
}

enum Effect: Equatable {
    case run(ButtonAction)
    case click(String)                 // rejouer un clic d'origine complet
    case press(String)                 // rejouer l'appui d'origine : la suite du geste passe
    case holdDown(ButtonAction), holdUp(ButtonAction)
    case wheel(WheelGesture, Int)
    case scroll(Double, Double)        // pointeur en défilement : déplacement de la souris
    case later(String, Int, Double)    // rappeler `fire` après ce délai
}

struct Machine {
    static let longDelay = 0.45, doubleDelay = 0.28, slop = 6.0

    enum Phase: Equatable { case passthrough, eaten, holding, pending, consumed, turning, scrolling }
    private struct Press { var a: Assignment; var phase: Phase; var dx = 0.0, dy = 0.0; var token = 0 }
    private var presses: [String: Press] = [:]
    private var clicks: [String: (token: Int, a: Assignment)] = [:]   // premier clic d'un possible double
    private var tokens = 0

    var busy: Bool { presses.values.contains { $0.phase != .passthrough && $0.phase != .eaten } }
    /// Vrai si les déplacements de la souris comptent en ce moment.
    var tracking: Bool { presses.values.contains { $0.phase == .pending || $0.phase == .scrolling } }
    func phase(_ id: String) -> Phase? { presses[id]?.phase }
    mutating func reset() -> [Effect] {
        let held = presses.values.compactMap { $0.phase == .holding ? $0.a.hold.map(Effect.holdUp) : nil }
        presses = [:]; clicks = [:]
        return held
    }

    private func single(_ a: Assignment, _ id: String) -> [Effect] {
        switch a.short.kind {
        case .original: return [.click(id)]
        case .none: return []
        default: return [.run(a.short)]
        }
    }

    mutating func down(_ id: String, _ a: Assignment) -> (swallow: Bool, effects: [Effect]) {
        // Combinaison : l'autre bouton est enfoncé et attend encore.
        for (other, p) in presses where other != id && p.phase == .pending {
            if let action = p.a.chords[id] ?? a.chords[other] {
                presses[other]?.phase = .consumed
                presses[id] = Press(a: a, phase: .consumed)
                return (true, [.run(action)])
            }
        }
        if clicks.removeValue(forKey: id) != nil, let double = a.double {
            presses[id] = Press(a: a, phase: .consumed)
            return (true, [.run(double)])
        }
        if let hold = a.hold {
            presses[id] = Press(a: a, phase: .holding)
            return (true, [.holdDown(hold)])
        }
        if !a.waits {
            if a.short.kind == .original { presses[id] = Press(a: a, phase: .passthrough); return (false, []) }
            presses[id] = Press(a: a, phase: .eaten)
            return (true, a.short.kind == .none ? [] : [.run(a.short)])
        }
        tokens += 1
        presses[id] = Press(a: a, phase: .pending, token: tokens)
        return (true, a.long == nil ? [] : [.later(id, tokens, Self.longDelay)])
    }

    mutating func up(_ id: String) -> (swallow: Bool, effects: [Effect]) {
        guard let p = presses.removeValue(forKey: id) else { return (false, []) }
        switch p.phase {
        case .passthrough: return (false, [])
        case .eaten, .consumed, .turning, .scrolling: return (true, [])
        case .holding: return (true, p.a.hold.map { [.holdUp($0)] } ?? [])
        case .pending:
            guard p.a.double != nil else { return (true, single(p.a, id)) }
            tokens += 1
            clicks[id] = (tokens, p.a)
            return (true, [.later(id, tokens, Self.doubleDelay)])
        }
    }

    mutating func fire(_ id: String, _ token: Int) -> [Effect] {
        if let p = presses[id], p.phase == .pending, p.token == token, let long = p.a.long {
            presses[id]?.phase = .consumed
            return [.run(long)]
        }
        if let c = clicks[id], c.token == token {
            clicks[id] = nil
            return single(c.a, id)
        }
        return []
    }

    /// Déplacement de la souris pendant qu'un bouton est enfoncé.
    mutating func move(_ dx: Double, _ dy: Double) -> (swallow: Bool, effects: [(id: String, effect: Effect)]) {
        var swallow = false, effects: [(id: String, effect: Effect)] = []
        for (id, var p) in presses {
            switch p.phase {
            case .scrolling: effects.append((id, .scroll(dx, dy))); swallow = true
            case .pending:
                p.dx += dx; p.dy += dy
                let far = max(abs(p.dx), abs(p.dy))
                if !p.a.drag.isEmpty {
                    swallow = true
                    if far >= Double(p.a.distance) {
                        let way: Direction = abs(p.dx) > abs(p.dy) ? (p.dx > 0 ? .right : .left) : (p.dy > 0 ? .down : .up)
                        if let action = p.a.drag[way] { effects.append((id, .run(action))) }
                        p.phase = .consumed
                    }
                } else if p.a.dragScroll {
                    swallow = true
                    if far > Self.slop { p.phase = .scrolling; effects.append((id, .scroll(p.dx, p.dy))) }
                } else if p.a.short.kind == .original && far > Self.slop {
                    // L'utilisateur fait glisser (orbite, sélection…) : on rend le bouton à l'appli. Ce glissement-ci est
                    // retenu pour que l'appui rejoué arrive le premier.
                    p.phase = .passthrough; effects.append((id, .press(id))); swallow = true
                } else { swallow = true }
                presses[id] = p
            case .consumed, .turning, .eaten, .holding, .passthrough: break
            }
        }
        return (swallow, effects)
    }

    mutating func wheel(_ delta: Int) -> (id: String, effect: Effect)? {
        for (id, p) in presses where p.a.wheel != .none && (p.phase == .pending || p.phase == .turning) {
            presses[id]?.phase = .turning
            return (id, .wheel(p.a.wheel, delta))
        }
        return nil
    }
}
