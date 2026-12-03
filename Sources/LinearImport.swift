// mMOUSE — reprise des réglages de LinearMouse (`linearmouse.json`). Les commandes shell ne sont jamais reprises.
import AppKit
import CoreGraphics

enum LinearImport {
    static var file: URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return [".config/linearmouse/linearmouse.json", "Library/Application Support/linearmouse/linearmouse.json"]
            .map { home.appendingPathComponent($0) }.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    struct Result { var config: Config; var imported = 0; var skipped = Set<String>() }
    private typealias Object = [String: Any]

    static func read(_ data: Data, into config: Config, appName: (String) -> String = name(of:)) -> Result? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? Object, let schemes = root["schemes"] as? [Object] else { return nil }
        var out = Result(config: config)
        for scheme in schemes {
            let conditions = (scheme["if"] as? [Object]) ?? [scheme["if"] as? Object ?? [:]]
            for condition in conditions { apply(scheme, when: condition, &out, appName) }
        }
        return out
    }

    private static func name(of app: String) -> String {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: app).map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") }
            ?? app.components(separatedBy: ".").last ?? app
    }

    private static func number(_ v: Any?) -> Int? {
        if let s = v as? String { return s.hasPrefix("0x") ? Int(s.dropFirst(2), radix: 16) : Int(s) }
        return v as? Int
    }
    /// Une valeur commune aux deux axes, ou une par axe.
    private static func axes(_ v: Any?) -> (vertical: Any?, horizontal: Any?) {
        if let o = v as? Object, o["vertical"] != nil || o["horizontal"] != nil { return (o["vertical"], o["horizontal"]) }
        return (v, v)
    }

    private static func apply(_ scheme: Object, when condition: Object, _ out: inout Result, _ appName: (String) -> String) {
        var mouse: String?
        if let d = condition["device"] as? Object {
            let categories = (d["category"] as? [String]) ?? [d["category"] as? String].compactMap { $0 }
            if categories == ["trackpad"] { return }
            if let v = number(d["vendorID"]), let p = number(d["productID"]) { mouse = String(format: "%04X:%04X", v, p) }
        }
        for key in ["processName", "processPath", "parentApp", "groupApp"] where condition[key] != nil { out.skipped.insert(key); return }
        let app = condition["app"] as? String, screen = condition["display"] as? String

        // Réglages matériels : propres à la souris.
        let pointer = scheme["pointer"] as? Object ?? [:]
        if let mouse {
            var h = out.config.hardware[mouse] ?? Hardware(), changed = false
            if let dpi = number(pointer["hardwareDPI"]) { h.dpi = dpi; changed = true; out.imported += 1 }
            if let fine = (scheme["logitech"] as? Object)?["highResolutionWheel"] as? Bool { h.hiRes = fine; changed = true; out.imported += 1 }
            if changed { out.config.hardware[mouse] = h }
        }

        let before = mouse.map { Profiles.base(out.config, $0) } ?? out.config.general
        var p = before
        var rules = Rules()
        var touched = false

        // Défilement
        if let s = scheme["scrolling"] as? Object {
            let reverse = axes(s["reverse"]), distance = axes(s["distance"]), smooth = axes(s["smoothed"])
            func axis(_ start: ScrollAxis, _ reverse: Any?, _ distance: Any?, _ smooth: Any?) -> ScrollAxis? {
                var a = start, changed = false
                if let r = reverse as? Bool { a.reverse = r; changed = true; out.imported += 1 }
                if let text = distance as? String, text.hasSuffix("px"), let px = Double(text.dropLast(2)) { a.mode = .pixels; a.pixels = max(5, min(200, Int(px))); changed = true; out.imported += 1 }
                else if let lines = number(distance) { a.mode = .lines; a.lines = max(1, min(10, lines)); changed = true; out.imported += 1 }
                if let o = smooth as? Object, o["enabled"] as? Bool ?? true {
                    a.mode = .smooth
                    var v = Smooth(preset: .custom)
                    func read(_ key: String, _ fallback: Double, _ range: ClosedRange<Double>) -> Double { min(range.upperBound, max(range.lowerBound, (o[key] as? NSNumber)?.doubleValue ?? fallback)) }
                    v.response = read("response", v.response, 0...1); v.speed = read("speed", v.speed, 0.2...3)
                    v.acceleration = read("acceleration", v.acceleration, 0...2); v.inertia = read("inertia", v.inertia, 0...1)
                    a.smooth = v; a.noBounce = !(o["bouncing"] as? Bool ?? true); changed = true; out.imported += 1
                }
                return changed ? a : nil
            }
            if let a = axis(p.scroll.vertical, reverse.vertical, distance.vertical, smooth.vertical) { p.scroll.vertical = a; rules.vertical = a; touched = true }
            if let a = axis(p.scroll.horizontal, reverse.horizontal, distance.horizontal, smooth.horizontal) { p.scroll.horizontal = a; rules.horizontal = a; touched = true }
            if let modifiers = axes(s["modifiers"]).vertical as? Object {
                for (key, value) in modifiers {
                    guard let o = value as? Object, let type = o["type"] as? String else { continue }
                    let m: WheelModifier?
                    switch type {
                    case "alterOrientation": m = .horizontal
                    case "zoom": m = .zoom
                    case "changeSpeed": m = ((o["scale"] as? NSNumber)?.doubleValue ?? 1) < 1 ? .precise : .fast
                    case "auto", "ignore": m = nil
                    default: m = nil; out.skipped.insert(type)
                    }
                    guard let m else { continue }
                    switch key {
                    case "shift": p.scroll.shift = m; rules.shift = m
                    case "command": p.scroll.command = m; rules.command = m
                    case "option": p.scroll.option = m; rules.option = m
                    case "control": p.scroll.control = m; rules.control = m
                    default: continue
                    }
                    touched = true; out.imported += 1
                }
            }
        }

        // Pointeur
        let acceleration = (pointer["acceleration"] as? NSNumber)?.doubleValue, off = pointer["disableAcceleration"] as? Bool
        if acceleration != nil || off != nil {
            var s = p.pointer
            s.custom = true
            if let acceleration { s.speed = max(0, min(3, acceleration)) }
            if let off { s.disableAcceleration = off }
            p.pointer = s; rules.pointer = s; touched = true; out.imported += 1
        }
        if pointer["speed"] is NSNumber { out.skipped.insert("pointer.speed") }
        var comfort = p.comfort
        if pointer["focusFollowsMouse"] as? Bool == true { comfort.focusFollows = true }
        if pointer["redirectsToScroll"] as? Bool == true {
            if let button = number(((pointer["redirectsToScrollTrigger"] as? Object)?["input"] as? Object)?["button"]), button > 0 { comfort.dragScroll = true; comfort.dragButton = button }
            else { out.skipped.insert("redirectsToScroll") }
        }

        // Boutons
        let buttons = scheme["buttons"] as? Object ?? [:]
        if let d = buttons["clickDebouncing"] as? Object, let ms = number(d["timeout"]), ms > 0 { comfort.debounce = true; comfort.debounceMs = max(10, min(100, ms)) }
        if comfort != p.comfort {
            if app == nil && screen == nil { p.comfort = comfort; touched = true; out.imported += 1 } else { out.skipped.insert("clickDebouncing") }
        }
        if buttons["switchPrimaryButtonAndSecondaryButtons"] as? Bool == true { out.skipped.insert("switchPrimaryButtonAndSecondaryButtons") }
        if buttons["autoScroll"] != nil { out.skipped.insert("autoScroll") }
        for mapping in buttons["mappings"] as? [Object] ?? [] {
            for (slot, action) in slots(mapping, &out) {
                p.buttons[slot] = action
                var all = rules.buttons ?? [:]; all[slot] = action; rules.buttons = all
                touched = true; out.imported += 1
            }
        }

        guard touched else { return }
        if let app {
            var profile = AppProfile(app: app, name: appName(app), mouse: mouse, screen: screen)
            if let i = out.config.apps.firstIndex(where: { $0.id == profile.id }) { profile = out.config.apps[i] }
            rules.apply(over: &profile.rules)
            if let i = out.config.apps.firstIndex(where: { $0.id == profile.id }) { out.config.apps[i] = profile } else { out.config.apps.append(profile) }
        } else if screen != nil {
            out.skipped.insert("display")
        } else if let mouse {
            out.config.mice[mouse] = p
        } else {
            out.config.general = p
        }
    }

    /// Les emplacements mMOUSE et leurs actions pour une affectation LinearMouse (ancienne ou nouvelle forme).
    private static func slots(_ mapping: Object, _ out: inout Result) -> [(String, ButtonAction)] {
        let trigger = mapping["trigger"] as? Object
        let input = trigger?["input"] as? Object
        guard let button = number(input?["button"] ?? mapping["button"]), button > 0 else { out.skipped.insert("wheel"); return [] }
        if trigger?["simultaneous"] != nil || trigger?["whileHeld"] != nil { out.skipped.insert("simultaneous"); return [] }
        var modifiers = CGEventFlags()
        let names = trigger?["modifiers"] as? [String] ?? ["command", "shift", "option", "control"].filter { mapping[$0] as? Bool == true }
        for n in names { if let f = flag(n) { modifiers.insert(f) } }
        func slot(_ t: Trigger) -> String { Profile.slot(String(button), t, modifiers: modifiers.rawValue) }
        var found: [(String, ButtonAction)] = []
        func add(_ t: Trigger, _ value: Any?) {
            guard let value else { return }
            if let a = action(value, &out) { found.append((slot(t), a)) }
        }
        if let outcomes = mapping["outcomes"] as? Object {
            if let press = outcomes["press"] as? Object { add(press["behavior"] as? String == "hold" ? .hold : .short, press["action"]) }
            add(.short, outcomes["shortPress"]); add(.long, outcomes["longPress"])
            if outcomes["swipe"] != nil { out.skipped.insert("swipe") }
        } else {
            add(mapping["hold"] as? Bool == true ? .hold : .short, mapping["action"])
        }
        return found
    }

    private static func flag(_ name: String) -> CGEventFlags? {
        switch name {
        case "command", "commandRight": return .maskCommand
        case "shift", "shiftRight": return .maskShift
        case "option", "optionRight": return .maskAlternate
        case "control", "controlRight": return .maskControl
        default: return nil
        }
    }

    private static let simple: [String: ActionKind] = [
        "auto": .original, "none": .none, "missionControl": .missionControl, "missionControl.spaceLeft": .spaceLeft, "missionControl.spaceRight": .spaceRight,
        "appExpose": .appExpose, "launchpad": .launchpad, "showDesktop": .showDesktop, "display.brightnessUp": .brightnessUp, "display.brightnessDown": .brightnessDown,
        "media.volumeUp": .volumeUp, "media.volumeDown": .volumeDown, "media.mute": .mute, "media.playPause": .playPause, "media.next": .nextTrack,
        "media.previous": .previousTrack, "mouse.button.left": .leftClick, "mouse.button.right": .rightClick, "mouse.button.middle": .middleClick,
        "mouse.button.back": .back, "mouse.button.forward": .forward]

    private static let keys: [String: Int] = [
        "enter": 36, "tab": 48, "space": 49, "delete": 51, "backspace": 51, "escape": 53, "arrowLeft": 123, "arrowRight": 124, "arrowDown": 125, "arrowUp": 126,
        "home": 115, "end": 119, "pageUp": 116, "pageDown": 121, "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100, "f9": 101,
        "f10": 109, "f11": 103, "f12": 111, "1": 18, "2": 19, "3": 20, "4": 21, "5": 23, "6": 22, "7": 26, "8": 28, "9": 25, "0": 29]

    private static func action(_ value: Any, _ out: inout Result) -> ButtonAction? {
        if let s = value as? String {
            if let k = simple[s] { return ButtonAction(kind: k) }
            out.skipped.insert(s); return nil
        }
        guard let o = value as? Object else { return nil }
        guard let press = o["keyPress"] as? [String] else { out.skipped.insert(o.keys.first ?? "?"); return nil }
        var flags = CGEventFlags(), code: Int?, text = ""
        for name in press {
            if let f = flag(name) { flags.insert(f); continue }
            if let c = keys[name] { code = c }
            else if name.count == 1 { code = HotKey.keyCode(for: name.lowercased(), fallback: -1) }
            text = name.count == 1 ? name.uppercased() : name
        }
        guard let code, code >= 0 else { out.skipped.insert("keyPress"); return nil }
        if (123...126).contains(code) { flags.formUnion([.maskSecondaryFn, .maskNumericPad]) }
        return ButtonAction(kind: .keystroke, keyCode: code, flags: flags.rawValue, label: KeyName.modifiers(flags.rawValue) + (code >= 123 && code <= 126 ? KeyName.key(code) : text))
    }
}

extension Rules {
    /// Complète `other` avec ce que ces règles-ci définissent.
    func apply(over other: inout Rules) {
        if let v = vertical { other.vertical = v }
        if let v = horizontal { other.horizontal = v }
        if let v = shift { other.shift = v }
        if let v = command { other.command = v }
        if let v = option { other.option = v }
        if let v = control { other.control = v }
        if let v = pointer { other.pointer = v }
        if let v = buttons { other.buttons = (other.buttons ?? [:]).merging(v) { _, new in new } }
    }
}
