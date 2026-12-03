// mMOUSE — quel réglage s'applique : écran, puis appli, puis souris, puis général. La règle la plus précise l'emporte.
import Foundation

enum Profiles {
    struct Context: Hashable { var device = "", app = "", screen = "" }

    static func base(_ c: Config, _ device: String) -> Profile { c.mice[device] ?? c.general }

    /// Profils d'appli valables ici, du moins précis au plus précis.
    static func matching(_ c: Config, _ x: Context) -> [AppProfile] {
        func weight(_ p: AppProfile) -> Int { (p.screen != nil ? 2 : 0) + (p.mouse != nil ? 1 : 0) }
        return c.apps.filter { p in
            p.enabled && p.app == x.app && (p.mouse == nil || p.mouse == x.device) && (p.screen == nil || p.screen == x.screen)
        }.sorted { weight($0) < weight($1) }
    }

    static func effective(_ c: Config, _ x: Context) -> Profile {
        var p = base(c, x.device)
        for a in matching(c, x) { a.rules.apply(to: &p) }
        return p
    }

    /// Tous les réglages qui peuvent s'appliquer : sert à savoir quels événements écouter.
    static func every(_ c: Config) -> [Profile] {
        let bases = [c.general] + Array(c.mice.values)
        return bases + c.apps.filter(\.enabled).map { a in var p = c.general; a.rules.apply(to: &p); return p }
    }
}

extension Rules {
    func apply(to p: inout Profile) {
        if let v = vertical { p.scroll.vertical = v }
        if let v = horizontal { p.scroll.horizontal = v }
        if let v = shift { p.scroll.shift = v }
        if let v = command { p.scroll.command = v }
        if let v = option { p.scroll.option = v }
        if let v = control { p.scroll.control = v }
        if let v = pointer { p.pointer = v }
        for (k, v) in buttons ?? [:] { p.buttons[k] = v }
    }
    var count: Int {
        [vertical != nil, horizontal != nil, shift != nil, command != nil, option != nil, control != nil, pointer != nil].filter { $0 }.count + (buttons?.count ?? 0)
    }
}
