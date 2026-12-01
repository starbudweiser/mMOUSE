// mMOUSE — briques d'interface aux mesures des maquettes validées (maquettes/detail.html), jetons Socle.
import AppKit
import SwiftUI

enum Brand {
    static let name = "mMOUSE"
    static let pink = Socle.dynamic(dark: (0.957, 0.447, 0.714, 1), light: (0.616, 0.090, 0.302, 1))
    static let onPink = Socle.dynamic(dark: (0.102, 0.102, 0.102, 1), light: (1, 1, 1, 1))
    static let number = Color(red: 0.012, green: 0.412, blue: 0.631)
}
typealias C = Socle.C

func ui(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight) }

struct Card<Content: View>: View {
    var title: String? = nil
    var more: String? = nil
    var moreAction: () -> Void = {}
    var sub: String? = nil
    var grow = false
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let title {
                HStack {
                    Text(title).font(ui(14, .bold)).foregroundStyle(C.textStrong)
                    Spacer(minLength: 8)
                    if let more { Button(more, action: moreAction).buttonStyle(.plain).font(ui(12, .medium)).foregroundStyle(C.accentText) }
                }
            }
            if let sub { Text(sub).font(ui(12)).foregroundStyle(C.accentText).padding(.top, -5).fixedSize(horizontal: false, vertical: true) }
            content
        }
        .padding(13)
        .frame(maxWidth: .infinity, maxHeight: grow ? .infinity : nil, alignment: .topLeading)
        .background(C.surface, in: RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(C.border, lineWidth: 1).allowsHitTesting(false))
    }
}

struct Hint: View {
    let text: String
    init(_ t: String) { text = t }
    var body: some View { Text(Socle.branded(text)).font(ui(12)).foregroundStyle(C.textMuted).fixedSize(horizontal: false, vertical: true) }
}

/// Bloc prévu par la maquette mais pas encore développé : grisé, avec le lot où il arrive.
struct Soon: View {
    let lot: Int
    var body: some View {
        Text(L.t("soon", lot)).font(ui(11, .semibold)).foregroundStyle(C.textMuted)
            .padding(.horizontal, 8).padding(.vertical, 3).background(C.control, in: RoundedRectangle(cornerRadius: 4))
    }
}
extension View {
    func pending() -> some View { opacity(0.4).disabled(true) }
}

struct Check: View {
    let label: String
    var on: Bool
    var radio = false
    var action: () -> Void = {}
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 8) {
                ZStack {
                    // Rayon en arc de cercle : en « continu », un bouton radio prend une forme d'octogone.
                    RoundedRectangle(cornerRadius: radio ? 8 : 4, style: .circular).fill(on ? C.accent : C.surface)
                    RoundedRectangle(cornerRadius: radio ? 8 : 4, style: .circular).strokeBorder(on ? C.accent : C.borderControl, lineWidth: 1.5)
                    if on {
                        if radio { Circle().fill(C.onAccent).frame(width: 6, height: 6) }
                        else { Image(systemName: "checkmark").font(ui(9, .bold)).foregroundStyle(C.onAccent) }
                    }
                }.frame(width: 16, height: 16)
                if !label.isEmpty { Text(Socle.branded(label)).font(ui(13)).foregroundStyle(C.text).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading) }
            }.frame(minHeight: 20).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct FlatSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double>
    var step: Double = 0.01
    var body: some View {
        GeometryReader { g in
            let w = g.size.width - 14
            let x = 7 + w * CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound))
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3).fill(C.control).frame(height: 6).padding(.horizontal, 7)
                RoundedRectangle(cornerRadius: 3).fill(C.accent).frame(width: max(0, x - 7), height: 6).padding(.leading, 7)
                Circle().fill(.white).overlay(Circle().strokeBorder(C.border, lineWidth: 1)).frame(width: 14, height: 14).offset(x: x - 7)
            }
            .frame(maxHeight: .infinity).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { d in
                let t = Double(min(1, max(0, (d.location.x - 7) / max(1, w))))
                let raw = range.lowerBound + t * (range.upperBound - range.lowerBound)
                value = (raw / step).rounded() * step
            })
        }.frame(height: 14)
    }
}

