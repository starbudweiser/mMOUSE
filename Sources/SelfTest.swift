// mMOUSE — essais des calculs et des formats, sans aucun effet sur le système (`mMOUSE --selftest`).
import AppKit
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

        // Molette latérale : multiplicateur de cran, seulement quand l'axe est laissé au système.
        s = ScrollSettings(); s.horizontal.gain = 3
        check(!Engine.scrollIsNeutral(s) && Engine.gain(s.horizontal) == 3 && Engine.gain(s.vertical) == 1, "sensibilité horizontale : réglage actif")
        check(Engine.scroll(v: 0, h: 1, modifiers: none, settings: s) == .keep(reverseVertical: false, reverseHorizontal: false), "sensibilité : événement gardé, multiplié à l'envoi")
        s.command = .horizontal
        check(Engine.scroll(v: 1, h: 0, modifiers: WheelModifiers(command: true), settings: s) == .replace(v: 0, h: 3, pixels: false, clearFlag: .horizontal), "sensibilité avec modificateur")
        s.horizontal.gain = 99; check(Engine.gain(s.horizontal) == 10, "sensibilité plafonnée à 10")
        s.horizontal.gain = 0; check(Engine.gain(s.horizontal) == 1, "sensibilité jamais sous 1")
        s.horizontal.gain = 4; s.horizontal.mode = .lines; check(Engine.gain(s.horizontal) == 1, "sensibilité ignorée hors mode système")
        if let w = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 2, wheel1: 2, wheel2: 1, wheel3: 0) {
            let p0 = w.getIntegerValueField(.scrollWheelEventPointDeltaAxis2), v0 = w.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
            EventTap.amplify(w, vertical: 1, horizontal: 3)
            check(w.getIntegerValueField(.scrollWheelEventDeltaAxis2) == 3 && w.getIntegerValueField(.scrollWheelEventDeltaAxis1) == 2, "molette amplifiée : lignes")
            check(w.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == p0 * 3 && w.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == v0, "molette amplifiée : points")
        } else { check(false, "événement de molette de test") }
        let gained = Config.decode(Data(#"{"version":1,"general":{"scroll":{"horizontal":{"gain":4}}}}"#.utf8))
        check(gained?.general.scroll.horizontal.gain == 4 && gained?.general.scroll.vertical.gain == 1, "sensibilité lue dans la configuration")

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
        check(Mouse(name: "LIFT", vendorID: 0x046D, productID: 0xB031).isLogitechMouse && !Mouse(name: "Viper", vendorID: 0x1532).isLogitechMouse, "souris Logitech reconnue")
        check(!Mouse(name: "MX Dialpad", vendorID: 0x046D, productID: 0xBC00).isLogitechMouse
              && !Mouse(name: "MX Dialpad", vendorID: 0x046D, productID: 0xC548).isLogitechMouse, "molette d'appoint : Logi Options+ laissé")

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

        // Dessins : tous chargés, tracés lisibles, noms de repères traduits, signaux connus rattachés à un repère.
        check(Drawings.all.count >= 14 && Drawings.find("right") != nil, "dessins chargés")
        check(Drawings.all.allSatisfy { d in (d.top + d.side + d.spots.flatMap(\.part)).allSatisfy { !SVGPath.path($0).isEmpty } }, "tracés lisibles")
        check(Drawings.all.allSatisfy { d in d.spots.allSatisfy { L.table[$0.label] != nil } && (d.model || L.table[d.name] != nil) }, "noms des repères")
        check(Drawings.all.allSatisfy { d in d.signals.values.allSatisfy { d.spot($0) != nil } }, "signaux rattachés")
        check(SVGPath.parse("M10 10h5v5q-2 2 -5 0Z").boundingRect.maxX == 15 && SVGPath.parse("M0 0 10 0 10 10").boundingRect.height == 10, "tracé relatif et répété")
        check(Drawings.match("Acme MX Master 3").id == "thumbrest" && Drawings.match("Wireless Mouse").id == "right", "forme d'après le nom")

        // Fiches : cohérentes avec les dessins, identifiants uniques, chaque nom mène au bon dessin.
        let cards = Cards.all
        check(cards.count >= 200, "fiches chargées")
        for card in cards {
            let ids = Set(Drawings.find(card.drawing)?.spots.map(\.id) ?? [])
            check(!ids.isEmpty && card.missing.isSubset(of: ids) && !card.missing.contains("lc"), "fiche « \(card.title) » : dessin et commandes")
            for p in card.products { check(Cards.find(name: "USB Mouse", vendor: card.vendor, product: p)?.title == card.title, "fiche « \(card.title) » : identifiant \(String(p, radix: 16))") }
            for name in card.names {
                let found = Cards.find(name: "Acme \(name)", vendor: card.vendor)
                check(found?.drawing == card.drawing && found?.missing == card.missing, "fiche « \(card.title) » : nom « \(name) »")
            }
        }
        let products = cards.flatMap { c in c.products.map { "\(c.vendor):\($0)" } }
        check(Set(products).count == products.count, "identifiants uniques")
        let announced: [(String, Int, Int, String?)] = [
            ("ME DW", 0x32C2, 0x0012, "ME_DW"), ("Logi M650 L", 0x046D, 0, "M650"), ("MX Master 3S", 0x046D, 0xB034, "MX Master 3S"),
            ("MX Master 3 Mac", 0, 0, "MX Master 3"), ("Logi POP Mouse", 0x046D, 0, "POP Mouse"), ("LIFT", 0x046D, 0, "Lift"),
            ("USB Gaming Mouse", 0x046D, 0xC08B, "G502 Hero"), ("Razer DeathAdder V3 Pro", 0x1532, 0, "DeathAdder V3 Pro"),
            ("Razer Pro Click V2 Vertical Edition", 0x1532, 0, "Pro Click Vertical"), ("Razer DeathAdder V9", 0x1532, 0xFFFF, "DeathAdder"),
            ("SteelSeries Aerox 9 Wireless", 0x1038, 0, "Aerox 9"), ("SteelSeries Rival 3 Wireless", 0x0111, 0, "Rival 3 Wireless"),
            ("CORSAIR M65 RGB ELITE Gaming Mouse", 0x1B1C, 0, "M65 RGB Elite"), ("USB Receiver", 0x046D, 0xC548, nil),
            ("Wireless Mouse", 0, 0, nil), ("Viper", 0x046D, 0, nil), ("M6500", 0, 0, nil)]
        for (name, vendor, product, expected) in announced {
            check(Cards.find(name: name, vendor: vendor, product: product)?.title == expected, "reconnaissance de « \(name) »")
        }
        let small = Drawings.match("Logi M185", vendor: 0x046D), master = Drawings.match("MX Master 3S", vendor: 0x046D)
        check(small.id == "compact" && small.spot("fwd") == nil && small.spot("mc") != nil, "compacte sans boutons latéraux")
        check(master.spot("tl") == nil && master.spot("wp") != nil && Drawings.find("thumbrest")?.spot("tl") != nil, "gabarit intact, dessin ajusté")
        let shapes: [(String, Int, Int, String, Bool)] = [("USB Trackball", 0x046D, 0xC408, "orb", false), ("Logitech G604", 0x046D, 0, "six", true),
            ("Razer Naga Hex V2", 0x1532, 0, "six", true), ("Logitech G502 HERO", 0x046D, 0, "sniper", true), ("Corsair M65 RGB Elite", 0x1B1C, 0, "sniper", false)]
        for (name, vendor, product, shape, tilt) in shapes {
            let d = Drawings.match(name, vendor: vendor, product: product)
            check(d.id == shape && (d.spot("tl") != nil) == tilt, "dessin de « \(name) »")
        }
        check(Drawings.match("Wireless Mouse").spots.count == Drawings.find("right")?.spots.count, "souris inconnue : droitière complète")
        check(Cards.parse("# x\n@1\nA ; B | 0a 0B | right | dpi\nligne fausse").map(\.names) == [["A", "B"]], "lecture des fiches")

        if let d = Drawings.find("right") {
            let b = Signal.button(3), k = Signal.key(124, .maskControl)
            check(Model.place(b, in: d, layout: DeviceLayout())?.spot == "bwd" && Model.place(k, in: d, layout: DeviceLayout()) == nil, "place automatique")
            let moved = DeviceLayout(places: [k.id: Place(spot: "bwd", v: "side", x: 0, y: 0), b.id: Place()])
            check(Model.place(k, in: d, layout: moved)?.spot == "bwd" && Model.place(b, in: d, layout: moved) == nil, "place choisie")
            var cl = Config(); cl.layout = ["1111:0001": moved]
            check(Config.decode(cl.encoded()) == cl, "emplacements enregistrés")
            check(Model.freePoint("top", CGPoint(x: 300, y: 100)).x == 214 && Model.freePoint("side", CGPoint(x: 120, y: 0)).y == 80, "point libre près de la souris")
        } else { check(false, "gabarit droitier") }

        check(Model.owner(.button(2), device: "", shown: "1111:0001") == "1111:0001" && Model.owner(.button(2), device: "2222:0002", shown: "1111:0001") == "2222:0002", "clic sans appareil : souris affichée")
        check(Model.owner(arrow, device: "", shown: "1111:0001").isEmpty, "touche sans appareil : ignorée")

        failed += batch2(&total)
        failed += tap(&total)

        let wide = NSSize(width: 3440, height: 1326), laptop = NSSize(width: 1512, height: 944)
        check(InterfaceZoom.available(in: wide, base: Zoom.base) == InterfaceZoom.levels && InterfaceZoom.available(in: laptop, base: Zoom.base) == [0.9, 1.0, 1.15] && InterfaceZoom.available(in: NSSize(width: 800, height: 600), base: Zoom.base) == [0.9, 1.0], "tailles qui tiennent à l'écran")
        check(InterfaceZoom.next(from: 1, step: 1, in: InterfaceZoom.levels) == 1.15 && InterfaceZoom.next(from: 1.15, step: 1, in: InterfaceZoom.available(in: laptop, base: Zoom.base)) == 1.15
              && InterfaceZoom.next(from: 0.9, step: -1, in: InterfaceZoom.levels) == 0.9 && InterfaceZoom.next(from: 1.5, step: 0, in: InterfaceZoom.levels) == 1, "paliers de taille")
        // Claviers français (= avec ⇧ +, à avec ⇧ 0) et américain.
        check(InterfaceZoom.step(plain: "=", shifted: "+") == 1 && InterfaceZoom.step(plain: "-", shifted: "_") == -1 && InterfaceZoom.step(plain: "à", shifted: "0") == 0
              && InterfaceZoom.step(plain: "0", shifted: ")") == 0 && InterfaceZoom.step(plain: "a", shifted: "A") == nil, "touches de taille")
        check(InterfaceZoom.fitting(1.5, in: wide, base: Zoom.base) == 1.5 && InterfaceZoom.fitting(1.5, in: laptop, base: Zoom.base) == 1.15 && InterfaceZoom.fitting(1.3, in: NSSize(width: 1080, height: 1920), base: Zoom.base) == 1.0
              && InterfaceZoom.fitting(0.9, in: wide, base: Zoom.base) == 0.9, "taille ramenée à l'écran")
        // Le chemin du clavier, avec la disposition active du Mac.
        func typed(_ character: String, _ modifiers: NSEvent.ModifierFlags) -> Int? {
            let code = HotKey.keyCode(for: character, fallback: -1)
            guard code >= 0, let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0, context: nil,
                                                      characters: character, charactersIgnoringModifiers: character, isARepeat: false, keyCode: UInt16(code)) else { return nil }
            return InterfaceZoom.step(of: e)
        }
        check(typed("=", .option) == 1 && typed("-", .option) == -1 && typed("=", .command) == 1 && typed("-", [.option, .shift]) == -1, "⌥ + et ⌥ − au clavier")
        check(typed("-", []) == nil && typed("-", .control) == nil && typed("-", [.command, .option]) == nil, "autres combinaisons laissées")
        let inner = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 200)), pressable = NSButton(frame: NSRect(x: 100, y: 50, width: 80, height: 30))
        inner.addSubview(pressable)
        let zoomed = ZoomView(inner, zoom: 1.5)
        check(zoomed.frame.size == NSSize(width: 600, height: 300) && zoomed.bounds.size == NSSize(width: 400, height: 200), "contenu à l'échelle")
        check(zoomed.hitTest(NSPoint(x: 260, y: 110)) === pressable && zoomed.hitTest(NSPoint(x: 110, y: 55)) !== pressable, "clic à l'échelle (fenêtre AppKit)")

        let problems = L.problems()
        check(problems.isEmpty, "langues : \(problems.joined(separator: ", "))")
        let access = MainActor.assumeIsolated { SystemAccess.setUp(lang: { L.code }, why: L.table["wiz.axText"] ?? []); return SystemAccess.problems() }
        check(access.isEmpty && SystemAccess.steps().count == 4, "marche à suivre de l'autorisation : \(access.joined(separator: ", "))")

        print(failed == 0 ? "OK : \(total) essais, \(L.table.count) textes × 4 langues" : "\(failed) échec(s) sur \(total)")
        return failed == 0 ? 0 : 1
    }
}

