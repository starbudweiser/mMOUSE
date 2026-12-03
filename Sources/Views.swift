// mMOUSE — fenêtre principale : bandeau, barre latérale, panneau de détail, confirmation Logitech.
import AppKit
import SwiftUI

struct RootView: View {
    @ObservedObject var m = Model.shared
    var body: some View {
        VStack(spacing: 0) {
            TitleBand(name: Brand.name) { if m.config.app.setupDone { BandActions(m: m) } }
            Group {
                if !m.config.app.setupDone { WizardView(m: m) }
                else if m.showSettings { SettingsView(m: m).padding(12) }
                else {
                    HStack(alignment: .top, spacing: 12) {
                        Sidebar(m: m).frame(width: 220)
                        MainPage(m: m).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        Detail(m: m).frame(width: 260)
                    }.padding(12)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .font(ui(13)).foregroundStyle(C.text).background(C.bg)
        .overlay { if m.prompt == .block { BlockDialog(m: m) } }
        .ignoresSafeArea(.container, edges: .top)
        .id("\(L.code)-\(m.config.app.legibleFont)")
    }
}

struct BandActions: View {
    @ObservedObject var m: Model
    var body: some View {
        if m.suspended { Pill(text: "● " + L.t("state.suspended"), kind: .warning) }
        else if !m.trusted { Pill(text: "● " + L.t("state.permission"), kind: .warning) }
        else { Pill(text: "● " + L.t("state.active")) }
        Button { m.suspended.toggle() } label: { IconLabel(icon: m.suspended ? "play" : "pause", text: L.t(m.suspended ? "band.resume" : "band.suspend")) }.buttonStyle(Btn())
        Button { Dialogs.importConfig() } label: { IconLabel(icon: "square.and.arrow.down", text: L.t("band.import")) }.buttonStyle(Btn())
        Button { m.showSettings.toggle() } label: { IconLabel(icon: "slider.horizontal.3", text: L.t("band.settings")) }.buttonStyle(Btn(kind: m.showSettings ? .on : .normal))
        Button { AppDelegate.shared?.hideToTray() } label: { IconLabel(icon: "arrow.down.to.line", text: L.t("band.tray")) }.buttonStyle(Btn())
    }
}

struct Sidebar: View {
    @ObservedObject var m: Model
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            section(L.t("side.mice"))
            if m.mice.isEmpty { Hint(L.t("side.none")).padding(.horizontal, 8) }
            ForEach(m.mice.prefix(7)) { mouse in
                row(selected: mouse.name == m.selection, action: { m.selection = mouse.name }) {
                    Image(systemName: "computermouse").font(ui(12)).frame(width: 16)
                    Text(mouse.name).lineLimit(1).truncationMode(.tail).foregroundStyle(mouse.connected ? C.text : C.textMuted).help(mouse.name)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if mouse.connected { Circle().fill(C.success).frame(width: 7, height: 7) }
                    Text(mouse.connected ? mouse.battery.map { "\($0) %" } ?? "" : L.t("side.offline")).font(ui(11)).foregroundStyle(C.textMuted).fixedSize()
                }
            }
            section(L.t("side.profiles"))
            row(selected: false, action: {}) {
                Text("✶").font(ui(10, .bold)).frame(width: 20, height: 20).background(C.control, in: RoundedRectangle(cornerRadius: 4))
                Text(L.t("side.allApps")).lineLimit(1)
            }
            Spacer(minLength: 8)
            if m.logi.installed { LogiBox(m: m).padding(.bottom, 8) }
            HStack(spacing: 6) { Text(L.t("side.addApp")); Soon(lot: 2) }
                .font(ui(13, .medium)).foregroundStyle(C.textMuted).frame(maxWidth: .infinity, minHeight: 28).background(C.control, in: RoundedRectangle(cornerRadius: 4))
        }
        .padding(6).frame(maxHeight: .infinity, alignment: .top)
        .background(alignment: .bottom) {
            GeometryReader { g in
                RoundedRectangle(cornerRadius: g.size.width * 0.52).fill(C.textStrong.opacity(0.05))
                    .frame(width: g.size.width * 0.9, height: g.size.width * 1.35).position(x: g.size.width * 0.62, y: g.size.height - g.size.width * 0.38)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
        .background(C.surfaceRaised).clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(C.border, lineWidth: 1).allowsHitTesting(false))
    }
    private func section(_ t: String) -> some View {
        Text(t).font(ui(11, .semibold)).foregroundStyle(C.textMuted).padding(.horizontal, 8).padding(.top, 8).padding(.bottom, 4)
    }
    private func row<V: View>(selected: Bool, action: @escaping () -> Void, @ViewBuilder _ content: () -> V) -> some View {
        Button(action: action) {
            HStack(spacing: 8) { content() }.padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                .background(selected ? C.surfaceSelected : .clear, in: RoundedRectangle(cornerRadius: 4)).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

struct LogiBox: View {
    @ObservedObject var m: Model
    var body: some View {
        let running = m.logi.running
        let mouse = m.mice.contains { $0.connected && $0.isLogitech }
        VStack(spacing: 6) {
            Text(running ? L.t("logi.running") : "✓ " + L.t("logi.blocked")).font(ui(12, .bold)).foregroundStyle(running ? (mouse ? C.warning : C.textMuted) : C.success)
            Text(running ? L.t(mouse ? "logi.conflict" : "logi.noMouse") : L.t("logi.stopped")).font(ui(11)).foregroundStyle(C.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Button(running ? L.t("logi.block") : L.t("logi.restore")) { if running { m.prompt = .block } else { m.unblockLogi() } }
                .buttonStyle(Btn()).disabled(m.logiBusy)
        }
        .multilineTextAlignment(.center).padding(10).frame(maxWidth: .infinity).background(C.bgInset, in: RoundedRectangle(cornerRadius: 4))
    }
}

struct Detail: View {
    @ObservedObject var m: Model
    var body: some View {
        VStack(spacing: 12) {
            if m.tab == .buttons { ButtonEditor(m: m) } else { state; test }
        }
    }
    private var state: some View {
        Card(title: m.current?.name ?? L.t("side.none")) {
            if let d = m.current {
                KeyValue(key: L.t("info.link"), value: d.transport ?? (d.connected ? "—" : L.t("side.offline")))
                KeyValue(key: L.t("info.battery"), value: d.battery.map { "\($0) %" } ?? "—")
                KeyValue(key: L.t("info.id"), value: d.identifier)
            }
            KeyValue(key: L.t("info.service"), value: L.t(m.serviceInstalled ? "info.atLogin" : "info.manual"))
            HStack {
                Spacer()
                if m.trusted { Pill(text: "✓ " + L.t("perm.axOk")) }
                else { Button(L.t("perm.axAsk")) { Dialogs.openAccessibility() }.buttonStyle(Btn()) }
                Spacer()
            }
        }
    }
    private var test: some View {
        Card(title: L.t("test.title"), more: L.t("test.clear"), moreAction: { m.log = [] }, grow: true) {
            Text(L.t(m.active && m.trusted ? "test.zone" : "test.off")).font(ui(12)).foregroundStyle(C.textMuted).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 70, maxHeight: .infinity)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(C.borderControl, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
            if !m.log.isEmpty {
                VStack(spacing: 0) {
                    ForEach(m.log) { l in
                        HStack { Text(l.source).foregroundStyle(C.textMuted); Spacer(minLength: 8); Text(l.result).fontWeight(.semibold).foregroundStyle(C.accentText) }
                            .lineLimit(1).padding(.vertical, 4)
                    }
                }.font(.system(size: 11, design: .monospaced)).padding(.horizontal, 10).padding(.vertical, 6).background(C.bgSunken, in: RoundedRectangle(cornerRadius: 4))
            }
        }
    }
}

struct BlockDialog: View {
    @ObservedObject var m: Model
    var body: some View {
        ZStack {
            C.scrim.contentShape(Rectangle()).onTapGesture { m.prompt = .none }
            VStack(spacing: 12) {
                Text(L.t("dialog.title")).font(ui(16, .bold)).foregroundStyle(C.textStrong)
                Hint(L.t("dialog.text")).multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(["dialog.mice", "dialog.others", "dialog.undo"], id: \.self) { Text(Socle.branded(L.t($0))).fixedSize(horizontal: false, vertical: true) }
                }.font(ui(12)).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.vertical, 10)
                    .background(C.bgSunken, in: RoundedRectangle(cornerRadius: 4))
                HStack(spacing: 8) {
                    Button(L.t("common.cancel")) { m.prompt = .none }.buttonStyle(Btn(kind: .large)).keyboardShortcut(.cancelAction)
                    Button(L.t("dialog.confirm")) { m.prompt = .none; m.blockLogi() }.buttonStyle(Btn(kind: .primary))
                }
            }
            .padding(24).frame(width: 440).background(C.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(C.border, lineWidth: 1))
        }
    }
}

@MainActor
enum Dialogs {
    static func openAccessibility() {
        EventTap.askTrust()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    static func openInputMonitoring() {
        IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
    }
    static func importConfig() {
        let p = NSOpenPanel(); p.allowedContentTypes = [.json]; p.allowsMultipleSelection = false
        guard p.runModal() == .OK, let url = p.url else { return }
        if !Model.shared.importConfig(from: url) { alert(L.t("import.failed")) }
    }
    static func exportConfig() {
        let p = NSSavePanel(); p.allowedContentTypes = [.json]; p.nameFieldStringValue = "mMOUSE.json"
        guard p.runModal() == .OK, let url = p.url else { return }
        do { try Model.shared.config.encoded().write(to: url, options: .atomic) } catch { alert(L.t("export.failed")) }
    }
    static func alert(_ text: String) {
        let a = NSAlert(); a.messageText = Brand.name; a.informativeText = text
        a.runCenteredOnAppWindow()
    }
}
