// mMOUSE — ce qu'une souris envoie quand on actionne une commande : bouton, touches de clavier, molette horizontale,
// commande média. mMOUSE apprend ces signaux souris par souris, puis les remplace.
import Carbon.HIToolbox
import CoreGraphics

struct Signal: Codable, Hashable {
    enum Kind: String, Codable {
        case button        // bouton de souris (code : numéro CGEvent, 1 = droit)
        case key           // touche de clavier envoyée par la souris (code : touche macOS)
        case pan           // molette horizontale (code : sens, +1 ou -1)
        case media         // touche média comprise par macOS (code : type NX)
        case consumer      // commande que macOS ignore, lue directement sur la souris (code : usage HID)
    }
    var kind: Kind
    var code: Int
    var modifiers: UInt64 = 0

    /// Identité de la commande sur sa souris (clé des emplacements et des noms).
    var id: String { "\(kind.rawValue):\(code):\(modifiers)" }

    static let modifierMask: UInt64 = CGEventFlags([.maskCommand, .maskControl, .maskAlternate, .maskShift]).rawValue
    static func button(_ n: Int) -> Signal { Signal(kind: .button, code: n) }
    static func key(_ code: Int, _ flags: CGEventFlags) -> Signal { Signal(kind: .key, code: code, modifiers: flags.rawValue & modifierMask) }

    /// Clé de l'action dans le profil. Les boutons de souris gardent leur numéro (réglages communs) ; le reste est propre à la souris.
    func actionKey(_ device: String) -> String {
        kind == .button ? String(code) : "\(device)|\(kind.rawValue):\(code):\(modifiers)"
    }
    /// Vrai si le remplacer demande de lire les événements de clavier ou média.
    static func needsKeyboard(_ actionKeys: [String]) -> Bool { actionKeys.contains { $0.contains("|key:") || $0.contains("|media:") } }
    static let defaults: [Signal] = [1, 2, 3, 4].map { .button($0) }
}

/// Nom lisible d'une combinaison envoyée par la souris (« ⌃ → », « ⌘ Pavé − »).
enum KeyName {
    static func modifiers(_ raw: UInt64) -> String {
        let f = CGEventFlags(rawValue: raw)
        return [(CGEventFlags.maskControl, "⌃ "), (.maskAlternate, "⌥ "), (.maskShift, "⇧ "), (.maskCommand, "⌘ ")].filter { f.contains($0.0) }.map(\.1).joined()
    }
    static let special: [Int: String] = [36: "↩", 48: "⇥", 49: "␣", 51: "⌫", 53: "esc", 117: "⌦", 115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
                                         123: "←", 124: "→", 125: "↓", 126: "↑", 69: "Num+", 78: "Num−", 67: "Num×", 75: "Num÷", 76: "Num↩",
                                         122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
                                         105: "F13", 107: "F14", 113: "F15"]
    static func key(_ code: Int) -> String {
        if let s = special[code] { return s }
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return "#\(code)" }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        return data.withUnsafeBytes { buffer -> String in
            guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return "#\(code)" }
            var dead: UInt32 = 0, length = 0, chars = [UniChar](repeating: 0, count: 4)
            UCKeyTranslate(layout, UInt16(code), UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, 4, &length, &chars)
            let s = String(utf16CodeUnits: chars, count: length).trimmingCharacters(in: .whitespacesAndNewlines)
            return s.isEmpty ? "#\(code)" : s.uppercased()
        }
    }
}

/// Appareil à l'origine d'un événement (API privée, vérifiée sur macOS 27). Sert à ne jamais toucher au clavier.
enum SourceID {
    private typealias Copy = @convention(c) (CGEvent) -> Unmanaged<AnyObject>?
    private typealias Sender = @convention(c) (AnyObject) -> UInt64
    private static let copy = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGEventCopyIOHIDEvent").map { unsafeBitCast($0, to: Copy.self) }
    private static let sender = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "IOHIDEventGetSenderID").map { unsafeBitCast($0, to: Sender.self) }
    static func of(_ event: CGEvent) -> UInt64? {
        guard let copy, let sender, let hid = copy(event)?.takeRetainedValue() else { return nil }
        return sender(hid)
    }
}