struct SlideRow: View {
    let label: String
    let shown: String
    @Binding var value: Double
    var range: ClosedRange<Double>
    var step: Double = 0.01
    var body: some View {
        VStack(spacing: 9) {
            HStack { Text(label).font(ui(13)); Spacer(); Text(shown).font(ui(12, .semibold)).foregroundStyle(C.accentText).monospacedDigit() }
            FlatSlider(value: $value, range: range, step: step)
        }
    }
}

struct Seg: View {
    let items: [String]
    var selected: Int
    var full = false
    var disabled: Set<Int> = []
    var padding: CGFloat = 10
    var action: (Int) -> Void = { _ in }
    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, t in
                Button { action(i) } label: {
                    Text(t).font(ui(12, .medium)).lineLimit(1).fixedSize()
                        .foregroundStyle(i == selected ? .white : C.textMuted)
                        .padding(.horizontal, padding).frame(maxWidth: full ? .infinity : nil, minHeight: 26)
                        .background(i == selected ? C.accentFill : .clear, in: RoundedRectangle(cornerRadius: 4))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(disabled.contains(i)).opacity(disabled.contains(i) ? 0.4 : 1)
                    .help(disabled.contains(i) ? L.t("soon.help") : "")
            }
        }.padding(2).background(C.bgSunken, in: RoundedRectangle(cornerRadius: 4))
    }
}

