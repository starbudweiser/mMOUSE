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

func ui(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    Fonts.legible ? .custom(Fonts.family, fixedSize: size).weight(weight) : .system(size: size, weight: weight)
}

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

/// Élément montré mais non réglable : grisé.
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
    var disabledHelp = "soon.help"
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
                    .help(disabled.contains(i) ? L.t(disabledHelp) : "")
            }
        }.padding(2).background(C.bgSunken, in: RoundedRectangle(cornerRadius: 4))
    }
}

/// Liste déroulante plate (angles droits) ; le menu est celui du système.
struct Pick: View {
    let value: String
    let items: [(String, () -> Void)]
    var width: CGFloat = 168
    var later: (() -> [(String, () -> Void)])? = nil    // liste préparée seulement à l'ouverture
    var body: some View {
        Button {
            let menu = NSMenu()
            for (title, action) in later?() ?? items {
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

struct Number: View {
    let n: Int
    var body: some View { Text("\(n)").font(ui(11, .bold)).foregroundStyle(.white).frame(width: 20, height: 20).background(Brand.number, in: Circle()) }
}

/// Courbe indicative : droite = réglage sans accélération, pointillés = allure de macOS.
struct Curve: View {
    var speed: Double
    var linear: Bool
    var smooth = false
    var flow = false                   // fluide continu : la vitesse monte, reste à plat tant que la molette tourne, puis retombe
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
            if smooth && flow { mine.addCurve(to: p(84, 18), control1: p(30, 76), control2: p(50, 18)); mine.addLine(to: p(176, 18)); mine.addCurve(to: p(294, 78), control1: p(214, 18), control2: p(236, 70)) }
            else if smooth { mine.addCurve(to: p(120, 16), control1: p(30, 20), control2: p(70, 8)); mine.addCurve(to: p(294, 78), control1: p(170, 24), control2: p(230, 74)) }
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
