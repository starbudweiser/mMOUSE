// mMOUSE — le dessin de la souris : côté pouce et dessus, un repère numéroté par commande, placement au clic ou en glissant.
import SwiftUI

struct MouseDrawing: View {
    @ObservedObject var m: Model
    var compact = false               // vue d'ensemble : numéros seuls
    @State private var dragged: Signal?
    @State private var began = false

    private struct Mark { let n: Int; let signal: Signal?; let name: String; let point: CGPoint; let spot: String?; var at = CGPoint.zero; var leading = true }
    private struct Pane { let v: String; let crop: CGRect; let k: CGFloat; let origin: CGPoint
        func screen(_ p: CGPoint) -> CGPoint { CGPoint(x: origin.x + (p.x - crop.minX) * k, y: origin.y + p.y * k) }
        func drawing(_ p: CGPoint) -> CGPoint { CGPoint(x: (p.x - origin.x) / k + crop.minX, y: (p.y - origin.y) / k) }
    }

    private func panes(_ size: CGSize) -> [Pane] {
        ["side", "top"].enumerated().map { i, v in
            let crop = !compact ? CGRect(x: 0, y: 0, width: Drawings.width, height: Drawings.height)
                : v == "top" ? CGRect(x: 71, y: 0, width: 180, height: Drawings.height) : CGRect(x: 40, y: 0, width: 242, height: Drawings.height)
            // En réduit, la légende garde sa place sous le dessin.
            let w = size.width / 2, h = size.height - (compact ? 10 : 0), k = min(w / crop.width, h / crop.height)
            return Pane(v: v, crop: crop, k: k, origin: CGPoint(x: CGFloat(i) * w + (w - crop.width * k) / 2, y: (h - crop.height * k) / 2))
        }
    }

    private var marks: [(String, Mark)] {
        var out: [(String, Mark)] = []
        if let s = m.drawing.spot("lc") { out.append((s.v, Mark(n: 1, signal: nil, name: L.t("button.left"), point: CGPoint(x: s.x, y: s.y), spot: s.id))) }
        for (i, signal) in m.controls.enumerated() {
            guard let p = m.place(signal) else { continue }
            out.append((p.v, Mark(n: i + 2, signal: signal, name: m.label(signal), point: CGPoint(x: p.x, y: p.y), spot: p.spot)))
        }
        return out
    }

    /// Position des numéros : à gauche et à droite du dessus ; au-dessus et au-dessous de la vue de côté.
    private func layout(_ list: [Mark], _ pane: Pane, _ ctx: GraphicsContext?) -> [Mark] {
        var out: [Mark] = []
        let list = list.filter { m.drawing.spot($0.spot)?.grid != true }
        if pane.v == "top" {
            let gap = compact ? 18 / pane.k : 23
            for left in [true, false] {
                var side = list.filter { ($0.point.x < 161) == left }.sorted { $0.point.y < $1.point.y }
                var y: CGFloat = 16
                for i in side.indices {
                    side[i].leading = !left
                    side[i].at = CGPoint(x: left ? (compact ? 92 : 90) : (compact ? 231 : 234), y: max(y, side[i].point.y)); y = side[i].at.y + gap
                }
                var maxY: CGFloat = Drawings.height - 22
                for i in side.indices.reversed() { side[i].at.y = min(side[i].at.y, maxY); maxY = side[i].at.y - gap }
                out += side
            }
        } else {
            for bottom in [false, true] {
                var band = list.filter { ($0.point.y >= 112) == bottom }.sorted { $0.point.x < $1.point.x }
                let rows = band.count > 4 ? 3 : band.count > 2 ? 2 : 1
                for i in band.indices {
                    let center = pane.crop.minX + pane.crop.width * (CGFloat(i) + 0.5) / CGFloat(band.count)
                    let text = compact ? 0 : ctx?.resolve(Text(band[i].name).font(ui(10.5))).measure(in: CGSize(width: 400, height: 40)).width ?? CGFloat(band[i].name.count) * 5.6
                    let step = CGFloat(i % rows) * 24
                    band[i].at = CGPoint(x: center - (compact ? 0 : (22 + text) / 2 - 9), y: bottom ? 178 + (rows > 1 ? min(step, 20) : 2) : 22 + step)
                }
                out += band
            }
        }
        return out
    }

