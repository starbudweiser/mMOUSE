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

        let problems = L.problems()
        check(problems.isEmpty, "langues : \(problems.joined(separator: ", "))")

        print(failed == 0 ? "OK : \(total) essais, \(L.table.count) textes × 4 langues" : "\(failed) échec(s) sur \(total)")
        return failed == 0 ? 0 : 1
    }
}
