// mMOUSE — réglages enregistrés (JSON versionné). Par défaut tout est neutre : rien ne change tant qu'on n'a rien réglé.
import Foundation

enum ScrollMode: String, Codable, CaseIterable { case system, lines, pixels, smooth }
enum WheelModifier: String, Codable, CaseIterable { case none, horizontal, zoom, precise, fast }
enum SmoothPreset: String, Codable, CaseIterable { case soft, natural, quick, custom }
/// Algorithme du défilement fluide : `impulse` rejoue chaque cran en glissade ; `flow` suit la vitesse de la molette, sans à-coup par cran.
enum SmoothStyle: String, Codable, CaseIterable { case impulse, flow }

/// Défilement fluide : la page glisse puis ralentit après chaque cran.
struct Smooth: Codable, Equatable {
    var preset = SmoothPreset.natural
    var response = 0.45          // 0 (mou) à 1 (immédiat)
    var speed = 1.2              // distance par cran
    var acceleration = 0.8       // gain des crans rapprochés
    var inertia = 0.65           // longueur de la glissade
    var style = SmoothStyle.impulse

    static func preset(_ p: SmoothPreset) -> Smooth {
        switch p {
        case .soft: return Smooth(preset: p, response: 0.25, speed: 1.0, acceleration: 0.5, inertia: 0.8)
        case .quick: return Smooth(preset: p, response: 0.8, speed: 1.4, acceleration: 1.0, inertia: 0.35)
        case .natural, .custom: return Smooth(preset: p)
        }
    }
}

struct ScrollAxis: Codable, Equatable {
    var mode = ScrollMode.system
    var lines = 3
    var pixels = 40
    var reverse = false
    var smooth = Smooth()
    var noBounce = true          // fluide : pas de phases, donc pas de rebond élastique en fin de page (il rend la molette « morte » au bord)
    var gain = 1                 // système : multiplie chaque cran (1 à 10) ; la molette latérale de beaucoup de souris est très lente

    /// Molette latérale : crans plus petits et plus lents que ceux de la molette principale, donc fluide continu et plus ample.
    static let horizontalDefault = ScrollAxis(smooth: Smooth(speed: 2.4, style: .flow))
}

struct ScrollSettings: Codable, Equatable {
    var vertical = ScrollAxis()
    var horizontal = ScrollAxis.horizontalDefault
    var shift = WheelModifier.none
    var command = WheelModifier.none
    var option = WheelModifier.none
    var control = WheelModifier.none
}

struct PointerSettings: Codable, Equatable {
    var custom = false                 // faux : mMOUSE ne touche pas au pointeur
    var disableAcceleration = false
    var speed = 0.69                   // valeur « HIDMouseAcceleration », 0 à 3
    var sensitivity = 1600             // 400 à 3200 ; 1600 = valeur de macOS
}

/// Pointeur en défilement et confort.
struct Comfort: Codable, Equatable {
    var dragScroll = false             // faire défiler en déplaçant la souris
    var dragButton = 2                 // numéro CGEvent du bouton à maintenir
    var dragSpeed = 1.0
    var focusFollows = false           // la fenêtre survolée prend le focus
    var debounce = false               // ignorer les doubles clics parasites
    var debounceMs = 30
}

enum ActionKind: String, Codable, CaseIterable {
    case original, back, forward, missionControl, appExpose, spaceLeft, spaceRight, showDesktop, launchpad
    case playPause, nextTrack, previousTrack, volumeUp, volumeDown, mute, brightnessUp, brightnessDown
    case leftClick, rightClick, middleClick, keystroke, script, shortcut, nextDPI, none
}

struct ButtonAction: Codable, Equatable {
    var kind = ActionKind.original
    var keyCode: Int? = nil
    var flags: UInt64? = nil
    var label: String? = nil
    var path: String? = nil            // fichier de script ou nom du Raccourci
}

enum Trigger: String, CaseIterable { case short, long, double, hold }
enum Direction: String, CaseIterable { case up, down, left, right }
enum WheelGesture: String, Codable, CaseIterable { case none, volume, tabs, zoom, spaces, horizontal, brightness }

