// mMOUSE — présence : icône de barre de menus (menu ouvert sous l'icône par `socleShow`), Dock, les deux ou aucun.
import AppKit
import Carbon.HIToolbox

@MainActor
final class Presence: NSObject {
    static let shared = Presence()
    private var item: NSStatusItem?
    private var m: Model { Model.shared }

    func apply() {
        let a = m.config.app
        let dock = a.presence == .dock || a.presence == .both
        let bar = a.presence == .menubar || a.presence == .both
        // `--pilot` : essais pilotés en arrière-plan, l'appli doit être visible comme application ordinaire.
        let pilot = CommandLine.arguments.contains("--pilot")
        let policy: NSApplication.ActivationPolicy = pilot || (dock && !AppDelegate.isQuiet) ? .regular : .accessory
        if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
        if !bar { if let i = item { NSStatusBar.system.removeStatusItem(i); item = nil }; return }
        if item == nil { item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength) }
        guard let b = item?.button else { return }
        b.image = Self.silhouette(color: a.colorIcon)
        let battery = a.batteryInMenuBar ? m.current?.battery : nil
        b.title = battery.map { " \($0) %" } ?? ""
        b.imagePosition = battery == nil ? .imageOnly : .imageLeading
        b.toolTip = Brand.name
        item?.menu = nil
        b.target = self; b.action = #selector(clicked); b.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    /// Silhouette de souris, sans carré de fond : monochrome (modèle) ou rose.
    static func silhouette(color: Bool) -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            let p = NSBezierPath(roundedRect: NSRect(x: 4, y: 1.5, width: 10, height: 15), xRadius: 5, yRadius: 5.6)
            p.appendRect(NSRect(x: 8.25, y: 3.8, width: 1.5, height: 4))
            p.windingRule = .evenOdd
            (color ? NSColor(srgbRed: 0.957, green: 0.447, blue: 0.714, alpha: 1) : .black).setFill(); p.fill()
            return true
        }
        img.isTemplate = !color
        return img
    }

    @objc private func clicked() {
        guard let item else { return }
        m.refresh(); m.refreshLogi()
        item.socleShow(makeMenu())
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        @discardableResult
        func add(_ title: String, _ action: (() -> Void)?, key: String = "", mods: NSEvent.ModifierFlags = .command, on: Bool = false, to target: NSMenu? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action == nil ? nil : #selector(MenuAction.go), keyEquivalent: key)
            if let action { let t = MenuAction(action); i.target = t; i.representedObject = t } else { i.isEnabled = false }
            i.keyEquivalentModifierMask = mods; i.state = on ? .on : .off
            (target ?? menu).addItem(i); return i
        }
        add(L.t("menu.open"), { AppDelegate.shared?.showMain() }, key: "o")
        add(L.t(m.suspended ? "menu.resume" : "menu.suspend"), { self.m.suspended.toggle() }, key: "m", mods: [.control, .option, .command])
        menu.addItem(.separator())
        if let d = m.mice.first(where: \.connected) { add(d.name + (d.battery.map { " · \($0) %" } ?? ""), nil) }
        let here = Profiles.Context(device: m.deviceKey, app: m.frontApp)
        add(L.t("menu.profile", Profiles.matching(m.config, here).last?.name ?? L.t("side.allApps")), nil)
        if m.logi.installed {
            let parent = add(L.t(m.logi.running ? "logi.running" : "logi.blocked"), {})
            let sub = NSMenu(); sub.autoenablesItems = false; parent.submenu = sub
            if m.logi.running { add(L.t("logi.block"), { AppDelegate.shared?.showMain(); self.m.prompt = .block }, to: sub) }
            else { add(L.t("logi.restore"), { self.m.unblockLogi() }, to: sub) }
        }
        menu.addItem(.separator())
        let presence = add(L.t("menu.presence"), {})
        let sub = NSMenu(); sub.autoenablesItems = false; presence.submenu = sub
        for p in PresenceMode.allCases {
            add(L.t("presence.\(p.rawValue)"), { self.m.config.app.presence = p; if p == .none || p == .dock { AppDelegate.shared?.showMain() } }, on: m.config.app.presence == p, to: sub)
        }
        add(L.t("menu.atLogin"), { self.m.setService(!self.m.serviceInstalled) }, on: m.serviceInstalled)
        add(L.t("menu.settings"), { self.m.showSettings = true; AppDelegate.shared?.showMain() }, key: ",")
        add(L.t("upd.check"), { UpdateEngine.shared.checkNow() })
        menu.addItem(.separator())
        add(L.t("menu.about"), { About.show() })
        add(L.t("menu.quit"), { NSApp.terminate(nil) }, key: "q")
        return menu
    }
}

/// Raccourci de secours ⌃⌥⌘M (suspend ou reprend), actif même sans fenêtre.
enum HotKey {
    /// Position de la touche qui écrit ce caractère dans la disposition active (le M d'un clavier AZERTY n'est pas celui d'un QWERTY).
    static func keyCode(for wanted: String, fallback: Int) -> Int {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return fallback }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        return data.withUnsafeBytes { buffer -> Int in
            guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return fallback }
            for code in 0..<128 {
                var dead: UInt32 = 0, length = 0, chars = [UniChar](repeating: 0, count: 4)
                UCKeyTranslate(layout, UInt16(code), UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, 4, &length, &chars)
                if length == 1, String(utf16CodeUnits: chars, count: 1) == wanted { return code }
            }
            return fallback
        }
    }

    @MainActor static func register() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { Model.shared.suspended.toggle() }
            return noErr
        }, 1, &spec, nil, nil)
        var ref: EventHotKeyRef?
        RegisterEventHotKey(UInt32(keyCode(for: "m", fallback: kVK_ANSI_M)), UInt32(controlKey | optionKey | cmdKey),
                            EventHotKeyID(signature: OSType(0x6D4D4F55), id: 1), GetApplicationEventTarget(), 0, &ref)
    }
}