// MARK: Lots 2 à 4

/// Fausse souris HID++ : répond comme une souris à résolution réglable, six commandes et une batterie.
final class FakeLink: HIDPPLink {
    var written: [[UInt8]] = []
    var dpi = 1000, mode: UInt8 = 0
    private let cids: [(Int, UInt8)] = [(0x50, 0x01), (0x52, 0x31), (0x53, 0x31), (0x56, 0x31), (0xC4, 0x31), (0xC3, 0x00)]
    func request(feature: UInt8, function: UInt8, _ p: [UInt8]) -> [UInt8]? {
        var r: [UInt8] = []
        switch (feature, function) {
        case (0, 0): r = [[0x2201: 1, 0x2121: 2, 0x1B04: 3, 0x1004: 4][Int(p[0]) << 8 | Int(p[1])] ?? 0]
        case (1, 1): r = [0, 0x01, 0x90, 0xE0, 0x32, 0x0F, 0xA0, 0, 0]                     // 400 à 4000 par 50
        case (1, 2): r = [0, UInt8(dpi >> 8), UInt8(dpi & 0xFF), 0x03, 0xE8]
        case (1, 3): dpi = Int(p[1]) << 8 | Int(p[2]); written.append([1, 3] + p); r = p
        case (2, 0): r = [8, 0x08]
        case (2, 1): r = [mode]
        case (2, 2): mode = p[0]; written.append([2, 2] + p); r = p
        case (3, 0): r = [UInt8(cids.count)]
        case (3, 1): let c = cids[Int(p[0])]; r = [0, UInt8(c.0), 0, 0, c.1, 0, 0, 0, 0]
        case (3, 3): written.append([3, 3] + p); r = p
        case (4, 1): r = [80, 8, 0, 0]
        default: return nil
        }
        return r + [UInt8](repeating: 0, count: max(0, 16 - r.count))
    }
}