struct Chord: Codable, Equatable {
    var a: String                      // clés d'action des deux boutons
    var b: String
    var action = ButtonAction(kind: .none)
    func joins(_ x: String, _ y: String) -> Bool { (a == x && b == y) || (a == y && b == x) }
}

struct Gestures: Codable, Equatable {
    var drag: [String: [String: ButtonAction]] = [:]   // bouton → direction → action
    var distance = 50
    var chords: [Chord] = []
    var wheel: [String: WheelGesture] = [:]
}

/// Place d'une commande sur le dessin : repère connu ou point libre ; vue vide : retirée du dessin à la main.
struct Place: Codable, Equatable {
    var spot: String? = nil
    var v = ""
    var x = 0.0
    var y = 0.0
}

/// Ce qu'on a réglé sur le dessin d'une souris : forme, emplacements et noms.
struct DeviceLayout: Codable, Equatable {
    var shape: String? = nil
    var places: [String: Place]? = nil
    var names: [String: String]? = nil
}

struct Profile: Codable, Equatable {
    var scroll = ScrollSettings()
    var pointer = PointerSettings()
    var comfort = Comfort()
    var gestures = Gestures()
    var buttons: [String: ButtonAction] = [:]          // clé : `Profile.slot` (bouton, déclencheur, touches)

    /// Bouton 3 : « 3 » (court), « 3#long », « 3@1048576#double » (avec ⌘).
    static func slot(_ key: String, _ trigger: Trigger = .short, modifiers: UInt64 = 0) -> String {
        key + (modifiers == 0 ? "" : "@\(modifiers)") + (trigger == .short ? "" : "#\(trigger.rawValue)")
    }
    func assigned(_ key: String, _ trigger: Trigger = .short, modifiers: UInt64 = 0) -> ButtonAction? { buttons[Self.slot(key, trigger, modifiers: modifiers)] }
    func action(_ key: String, _ trigger: Trigger = .short, modifiers: UInt64 = 0) -> ButtonAction { assigned(key, trigger, modifiers: modifiers) ?? ButtonAction() }
    mutating func set(_ key: String, _ a: ButtonAction, _ trigger: Trigger = .short, modifiers: UInt64 = 0) {
        // Le clic gauche seul n'est jamais réaffecté.
        if key == "0" { return }
        buttons[Self.slot(key, trigger, modifiers: modifiers)] = a == ButtonAction() ? nil : a
    }
    mutating func clear(_ key: String) {
        buttons = buttons.filter { $0.key != key && !$0.key.hasPrefix(key + "@") && !$0.key.hasPrefix(key + "#") }
        gestures.drag[key] = nil; gestures.wheel[key] = nil
        gestures.chords.removeAll { $0.a == key || $0.b == key }
    }
}

/// Ce qu'un profil d'appli remplace : un champ absent vient du profil de la souris.
struct Rules: Codable, Equatable {
    var vertical: ScrollAxis? = nil
    var horizontal: ScrollAxis? = nil
    var shift: WheelModifier? = nil
    var command: WheelModifier? = nil
    var option: WheelModifier? = nil
    var control: WheelModifier? = nil
    var pointer: PointerSettings? = nil
    var buttons: [String: ButtonAction]? = nil
}

struct AppProfile: Codable, Equatable, Identifiable {
    var app = ""                       // identifiant de l'appli (bundle id)
    var name = ""
    /// Une appli peut avoir un profil par souris ou par écran.
    var id: String { app + "|" + (mouse ?? "") + "|" + (screen ?? "") }
    var enabled = true
    var mouse: String? = nil           // nil : toutes les souris
    var screen: String? = nil          // nil : tous les écrans
    var rules = Rules()
}

/// Réglages écrits dans une souris Logitech ; nil : mMOUSE n'y touche pas.
struct Hardware: Codable, Equatable {
    var dpi: Int? = nil
    var hiRes: Bool? = nil
    var invert: Bool? = nil
    var controls: [String: ButtonAction] = [:]         // identifiant de commande (hexa) → action ; absent : comme dans Boutons
    var warnLow = true
}

enum PresenceMode: String, Codable, CaseIterable { case menubar, dock, both, none }
enum LogiScope: String, Codable { case mice, all }
enum LogiWhen: String, Codable, CaseIterable { case mouseConnected, whileRunning, manual }
enum ThemeChoice: String, Codable, CaseIterable { case dark, sand, auto }

