// mMOUSE — profil d'appli : quand il s'applique et ce qu'il remplace.
import AppKit
import SwiftUI

/// Une ligne de réglage qu'un profil peut remplacer.
enum RuleKind: Hashable {
    case vertical, horizontal, shift, command, option, control, pointer
    case button(String)                 // `Profile.slot`
}

func ruleCount(_ n: Int) -> String { L.t(n == 1 ? "rules.one" : "rules.many", n) }

struct AppProfilePage: View {
    @ObservedObject var m: Model

    var body: some View {
        if let p = m.appProfile {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name).font(ui(20, .bold)).tracking(0.5).foregroundStyle(C.textStrong).lineLimit(1)
                        Text(L.t(p.rules.count == 1 ? "app.subOne" : "app.sub", p.rules.count)).font(ui(12)).foregroundStyle(C.textMuted).lineLimit(2)
                    }
                    Spacer(minLength: 8)
                    Button(L.t(p.enabled ? "app.disable" : "app.enable")) { m.editApp { $0.enabled.toggle() } }.buttonStyle(Btn())
                }.frame(minHeight: 44)
                conditions(p)
                rules(p)
            }
        }
    }

    private func mouseName(_ id: String?) -> String {
        guard let id else { return L.t("app.allMice") }
        return m.mice.first { $0.identifier == id }?.name ?? id
    }

    private func conditions(_ p: AppProfile) -> some View {
        Card(title: L.t("app.when")) {
            PickRow(label: L.t("app.front"), value: p.name, width: 220, items: [(L.t("side.chooseApp"), {
                guard let a = Dialogs.chooseApp() else { return }
                m.editApp { $0.app = a.id; $0.name = a.name }
            })])
            PickRow(label: L.t("app.mouse"), value: mouseName(p.mouse), width: 220,
                    items: [(L.t("app.allMice"), { m.editApp { $0.mouse = nil } })]
                        + m.mice.filter { $0.vendorID != 0 }.map { d in (d.name, { m.editApp { $0.mouse = d.identifier } }) })
            PickRow(label: L.t("app.screen"), value: p.screen ?? L.t("app.allScreens"), width: 220,
                    items: [(L.t("app.allScreens"), { m.editApp { $0.screen = nil } })]
                        + NSScreen.screens.map(\.localizedName).map { name in (name, { m.editApp { $0.screen = name } }) })
        }
    }

    // MARK: Règles

    private var base: Profile { Profiles.base(m.config, m.appProfile?.mouse ?? m.deviceKey) }

    private func present(_ p: AppProfile) -> [RuleKind] {
        let r = p.rules
        var out: [RuleKind] = []
        if r.vertical != nil { out.append(.vertical) }
        if r.horizontal != nil { out.append(.horizontal) }
        if r.shift != nil { out.append(.shift) }
        if r.command != nil { out.append(.command) }
        if r.option != nil { out.append(.option) }
        if r.control != nil { out.append(.control) }
        if r.pointer != nil { out.append(.pointer) }
        return out + (r.buttons ?? [:]).keys.sorted().map(RuleKind.button)
    }

    /// Tous les réglages qu'on peut remplacer, pour « Ajouter une règle ».
    private var offered: [RuleKind] {
        let controls = m.controls.filter { $0 != .button(1) || m.learned }
        let buttons = [Trigger.short, .long, .double].flatMap { t in controls.map { RuleKind.button(Profile.slot($0.actionKey(m.deviceKey), t)) } }
        return [.vertical, .horizontal, .shift, .command, .option, .control, .pointer] + buttons
    }

    private func title(_ kind: RuleKind) -> String {
        switch kind {
        case .vertical: return L.t("rule.vertical")
        case .horizontal: return L.t("rule.horizontal")
        case .shift: return L.t("scroll.plusWheel", "⇧")
        case .command: return L.t("scroll.plusWheel", "⌘")
        case .option: return L.t("scroll.plusWheel", "⌥")
        case .control: return L.t("scroll.plusWheel", "⌃")
        case .pointer: return L.t("tab.3")
        case let .button(slot):
            let parts = slot.split(separator: "#")
            let key = String(parts[0].split(separator: "@")[0])
            let name = m.controls.first { $0.actionKey(m.deviceKey) == key }.map(m.label) ?? Int(key).map(buttonName) ?? L.t("rule.otherMouse")
            return parts.count > 1 ? name + " · " + L.t("trigger.\(parts[1])").lowercased() : name
        }
    }

    private func axis(_ a: ScrollAxis) -> String {
        var text: String
        switch a.mode {
        case .system: text = L.t("scroll.system")
        case .lines: text = L.t("rule.lines", a.lines)
        case .pixels: text = L.t("rule.pixels", a.pixels)
        case .smooth: text = L.t("scroll.smooth")
        }
        if a.reverse { text += ", " + L.t("rule.reversed") }
        return text
    }
    private func pointer(_ p: PointerSettings) -> String {
        if !p.custom { return L.t("scroll.system") }
        return L.num(p.speed) + " ×" + (p.disableAcceleration ? ", " + L.t("rule.noAccel") : "")
    }

    private func value(_ kind: RuleKind, in r: Rules?) -> String {
        let b = base
        switch kind {
        case .vertical: return axis(r?.vertical ?? b.scroll.vertical)
        case .horizontal: return axis(r?.horizontal ?? b.scroll.horizontal)
        case .shift: return modifierName(r?.shift ?? b.scroll.shift)
        case .command: return modifierName(r?.command ?? b.scroll.command)
        case .option: return modifierName(r?.option ?? b.scroll.option)
        case .control: return modifierName(r?.control ?? b.scroll.control)
        case .pointer: return pointer(r?.pointer ?? b.pointer)
        case let .button(slot): return actionName(r?.buttons?[slot] ?? b.buttons[slot] ?? ButtonAction())
        }
    }

    private func add(_ kind: RuleKind) {
        let b = base
        m.editApp { p in
            switch kind {
            case .vertical: p.rules.vertical = b.scroll.vertical
            case .horizontal: p.rules.horizontal = b.scroll.horizontal
            case .shift: p.rules.shift = b.scroll.shift
            case .command: p.rules.command = b.scroll.command
            case .option: p.rules.option = b.scroll.option
            case .control: p.rules.control = b.scroll.control
            case .pointer: p.rules.pointer = b.pointer
            case let .button(slot): var all = p.rules.buttons ?? [:]; all[slot] = b.buttons[slot] ?? ButtonAction(); p.rules.buttons = all
            }
        }
    }
    private func remove(_ kind: RuleKind) {
        m.editApp { p in
            switch kind {
            case .vertical: p.rules.vertical = nil
            case .horizontal: p.rules.horizontal = nil
            case .shift: p.rules.shift = nil
            case .command: p.rules.command = nil
            case .option: p.rules.option = nil
            case .control: p.rules.control = nil
            case .pointer: p.rules.pointer = nil
            case let .button(slot): p.rules.buttons?[slot] = nil; if p.rules.buttons?.isEmpty == true { p.rules.buttons = nil }
            }
        }
    }

    private func choices(_ kind: RuleKind) -> [(String, () -> Void)] {
        var items: [(String, () -> Void)] = []
        switch kind {
        case .vertical, .horizontal:
            let path: WritableKeyPath<Rules, ScrollAxis?> = kind == .vertical ? \.vertical : \.horizontal
            let fallback = kind == .vertical ? base.scroll.vertical : base.scroll.horizontal
            func set(_ change: @escaping (inout ScrollAxis) -> Void) -> () -> Void {
                { m.editApp { p in var a = p.rules[keyPath: path] ?? fallback; change(&a); p.rules[keyPath: path] = a } }
            }
            items.append((L.t("scroll.system"), set { $0.mode = .system; $0.gain = 1 }))
            if kind == .horizontal { items += [2, 3, 5].map { n in (L.t("rule.gain", n), set { $0.mode = .system; $0.gain = n }) } }
            items += [1, 3, 5, 8].map { n in (L.t("rule.lines", n), set { $0.mode = .lines; $0.lines = n }) }
            items += [20, 40, 80, 120].map { n in (L.t("rule.pixels", n), set { $0.mode = .pixels; $0.pixels = n }) }
            items.append((L.t("scroll.smooth"), set { $0.mode = .smooth }))
            items.append((L.t("rule.reverseToggle"), set { $0.reverse.toggle() }))
        case .shift, .command, .option, .control:
            let path: WritableKeyPath<Rules, WheelModifier?> = kind == .shift ? \.shift : kind == .command ? \.command : kind == .option ? \.option : \.control
            items = WheelModifier.allCases.map { v in (modifierName(v), { m.editApp { $0.rules[keyPath: path] = v } }) }
        case .pointer:
            func set(_ change: @escaping (inout PointerSettings) -> Void) -> () -> Void {
                { m.editApp { p in
                    var s = p.rules.pointer ?? base.pointer
                    if !s.custom { s.speed = m.systemSpeed; s.custom = true }
                    change(&s); p.rules.pointer = s
                } }
            }
            items.append((L.t("rule.accelToggle"), set { $0.disableAcceleration.toggle() }))
            items += [0.35, 0.69, 1.0, 1.4, 2.0, 3.0].map { v in (L.num(v) + " ×", set { $0.speed = v }) }
        case let .button(slot):
            items = m.choices { a in m.editApp { p in var all = p.rules.buttons ?? [:]; all[slot] = a; p.rules.buttons = all } }
        }
        items.append((L.t("rule.remove"), { remove(kind) }))
        return items
    }

    private func rules(_ p: AppProfile) -> some View {
        let rows = present(p)
        return Card(title: L.t("app.rules"), grow: true) {
            ScrollView {
                VStack(spacing: 0) {
                    line(AnyView(Text(L.t("app.colSetting"))), AnyView(Text(L.t("app.colHere"))), L.t("app.colGeneral"), header: true)
                    ForEach(rows, id: \.self) { kind in
                        line(AnyView(Text(title(kind)).lineLimit(1).help(title(kind))), AnyView(here(kind, p)), value(kind, in: nil))
                    }
                }
            }
            if rows.isEmpty { Hint(L.t("app.noRule")) }
            HStack(spacing: 8) {
                Spacer()
                Pick(value: L.t("app.addRule"), items: offered.filter { !rows.contains($0) }.map { kind in (title(kind), { add(kind) }) }, width: 170)
                Button(L.t("app.delete")) { m.removeApp() }.buttonStyle(Btn())
                Spacer()
            }
        }
    }

    /// Valeur dans cette appli : un clic ouvre la liste des choix.
    private func here(_ kind: RuleKind, _ p: AppProfile) -> some View {
        Button {
            let menu = NSMenu()
            for (title, action) in choices(kind) {
                let target = MenuAction(action)
                let i = NSMenuItem(title: title, action: #selector(MenuAction.go), keyEquivalent: ""); i.target = target; i.representedObject = target
                menu.addItem(i)
            }
            menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        } label: {
            Text(value(kind, in: p.rules)).foregroundStyle(C.accentText).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private func line(_ a: AnyView, _ b: AnyView, _ c: String, header: Bool = false) -> some View {
        GeometryReader { g in
            HStack(spacing: 0) {
                a.padding(.horizontal, 8).frame(width: g.size.width * 0.34, alignment: .leading)
                b.padding(.horizontal, 8).frame(width: g.size.width * 0.30, alignment: .leading)
                Text(c).lineLimit(1).help(c).foregroundStyle(C.textMuted).padding(.horizontal, 8).frame(width: g.size.width * 0.36, alignment: .leading)
            }.frame(height: g.size.height)
        }
        .font(header ? ui(11, .semibold) : ui(13)).foregroundStyle(header ? C.textMuted : C.text)
        .frame(height: header ? 22 : 29)
        .overlay(alignment: .top) { if !header { Rectangle().fill(C.border).frame(height: 1) } }
    }
}
