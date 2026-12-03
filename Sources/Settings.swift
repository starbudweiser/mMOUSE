// mMOUSE — réglages de l'application et premier lancement.
import SwiftUI

struct SettingsView: View {
    @ObservedObject var m: Model
    @ObservedObject var updates = UpdateEngine.shared
    private var info: [String: Any] { Bundle.main.infoDictionary ?? [:] }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.t("band.settings")).font(ui(20, .bold)).tracking(0.5).foregroundStyle(C.textStrong)
                    Text(L.t("settings.sub")).font(ui(12)).foregroundStyle(C.textMuted)
                }
                Spacer()
                Button { m.showSettings = false } label: { IconLabel(icon: "chevron.left", text: L.t("settings.back")) }.buttonStyle(Btn())
            }.frame(minHeight: 44)
            // Les colonnes remplissent la fenêtre ; elles défilent seulement quand la place manque.
            ViewThatFits(in: .vertical) { grid; ScrollView { grid.fixedSize(horizontal: false, vertical: true) } }
        }
    }

    private var grid: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 12) { service; presence }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            VStack(spacing: 12) { logi; permissions }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            VStack(spacing: 12) { update; configuration; look; rescue }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private func toggle(_ key: String, _ path: WritableKeyPath<AppSettings, Bool>) -> some View {
        Check(label: L.t(key), on: m.config.app[keyPath: path]) { m.config.app[keyPath: path].toggle() }
    }

    private var service: some View {
        Card(title: L.t("svc.title")) {
            Check(label: L.t("svc.atLogin"), on: m.serviceInstalled) { m.setService(!m.serviceInstalled) }
            toggle("svc.keepAlive", \.keepAlive)
            toggle("svc.hidden", \.startHidden)
            KeyValue(key: L.t("svc.state"), value: L.t("svc.since", m.startDate.formatted(date: .omitted, time: .shortened)))
            HStack { Spacer(); Button(L.t("svc.restart")) { m.shutdown(); ServiceAgent.restart() }.buttonStyle(Btn()); Spacer() }
        }
    }

    private var presence: some View {
        Card(title: L.t("presence.title"), grow: true) {
            Hint(L.t("presence.where"))
            Seg(items: PresenceMode.allCases.map { L.t("presence.\($0.rawValue)") }, selected: PresenceMode.allCases.firstIndex(of: m.config.app.presence)!, full: true, padding: 6) { m.config.app.presence = PresenceMode.allCases[$0] }
            Hint(L.t("presence.icon"))
            Seg(items: [L.t("presence.mono"), L.t("presence.color")], selected: m.config.app.colorIcon ? 1 : 0, full: true) { m.config.app.colorIcon = $0 == 1 }
            toggle("presence.close", \.closeToTray)
            toggle("presence.minimize", \.minimizeToTray)
            toggle("presence.battery", \.batteryInMenuBar)
            Hint(L.t("presence.noneHint"))
        }
    }

    private var logi: some View {
        Card(title: "Logi Options+") {
            if !m.logi.installed { Pill(text: L.t("logi.absent"), kind: .neutral); Hint(L.t("logi.absentHint")) }
            else {
                Pill(text: L.t(m.logi.running ? "logi.stateOn" : "logi.stateOff", m.logi.version), kind: .neutral)
                Hint(L.t("logi.what"))
                Seg(items: [L.t("logi.scopeMice"), L.t("logi.scopeAll")], selected: 1, full: true, disabled: [0])
                Hint(L.t("logi.miceLater"))
                Warning(text: L.t("logi.sideEffect"))
                Hint(L.t("logi.when"))
                ForEach([LogiWhen.mouseConnected, .whileRunning, .manual], id: \.self) { w in
                    Check(label: L.t("logi.when.\(w.rawValue)"), on: m.config.app.logiWhen == w, radio: true) { m.config.app.logiWhen = w }
                }
                HStack { Spacer(); Button(m.logi.running ? L.t("logi.blockNow") : L.t("logi.restore")) { if m.logi.running { m.prompt = .block } else { m.unblockLogi() } }.buttonStyle(Btn()).disabled(m.logiBusy); Spacer() }
            }
        }
    }

    private var permissions: some View {
        Card(title: L.t("perm.title"), grow: true) {
            permission("perm.ax", m.trusted) { Dialogs.openAccessibility() }
            permission("perm.input", m.inputMonitoring) { Dialogs.openInputMonitoring() }
            Hint(L.t("perm.inputHint"))
        }
    }
    private func permission(_ key: String, _ ok: Bool, _ open: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Text(L.t(key)); Spacer(minLength: 0)
            if ok { Pill(text: "✓ " + L.t("perm.granted")) } else { Button { open() } label: { Pill(text: "⚠ " + L.t("perm.missing"), kind: .warning) }.buttonStyle(.plain).help(L.t("perm.open")) }
        }
    }

    private var update: some View {
        Card(title: L.t("upd.title")) {
            toggle("upd.auto", \.autoUpdate)
            KeyValue(key: L.t("upd.version"), value: "\(info["CFBundleShortVersionString"] as? String ?? "?") (\(info["CFBundleVersion"] as? String ?? "?"))")
            HStack { Spacer(); Button(L.t("upd.check")) { updates.checkNow() }.buttonStyle(Btn()).disabled(updates.isBusy); Spacer() }
        }
    }

    private var configuration: some View {
        Card(title: L.t("cfg.title")) {
            HStack(spacing: 8) { Spacer(); Button(L.t("cfg.export")) { Dialogs.exportConfig() }.buttonStyle(Btn()); Button(L.t("cfg.import")) { Dialogs.importConfig() }.buttonStyle(Btn()); Spacer() }
            HStack { Spacer(); Button(L.t("cfg.linearmouse")) { Dialogs.importLinearMouse() }.buttonStyle(Btn()).disabled(LinearImport.file == nil).help(LinearImport.file == nil ? L.t("lm.absent") : ""); Spacer() }
        }
    }

    private var look: some View {
        Card(title: L.t("look.title")) {
            Seg(items: [L.t("look.dark"), L.t("look.sand"), L.t("look.auto")], selected: ThemeChoice.allCases.firstIndex(of: m.config.app.theme)!, full: true) { m.config.app.theme = ThemeChoice.allCases[$0] }
            let names = ["auto": L.t("look.langAuto"), "fr": "Français", "en": "English", "es": "Español", "it": "Italiano"]
            PickRow(label: L.t("look.language"), value: names[m.config.app.language] ?? "?",
                    items: ["auto", "fr", "en", "es", "it"].map { code in (names[code]!, { m.config.app.language = code }) })
            toggle("look.legible", \.legibleFont)
            Hint(L.t("look.size"))
            let allowed = InterfaceZoom.available(in: Zoom.screenArea, base: Zoom.base)
            Seg(items: InterfaceZoom.levels.map(InterfaceZoom.label), selected: InterfaceZoom.levels.firstIndex(of: m.shownZoom) ?? -1, full: true,
                disabled: Set(InterfaceZoom.levels.indices.filter { !allowed.contains(InterfaceZoom.levels[$0]) }), padding: 4, disabledHelp: "look.sizeTooBig") { m.config.app.zoom = InterfaceZoom.levels[$0] }
        }
    }

    private var rescue: some View {
        Card(title: L.t("rescue.title"), grow: true) {
            HStack { Text(L.t("rescue.all")); Spacer(); Text("⌃ ⌥ ⌘ M").font(ui(12, .semibold)).foregroundStyle(C.accentText).padding(.horizontal, 8).frame(minHeight: 26).background(C.bgSunken) }
            Hint(L.t("rescue.hint"))
        }
    }
}

