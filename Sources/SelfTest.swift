// mMOUSE — essais des calculs et des formats, sans aucun effet sur le système (`mMOUSE --selftest`).
import CoreGraphics
import Foundation

enum SelfTest {
    static func run() -> Int32 {
        var failed = 0, total = 0
        func check(_ ok: Bool, _ name: String) { total += 1; if !ok { failed += 1; print("ÉCHEC : \(name)") } }
        let none = WheelModifiers()

        var s = ScrollSettings()
        check(Engine.scrollIsNeutral(s), "réglages par défaut neutres")
        check(Engine.scroll(v: 2, h: 0, modifiers: none, settings: s) == .keep(reverseVertical: false, reverseHorizontal: false), "système : intact")
        s.vertical.reverse = true
        check(Engine.scroll(v: 2, h: 0, modifiers: none, settings: s) == .keep(reverseVertical: true, reverseHorizontal: false), "système inversé")
        s.vertical.mode = .lines; s.vertical.lines = 3
        check(Engine.scroll(v: 5, h: 0, modifiers: none, settings: s) == .replace(v: -3, h: 0, pixels: false, clearFlag: nil), "lignes inversées")
        check(Engine.scroll(v: -1, h: 0, modifiers: none, settings: s) == .replace(v: 3, h: 0, pixels: false, clearFlag: nil), "lignes, sens opposé")
        s.vertical.mode = .pixels; s.vertical.pixels = 40; s.vertical.reverse = false
        check(Engine.scroll(v: 1, h: 0, modifiers: none, settings: s) == .replace(v: 40, h: 0, pixels: true, clearFlag: nil), "pixels")
        s = ScrollSettings(); s.shift = .horizontal; s.horizontal.mode = .lines; s.horizontal.lines = 2
        check(Engine.scroll(v: 1, h: 0, modifiers: WheelModifiers(shift: true), settings: s) == .replace(v: 0, h: 2, pixels: false, clearFlag: .horizontal), "⇧ horizontal")
        check(Engine.scroll(v: 0, h: 1, modifiers: WheelModifiers(shift: true), settings: s) == .replace(v: 0, h: 2, pixels: false, clearFlag: .horizontal), "⇧ déjà basculé par macOS")
        s = ScrollSettings(); s.command = .zoom
        check(Engine.scroll(v: -3, h: 0, modifiers: WheelModifiers(command: true), settings: s) == .zoom(-1), "⌘ zoom")
        check(Engine.scroll(v: 1, h: 0, modifiers: none, settings: s) == .replace(v: 1, h: 0, pixels: false, clearFlag: nil) || Engine.scroll(v: 1, h: 0, modifiers: none, settings: s) == .keep(reverseVertical: false, reverseHorizontal: false), "sans ⌘ : normal")
        s = ScrollSettings(); s.vertical.mode = .lines; s.vertical.lines = 8; s.option = .precise; s.control = .fast
        check(Engine.scroll(v: 1, h: 0, modifiers: WheelModifiers(option: true), settings: s) == .replace(v: 2, h: 0, pixels: false, clearFlag: .precise), "précis")
        check(Engine.scroll(v: 1, h: 0, modifiers: WheelModifiers(control: true), settings: s) == .replace(v: 24, h: 0, pixels: false, clearFlag: .fast), "rapide")

        check(Engine.resolution(forSensitivity: 1600) == 400 * 65536, "sensibilité neutre")
        check(Engine.resolution(forSensitivity: 3200) == 200 * 65536, "sensibilité double")

        var p = Profile(); p.set("0", ButtonAction(kind: .none)); p.set("3", ButtonAction(kind: .back))
        check(p.buttons["0"] == nil, "clic gauche jamais réaffecté")
        check(p.action(Signal.button(3).actionKey("A:B")).kind == .back && p.action("4").kind == .original, "affectations")
        p.set("3", ButtonAction()); check(p.buttons.isEmpty, "retour à l'origine")

        // Signaux détectés : une touche envoyée par une souris est propre à cette souris, les repères de pavé et de fonction sont ignorés.
        let arrow = Signal.key(124, [.maskControl, .maskNumericPad, .maskSecondaryFn])
        check(arrow == Signal.key(124, .maskControl) && arrow.actionKey("1111:0001") != arrow.actionKey("2222:0002"), "touche propre à la souris")
        check(Signal.needsKeyboard([arrow.actionKey("A:B")]) && !Signal.needsKeyboard(["3", Signal(kind: .pan, code: 1).actionKey("A:B")]), "clavier lu seulement si nécessaire")
        check(KeyName.modifiers(arrow.modifiers) + KeyName.key(arrow.code) == "⌃ →", "nom d'une combinaison")
        check(HIDListener.handledByMacOS.contains(0x238) && !HIDListener.handledByMacOS.contains(0x224), "commandes lues sur la souris")

        var c = Config(); c.general = p; c.general.scroll.vertical.reverse = true; c.app.theme = .sand
        c.devices = ["1111:0001": [.button(2), arrow, Signal(kind: .pan, code: -1)]]
        check(Config.decode(c.encoded()) == c, "aller-retour de la configuration")
        let partial = Data(#"{"version":1,"general":{"scroll":{"vertical":{"reverse":true}}}}"#.utf8)
        let d = Config.decode(partial)
        check(d?.general.scroll.vertical.reverse == true && d?.general.scroll.vertical.lines == 3 && d?.app == AppSettings(), "champs absents")
        check(Config.decode(Data(#"{"autre":1}"#.utf8)) == nil, "fichier étranger refusé")
        check(AppSettings().logiWhen == .manual && !Profile().pointer.custom, "rien d'actif par défaut")

        check(LogiBlocker.decision(when: .manual, logiMouseConnected: true, running: true, blockedByUs: false) == nil, "à la main")
        check(LogiBlocker.decision(when: .mouseConnected, logiMouseConnected: true, running: true, blockedByUs: false) == true, "souris connectée")
        check(LogiBlocker.decision(when: .mouseConnected, logiMouseConnected: false, running: false, blockedByUs: true) == false, "souris débranchée")
        check(LogiBlocker.decision(when: .mouseConnected, logiMouseConnected: false, running: false, blockedByUs: false) == nil, "arrêté par un autre : laissé")

        let agent = ServiceAgent.plist(executable: "/x/mMOUSE", keepAlive: true, hidden: true)
        check(agent["ProgramArguments"] as? [String] == ["/x/mMOUSE", "--service"] && agent["KeepAlive"] != nil, "agent de session")
        check(ServiceAgent.plist(executable: "/x", keepAlive: false, hidden: false)["KeepAlive"] == nil, "agent sans relance")

        let bt = Data(#"{"SPBluetoothDataType":[{"device_connected":[{"A":{"device_minorType":"Mouse","device_batteryLevelMain":"80%","device_vendorID":"0x2222","device_productID":"0x0002"}}],"device_not_connected":[{"B":{"device_minorType":"Keyboard"}},{"C":{"device_minorType":"Mouse"}}]}]}"#.utf8)
        let paired = Bluetooth.parse(bt)
        check(paired.count == 2 && paired.first?.battery == 80 && paired.first?.identifier == "2222:0002", "lecture Bluetooth")
        let merged = Bluetooth.merge(live: [Mouse(name: "A", connected: true)], paired: paired)
        check(merged.map(\.name) == ["A", "C"] && merged[0].battery == 80 && !merged[1].connected, "liste des souris")

        // Inversion d'un vrai événement de molette (créé, jamais envoyé).
        if let e = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 2, wheel1: 3, wheel2: -2, wheel3: 0) {
            let point = e.getIntegerValueField(.scrollWheelEventPointDeltaAxis1), fixed = e.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
            EventTap.reverse(e, vertical: true, horizontal: false)
            check(e.getIntegerValueField(.scrollWheelEventDeltaAxis1) == -3, "inversion : lignes")
            check(e.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == -point && e.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1) == -fixed, "inversion : points")
            check(e.getIntegerValueField(.scrollWheelEventDeltaAxis2) == -2, "inversion : autre axe intact")
        } else { check(false, "création d'un événement") }

        let problems = L.problems()
        check(problems.isEmpty, "langues : \(problems.joined(separator: ", "))")

        print(failed == 0 ? "OK : \(total) essais, \(L.table.count) textes × 4 langues" : "\(failed) échec(s) sur \(total)")
        return failed == 0 ? 0 : 1
    }
}
