// mMOUSE — pages de réglage d'une souris : vue d'ensemble, boutons, défilement, pointeur, gestes.
import SwiftUI

func buttonName(_ n: Int) -> String {
    switch n { case 1: return L.t("button.right"); case 2: return L.t("button.middle"); case 3: return L.t("button.back"); case 4: return L.t("button.forward"); default: return L.t("button.other", n + 1) }
}
func signalName(_ s: Signal) -> String {
    switch s.kind {
    case .button: return buttonName(s.code)
    case .key: return L.t("control.key", KeyName.modifiers(s.modifiers) + KeyName.key(s.code))
    case .pan: return L.t(s.code > 0 ? "control.panPlus" : "control.panMinus")
    case .media:
        let kinds: [Int: ActionKind] = [0: .volumeUp, 1: .volumeDown, 2: .brightnessUp, 3: .brightnessDown, 7: .mute, 16: .playPause, 17: .nextTrack, 18: .previousTrack]
        return L.t("control.media", kinds[s.code].map { L.t("act.\($0.rawValue)") } ?? "\(s.code)")
    case .consumer: return L.t("control.consumer", String(format: "%03X", s.code))
    }
}
func actionName(_ a: ButtonAction) -> String {
    if a.kind == .keystroke { return a.label ?? L.t("act.keystroke") }
    if a.kind == .script, let path = a.path { return (path as NSString).lastPathComponent }
    if a.kind == .shortcut, let name = a.path { return name }
    return L.t("act.\(a.kind.rawValue)")
}
func modifierName(_ m: WheelModifier) -> String { L.t("mod.\(m.rawValue)") }

@MainActor
extension Model {
    func bind<T>(_ path: WritableKeyPath<Profile, T>) -> Binding<T> { Binding(get: { self.profile[keyPath: path] }, set: { self.profile[keyPath: path] = $0 }) }
    func number(_ path: WritableKeyPath<Profile, Int>) -> Binding<Double> { Binding(get: { Double(self.profile[keyPath: path]) }, set: { self.profile[keyPath: path] = Int($0) }) }
    /// Toute retouche du pointeur en prend la main, en partant de la vitesse actuelle de macOS.
    func editPointer(_ change: (inout PointerSettings) -> Void) {
        var p = profile.pointer
        if !p.custom { p.speed = systemSpeed; p.custom = true }
        change(&p); profile.pointer = p
    }
    var speed: Double { profile.pointer.custom ? profile.pointer.speed : systemSpeed }
    var speedBinding: Binding<Double> { Binding(get: { self.speed }, set: { v in self.editPointer { $0.speed = v } }) }
    var sensitivityBinding: Binding<Double> { Binding(get: { Double(self.profile.pointer.sensitivity) }, set: { v in self.editPointer { $0.sensitivity = Int(v) } }) }

    /// Actions proposées dans les listes : chacune va à `receive`.
    func choices(_ receive: @escaping (ButtonAction) -> Void, original: Bool = true) -> [(String, () -> Void)] {
        let kinds: [ActionKind] = [.original, .back, .forward, .missionControl, .appExpose, .showDesktop, .launchpad, .spaceLeft, .spaceRight,
                                   .playPause, .nextTrack, .previousTrack, .volumeUp, .volumeDown, .mute, .brightnessUp, .brightnessDown,
                                   .leftClick, .rightClick, .middleClick, .none]
        var items: [(String, () -> Void)] = kinds.filter { original || $0 != .original }.map { k in (L.t("act.\(k.rawValue)"), { receive(ButtonAction(kind: k)) }) }
        items.append((L.t("act.record"), { self.recordKeys(receive) }))
        return items
    }
    func actionItems(_ signal: Signal) -> [(String, () -> Void)] { choices { self.setAction(signal, $0) } }
}

