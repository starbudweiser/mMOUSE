// mMOUSE — calculs purs du défilement (sans système, testés par `--selftest`).
import Foundation

struct WheelModifiers: Equatable { var shift = false, command = false, option = false, control = false }

enum ScrollOutput: Equatable {
    /// Événement d'origine, éventuellement inversé axe par axe.
    case keep(reverseVertical: Bool, reverseHorizontal: Bool)
    /// Nouvel événement en lignes ou en pixels (v : vertical, h : horizontal).
    case replace(v: Int, h: Int, pixels: Bool, clearFlag: WheelModifier?)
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
        let pixels = main.mode == .pixels
        func amount(_ delta: Int, _ axis: ScrollAxis) -> Int {
            guard delta != 0 else { return 0 }
            let sign = delta.signum() * (axis.reverse ? -1 : 1)
            var n: Int
            switch axis.mode {
            case .system: n = pixels ? abs(delta) * 10 : abs(delta)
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
