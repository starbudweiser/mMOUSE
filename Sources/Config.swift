// mMOUSE — réglages enregistrés (JSON versionné). Par défaut tout est neutre : rien ne change tant qu'on n'a rien réglé.
import Foundation

enum ScrollMode: String, Codable, CaseIterable { case system, lines, pixels }
enum WheelModifier: String, Codable, CaseIterable { case none, horizontal, zoom, precise, fast }

struct ScrollAxis: Codable, Equatable {
    var mode = ScrollMode.system
    var lines = 3
    var pixels = 40
    var reverse = false
}

struct ScrollSettings: Codable, Equatable {
    var vertical = ScrollAxis()
    var horizontal = ScrollAxis()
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

enum ActionKind: String, Codable {
    case original, back, forward, missionControl, appExpose, spaceLeft, spaceRight, showDesktop, launchpad
    case playPause, nextTrack, previousTrack, volumeUp, volumeDown, mute, brightnessUp, brightnessDown
    case leftClick, rightClick, middleClick, keystroke, none
}

struct ButtonAction: Codable, Equatable {
    var kind = ActionKind.original
    var keyCode: Int? = nil
    var flags: UInt64? = nil
    var label: String? = nil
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
    var buttons: [String: ButtonAction] = [:]          // clé : `Signal.actionKey` (numéro de bouton, ou souris et signal)

    func action(_ key: String) -> ButtonAction { buttons[key] ?? ButtonAction() }
    mutating func set(_ key: String, _ a: ButtonAction) { if key == "0" { return }; buttons[key] = a == ButtonAction() ? nil : a }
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
    var autoUpdate = true
}

struct Config: Codable, Equatable {
    var version = 1
    var general = Profile()
    var devices: [String: [Signal]] = [:]              // commandes détectées, souris par souris (« VVVV:PPPP »)
    var layout: [String: DeviceLayout] = [:]
    var app = AppSettings()

    static var folder: URL {
        let dev = (Bundle.main.bundleIdentifier ?? "").hasSuffix(".dev")
        let base = ProcessInfo.processInfo.environment["MMOUSE_DATA"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(dev ? "mMOUSE DEV" : "mMOUSE")
        return base
    }
    static var file: URL { folder.appendingPathComponent("config.json") }

    static func decode(_ data: Data) -> Config? {
        // Un champ absent (ancienne version) reprend sa valeur par défaut.
        guard let given = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              given["version"] != nil, given["general"] != nil,
              let base = try? JSONSerialization.jsonObject(with: JSONEncoder().encode(Config())) as? [String: Any],
              let merged = try? JSONSerialization.data(withJSONObject: merge(base, given)) else { return nil }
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
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try? encoded().write(to: Self.file, options: .atomic)
    }
}
