// mMOUSE — onglet Gestes : maintenir et glisser, boutons ensemble, bouton maintenu et molette.
import SwiftUI

struct GesturesPage: View {
    @ObservedObject var m: Model

    private func name(_ key: String) -> String {
        if let s = m.controls.first(where: { $0.actionKey(m.deviceKey) == key }) { return m.label(s) }
        return Int(key).map(buttonName) ?? key
    }
    private func key(_ s: Signal) -> String { s.actionKey(m.deviceKey) }
    /// Boutons du pouce de cette souris (ou les deux habituels).
    private var thumbs: [Signal] { Array(m.holdable.filter { $0 != .button(2) }.prefix(2)) }

    var body: some View {
        columns {
            Card(title: L.t("gesture.holdDrag"), grow: true) { drag }
        } _: {
            Card(title: L.t("gesture.chords")) { chords }
            Card(title: L.t("gesture.holdWheel"), grow: true) { wheel }
        }
    }

    @ViewBuilder private var drag: some View {
        if let s = m.gestureSignal {
            let all = m.profile.gestures.drag[key(s)] ?? [:]
            Seg(items: m.holdable.prefix(3).map(m.label), selected: min(m.gestureButton, 2), full: true, padding: 8) { m.gestureButton = $0 }
            ZStack {
                // Même tracé que la maquette (repère de 120).
                SVGPath.parse("M60 12v96M12 60h96M52 20l8-8 8 8M52 100l8 8 8-8M20 52l-8 8 8 8M100 52l8 8-8 8")
                    .applying(CGAffineTransform(scaleX: 1.25, y: 1.25))
                    .stroke(C.text, lineWidth: 1.9).frame(width: 150, height: 150)
                Circle().fill(C.accentFill).frame(width: 35, height: 35)
            }
            .frame(maxWidth: .infinity, minHeight: 120, maxHeight: .infinity).background(C.bgSunken, in: RoundedRectangle(cornerRadius: 4))
            ForEach([(Direction.up, "gesture.up"), (.down, "gesture.down"), (.left, "gesture.left"), (.right, "gesture.right")], id: \.1) { way, label in
                PickRow(label: L.t(label), value: all[way.rawValue].map(actionName) ?? L.t("act.none"), items: m.choices({ m.setDrag(s, way, $0) }, original: false))
            }
            PickRow(label: L.t("gesture.click"), value: L.t("gesture.asButtons"), items: [(L.t("gesture.openButtons"), { m.selected = s; m.tab = .buttons })])
            SlideRow(label: L.t("gesture.distance"), shown: "\(m.profile.gestures.distance) px", value: m.number(\.gestures.distance), range: 20...200, step: 5)
        } else {
            Hint(L.t("gesture.noButton"))
        }
    }

    @ViewBuilder private var chords: some View {
        // Les deux paires de départ suivent les commandes réelles de la souris.
        let rows = chordList
        ForEach(rows, id: \.id) { row in
            PickRow(label: name(row.chord.a) + " + " + name(row.chord.b), value: actionName(row.chord.action),
                    items: m.choices({ a in var c = row.chord; c.action = a; m.setChord(c) }, original: false))
        }
        HStack { Spacer(); Pick(value: L.t("gesture.addChord"), items: pairs(excluding: rows.map(\.chord)), width: 200); Spacer() }
    }

    private struct Row { let chord: Chord; var id: String { chord.a + "+" + chord.b } }
    private var chordList: [Row] {
        var base: [Chord] = []
        if thumbs.count == 2 { base.append(Chord(a: key(thumbs[0]), b: key(thumbs[1]))) }
        base.append(Chord(a: "2", b: "1"))
        for c in m.profile.gestures.chords {
            if let i = base.firstIndex(where: { $0.joins(c.a, c.b) }) { base[i] = c } else { base.append(c) }
        }
        return base.map(Row.init)
    }
    private func pairs(excluding shown: [Chord]) -> [(String, () -> Void)] {
        let all = m.controls.filter { $0.kind != .pan && $0.kind != .consumer }.map(key)
        var items: [(String, () -> Void)] = []
        for (i, a) in all.enumerated() {
            for b in all.dropFirst(i + 1) where !shown.contains(where: { $0.joins(a, b) }) {
                // Ajoutée avec « Mission Control » : la ligne apparaît et se règle aussitôt.
                items.append((name(a) + " + " + name(b), { m.setChord(Chord(a: a, b: b, action: ButtonAction(kind: .missionControl))) }))
            }
        }
        return items
    }

    @ViewBuilder private var wheel: some View {
        let usual = (thumbs + [.button(1)]).map(key)
        let others = m.profile.gestures.wheel.keys.filter { !usual.contains($0) }.sorted()
        ForEach(usual + others, id: \.self) { k in
            PickRow(label: name(k), value: title(m.profile.gestures.wheel[k] ?? .none), items: wheelItems(k))
        }
        let free = m.controls.filter { $0.kind != .pan && $0.kind != .consumer }.map(key).filter { !usual.contains($0) && !others.contains($0) }
        HStack {
            Spacer()
            Pick(value: L.t("gesture.addWheel"), items: free.map { k in (name(k), { m.profile.gestures.wheel[k] = .volume }) }, width: 200)
            Spacer()
        }
    }
    private func title(_ g: WheelGesture) -> String { g == .none ? L.t("act.none") : L.t("wheel.\(g.rawValue)") }
    private func wheelItems(_ k: String) -> [(String, () -> Void)] {
        WheelGesture.allCases.map { g in (title(g), { m.profile.gestures.wheel[k] = g == .none ? nil : g }) }
    }
}