/// Liste déroulante plate (angles droits) ; le menu est celui du système.
struct Pick: View {
    let value: String
    let items: [(String, () -> Void)]
    var width: CGFloat = 168
    var body: some View {
        Button {
            let menu = NSMenu()
            for (title, action) in items {
                let target = MenuAction(action)
                let i = NSMenuItem(title: title, action: #selector(MenuAction.go), keyEquivalent: "")
                i.target = target; i.representedObject = target; i.state = title == value ? .on : .off
                menu.addItem(i)
            }
            menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        } label: {
            HStack(spacing: 8) {
                Text(value).font(ui(12)).lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.down").font(ui(8, .semibold)).foregroundStyle(C.textMuted)
            }
            .padding(.horizontal, 8).frame(minWidth: width, minHeight: 26).fixedSize(horizontal: true, vertical: false)
            .background(C.bgSunken).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
final class MenuAction: NSObject {
    let run: () -> Void
    init(_ run: @escaping () -> Void) { self.run = run }
    @objc func go() { run() }
}

struct PickRow: View {
    let label: String
    let value: String
    var width: CGFloat = 168
    let items: [(String, () -> Void)]
    var body: some View {
        HStack(spacing: 10) { Text(label).font(ui(13)).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0); Pick(value: value, items: items, width: width) }
    }
}

enum BtnKind { case normal, on, large, primary, cta }
struct Btn: ButtonStyle {
    var kind = BtnKind.normal
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View { Inner(kind: kind, enabled: enabled, configuration: configuration) }
    struct Inner: View {
        let kind: BtnKind, enabled: Bool, configuration: ButtonStyleConfiguration
        @State private var hover = false
        var body: some View {
            let large = kind == .large || kind == .primary
            var fill: Color = C.control
            if hover && enabled { fill = C.controlHover }
            if configuration.isPressed { fill = C.controlPressed }
            if kind == .on { fill = C.surfaceSelected }
            if kind == .primary { fill = configuration.isPressed || hover ? C.accentFillHover : C.accentFill }
            if kind == .cta { fill = Brand.pink }
            return configuration.label
                .textCase(large ? .uppercase : nil)
                .font(kind == .cta ? ui(15, .bold) : large ? ui(13, .bold) : ui(13, .medium))
                .foregroundStyle(kind == .cta ? Brand.onPink : kind == .primary ? .white : C.text)
                .multilineTextAlignment(.center)
                .padding(.horizontal, large ? 16 : 12).padding(.vertical, 4)
                .frame(maxWidth: kind == .cta ? .infinity : nil, minHeight: kind == .cta ? 56 : large ? 36 : 28)
                .background(fill, in: RoundedRectangle(cornerRadius: 4))
                .opacity(enabled ? 1 : 0.4).contentShape(Rectangle()).onHover { hover = $0 }
        }
    }
}

struct IconLabel: View {
    let icon: String, text: String
    var body: some View { HStack(spacing: 6) { Image(systemName: icon).font(ui(12)).frame(width: 16, height: 16); Text(text).fixedSize() } }
}

enum PillKind { case ok, warning, neutral }
struct Pill: View {
    let text: String
    var kind = PillKind.ok
    var body: some View {
        Text(text).font(ui(12, .semibold)).lineLimit(1).fixedSize()
            .foregroundStyle(kind == .ok ? C.successSoft : kind == .warning ? C.warningSoft : C.textMuted)
            .padding(.horizontal, 10).frame(minHeight: 28)
            .background(kind == .ok ? C.successBg : kind == .warning ? C.warningBg : C.control, in: RoundedRectangle(cornerRadius: 4))
    }
}

struct Warning: View {
    let text: String
    var body: some View {
        Text("⚠ " + text).font(ui(12)).foregroundStyle(C.warningSoft).fixedSize(horizontal: false, vertical: true)
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(C.warningBg, in: RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(C.warningBorder, lineWidth: 1))
    }
}

struct KeyValue: View {
    let key: String, value: String
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(key).foregroundStyle(C.textMuted).fixedSize()
            Spacer(minLength: 0)
            Text(value).fontWeight(.semibold).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
        }.font(ui(12))
    }
}

/// Souris vue de dessus (repère 280 × 250 des maquettes), boutons numérotés.
struct MouseMap: View {
    var highlighted = 0
    var markers = true                     // faux quand la liste vient de la détection : les repères ne correspondraient plus
    var body: some View {
        Canvas { ctx, size in
            let k = min(size.width / 280, size.height / 250)
            ctx.translateBy(x: (size.width - 280 * k) / 2, y: (size.height - 250 * k) / 2)
            ctx.scaleBy(x: k, y: k)
            var body = Path()
            body.move(to: CGPoint(x: 140, y: 12))
            body.addCurve(to: CGPoint(x: 206, y: 92), control1: CGPoint(x: 182, y: 12), control2: CGPoint(x: 206, y: 42))
            body.addLine(to: CGPoint(x: 206, y: 150))
            body.addCurve(to: CGPoint(x: 140, y: 238), control1: CGPoint(x: 206, y: 202), control2: CGPoint(x: 180, y: 238))
            body.addCurve(to: CGPoint(x: 74, y: 150), control1: CGPoint(x: 100, y: 238), control2: CGPoint(x: 74, y: 202))
            body.addLine(to: CGPoint(x: 74, y: 92))
            body.addCurve(to: CGPoint(x: 140, y: 12), control1: CGPoint(x: 74, y: 42), control2: CGPoint(x: 98, y: 12))
            ctx.fill(body, with: .color(C.control)); ctx.stroke(body, with: .color(C.border), lineWidth: 1.5)
            var lines = Path(), leaders = Path()
            lines.move(to: CGPoint(x: 140, y: 14)); lines.addLine(to: CGPoint(x: 140, y: 112))
            lines.move(to: CGPoint(x: 76, y: 112)); lines.addQuadCurve(to: CGPoint(x: 204, y: 112), control: CGPoint(x: 140, y: 126))
            for (a, b) in [((104, 56), (38, 56)), ((176, 56), (242, 56)), ((68, 141), (38, 141)), ((68, 179), (38, 179)), ((120, 215), (38, 215))] {
                leaders.move(to: CGPoint(x: a.0, y: a.1)); leaders.addLine(to: CGPoint(x: b.0, y: b.1))
            }
            leaders.move(to: CGPoint(x: 150, y: 66)); leaders.addLine(to: CGPoint(x: 242, y: 66)); leaders.addLine(to: CGPoint(x: 242, y: 106))
            ctx.stroke(lines, with: .color(C.textMuted), lineWidth: 1)
            if markers { ctx.stroke(leaders, with: .color(C.textMuted), lineWidth: 1) }
            func part(_ r: CGRect, _ radius: CGFloat, _ hot: Bool) { ctx.fill(Path(roundedRect: r, cornerRadius: radius), with: .color(hot ? C.accentFill : C.surfaceSelected)) }
            part(CGRect(x: 130, y: 42, width: 20, height: 46), 10, highlighted == 3)
            part(CGRect(x: 68, y: 126, width: 13, height: 30), 6, highlighted == 5)
            part(CGRect(x: 68, y: 164, width: 13, height: 30), 6, highlighted == 4)
            for (x, y, n) in [(30, 56, 1), (250, 56, 2), (242, 114, 3), (30, 179, 4), (30, 141, 5), (30, 215, 6)] where markers {
                ctx.fill(Path(ellipseIn: CGRect(x: x - 10, y: y - 10, width: 20, height: 20)), with: .color(Brand.number))
                ctx.draw(Text("\(n)").font(.system(size: 11, weight: .bold)).foregroundColor(.white), at: CGPoint(x: x, y: y))
            }
        }
    }
}

struct Number: View {
    let n: Int
    var body: some View { Text("\(n)").font(ui(11, .bold)).foregroundStyle(.white).frame(width: 20, height: 20).background(Brand.number, in: Circle()) }
}

/// Courbe indicative : droite = réglage sans accélération, pointillés = allure de macOS.
struct Curve: View {
    var speed: Double
    var linear: Bool
    var smooth = false
    let left: String, right: String
    var body: some View {
        Canvas { ctx, size in
            func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x / 300 * size.width, y: y / 84 * size.height) }
            var grid = Path()
            for y in [28.0, 56] { grid.move(to: p(0, y)); grid.addLine(to: p(300, y)) }
            for x in [100.0, 200] { grid.move(to: p(x, 0)); grid.addLine(to: p(x, 84)) }
            ctx.stroke(grid, with: .color(C.border), lineWidth: 1)
            var system = Path(); system.move(to: p(6, 78)); system.addCurve(to: p(190, 32), control1: p(80, 74), control2: p(140, 56))
            system.addCurve(to: p(294, 6), control1: p(240, 8), control2: p(260, 8))
            var mine = Path(); mine.move(to: p(6, 78))
            if smooth { mine.addCurve(to: p(120, 16), control1: p(30, 20), control2: p(70, 8)); mine.addCurve(to: p(294, 78), control1: p(170, 24), control2: p(230, 74)) }
            else {
                let end = 78 - max(0.08, min(1.1, speed / 1.4)) * 64
                if linear { mine.addLine(to: p(294, end)) } else { mine.addCurve(to: p(294, end), control1: p(110, 74), control2: p(190, end + 4)) }
                ctx.stroke(system, with: .color(C.textMuted), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            }
            ctx.stroke(mine, with: .color(C.accent), lineWidth: 2.5)
        }
        .overlay(alignment: .topLeading) { Text(left).font(ui(10)).foregroundStyle(C.textMuted).padding(.leading, 8).padding(.top, 5) }
        .overlay(alignment: .bottomTrailing) { Text(right).font(ui(10)).foregroundStyle(C.textMuted).padding(.trailing, 8).padding(.bottom, 4) }
        .frame(minHeight: 70).background(C.bgSunken, in: RoundedRectangle(cornerRadius: 4))
    }
}