struct MainPage: View {
    @ObservedObject var m: Model
    private var tabs: [Tab] { Tab.allCases.filter { $0 != .logitech || m.current?.isLogitech == true } }
    var body: some View {
        let tab = tabs.contains(m.tab) ? m.tab : .overview
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tab == .overview || tab == .logitech ? m.current?.name ?? L.t("side.none") : title(tab)).font(ui(20, .bold)).tracking(0.5).foregroundStyle(C.textStrong).lineLimit(1)
                    Text(subtitle(tab)).font(ui(12)).foregroundStyle(C.textMuted).lineLimit(2)
                }
                Spacer(minLength: 8)
                Seg(items: tabs.map(title), selected: tabs.firstIndex(of: tab)!, padding: tabs.count > 5 ? 6 : 8) { m.tab = tabs[$0]; m.setDetecting(false); m.stopRecording() }.fixedSize()
            }.frame(minHeight: 44)
            switch tab {
            case .overview: OverviewPage(m: m)
            case .buttons: ButtonsPage(m: m)
            case .scroll: ScrollPage(m: m)
            case .pointer: PointerPage(m: m)
            case .gestures: GesturesPage(m: m)
            case .logitech: LogitechPage(m: m)
            }
        }
    }
    private func title(_ t: Tab) -> String { L.t("tab.\(t.rawValue)") }
    private func subtitle(_ t: Tab) -> String {
        switch t {
        case .overview: return L.t("profile.general")
        case .logitech: return L.t("hw.sub")
        default: return (m.current?.name ?? L.t("side.none")) + " · " + L.t("side.allApps").lowercased()
        }
    }
}