struct AppSettings: Codable, Equatable {
    var setupDone = false
    var presence = PresenceMode.menubar
    var colorIcon = false
    var closeToTray = true
    var minimizeToTray = true
    var batteryInMenuBar = false
    var keepAlive = true
    var startHidden = true
    var logiScope = LogiScope.all                      // « souris seulement » reste à prouver
    var logiWhen = LogiWhen.manual                     // jamais de blocage sans choix explicite
    var theme = ThemeChoice.dark
    var language = "auto"
    var legibleFont = false                            // police Atkinson Hyperlegible Next au lieu de celle du système
    var zoom = 1.0                                     // taille de toute l'interface (`Zoom.levels`)
    var autoUpdate = true
}

struct Config: Codable, Equatable {
    var version = 1
    var general = Profile()                            // souris sans réglages propres
    var mice: [String: Profile] = [:]                  // réglages souris par souris (« VVVV:PPPP »)
    var apps: [AppProfile] = []
    var hardware: [String: Hardware] = [:]
    var devices: [String: [Signal]] = [:]              // commandes détectées, souris par souris
    var layout: [String: DeviceLayout] = [:]
    var app = AppSettings()

    static var folder: URL {
        let dev = (Bundle.main.bundleIdentifier ?? "").hasSuffix(".dev")
        let base = ProcessInfo.processInfo.environment["MMOUSE_DATA"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(dev ? "mMOUSE DEV" : "mMOUSE")
        return base
    }
    static var file: URL { folder.appendingPathComponent("config.json") }

    private static func object<T: Encodable>(_ value: T) -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(value))) as? [String: Any] ?? [:]
    }

    static func decode(_ data: Data) -> Config? {
        // Un champ absent (ancienne version) reprend sa valeur par défaut.
        guard let given = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              given["version"] != nil, given["general"] != nil else { return nil }
        var all = merge(object(Config()), given)
        if let mice = all["mice"] as? [String: [String: Any]] { all["mice"] = mice.mapValues { merge(object(Profile()), $0) } }
        if let hardware = all["hardware"] as? [String: [String: Any]] { all["hardware"] = hardware.mapValues { merge(object(Hardware()), $0) } }
        if let apps = all["apps"] as? [[String: Any]] {
            all["apps"] = apps.map { raw -> [String: Any] in
                var p = merge(object(AppProfile()), raw)
                var rules = p["rules"] as? [String: Any] ?? [:]
                for key in ["vertical", "horizontal"] { if let a = rules[key] as? [String: Any] { rules[key] = merge(object(key == "horizontal" ? ScrollAxis.horizontalDefault : ScrollAxis()), a) } }
                if let a = rules["pointer"] as? [String: Any] { rules["pointer"] = merge(object(PointerSettings()), a) }
                p["rules"] = rules
                return p
            }
        }
        guard let merged = try? JSONSerialization.data(withJSONObject: all) else { return nil }
        return try? JSONDecoder().decode(Config.self, from: merged)
    }
    private static func merge(_ base: [String: Any], _ over: [String: Any]) -> [String: Any] {
        var out = base
        for (k, v) in over {
            if let b = base[k] as? [String: Any], let o = v as? [String: Any] { out[k] = merge(b, o) } else { out[k] = v }
        }
        return out
    }
    func encoded() -> Data {
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? e.encode(self)) ?? Data()
    }
    static func load() -> Config {
        guard let d = try? Data(contentsOf: file) else { return Config() }
        if let c = decode(d) { return c }
        // Fichier illisible : on le met de côté au lieu de l'écraser.
        try? FileManager.default.removeItem(at: folder.appendingPathComponent("config.illisible.json"))
        try? FileManager.default.moveItem(at: file, to: folder.appendingPathComponent("config.illisible.json"))
        return Config()
    }
    func save() {
        let fm = FileManager.default
        try? fm.createDirectory(at: Self.folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? encoded().write(to: Self.file, options: .atomic)
        // Les réglages (chemins de scripts, applis) ne regardent que leur propriétaire.
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: Self.file.path)
    }
}