struct WizardView: View {
    @ObservedObject var m: Model
    @State private var blockLogi = false
    @State private var atLogin = true

    var body: some View {
        VStack(spacing: 16) {
            Text(L.t("wiz.title")).font(ui(22, .bold)).foregroundStyle(C.textStrong)
            Hint(m.mice.first(where: \.connected).map { L.t("wiz.detected", $0.name) } ?? L.t("wiz.noMouse"))
            step(1) {
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) { Text(L.t("wiz.axTitle")).fontWeight(.bold); Hint(L.t("wiz.axText")) }
                    Spacer(minLength: 0)
                    if m.trusted { Pill(text: "✓ " + L.t("perm.granted")) } else { Button(L.t("perm.open")) { Dialogs.openAccessibility() }.buttonStyle(Btn(kind: .primary)) }
                }
            }
            if m.logi.installed {
                step(2) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L.t("wiz.logiTitle")).fontWeight(.bold); Hint(L.t("wiz.logiText"))
                        Check(label: L.t("wiz.logiCheck"), on: blockLogi) { blockLogi.toggle() }
                    }
                }
            }
            step(m.logi.installed ? 3 : 2) {
                VStack(alignment: .leading, spacing: 6) { Text(L.t("wiz.startTitle")).fontWeight(.bold); Check(label: L.t("wiz.startCheck"), on: atLogin) { atLogin.toggle() } }
            }
            Button { activate() } label: { Text(L.t("wiz.activate")) }.buttonStyle(Btn(kind: .cta)).disabled(!m.trusted).frame(width: 640)
            Hint(L.t(m.trusted ? "wiz.ready" : "wiz.waiting"))
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private func step<V: View>(_ n: Int, @ViewBuilder _ content: () -> V) -> some View {
        Card { HStack(alignment: .top, spacing: 14) { Number(n: n); content().frame(maxWidth: .infinity, alignment: .leading) } }.frame(width: 640)
    }
    private func activate() {
        var c = m.config
        c.app.setupDone = true
        c.app.logiWhen = blockLogi ? .mouseConnected : .manual
        m.config = c
        if atLogin { m.setService(true) }
    }
}