    var body: some View {
        GeometryReader { g in
            Canvas { ctx, size in
                let all = marks, drawing = m.drawing
                for pane in panes(size) {
                    let here = all.filter { $0.0 == pane.v }.map(\.1)
                    let lit = Set(here.filter { isLit($0.signal) }.compactMap { drawing.spot($0.spot).map { $0.share ?? $0.id } })
                    var d = ctx
                    d.translateBy(x: pane.origin.x - pane.crop.minX * pane.k, y: pane.origin.y)
                    d.scaleBy(x: pane.k, y: pane.k)
                    for e in pane.v == "top" ? drawing.top : drawing.side {
                        let p = SVGPath.path(e)
                        switch e.c {
                        case "body": d.fill(p, with: .color(C.control)); d.stroke(p, with: .color(C.borderControl), lineWidth: 1.1)
                        case "ball": d.fill(p, with: .color(C.controlStrong)); d.stroke(p, with: .color(C.borderControl), lineWidth: 1.1)
                        case "led": d.fill(p, with: .color(C.accent))
                        case "dot": d.fill(p, with: .color(C.textMuted))
                        default: d.stroke(p, with: .color(C.borderControl), style: StrokeStyle(lineWidth: e.c == "ln" ? 0.9 : 1, lineCap: .round))
                        }
                    }
                    for s in drawing.spots where s.v == pane.v {
                        let hot = lit.contains(s.id)
                        for e in s.part {
                            let p = SVGPath.path(e)
                            d.fill(p, with: .color(hot ? C.accentFill : C.controlStrong)); d.stroke(p, with: .color(hot ? C.accentText : C.borderControl), lineWidth: hot ? 1.5 : 1)
                        }
                        if let r = s.ridges { d.stroke(SVGPath.parse(r), with: .color(C.borderControl), lineWidth: 0.9) }
                    }
                    // Repère posé hors des pièces connues : une pastille à cet endroit.
                    for mark in here where mark.spot == nil {
                        let p = Path(ellipseIn: CGRect(x: mark.point.x - 8, y: mark.point.y - 8, width: 16, height: 16))
                        d.fill(p, with: .color(isLit(mark.signal) ? C.accentFill : C.controlStrong)); d.stroke(p, with: .color(C.borderControl), lineWidth: 1)
                    }
                    for mark in here where drawing.spot(mark.spot)?.grid == true {
                        ctx.draw(Text("\(mark.n)").font(ui(9, .bold)).foregroundColor(isLit(mark.signal) ? .white : C.text), at: pane.screen(mark.point))
                    }
                    let r: CGFloat = compact ? 8 : 9
                    for mark in layout(here, pane, ctx) {
                        let on = isLit(mark.signal), c = pane.screen(mark.at), a = pane.screen(mark.point)
                        let from = pane.v == "top" ? CGPoint(x: c.x + (mark.leading ? -r - 1 : r + 1), y: c.y) : CGPoint(x: c.x, y: c.y + (mark.at.y < 112 ? r : -r))
                        var lead = Path(); lead.move(to: from); lead.addLine(to: a)
                        ctx.stroke(lead, with: .color(on ? C.accentText : C.textMuted), lineWidth: on ? 1.8 : 0.8)
                        ctx.fill(Path(ellipseIn: CGRect(x: a.x - 2.2, y: a.y - 2.2, width: 4.4, height: 4.4)), with: .color(on ? C.accentText : C.text))
                        let circle = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
                        ctx.fill(circle, with: .color(Brand.number))
                        if on { ctx.stroke(circle, with: .color(C.textStrong), lineWidth: 2) }
                        ctx.draw(Text("\(mark.n)").font(ui(10, .bold)).foregroundColor(.white), at: c)
                        if !compact {
                            ctx.draw(Text(mark.name).font(ui(10.5, on ? .bold : .regular)).foregroundColor(on ? C.accentText : C.text),
                                     at: CGPoint(x: c.x + (mark.leading ? 13 : -13), y: c.y), anchor: mark.leading ? .leading : .trailing)
                        }
                    }
                    ctx.draw(Text(L.t(pane.v == "top" ? "draw.top" : "draw.side")).font(ui(10, .semibold)).foregroundColor(C.textMuted),
                             at: CGPoint(x: pane.screen(CGPoint(x: 161, y: 0)).x, y: size.height - 6))
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in touch(v, g.size) }.onEnded { v in release(v, g.size) })
        }
        .accessibilityElement().accessibilityLabel(L.t("draw.title"))
    }

    private func isLit(_ s: Signal?) -> Bool { guard let s else { return false }; return s == m.pressed || s == m.edited }

    private func hit(_ p: CGPoint, _ size: CGSize) -> Mark? {
        let all = marks
        for pane in panes(size) {
            let here = all.filter { $0.0 == pane.v }.map(\.1)
            let near: (CGPoint) -> Bool = { hypot($0.x - p.x, $0.y - p.y) < 11 }
            if let found = layout(here, pane, nil).first(where: { near(pane.screen($0.at)) || near(pane.screen($0.point)) }) { return found }
            if let found = here.first(where: { m.drawing.spot($0.spot)?.grid == true && near(pane.screen($0.point)) }) { return found }
        }
        return nil
    }
    private func target(_ p: CGPoint, _ size: CGSize) -> (String, CGPoint)? {
        for pane in panes(size) {
            let q = pane.drawing(p)
            if q.x >= 0 && q.x <= Drawings.width && p.x >= pane.origin.x && p.x <= pane.origin.x + pane.crop.width * pane.k { return (pane.v, q) }
        }
        return nil
    }
    private func touch(_ v: DragGesture.Value, _ size: CGSize) {
        if !began {
            began = true
            if let s = hit(v.startLocation, size)?.signal { m.selected = s; m.recording = false; dragged = compact ? nil : s }
        }
        if let s = dragged, hypot(v.translation.width, v.translation.height) > 4, let (view, p) = target(v.location, size) { m.put(s, view: view, at: p) }
    }
    private func release(_ v: DragGesture.Value, _ size: CGSize) {
        defer { began = false; dragged = nil }
        // Un clic dans le vide pose la commande choisie, si elle n'a pas encore de place.
        guard !compact, hit(v.startLocation, size) == nil, hypot(v.translation.width, v.translation.height) <= 4,
              m.learned, m.place(m.edited) == nil, let (view, p) = target(v.location, size) else { return }
        m.put(m.edited, view: view, at: p)
        if let next = m.controls.first(where: { m.place($0) == nil }) { m.selected = next }
    }
}
