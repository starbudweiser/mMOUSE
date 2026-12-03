// mMOUSE — calculs purs du défilement (sans système, testés par `--selftest`).
import Foundation

struct WheelModifiers: Equatable { var shift = false, command = false, option = false, control = false }

enum ScrollOutput: Equatable {
    /// Événement d'origine, éventuellement inversé axe par axe.
    case keep(reverseVertical: Bool, reverseHorizontal: Bool)
    /// Nouvel événement en lignes ou en pixels (v : vertical, h : horizontal).
    case replace(v: Int, h: Int, pixels: Bool, clearFlag: WheelModifier?)
    /// Défilement fluide : crans à étaler dans le temps.
    case smooth(v: Double, h: Double, clearFlag: WheelModifier?)
    /// Zoom : nombre de crans (positif = agrandir).
    case zoom(Int)
}

enum Engine {
    /// `v` et `h` : crans reçus (seul le signe compte pour les modes lignes et pixels).
    static func scroll(v: Int, h: Int, modifiers: WheelModifiers, settings s: ScrollSettings) -> ScrollOutput {
        var action = WheelModifier.none
        if modifiers.shift, s.shift != .none { action = s.shift }
        else if modifiers.command, s.command != .none { action = s.command }
        else if modifiers.option, s.option != .none { action = s.option }
        else if modifiers.control, s.control != .none { action = s.control }

        if action == .none {
            if s.vertical.mode == .system && s.horizontal.mode == .system {
                return .keep(reverseVertical: s.vertical.reverse, reverseHorizontal: s.horizontal.reverse)
            }
        }
        var v = v, h = h
        // Avec ⇧, macOS a déjà pu basculer le cran sur l'axe horizontal : on repart du cran d'origine.
        if action != .none && v == 0 { v = h; h = 0 }
        if action == .zoom {
            let sign = v.signum() * (s.vertical.reverse ? -1 : 1)
            return .zoom(sign)
        }
        if action == .horizontal { h = v; v = 0 }

        // Un seul format par événement : celui de l'axe qui porte le mouvement.
        let main = abs(v) >= abs(h) ? s.vertical : s.horizontal
        if main.mode == .smooth {
            func ticks(_ delta: Int, _ axis: ScrollAxis) -> Double {
                guard delta != 0 else { return 0 }
                var n = Double(delta.signum() * min(abs(delta), 3)) * (axis.reverse ? -1 : 1)
                if action == .precise { n /= 4 }
                if action == .fast { n *= 3 }
                return n
            }
            return .smooth(v: ticks(v, s.vertical), h: ticks(h, s.horizontal), clearFlag: action == .none ? nil : action)
        }
        let pixels = main.mode == .pixels
        func amount(_ delta: Int, _ axis: ScrollAxis) -> Int {
            guard delta != 0 else { return 0 }
            let sign = delta.signum() * (axis.reverse ? -1 : 1)
            var n: Int
            switch axis.mode {
            case .system, .smooth: n = pixels ? abs(delta) * 10 : abs(delta)
            case .lines: n = pixels ? axis.lines * 10 : axis.lines
            case .pixels: n = pixels ? axis.pixels : max(1, axis.pixels / 10)
            }
            if action == .precise { n = max(1, n / 4) }
            if action == .fast { n *= 3 }
            return sign * n
        }
        return .replace(v: amount(v, s.vertical), h: amount(h, s.horizontal), pixels: pixels, clearFlag: action == .none ? nil : action)
    }

    /// Vrai si le réglage peut modifier un cran de molette (sinon l'événement n'est pas touché).
    static func scrollIsNeutral(_ s: ScrollSettings) -> Bool {
        s.vertical.mode == .system && s.horizontal.mode == .system && !s.vertical.reverse && !s.horizontal.reverse
            && [s.shift, s.command, s.option, s.control].allSatisfy { $0 == .none }
    }

    /// Valeur de résolution HID (format 16.16) pour une sensibilité donnée ; 1600 = 400 points (macOS).
    static func resolution(forSensitivity s: Int) -> Int { Int(400.0 * 1600.0 / Double(max(400, min(3200, s))) * 65536.0) }
}

/// Glissade d'un axe : chaque cran ajoute une distance, parcourue en douceur. Calcul pur.
struct Smoother {
    static let tickPixels = 40.0
    private var remaining = 0.0, velocity = 0.0, last = -10.0, streak = 0.0
    private var settings = Smooth()
    var idle: Bool { remaining == 0 }

    mutating func add(_ ticks: Double, at time: Double, _ s: Smooth) {
        guard ticks != 0 else { return }
        settings = s
        // Changement de sens : on s'arrête net au lieu de finir la glissade.
        if ticks * remaining < 0 { remaining = 0; velocity = 0; streak = 0 }
        streak = time - last < 0.12 ? min(streak + 1, 6) : 0
        last = time
        remaining += ticks * Self.tickPixels * s.speed * (1 + streak * s.acceleration * 0.15)
    }
    /// Distance à parcourir pendant `dt` secondes.
    mutating func step(_ dt: Double) -> Double {
        guard remaining != 0 else { return 0 }
        if abs(remaining) < 0.5 { let r = remaining; remaining = 0; velocity = 0; return r }
        let glide = 0.03 + settings.inertia * 0.22
        let follow = min(1, dt / (0.004 + (1 - settings.response) * 0.08))
        velocity += (remaining / glide - velocity) * follow
        var out = velocity * dt
        if abs(out) >= abs(remaining) || out * remaining < 0 { out = remaining; velocity = 0 }
        remaining -= out
        return out
    }
    mutating func stop() { remaining = 0; velocity = 0; streak = 0 }
}