extension SelfTest {
    static func batch2(_ total: inout Int) -> Int {
        var failed = 0, count = 0
        defer { total += count }
        func check(_ ok: Bool, _ name: String) { count += 1; if !ok { failed += 1; print("ÉCHEC : \(name)") } }
        let back = ButtonAction(kind: .back), mission = ButtonAction(kind: .missionControl), mute = ButtonAction(kind: .mute)

        // Emplacements et touches.
        var p = Profile()
        p.set("3", back); p.set("3", mission, .long); p.set("3", mute, modifiers: 0x100000)
        check(p.assignment("3").short == back && p.assignment("3").long == mission && p.assignment("3", modifiers: 0x100000).short == mute, "déclencheurs et touches")
        check(p.assignment("3", modifiers: 0x20000).short == back, "touches sans réglage : réglage simple")
        p.clear("3"); check(p.buttons.isEmpty, "bouton effacé")
        p.gestures.chords = [Chord(a: "3", b: "4", action: mission), Chord(a: "2", b: "1")]
        check(p.assignment("4").chords == ["3": mission] && p.assignment("2").chords.isEmpty && p.assignment("5").neutral, "combinaisons actives seulement")
        p.comfort.dragScroll = true
        check(p.assignment("2").dragScroll && !p.assignment("3").dragScroll, "pointeur en défilement sur son bouton")

        // Profils : souris, puis appli, puis écran ou souris précise.
        var c = Config()
        c.general.buttons = ["3": back]
        var mouse = c.general; mouse.buttons["3"] = mission; c.mice["1111:0001"] = mouse
        check(Profiles.effective(c, .init(device: "1111:0001")).action("3") == mission && Profiles.effective(c, .init(device: "2222:0002")).action("3") == back, "profil de souris")
        c.apps = [AppProfile(app: "a.b", name: "A", screen: "Écran 2", rules: Rules(shift: .zoom)),
                  AppProfile(app: "a.b", name: "A", rules: Rules(shift: .fast, command: .zoom, buttons: ["3": mute]))]
        let here = Profiles.effective(c, .init(device: "1111:0001", app: "a.b", screen: "Écran 2"))
        check(here.action("3") == mute && here.scroll.shift == .zoom && here.scroll.command == .zoom, "l'écran l'emporte sur l'appli")
        check(Profiles.effective(c, .init(device: "1111:0001", app: "autre")).action("3") == mission, "autre appli : profil de la souris")
        c.apps[1].enabled = false
        check(Profiles.effective(c, .init(device: "1111:0001", app: "a.b")).action("3") == mission, "profil désactivé")
        check(c.apps[1].rules.count == 3, "nombre de règles")
        c.hardware["046D:B031"] = Hardware(dpi: 1600, controls: ["00C4": ButtonAction(kind: .nextDPI)])
        check(Config.decode(c.encoded()) == c, "aller-retour avec profils")
        let old = Data(#"{"version":1,"general":{},"mice":{"1:2":{"buttons":{}}},"apps":[{"app":"x","rules":{"vertical":{"mode":"lines"}}}]}"#.utf8)
        let decoded = Config.decode(old)
        check(decoded?.mice["1:2"]?.comfort == Comfort() && decoded?.apps.first?.rules.vertical?.pixels == 40 && decoded?.apps.first?.enabled == true, "champs absents dans les profils")

        // Appuis.
        var m = Machine()
        check(m.down("3", Assignment()).swallow == false && m.up("3").swallow == false, "appui neutre intact")
        let simple = Assignment(short: back)
        var r = m.down("3", simple)
        check(r.swallow && r.effects == [.run(back)] && m.up("3").effects.isEmpty, "action immédiate")

        let long = Assignment(short: back, long: mission)
        r = m.down("3", long)
        guard case let .later(_, token, _)? = r.effects.first else { check(false, "minuterie d'appui long"); return failed }
        check(m.fire("3", token) == [.run(mission)] && m.up("3").effects.isEmpty, "appui long")
        r = m.down("3", long)
        check(m.up("3").effects == [.run(back)], "appui court d'un bouton à appui long")
        if case let .later(_, t, _)? = r.effects.first { check(m.fire("3", t).isEmpty, "minuterie périmée") }
        check(m.down("3", Assignment(long: mission)).swallow && m.up("3").effects == [.click("3")], "court d'origine rejoué")

        let double = Assignment(short: back, double: mute)
        _ = m.down("3", double)
        var u = m.up("3")
        check(u.effects.count == 1, "attente du second clic")
        r = m.down("3", double)
        check(r.effects == [.run(mute)] && m.up("3").effects.isEmpty, "double clic")
        _ = m.down("3", double); u = m.up("3")
        if case let .later(_, t, _)? = u.effects.first { check(m.fire("3", t) == [.run(back)], "clic seul après le délai") } else { check(false, "délai du double clic") }

        let held = Assignment(hold: mute)
        check(m.down("3", held).effects == [.holdDown(mute)] && m.up("3").effects == [.holdUp(mute)], "maintenu")

        let first = Assignment(short: back, chords: ["4": mission])
        _ = m.down("3", first)
        r = m.down("4", Assignment())
        check(r.swallow && r.effects == [.run(mission)] && m.up("4").swallow && m.up("3").effects.isEmpty, "combinaison")

        let drag = Assignment(drag: [.up: mission], distance: 50)
        _ = m.down("2", drag)
        check(m.move(0, -20).effects.isEmpty, "glissement trop court")
        check(m.move(0, -40).effects.map(\.effect) == [.run(mission)] && m.up("2").effects.isEmpty, "glissé vers le haut")
        _ = m.down("2", drag)
        check(m.up("2").effects == [.click("2")], "clic sans glisser")

        _ = m.down("2", long)
        var moved = m.move(10, 0)
        check(moved.swallow && moved.effects.isEmpty, "action prévue : le glissement ne rend rien")
        _ = m.up("2")
        _ = m.down("2", Assignment(long: mission))
        moved = m.move(10, 0)
        check(moved.effects.map(\.effect) == [.press("2")] && m.up("2").swallow == false, "glisser rend le bouton à l'appli")

        _ = m.down("3", Assignment(short: back, wheel: .volume))
        check(m.wheel(1)?.effect == .wheel(.volume, 1) && m.wheel(-1)?.effect == .wheel(.volume, -1) && m.up("3").effects.isEmpty, "bouton maintenu et molette")
        check(m.wheel(1) == nil, "molette seule")

        _ = m.down("2", Assignment(dragScroll: true))
        check(m.move(0, 12).effects.map(\.effect) == [.scroll(0, 12)] && m.move(3, 1).effects.map(\.effect) == [.scroll(3, 1)] && m.up("2").swallow, "pointeur en défilement")
        _ = m.down("3", held)
        check(m.reset() == [.holdUp(mute)] && !m.busy, "arrêt : tout est relâché")

        // Glissade.
        var smooth = Smoother()
        smooth.add(1, at: 0, Smooth())
        var sum = 0.0, frames = 0
        while !smooth.idle && frames < 600 { sum += smooth.step(1.0 / 120); frames += 1 }
        check(abs(sum - Smoother.tickPixels * 1.2) < 0.001 && frames > 5 && frames < 240, "glissade : distance exacte (\(frames) images)")
        smooth.add(1, at: 1, Smooth()); _ = smooth.step(0.008); smooth.add(-1, at: 1.01, Smooth())
        check(smooth.step(0.008) < 0, "changement de sens immédiat")
        var s = ScrollSettings(); s.vertical.mode = .smooth; s.vertical.reverse = true
        check(Engine.scroll(v: 2, h: 0, modifiers: WheelModifiers(), settings: s) == .smooth(v: -2, h: 0, clearFlag: nil), "défilement fluide")

        // Défilement continu (molette latérale) : la vitesse suit la molette, sans à-coup par cran.
        func spin(_ style: SmoothStyle, gap: Double, notches: Int, sign: Double = 1, acceleration: Double = 0.8) -> (frames: [Double], steady: ClosedRange<Int>) {
            var sm = Smoother(); let cfg = Smooth(acceleration: acceleration, style: style)
            var frames: [Double] = [], t = 0.0, k = 0
            while (k < notches || !sm.idle) && frames.count < 4000 {
                while k < notches && Double(k) * gap <= t + 1e-9 { sm.add(sign, at: t, cfg); k += 1 }
                frames.append(sm.step(1.0 / 120)); t += 1.0 / 120
            }
            return (frames, Int(1.5 * 120)...Int((Double(notches - 2) * gap) * 120))
        }
        func ripple(_ r: (frames: [Double], steady: ClosedRange<Int>)) -> Double {
            let w = r.frames[r.steady].filter { $0 != 0 }
            return (w.max() ?? 0) / max(0.0001, w.min() ?? 1)
        }
        for gap in [0.08, 0.15, 0.25] {
            check(ripple(spin(.flow, gap: gap, notches: 24)) < 1.15, "continu : vitesse régulière, un cran toutes les \(Int(gap * 1000)) ms")
        }
        check(ripple(spin(.impulse, gap: 0.25, notches: 24)) > 2, "par cran : à-coups visibles quand la molette est lente (ce que « continu » corrige)")
        for gap in [0.08, 0.25] {
            let total = spin(.flow, gap: gap, notches: 24, acceleration: 0).frames.reduce(0, +)
            check(abs(total - 24 * Smoother.tickPixels * 1.2) < 0.01, "continu : distance exacte, un cran toutes les \(Int(gap * 1000)) ms")
        }
        var flow = Smoother(), flowSettings = Smooth(style: .flow)
        flow.add(1, at: 0, flowSettings)
        var one = 0.0, oneFrames = 0
        while !flow.idle && oneFrames < 600 { one += flow.step(1.0 / 120); oneFrames += 1 }
        check(abs(one - Smoother.tickPixels * 1.2) < 0.001 && oneFrames < 240, "continu : un seul cran, distance exacte")
        flow.add(1, at: 2, flowSettings); _ = flow.step(0.008); flow.add(1, at: 2.1, flowSettings); _ = flow.step(0.05)
        flow.add(-1, at: 2.2, flowSettings)
        check(flow.step(0.008) < 0, "continu : changement de sens immédiat")
        check(ScrollSettings().horizontal.smooth.style == .flow && ScrollSettings().vertical.smooth.style == .impulse && ScrollSettings().horizontal.mode == .system, "molette latérale : continu par défaut, natif tant qu'on n'y touche pas")
        let ruled = Config.decode(Data(#"{"version":1,"general":{},"apps":[{"app":"x","name":"X","rules":{"horizontal":{"mode":"smooth"}}}]}"#.utf8))
        check(ruled?.apps.first?.rules.horizontal?.smooth.style == .flow && ruled?.apps.first?.rules.horizontal?.smooth.speed == 2.4, "règle d'appli : horizontal garde le défilement continu")

        // LinearMouse.
        let lm = Data(##"""
        {"schemes":[
          {"if":{"device":{"vendorID":"0x46d","productID":"0xb030","category":"mouse"}},
           "pointer":{"hardwareDPI":1200},"buttons":{"clickDebouncing":{"timeout":50,"buttons":[0]},
             "mappings":[{"button":3,"action":"mouse.button.back"},{"trigger":{"input":{"button":4},"modifiers":["command"]},"outcomes":{"longPress":"appExpose","shortPress":{"run":"rm -rf x"}}}]},
           "scrolling":{"reverse":{"vertical":true},"distance":"3","smoothed":{"vertical":{"enabled":true,"response":1,"speed":1.2,"acceleration":1.1,"inertia":0.74,"bouncing":true}}}},
          {"if":{"device":{"vendorID":1133,"productID":45104},"app":"com.apple.finder"},"pointer":{"disableAcceleration":true},"logitech":{"highResolutionWheel":false}},
          {"if":{"device":{"category":"trackpad"}},"scrolling":{"reverse":true}}
        ]}
        """##.utf8)
        let result = LinearImport.read(lm, into: Config(), appName: { _ in "Finder" })
        let mp = result?.config.mice["046D:B030"]
        check(mp?.scroll.vertical.mode == .smooth && mp?.scroll.vertical.reverse == true && mp?.scroll.vertical.smooth.inertia == 0.74 && mp?.scroll.horizontal.mode == .lines, "import : défilement")
        check(mp?.buttons["3"]?.kind == .back && mp?.buttons["4@1048576#long"]?.kind == .appExpose && mp?.buttons["4@1048576"] == nil, "import : boutons, sans commande shell")
        check(mp?.comfort.debounceMs == 50 && result?.config.hardware["046D:B030"]?.dpi == 1200 && result?.config.hardware["046D:B030"]?.hiRes == false, "import : confort et matériel")
        check(result?.config.apps.first?.mouse == "046D:B030" && result?.config.apps.first?.rules.pointer?.disableAcceleration == true && result?.config.general == Profile(), "import : profil d'appli")
        check(result?.skipped.contains("run") == true && LinearImport.read(Data("{}".utf8), into: Config()) == nil, "import : refus")
        check(Actions.command(for: "/x/a.applescript").0 == "/usr/bin/osascript" && Actions.command(for: "/x/a.sh").0 == "/bin/zsh", "lanceur de script")

        // Logitech.
        check(LogiMouse.resolutions([0x01, 0x90, 0xE0, 0x64, 0x02, 0xBC, 0, 0]) == [400, 500, 600, 700] && LogiMouse.resolutions([0x03, 0x20, 0x06, 0x40]) == [800, 1600], "liste des résolutions")
        check(LogiMouse.pressed([0, 0x53, 0, 0xC4, 0, 0, 0, 0]) == [0x53, 0xC4], "commandes enfoncées")
        check(LogiMouse.next(after: 1000, accepted: [400, 4000]) == 1200 && LogiMouse.next(after: 4000, accepted: [400, 4000]) == 800 && LogiMouse.closest(1620, in: [800, 1600, 2400]) == 1600, "paliers")
        check(LogiHub.handles("046D:B031") && LogiHub.handles("046D:C548") && !LogiHub.handles("046D:BC00") && !LogiHub.handles("046D:bc00") && !LogiHub.handles("1532:0043"), "le Dialpad n'est jamais ouvert en HID++")
        check(LogiHub.mayRetry(failedAt: nil, now: 5) && !LogiHub.mayRetry(failedAt: 100, now: 130) && LogiHub.mayRetry(failedAt: 100, now: 100 + LogiHub.retryDelay), "souris muette : nouvel essai espacé")
        check(Actions.needsMainThread(.missionControl) && Actions.needsMainThread(.launchpad) && !Actions.needsMainThread(.keystroke) && !Actions.needsMainThread(.playPause) && !Actions.needsMainThread(.script), "seul le Dock passe par le fil principal")
        let link = FakeLink(), logi = LogiMouse(link)
        let state = logi.read()
        check(state.resolutions.first == 400 && state.resolutions.last == 4000 && state.dpi == 1000 && state.battery == 80, "lecture de la souris")
        check(state.hasWheel && state.canInvert && state.controls == [0x52, 0x53, 0x56, 0xC4], "commandes confiables")
        check(link.written.isEmpty, "la lecture n'écrit rien")
        logi.setResolution(1600); logi.setWheel(hiRes: true, invert: nil); logi.setWheel(hiRes: nil, invert: nil)
        check(link.dpi == 1600 && link.mode == 0x02 && link.written.count == 2, "écriture de la résolution et de la molette")
        logi.divert([0xC4]); logi.divert([0xC4]); logi.divert([])
        check(link.written.suffix(2).map { Array($0.prefix(5)) } == [[3, 3, 0, 0xC4, 0x03], [3, 3, 0, 0xC4, 0x02]], "bouton confié puis rendu")
        return failed
    }
}

/// Événements recueillis pendant les essais de l'interception.
final class Sent: @unchecked Sendable {
    private let lock = NSLock()
    private var events: [CGEvent] = []
    private var times: [Double] = []
    func add(_ e: CGEvent) { lock.withLock { events.append(e); times.append(Double(DispatchTime.now().uptimeNanoseconds) / 1e9) } }
    func take() -> [CGEvent] { lock.withLock { let e = events; events = []; times = []; return e } }
    /// Événements et heure de réception de chacun (secondes).
    func takeTimed() -> [(event: CGEvent, time: Double)] { lock.withLock { let r = Array(zip(events, times)); events = []; times = []; return r.map { (event: $0.0, time: $0.1) } } }
}

extension SelfTest {
    /// L'interception entière, avec des événements fabriqués : rien n'est envoyé au Mac.
    static func tap(_ total: inout Int) -> Int {
        var failed = 0, count = 0
        defer { total += count }
        func check(_ ok: Bool, _ name: String) { count += 1; if !ok { failed += 1; print("ÉCHEC : \(name)") } }
        let sent = Sent()
        Actions.sink = { sent.add($0) }
        defer { Actions.sink = nil }
        let tap = EventTap.shared
        func wait(_ s: Double = 0.05) { RunLoop.current.run(until: Date().addingTimeInterval(s)) }
        func mouse(_ type: CGEventType, _ n: Int, dx: Int = 0) -> Bool {
            let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: CGPoint(x: 10, y: 10), mouseButton: n == 0 ? .left : n == 1 ? .right : .center)!
            e.setIntegerValueField(.mouseEventButtonNumber, value: Int64(n))
            e.setIntegerValueField(.mouseEventDeltaX, value: Int64(dx))
            e.flags = []
            return tap.handle(type, e) == nil
        }
        let z = ButtonAction(kind: .keystroke, keyCode: 6), x = ButtonAction(kind: .keystroke, keyCode: 7)
        func keys() -> [Int] { sent.take().filter { $0.type == .keyDown }.map { Int($0.getIntegerValueField(.keyboardEventKeycode)) } }
        var c = Config()
        func apply() { tap.update(c, Surroundings(fallback: "1111:0001"), engaged: true); _ = sent.take() }

        apply()
        check(!mouse(.otherMouseDown, 3) && !mouse(.otherMouseUp, 3), "sans réglage : clic intact")

        c.general.set("3", z); apply()
        check(mouse(.otherMouseDown, 3), "appui réaffecté avalé"); wait()
        check(keys() == [6] && mouse(.otherMouseUp, 3), "action exécutée, relâchement avalé")

        c.general.set("3", x, .long); apply()
        check(mouse(.otherMouseDown, 3) && mouse(.otherMouseUp, 3), "appui court avec appui long"); wait()
        check(keys() == [6], "action courte au relâchement")
        check(mouse(.otherMouseDown, 3), "appui long avalé"); wait(Machine.longDelay + 0.15)
        check(keys() == [7] && mouse(.otherMouseUp, 3), "action longue après le délai"); wait()
        check(keys().isEmpty, "pas d'action courte en plus")

        c = Config(); c.general.set("2", x, .long); apply()
        check(mouse(.otherMouseDown, 2), "molette retenue")
        check(mouse(.otherMouseDragged, 2, dx: 20), "premier glissement retenu")
        check(sent.take().map(\.type) == [.otherMouseDown], "appui rendu à l'appli")
        check(!mouse(.otherMouseDragged, 2, dx: 5) && !mouse(.otherMouseUp, 2), "la suite du glissement passe")

        c = Config(); c.general.set("2", x, .long); apply()
        _ = mouse(.otherMouseDown, 2); _ = mouse(.otherMouseUp, 2); wait()
        check(sent.take().map(\.type) == [.otherMouseDown, .otherMouseUp], "clic d'origine rejoué")

        c = Config(); c.general.gestures.chords = [Chord(a: "3", b: "4", action: x)]; apply()
        check(mouse(.otherMouseDown, 3) && mouse(.otherMouseDown, 4), "deux boutons avalés"); wait()
        check(keys() == [7] && mouse(.otherMouseUp, 4) && mouse(.otherMouseUp, 3), "combinaison exécutée une fois")

        c = Config(); c.general.gestures.drag = ["2": ["right": x]]; apply()
        _ = mouse(.otherMouseDown, 2); _ = mouse(.otherMouseDragged, 2, dx: 80); wait()
        check(keys() == [7] && mouse(.otherMouseUp, 2), "maintenir et glisser")

        c = Config(); c.general.set("3", ButtonAction(kind: .keystroke, keyCode: 56), .hold); apply()
        _ = mouse(.otherMouseDown, 3)
        check(!sent.take().isEmpty, "maintenu : touche enfoncée")
        _ = mouse(.otherMouseUp, 3)
        check(!sent.take().isEmpty, "maintenu : touche relâchée")

        // Fil principal occupé (interface qui se redessine) : l'action part quand même, sans attendre qu'il se libère.
        c = Config(); c.general.set("3", z); apply()
        let pressedAt = Double(DispatchTime.now().uptimeNanoseconds) / 1e9
        _ = mouse(.otherMouseDown, 3)
        Thread.sleep(forTimeInterval: 0.15)              // sans faire tourner la boucle principale
        let early = sent.takeTimed().filter { $0.event.type == .keyDown }
        check(early.count == 1 && early[0].time - pressedAt < 0.08, "action partie malgré un fil principal occupé")
        _ = mouse(.otherMouseUp, 3); wait(); _ = sent.take()

        c = Config(); c.general.comfort.debounce = true; c.general.comfort.debounceMs = 60; apply()
        check(!mouse(.leftMouseDown, 0) && !mouse(.leftMouseUp, 0), "premier clic gauche intact")
        check(mouse(.leftMouseDown, 0) && mouse(.leftMouseUp, 0), "rebond avalé")
        wait(0.1)
        check(!mouse(.leftMouseDown, 0) && !mouse(.leftMouseUp, 0), "clic suivant intact")

        c = Config(); c.general.scroll.vertical.mode = .smooth; apply()
        let notch = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 2, wheel1: 1, wheel2: 0, wheel3: 0)!
        check(tap.handle(.scrollWheel, notch) == nil, "cran fluide avalé"); wait(0.6)
        let glide = sent.take()
        let travelled = glide.reduce(0) { $0 + Int($1.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)) }
        check(glide.count > 5 && travelled > 40 && travelled < 55, "cran rejoué en douceur (\(glide.count) pas, \(travelled) px)")

        // Rafales à toutes les cadences : chaque rafale doit se voir tout de suite, sans temps mort, jusqu'au bout.
        let verbose = ProcessInfo.processInfo.environment["MMOUSE_STRESS"] != nil
        for (round, gap) in [0.02, 0.06, 0.12, 0.035].enumerated() {
            let n = round % 2 == 0 ? 10 : 4, down = round % 3 != 2
            _ = sent.take()
            let start = Double(DispatchTime.now().uptimeNanoseconds) / 1e9
            for _ in 0..<n {
                let e = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 2, wheel1: down ? 1 : -1, wheel2: 0, wheel3: 0)!
                _ = tap.handle(.scrollWheel, e); wait(gap)
            }
            wait(0.7)
            let frames = sent.takeTimed().filter { $0.event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) != 0 }
            let moved = frames.reduce(0) { $0 + Int($1.event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)) }
            let first = frames.first.map { $0.time - start } ?? 9
            let holes = zip(frames, frames.dropFirst()).map { $1.time - $0.time }.max() ?? 0
            if verbose { print("rafale \(round) : \(n) crans toutes les \(Int(gap * 1000)) ms → \(frames.count) pas, \(moved) px, premier pas après \(Int(first * 1000)) ms, plus long trou \(Int(holes * 1000)) ms") }
            check(abs(moved) >= n * 40 && (moved > 0) == down, "rafale \(round) : \(moved) px pour \(n) crans")
            check(first < 0.08, "rafale \(round) : premier pas après \(Int(first * 1000)) ms")
            check(holes < 0.12, "rafale \(round) : trou de \(Int(holes * 1000)) ms")
        }

        // Le rebond élastique vient des phases de défilement : sans elles, la molette ne rebondit pas au bord d'une page.
        func phases(bounce: Bool) -> Set<Int64> {
            c = Config(); c.general.scroll.vertical.mode = .smooth; c.general.scroll.vertical.noBounce = !bounce; apply(); _ = sent.take()
            let e = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 2, wheel1: 1, wheel2: 0, wheel3: 0)!
            _ = tap.handle(.scrollWheel, e); wait(0.6)
            return Set(sent.take().map { $0.getIntegerValueField(CGEventField(rawValue: 99)!) })
        }
        check(Config().general.scroll.vertical.noBounce, "défilement fluide sans rebond par défaut")
        check(phases(bounce: false) == [0], "sans rebond : aucune phase")
        check(phases(bounce: true).isSuperset(of: [1, 4]), "avec rebond : début et fin de geste")

        tap.update(Config(), Surroundings(), engaged: false)
        return failed
    }
}
