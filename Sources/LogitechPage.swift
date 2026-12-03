// mMOUSE — onglet Logitech : ce qui s'enregistre dans la souris. Les réglages affichés dépendent de ce qu'elle annonce.
import IOKit.hid
import SwiftUI

func logiControlName(_ cid: Int) -> String {
    switch cid {
    case 0x52: return buttonName(2)
    case 0x53: return buttonName(3)
    case 0x56: return buttonName(4)
    case 0xC3, 0xD0: return L.t("hw.gestureButton")
    default: return L.t("hw.topButton")
    }
}
private let topControls = [0xC4, 0xFD, 0xED]

struct LogitechPage: View {
    @ObservedObject var m: Model

    private var settings: Hardware { m.config.hardware[m.deviceKey] ?? Hardware() }
    private func edit(_ change: (inout Hardware) -> Void) {
        var s = settings; change(&s)
        m.config.hardware[m.deviceKey] = s
    }

    var body: some View {
        if let state = m.hardwareState[m.deviceKey] {
            VStack(spacing: 12) {
                if m.logi.running { Warning(text: L.t("hw.optionsRunning")) }
                columns {
                    if !state.resolutions.isEmpty { resolution(state) }
                    if state.hasWheel { wheel(state) }
                } _: {
                    if !state.controls.isEmpty { buttons(state) }
                    battery(state)
                }
            }
        } else {
            Card(title: "Logitech", grow: true) {
                if !m.inputMonitoring {
                    Warning(text: L.t("hw.needInput"))
                    Button(L.t("detect.allowInput")) { Dialogs.openInputMonitoring() }.buttonStyle(Btn())
                } else {
                    Hint(L.t(m.current?.connected == true ? "hw.silent" : "hw.offline"))
                }
            }
        }
    }

    private func number(_ v: Int) -> String { v.formatted(.number.locale(Locale(identifier: L.code)).grouping(.automatic)) }

    private func resolution(_ state: LogiMouseState) -> some View {
        let low = state.resolutions.first!, high = state.resolutions.last!
        let dpi = settings.dpi ?? state.dpi ?? low
        let presets = LogiMouse.presets.filter { $0 >= low && $0 <= high }
        let top = state.controls.first { topControls.contains($0) }
        return Card(title: L.t("hw.resolution"), sub: L.t("hw.resolutionSub")) {
            SlideRow(label: L.t("hw.dpiLabel"), shown: L.t("hw.dpi", number(dpi)),
                     value: Binding(get: { Double(dpi) }, set: { v in edit { $0.dpi = LogiMouse.closest(Int(v), in: state.resolutions) } }),
                     range: Double(low)...Double(max(high, low + 1)), step: 50)
            Seg(items: presets.map(number), selected: presets.firstIndex(of: dpi) ?? -1, full: true, padding: 6) { i in edit { $0.dpi = presets[i] } }
            if let top {
                let key = String(format: "%04X", top)
                let on = settings.controls[key]?.kind == .nextDPI
                Check(label: L.t("hw.cycle"), on: on) { edit { $0.controls[key] = on ? nil : ButtonAction(kind: .nextDPI) } }
            }
        }
    }

    private func wheel(_ state: LogiMouseState) -> some View {
        Card(title: L.t("hw.wheel"), grow: true) {
            let fine = settings.hiRes ?? state.hiRes, inverted = settings.invert ?? state.invert
            Check(label: L.t("hw.hiRes"), on: fine) { edit { $0.hiRes = !fine } }
            if state.canInvert { Check(label: L.t("hw.invert"), on: inverted) { edit { $0.invert = !inverted } } }
        }
    }

    private func buttons(_ state: LogiMouseState) -> some View {
        Card(title: L.t("hw.buttons")) {
            ForEach(state.controls, id: \.self) { cid in
                let key = String(format: "%04X", cid)
                let action = settings.controls[key]
                let value = action.map { $0.kind == .nextDPI ? L.t("act.nextDPI") : actionName($0) } ?? L.t("gesture.asButtons")
                var items: [(String, () -> Void)] = [(L.t("gesture.asButtons"), { edit { $0.controls[key] = nil } })]
                if topControls.contains(cid), !state.resolutions.isEmpty { items.append((L.t("act.nextDPI"), { edit { $0.controls[key] = ButtonAction(kind: .nextDPI) } })) }
                items += m.choices({ a in edit { $0.controls[key] = a } }, original: false)
                return PickRow(label: logiControlName(cid), value: value, items: items)
            }
            Hint(L.t("hw.direct"))
        }
    }

    private func battery(_ state: LogiMouseState) -> some View {
        Card(title: L.t("info.battery"), grow: true) {
            let level = state.battery ?? m.current?.battery
            HStack { Text(L.t("hw.level")).font(ui(13)); Spacer(); Text(level.map { "\($0) %" } ?? "—").font(ui(12, .semibold)).foregroundStyle(C.accentText) }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3).fill(C.control)
                    RoundedRectangle(cornerRadius: 3).fill(C.accent).frame(width: g.size.width * CGFloat(level ?? 0) / 100)
                }
            }.frame(height: 6)
            Check(label: L.t("hw.warn", LowBattery.threshold), on: settings.warnLow) { edit { $0.warnLow.toggle() } }
            Check(label: L.t("hw.inMenuBar"), on: m.config.app.batteryInMenuBar) { m.config.app.batteryInMenuBar.toggle() }
        }
    }
}