func columns<A: View, B: View>(@ViewBuilder _ a: () -> A, @ViewBuilder _ b: () -> B) -> some View {
    HStack(alignment: .top, spacing: 12) {
        VStack(spacing: 12) { a() }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        VStack(spacing: 12) { b() }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct OverviewPage: View {
    @ObservedObject var m: Model
    var body: some View {
        columns {
            Card(title: L.t("tab.1"), more: m.detecting ? L.t(m.detected == 1 ? "detect.doneOne" : "detect.done", m.detected) : L.t("detect.start"), moreAction: { m.setDetecting(!m.detecting) }, grow: true) {
                if m.detecting { DetectionNote(m: m) }
                MouseDrawing(m: m, compact: true).frame(height: 180)
                ScrollView { rows }.frame(maxHeight: .infinity)
                if !m.learned { Hint(L.t("detect.invite")) }
            }
        } _: {
            Card(title: L.t("tab.2")) { ScrollBasics(m: m, axis: \.scroll.vertical, summary: true)
                Check(label: L.t("scroll.reverseV"), on: m.profile.scroll.vertical.reverse) { m.profile.scroll.vertical.reverse.toggle() }
                Check(label: L.t("scroll.reverseH"), on: m.profile.scroll.horizontal.reverse) { m.profile.scroll.horizontal.reverse.toggle() }
                Check(label: L.t("scroll.shiftH"), on: m.profile.scroll.shift == .horizontal) { m.profile.scroll.shift = m.profile.scroll.shift == .horizontal ? .none : .horizontal }
                Check(label: L.t("scroll.cmdZoom"), on: m.profile.scroll.command == .zoom) { m.profile.scroll.command = m.profile.scroll.command == .zoom ? .none : .zoom }
            }
            Card(title: L.t("tab.3"), grow: true) {
                Check(label: L.t("pointer.noAccel"), on: m.profile.pointer.custom && m.profile.pointer.disableAcceleration) { m.editPointer { $0.disableAcceleration.toggle() } }
                SlideRow(label: L.t("pointer.speed"), shown: L.num(m.speed) + " ×", value: m.speedBinding, range: 0...3, step: 0.05)
                Curve(speed: m.speed, linear: m.profile.pointer.disableAcceleration, left: L.t("pointer.curveY"), right: L.t("pointer.curveX"))
                Hint(L.t("pointer.curveHint"))
            }
        }
    }
    private var rows: some View {
        VStack(spacing: 0) {
            row(1, L.t("button.left")) { Pick(value: L.t("act.primary"), items: [], width: 140).pending().help(L.t("button.leftNote")) }
            ForEach(Array(m.controls.enumerated()), id: \.element) { i, s in
                Divider().overlay(C.border)
                row(i + 2, m.label(s)) { Pick(value: actionName(m.action(s)), items: m.actionItems(s), width: 140) }
                    .background(s == (m.pressed ?? m.edited) ? C.surfaceSelected : .clear)
                    .contentShape(Rectangle()).onTapGesture { m.selected = s }
            }
        }
    }
    private func row<V: View>(_ n: Int, _ name: String, @ViewBuilder _ trailing: () -> V) -> some View {
        HStack(spacing: 9) {
            Number(n: n)
            Text(name).foregroundStyle(C.textMuted).lineLimit(1).help(name)
            Spacer(minLength: 0)
            trailing()
        }.frame(height: 33)
    }
}

struct DetectionNote: View {
    @ObservedObject var m: Model
    var body: some View {
        VStack(spacing: 8) {
            Warning(text: L.t("detect.hint"))
            if !m.inputMonitoring { Button(L.t("detect.allowInput")) { Dialogs.openInputMonitoring() }.buttonStyle(Btn()) }
        }
    }
}

/// Mode et distance par cran d'un axe.
struct ScrollBasics: View {
    @ObservedObject var m: Model
    let axis: WritableKeyPath<Profile, ScrollAxis>
    var horizontal = false
    var summary = false                // vue d'ensemble : on renvoie vers l'onglet Défilement
    var body: some View {
        let a = m.profile[keyPath: axis]
        Seg(items: [L.t("scroll.system"), L.t("scroll.lines"), L.t("scroll.pixels"), L.t("scroll.smooth")], selected: ScrollMode.allCases.firstIndex(of: a.mode)!, full: true) {
            m.profile[keyPath: axis].mode = ScrollMode.allCases[$0]
        }
        switch a.mode {
        case .system:
            Hint(L.t("scroll.systemHint"))
            if horizontal { SlideRow(label: L.t("scroll.gain"), shown: "×\(a.gain)", value: m.number(axis.appending(path: \.gain)), range: 1...10, step: 1) }
        case .lines: SlideRow(label: L.t(horizontal ? "scroll.columnsPer" : "scroll.linesPer"), shown: "\(a.lines)", value: m.number(axis.appending(path: \.lines)), range: 1...10, step: 1)
        case .pixels: SlideRow(label: L.t("scroll.pixelsPer"), shown: "\(a.pixels)", value: m.number(axis.appending(path: \.pixels)), range: 5...200, step: 5)
        case .smooth: if summary { Hint(L.t("scroll.smoothHint")) }
        }
    }
}

struct ButtonsPage: View {
    @ObservedObject var m: Model
    var body: some View {
        VStack(spacing: 12) {
            Card {
                HStack(spacing: 8) {
                    Text(L.t("draw.title")).font(ui(14, .bold)).foregroundStyle(C.textStrong).fixedSize()
                    Text(L.t("draw.shape")).font(ui(12)).foregroundStyle(C.textMuted).padding(.leading, 6).fixedSize()
                    Pick(value: m.drawing.title, items: shapes, width: 150)
                    Spacer(minLength: 6)
                    Text(L.t(m.controls.contains(where: m.isNew) ? "draw.place" : "draw.press")).font(ui(12, .medium)).foregroundStyle(C.textMuted)
                        .lineLimit(2).multilineTextAlignment(.trailing)
                }
                MouseDrawing(m: m).frame(height: 210).padding(.horizontal, -13)
            }
            Card(title: L.t("buttons.table"), more: m.detecting ? L.t(m.detected == 1 ? "detect.doneOne" : "detect.done", m.detected) : L.t("detect.start"), moreAction: { m.setDetecting(!m.detecting) }, grow: true) {
                if m.detecting { DetectionNote(m: m) }
                ScrollView {
                    VStack(spacing: 0) {
                        line(L.t("col.button"), L.t("col.short"), L.t("col.long"), L.t("col.double"), header: true)
                        line(L.t("button.left"), L.t("act.primary"), "—", "—", number: 1)
                        ForEach(Array(m.controls.enumerated()), id: \.element) { i, s in
                            Button { m.selected = s; m.stopRecording() } label: {
                                line(m.label(s), actionName(m.action(s)), cell(s, .long), cell(s, .double), number: i + 2, selected: s == (m.pressed ?? m.edited), new: m.isNew(s))
                            }.buttonStyle(.plain)
                        }
                    }
                }
                Hint(L.t(m.learned ? "detect.missing" : "detect.invite"))
            }
        }
    }
    private func cell(_ s: Signal, _ t: Trigger) -> String {
        let a = m.action(s, t)
        return a.kind == .original ? "—" : actionName(a)
    }
    private var shapes: [(String, () -> Void)] {
        [(L.t("draw.auto", m.automaticDrawing.title), { m.setShape(nil) })] + Drawings.all.map { d in (d.title, { m.setShape(d.id) }) }
    }
    private func line(_ a: String, _ b: String, _ c: String, _ d: String, header: Bool = false, number: Int? = nil, selected: Bool = false, new: Bool = false) -> some View {
        GeometryReader { g in
            HStack(spacing: 0) {
                HStack(spacing: 8) {
                    if let number { Number(n: number) }
                    Text(a).lineLimit(1).help(a)
                    if new { Text(L.t("draw.new")).font(ui(10, .bold)).foregroundStyle(C.warningSoft).padding(.horizontal, 5).padding(.vertical, 1)
                        .background(C.warningBg, in: RoundedRectangle(cornerRadius: 4)).fixedSize() }
                }.cell(g.size.width * 0.31)
                Text(b).lineLimit(1).help(b).cell(g.size.width * 0.27)
                Text(c).lineLimit(1).help(c).foregroundStyle(c == "—" ? C.textMuted : C.text).cell(g.size.width * 0.21)
                Text(d).lineLimit(1).help(d).foregroundStyle(d == "—" ? C.textMuted : C.text).cell(g.size.width * 0.21)
            }.frame(height: g.size.height)
        }
        .font(header ? ui(11, .semibold) : ui(13)).foregroundStyle(header ? C.textMuted : C.text)
        .frame(height: header ? 22 : 29).background(selected ? C.surfaceSelected : .clear)
        .overlay(alignment: .top) { if !header { Rectangle().fill(C.border).frame(height: 1) } }.contentShape(Rectangle())
    }
}
private extension View { func cell(_ w: CGFloat) -> some View { padding(.horizontal, 8).frame(width: w, alignment: .leading) } }

struct ButtonEditor: View {
    @ObservedObject var m: Model
    private struct Group { let title: String; let kinds: [ActionKind] }
    private var groups: [Group] {
        [Group(title: "group.original", kinds: [.original]), Group(title: "group.pages", kinds: [.back, .forward]),
         Group(title: "group.spaces", kinds: [.missionControl, .appExpose, .spaceLeft, .spaceRight, .showDesktop, .launchpad]),
         Group(title: "group.media", kinds: [.playPause, .nextTrack, .previousTrack, .volumeUp, .volumeDown, .mute]),
         Group(title: "group.brightness", kinds: [.brightnessUp, .brightnessDown]), Group(title: "group.mouse", kinds: [.leftClick, .rightClick, .middleClick])]
    }
    private func spotName(_ s: Signal) -> String {
        guard let p = m.place(s) else { return L.t("editor.unplaced") }
        return m.drawing.spot(p.spot)?.title ?? L.t("editor.free")
    }
    private func spotItems(_ s: Signal) -> [(String, () -> Void)] {
        [(L.t("editor.unplaced"), { m.unplace(s) })] + m.drawing.spots.filter { $0.id != "lc" }.map { spot in (spot.title, { m.setSpot(s, spot.id) }) }
    }
    /// Molette latérale et commandes lues sur la souris n'ont pas de relâchement : appui court seulement.
    private func instant(_ s: Signal) -> Bool { s.kind == .pan || s.kind == .consumer }

    private func scriptName(_ a: ButtonAction) -> String? {
        if a.kind == .shortcut { return a.path }
        return a.kind == .script ? a.path.map { ($0 as NSString).lastPathComponent } : nil
    }
    private func chooseFile() {
        let p = NSOpenPanel(); p.allowsMultipleSelection = false; p.canChooseDirectories = false; p.treatsFilePackagesAsDirectories = false
        if p.runModal() == .OK, let url = p.url { m.setEditorAction(ButtonAction(kind: .script, path: url.path)) }
    }
    private func scripts() -> [(String, () -> Void)] {
        var items: [(String, () -> Void)] = [(L.t("script.file"), chooseFile)]
        items += Shell.run("/usr/bin/shortcuts", ["list"]).out.split(separator: "\n").map(String.init).sorted().prefix(60).map { name in
            (name, { m.setEditorAction(ButtonAction(kind: .shortcut, path: name)) })
        }
        return items
    }

    var body: some View {
        let b = m.edited
        let trigger = instant(b) ? .short : m.trigger
        let a = m.action(b, trigger, modifiers: m.combo)
        Card(title: m.label(b), grow: true) {
            Hint(L.t("editor.sends", b.kind == .button ? L.t("button.other", b.code + 1) : b.kind == .key ? KeyName.modifiers(b.modifiers) + KeyName.key(b.code) : signalName(b)))
            Text(L.t("editor.name")).font(ui(12)).foregroundStyle(C.textMuted)
            TextField("", text: Binding(get: { m.layout.names?[b.id] ?? "" }, set: { m.setName(b, $0) }), prompt: Text(m.proposedLabel(b)).foregroundColor(C.text))
                .textFieldStyle(.plain).font(ui(13)).padding(.horizontal, 10).frame(minHeight: 30).background(C.bgSunken)
            HStack(spacing: 6) { Text(L.t("editor.spot")).font(ui(13)).fixedSize(); Spacer(minLength: 0); Pick(value: spotName(b), items: spotItems(b), width: 136) }
            Seg(items: Trigger.allCases.map { L.t("trigger.\($0.rawValue)") }, selected: Trigger.allCases.firstIndex(of: trigger)!, full: true,
                disabled: instant(b) ? [1, 2, 3] : [], padding: 8) { m.trigger = Trigger.allCases[$0]; m.stopRecording() }
            ScrollView {
                VStack(alignment: .leading, spacing: 9) {
                    if trigger == .hold { Hint(L.t("editor.holdHint")) }
                    ForEach(groups, id: \.title) { g in
                        Check(label: L.t(trigger != .short && g.title == "group.original" ? "editor.unset" : g.title), on: g.kinds.contains(a.kind), radio: true) { m.stopRecording(); m.setEditorAction(ButtonAction(kind: g.kinds[0])) }
                        if g.kinds.count > 1 && g.kinds.contains(a.kind) {
                            Pick(value: actionName(a), items: g.kinds.map { k in (L.t("act.\(k.rawValue)"), { m.setEditorAction(ButtonAction(kind: k)) }) }, width: 200).padding(.leading, 24)
                        }
                    }
                    Check(label: L.t("act.keystroke"), on: a.kind == .keystroke, radio: true) { m.recordKeys { m.setEditorAction($0) } }
                    Button { if m.recording { m.stopRecording() } else { m.recordKeys { m.setEditorAction($0) } } } label: {
                        HStack { Text(a.kind == .keystroke ? a.label ?? "" : "").foregroundStyle(C.accentText); Spacer(); Text(L.t(m.recording ? "keys.press" : "keys.record")).foregroundStyle(C.textMuted) }
                            .font(ui(13)).padding(.horizontal, 12).frame(minHeight: 36).background(C.bgSunken).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Check(label: L.t("act.script"), on: a.kind == .script || a.kind == .shortcut, radio: true, action: chooseFile)
                    Pick(value: scriptName(a) ?? L.t("script.choose"), items: [], width: 210, later: scripts)
                    Check(label: L.t("act.none"), on: a.kind == .none, radio: true) { m.stopRecording(); m.setEditorAction(ButtonAction(kind: .none)) }
                    if b.kind == .button {
                        Hint(L.t("editor.withKeys"))
                        HStack(spacing: 14) {
                            ForEach([(CGEventFlags.maskControl, "⌃"), (.maskAlternate, "⌥"), (.maskShift, "⇧"), (.maskCommand, "⌘")], id: \.1) { flag, symbol in
                                Check(label: symbol, on: m.combo & flag.rawValue != 0) { m.combo ^= flag.rawValue }
                            }
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(spacing: 8) {
                Button(L.t("button.reset")) { m.stopRecording(); m.profile.clear(b.actionKey(m.deviceKey)) }.buttonStyle(Btn())
                if m.learned { Button(L.t("button.forget")) { m.stopRecording(); m.forget(b) }.buttonStyle(Btn()) }
            }.frame(maxWidth: .infinity)
        }
        .onChange(of: b) { m.trigger = .short; m.combo = 0 }
    }
}

struct ScrollPage: View {
    @ObservedObject var m: Model
    var body: some View {
        columns {
            Card(title: L.t("scroll.vertical")) {
                ScrollBasics(m: m, axis: \.scroll.vertical)
                Check(label: L.t("scroll.reverse"), on: m.profile.scroll.vertical.reverse) { m.profile.scroll.vertical.reverse.toggle() }
                Check(label: L.t("scroll.noBounce"), on: m.profile.scroll.vertical.noBounce) { m.profile.scroll.vertical.noBounce.toggle() }
                    .disabled(m.profile.scroll.vertical.mode != .smooth).opacity(m.profile.scroll.vertical.mode == .smooth ? 1 : 0.4)
            }
            Card(title: L.t("scroll.horizontal")) {
                ScrollBasics(m: m, axis: \.scroll.horizontal, horizontal: true)
                Check(label: L.t("scroll.reverse"), on: m.profile.scroll.horizontal.reverse) { m.profile.scroll.horizontal.reverse.toggle() }
            }
            Card(title: L.t("scroll.modifiers"), grow: true) {
                modifier("⇧", \.scroll.shift); modifier("⌘", \.scroll.command); modifier("⌥", \.scroll.option); modifier("⌃", \.scroll.control)
            }
        } _: {
            let axis = m.profile[keyPath: smoothPath], s = axis.smooth, on = axis.mode == .smooth
            Card(title: L.t("smooth.title"), sub: L.t(s.style == .flow ? "smooth.subFlow" : "smooth.sub"), grow: true) {
                VStack(spacing: 9) {
                    Seg(items: [L.t("scroll.vertical"), L.t("scroll.horizontal")], selected: smoothAxis, full: true, padding: 8) { smoothAxis = $0 }
                    Check(label: L.t("smooth.force"), on: on) { m.profile[keyPath: smoothPath].mode = on ? .system : .smooth }.frame(maxWidth: .infinity, alignment: .leading)
                    Hint(L.t("smooth.forceHint"))
                    VStack(spacing: 9) {
                        Seg(items: [L.t("smooth.styleImpulse"), L.t("smooth.styleFlow")], selected: SmoothStyle.allCases.firstIndex(of: s.style)!, full: true, padding: 8) { i in
                            m.profile[keyPath: smoothPath].smooth.style = SmoothStyle.allCases[i]
                        }
                        Seg(items: [L.t("smooth.soft"), L.t("smooth.natural"), L.t("smooth.quick"), L.t("smooth.custom")], selected: SmoothPreset.allCases.firstIndex(of: s.preset)!, full: true, padding: 8) { i in
                            let preset = SmoothPreset.allCases[i]
                            if preset == .custom { m.profile[keyPath: smoothPath].smooth.preset = .custom }
                            else { var n = Smooth.preset(preset); n.style = s.style; m.profile[keyPath: smoothPath].smooth = n }
                        }
                        slide("smooth.response", L.num(s.response), \.response, 0...1)
                        slide("smooth.speed", L.num(s.speed) + " ×", \.speed, 0.2...(smoothAxis == 1 ? 6 : 3))
                        slide("smooth.accel", L.num(s.acceleration), \.acceleration, 0...2)
                        slide("smooth.inertia", L.num(s.inertia), \.inertia, 0...1)
                        Curve(speed: 1, linear: true, smooth: true, flow: s.style == .flow, left: L.t("smooth.curveY"), right: L.t(s.style == .flow ? "smooth.curveXFlow" : "smooth.curveX")).frame(maxHeight: .infinity)
                    }.disabled(!on).opacity(on ? 1 : 0.4)
                }
            }
        }
    }
    /// Axe dont on règle le défilement fluide (0 : vertical, 1 : horizontal).
    @State private var smoothAxis = 0
    private var smoothPath: WritableKeyPath<Profile, ScrollAxis> { smoothAxis == 0 ? \.scroll.vertical : \.scroll.horizontal }
    /// Toucher un curseur fait passer au préréglage « Personnalisé ».
    private func slide(_ key: String, _ shown: String, _ path: WritableKeyPath<Smooth, Double>, _ range: ClosedRange<Double>) -> some View {
        SlideRow(label: L.t(key), shown: shown, value: Binding(get: { m.profile[keyPath: smoothPath].smooth[keyPath: path] }, set: { v in
            var s = m.profile[keyPath: smoothPath].smooth
            s[keyPath: path] = v; s.preset = .custom
            m.profile[keyPath: smoothPath].smooth = s
        }), range: range, step: 0.05)
    }
    private func modifier(_ key: String, _ path: WritableKeyPath<Profile, WheelModifier>) -> some View {
        PickRow(label: L.t("scroll.plusWheel", key), value: modifierName(m.profile[keyPath: path]),
                items: WheelModifier.allCases.map { v in (modifierName(v), { m.profile[keyPath: path] = v }) })
    }
}

struct PointerPage: View {
    @ObservedObject var m: Model
    var body: some View {
        columns {
            Card(title: L.t("pointer.speed")) {
                Check(label: L.t("pointer.noAccel"), on: m.profile.pointer.custom && m.profile.pointer.disableAcceleration) { m.editPointer { $0.disableAcceleration.toggle() } }
                SlideRow(label: L.t("pointer.speed"), shown: L.num(m.speed) + " ×", value: m.speedBinding, range: 0...3, step: 0.05)
                SlideRow(label: L.t("pointer.sensitivity"), shown: m.profile.pointer.sensitivity.formatted(.number.locale(Locale(identifier: L.code)).grouping(.automatic)), value: m.sensitivityBinding, range: 400...3200, step: 100)
                HStack { Spacer(); Button(L.t("pointer.revert")) { m.profile.pointer = PointerSettings() }.buttonStyle(Btn()).disabled(!m.profile.pointer.custom); Spacer() }
            }
            Card(title: L.t("pointer.asScroll")) {
                let comfort = m.profile.comfort
                Check(label: L.t("pointer.asScrollOn"), on: comfort.dragScroll) { m.profile.comfort.dragScroll.toggle() }
                PickRow(label: L.t("pointer.onlyWith"), value: L.t("pointer.held", buttonName(comfort.dragButton)),
                        items: [2, 3, 4, 5].map { n in (L.t("pointer.held", buttonName(n)), { m.profile.comfort.dragButton = n }) })
                SlideRow(label: L.t("pointer.dragSpeed"), shown: L.num(comfort.dragSpeed) + " ×", value: m.bind(\.comfort.dragSpeed), range: 0.25...3, step: 0.05)
            }
            Card(title: L.t("pointer.comfort"), grow: true) {
                let comfort = m.profile.comfort
                Check(label: L.t("pointer.focus"), on: comfort.focusFollows) { m.profile.comfort.focusFollows.toggle() }
                Check(label: L.t("pointer.debounce"), on: comfort.debounce) { m.profile.comfort.debounce.toggle() }
                SlideRow(label: L.t("pointer.delay"), shown: "\(comfort.debounceMs) ms", value: m.number(\.comfort.debounceMs), range: 10...100, step: 5)
            }
        } _: {
            Card(title: L.t("pointer.curve"), grow: true) {
                Curve(speed: m.speed, linear: m.profile.pointer.disableAcceleration, left: L.t("pointer.curveY"), right: L.t("pointer.curveX")).frame(maxHeight: .infinity)
                Hint(L.t("pointer.curveHint"))
            }
        }
    }
}

