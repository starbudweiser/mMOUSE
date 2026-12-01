// mMOUSE — exécution des actions : touches, bureaux, média. Les événements créés ici sont marqués pour ne pas être retraités.
import AppKit
import ApplicationServices

enum Actions {
    static let mark: Int64 = 0x6D4D4F55   // « mMOU »

    static func post(_ e: CGEvent?) {
        e?.setIntegerValueField(.eventSourceUserData, value: mark)
        e?.post(tap: .cghidEventTap)
    }
    static func key(_ code: CGKeyCode, _ flags: CGEventFlags) {
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
            e?.flags = flags; post(e)
        }
    }
    private static func media(_ type: Int32) {
        for down in [true, false] {
            let state = down ? 0xA : 0xB
            let data = Int((type << 16) | Int32(state << 8))
            let e = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                                       timestamp: 0, windowNumber: 0, context: nil, subtype: 8, data1: data, data2: -1)
            post(e?.cgEvent)
        }
    }
    private static func dock(_ name: String) {
        typealias Send = @convention(c) (CFString, Int32) -> Void
        guard let s = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CoreDockSendNotification") else { return }
        unsafeBitCast(s, to: Send.self)(name as CFString, 0)
    }
    private static func click(_ button: CGMouseButton, _ down: CGEventType, _ up: CGEventType, at point: CGPoint) {
        for t in [down, up] { post(CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: point, mouseButton: button)) }
    }

    static func run(_ a: ButtonAction, at point: CGPoint) {
        let arrows: CGEventFlags = [.maskControl, .maskSecondaryFn, .maskNumericPad]
        switch a.kind {
        case .original, .none: break
        case .back: key(33, .maskCommand)                 // ⌘ [ (position physique)
        case .forward: key(30, .maskCommand)              // ⌘ ]
        case .missionControl: dock("com.apple.expose.awake")
        case .appExpose: dock("com.apple.expose.front.awake")
        case .showDesktop: dock("com.apple.showdesktop.awake")
        case .launchpad: dock("com.apple.launchpad.toggle")
        case .spaceLeft: key(123, arrows)
        case .spaceRight: key(124, arrows)
        case .playPause: media(16)
        case .nextTrack: media(17)
        case .previousTrack: media(18)
        case .volumeUp: media(0)
        case .volumeDown: media(1)
        case .mute: media(7)
        case .brightnessUp: media(2)
        case .brightnessDown: media(3)
        case .leftClick: click(.left, .leftMouseDown, .leftMouseUp, at: point)
        case .rightClick: click(.right, .rightMouseDown, .rightMouseUp, at: point)
        case .middleClick: click(.center, .otherMouseDown, .otherMouseUp, at: point)
        case .keystroke: if let c = a.keyCode { key(CGKeyCode(c), CGEventFlags(rawValue: a.flags ?? 0)) }
        }
    }
}
