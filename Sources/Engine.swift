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
            case .system: n = (pixels ? abs(delta) * 10 : abs(delta)) * Engine.gain(axis)
            case .smooth: n = pixels ? abs(delta) * 10 : abs(delta)
            case .lines: n = pixels ? axis.lines * 10 : axis.lines
            case .pixels: n = pixels ? axis.pixels : max(1, axis.pixels / 10)
            }
            if action == .precise { n = max(1, n / 4) }
            if action == .fast { n *= 3 }
            return sign * n
        }
        return .replace(v: amount(v, s.vertical), h: amount(h, s.horizontal), pixels: pixels, clearFlag: action == .none ? nil : action)
    }

    /// Multiplicateur de cran d'un axe laissé au système (1 à 10).
    static func gain(_ axis: ScrollAxis) -> Int { axis.mode == .system ? max(1, min(10, axis.gain)) : 1 }

    /// Vrai si le réglage peut modifier un cran de molette (sinon l'événement n'est pas touché).
    static func scrollIsNeutral(_ s: ScrollSettings) -> Bool {
        s.vertical.mode == .system && s.horizontal.mode == .system && !s.vertical.reverse && !s.horizontal.reverse
            && gain(s.vertical) == 1 && gain(s.horizontal) == 1
            && [s.shift, s.command, s.option, s.control].allSatisfy { $0 == .none }
    }

    /// Valeur de résolution HID (format 16.16) pour une sensibilité donnée ; 1600 = 400 points (macOS).
    static func resolution(forSensitivity s: Int) -> Int { Int(400.0 * 1600.0 / Double(max(400, min(3200, s))) * 65536.0) }
}

/// Glissade d'un axe, calcul pur. Deux algorithmes (`Smooth.style`) :
/// - `impulse` : chaque cran ajoute une distance, parcourue en douceur ;
/// - `flow` : la molette est lue comme une vitesse (crans par seconde, lissés). La page avance à cette vitesse sans à-coup entre les crans,
///   puis s'arrête en douceur quand la molette est lâchée. Chaque cran reste dû en entier : la distance totale est exacte.
struct Smoother {
    static let tickPixels = 40.0
    private var remaining = 0.0, velocity = 0.0, last = -10.0, streak = 0.0
    private var rate = 0.0, interval = 0.0, since = 10.0          // style continu : crans par seconde, écart entre crans, temps depuis le dernier
    private var settings = Smooth()
    var idle: Bool { remaining == 0 }

    mutating func add(_ ticks: Double, at time: Double, _ s: Smooth) {
        guard ticks != 0 else { return }
        settings = s
        if s.style == .flow { addFlow(ticks, at: time, s); return }
        // Changement de sens : on s'arrête net au lieu de finir la glissade.
        if ticks * remaining < 0 { remaining = 0; velocity = 0; streak = 0 }
        streak = time - last < 0.12 ? min(streak + 1, 6) : 0
        last = time
        remaining += ticks * Self.tickPixels * s.speed * (1 + streak * s.acceleration * 0.15)
    }

    /// Distance par cran en style continu : plus la molette tourne vite, plus chaque cran compte (réglage « accélération »).
    private static func boost(_ rate: Double, _ s: Smooth) -> Double { 1 + s.acceleration * min(abs(rate), 40) / 40 * 1.5 }

    private mutating func addFlow(_ ticks: Double, at time: Double, _ s: Smooth) {
        let gap = time - last
        if ticks * remaining < 0 || ticks * rate < 0 {
            remaining = 0; velocity = 0; rate = 0; interval = 0                // changement de sens : arrêt net
        } else if gap > 0.45 {
            rate = 0; interval = 0                                              // nouvelle rotation : la vitesse de la molette est à réapprendre
        } else if gap > 0.004 {
            let instant = max(-80, min(80, ticks / gap))
            rate = rate == 0 ? instant : rate + (instant - rate) * 0.45
            interval = interval == 0 ? gap : interval + (gap - interval) * 0.45
        }
        last = time; since = 0
        remaining += ticks * Self.tickPixels * s.speed * Self.boost(rate, s)
    }

    /// Distance à parcourir pendant `dt` secondes.
    mutating func step(_ dt: Double) -> Double {
        if settings.style == .flow { return stepFlow(dt) }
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

    private mutating func stepFlow(_ dt: Double) -> Double {
        since += dt
        guard remaining != 0 else { velocity = 0; return 0 }
        if abs(remaining) < 0.5 { let r = remaining; remaining = 0; velocity = 0; return r }
        let s = settings
        let tail = 0.04 + s.inertia * 0.26                                    // arrêt : ce qui reste dû s'écoule avec cette constante de temps
        var target = remaining / tail
        if rate != 0 && since < max(0.12, interval * 1.7) {                   // molette en mouvement : on suit sa vitesse, sans dépasser ce qui est dû
            let wheel = rate * Self.tickPixels * s.speed * Self.boost(rate, s)
            if abs(wheel) < abs(target) { target = wheel }
        }
        let follow = min(1, dt / (0.004 + (1 - s.response) * 0.12))
        velocity += (target - velocity) * follow
        var out = velocity * dt
        if abs(out) >= abs(remaining) || out * remaining < 0 { out = remaining; velocity = 0 }
        remaining -= out
        return out
    }

    mutating func stop() { remaining = 0; velocity = 0; streak = 0; rate = 0; interval = 0 }
}
