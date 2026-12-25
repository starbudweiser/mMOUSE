// mMOUSE — état de l'application : réglages, souris, moteur. Tout changement de réglage est appliqué et enregistré aussitôt.
import AppKit
import IOKit.hid
import SwiftUI

enum Tab: Int, CaseIterable { case overview, buttons, scroll, pointer, gestures, logitech }
enum LogiPrompt { case none, block }

struct LogLine: Identifiable { let id = UUID(); let source: String; let result: String }

@MainActor
final class Model: ObservableObject {
    static let shared = Model()
    /// Captures et essais : aucun effet sur le système (ni interception, ni pointeur, ni Logitech, ni agent, ni écriture).
    var preview = false

    @Published var config = Config() { didSet { if oldValue != config { changed(from: oldValue) } } }
    @Published var suspended = false { didSet { applyEngine() } }
    @Published var pressed: Signal?                    // commande actionnée à l'instant : son repère s'allume
    var windowShown = false { didSet { if oldValue != windowShown { applyEngine(); if windowShown { refreshLogi() } } } }
    private var lastLogiMouse = false
    private var pressTask: Task<Void, Never>?
    @Published var trusted = false
    @Published var inputMonitoring = false
    @Published var mice: [Mouse] = []
    @Published var selection = ""
    @Published var tab = Tab.overview { didSet { if oldValue != tab { applyEngine() } } }
    @Published var showSettings = false { didSet { if oldValue != showSettings { applyEngine() } } }
    @Published var logi = LogiBlocker.State()
    @Published var logiBusy = false
    @Published var prompt = LogiPrompt.none
    @Published var log: [LogLine] = []
    @Published var selected = Signal.button(3)
    @Published var trigger = Trigger.short             // déclencheur réglé dans l'éditeur
    @Published var combo: UInt64 = 0                   // « Avec les touches » ⌃ ⌥ ⇧ ⌘
    @Published var gestureButton = 0                   // bouton choisi dans « Maintenir et glisser »
    @Published var appSelection: String?               // profil d'appli ouvert ; nil : la souris
    @Published var frontApp = ""
    @Published var shownZoom = 1.0                     // taille utilisée : celle choisie, si elle tient à l'écran
    @Published var hardwareState: [String: LogiMouseState] = [:]   // souris Logitech ouvertes
    @Published var detecting = false
    @Published var detected = 0                        // commandes apprises pendant la détection en cours
    @Published var recording = false
    var onRecord: ((ButtonAction) -> Void)?            // destinataire de la combinaison en cours de saisie
    @Published var serviceInstalled = false
    @Published var systemSpeed = 0.69

    let startDate = Date()
    private var paired: [Mouse] = []
    private var senders: [UInt64: String] = [:]
    private var timer: Timer?
    private var ticks = 0

    /// Réglages de la souris affichée, pour toutes les applis.
    var profile: Profile {
        get { Profiles.base(config, deviceKey) }
        set {
            guard newValue != profile else { return }
            if deviceKey.isEmpty || deviceKey == "—" { config.general = newValue } else { config.mice[deviceKey] = newValue }
        }
    }
    var current: Mouse? { mice.first { $0.name == selection } ?? mice.first }
    var active: Bool { config.app.setupDone && !suspended }

    func start() {
        config = preview ? config : Config.load()
        refresh(); scanBluetooth()
        EventTap.shared.onEvent = { e in MainActor.assumeIsolated { Model.shared.record(e) } }
        EventTap.shared.onLearn = { s, d in MainActor.assumeIsolated { Model.shared.learn(s, from: d) } }
        LogiHub.shared.onState = { id, state in DispatchQueue.main.async { Model.shared.logitech(id, state) } }
        LogiHub.shared.onButton = { id, cid in DispatchQueue.main.async { Model.shared.logitechButton(id, cid) } }
        Actions.onNextDPI = { DispatchQueue.main.async { Model.shared.nextResolution(Model.shared.deviceKey) } }
        HIDListener.shared.onSignal = { s, d in Model.shared.direct(s, from: d) }
        frontApp = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        applyEngine()
        if preview { return }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { n in
            let app = (n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier ?? ""
            MainActor.assumeIsolated { Model.shared.frontApp = app; Model.shared.applyEngine() }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { _ in MainActor.assumeIsolated { Model.shared.tick() } }
    }

    private func tick() {
        ticks += 1
        refresh()
        if ticks % 20 == 0 { scanBluetooth() }
        applyEngine()
        reconcileLogi()
    }

    func refresh() {
        let t = EventTap.trusted; if t != trusted { trusted = t }
        let i = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted; if i != inputMonitoring { inputMonitoring = i }
        let services = HIDServices.shared.mice()
        senders = Dictionary(services.compactMap { s in UInt64(s.id).map { ($0, s.mouse.identifier) } }, uniquingKeysWith: { a, _ in a })
        let list = Bluetooth.merge(live: services.map(\.mouse), paired: paired)
        if list != mice { mice = list }
        if !mice.contains(where: { $0.name == selection }) { selection = mice.first?.name ?? "" }
        if !profile.pointer.custom, let v = HIDServices.shared.currentSpeed(), v != systemSpeed { systemSpeed = v }
        if !preview { let s = ServiceAgent.isInstalled; if s != serviceInstalled { serviceInstalled = s } }
        // L'état de Logi Options+ coûte un processus (`launchctl`) : relevé quand il sert (fenêtre visible, blocage automatique),
        // et tout de suite quand une souris Logitech arrive ou part, sinon toutes les 15 s au plus.
        let logiMouse = mice.contains { $0.connected && $0.isLogitechMouse }
        if logiMouse != lastLogiMouse { lastLogiMouse = logiMouse; refreshLogi() }
        else if windowShown ? ticks % 2 == 0 : (config.app.logiWhen != .manual && ticks % 5 == 0) { refreshLogi() }
    }
    func scanBluetooth() {
        if preview { paired = Bluetooth.pairedMice(); refresh(); return }
        DispatchQueue.global(qos: .utility).async {
            let p = Bluetooth.pairedMice()
            DispatchQueue.main.async {
                // Le système n'annonce pas la batterie à chaque relevé : on garde la dernière valeur connue d'une souris connectée.
                let old = Model.shared.paired
                Model.shared.paired = p.map { n in var n = n; if n.connected && n.battery == nil { n.battery = old.first { $0.name == n.name }?.battery }; return n }
                Model.shared.refresh()
            }
        }
    }

    private var surroundings: Surroundings {
        var around = Surroundings()
        around.app = frontApp
        around.devices = senders
        let connected = mice.filter(\.connected)
        around.fallback = connected.count == 1 ? connected[0].identifier : deviceKey
        around.screens = NSScreen.screens.map { screen in
            let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
            return (CGDisplayBounds(id), screen.localizedName)
        }
        return around
    }

    /// Réglage en vigueur pour une souris, là où se trouve le pointeur.
    func effective(_ device: String) -> Profile {
        let around = surroundings
        let point = CGEvent(source: nil)?.location ?? .zero
        return Profiles.effective(config, Profiles.Context(device: device, app: around.app, screen: around.screen(at: point)))
    }

    func applyEngine() {
        guard !preview else { return }
        EventTap.shared.update(config, surroundings, engaged: active)
        // Dessin à l'écran : les touches envoyées par la souris sont lues pour allumer leur repère.
        EventTap.shared.setWatching(windowShown && !showSettings && (tab == .overview || tab == .buttons))
        EventTap.shared.setReporting(windowShown)
        if (active || detecting) && trusted { EventTap.shared.start() } else { EventTap.shared.stop() }
        // Lecture directe des souris : pendant une détection, ou si une de leurs commandes ignorées par macOS est réaffectée.
        let all = Profiles.every(config)
        let direct = all.flatMap { $0.buttons.keys }.filter { $0.contains("|consumer:") }.map { String($0.prefix(while: { $0 != "|" })) }
        HIDListener.shared.watch(detecting ? Set(senders.values) : active ? Set(direct) : [])
        // Avec plusieurs souris, on note laquelle vient de cliquer : un clic ne le dit pas lui-même.
        HIDListener.shared.track(active && Set(senders.values).count > 1 && !config.mice.isEmpty)
        HIDServices.shared.applyPointer(active ? { self.effective($0).pointer } : nil)
        FocusFollow.shared.set(active && trusted && all.contains(where: \.comfort.focusFollows) && effective(surroundings.fallback).comfort.focusFollows)
        if active { LogiHub.shared.sync(mice: Set(mice.filter(\.connected).map(\.identifier)), settings: config.hardware) }
        else { LogiHub.shared.release() }
        if ticks % 60 == 59 { LogiHub.shared.refreshBattery() }
    }

    private func changed(from old: Config) {
        guard !preview else { return }
        config.save()
        applyEngine()
        let a = config.app, b = old.app
        if a.theme != b.theme { applyTheme() }
        if a.legibleFont != b.legibleFont { Fonts.apply(a.legibleFont) }
        if a.zoom != b.zoom { AppDelegate.shared?.applyZoom() }
        if a.presence != b.presence || a.colorIcon != b.colorIcon || a.batteryInMenuBar != b.batteryInMenuBar || a.language != b.language { Presence.shared.apply() }
        if a.language != b.language { L.force(a.language); NSApp.mainMenu = AppDelegate.shared?.mainMenu() }
        if serviceInstalled && (a.keepAlive != b.keepAlive || a.startHidden != b.startHidden) { ServiceAgent.install(keepAlive: a.keepAlive, hidden: a.startHidden) }
        if a.logiWhen != b.logiWhen { reconcileLogi() }
    }

    /// ⌥ + (1), ⌥ − (−1), ⌥ 0 (0).
    func zoom(_ step: Int) { config.app.zoom = InterfaceZoom.next(from: shownZoom, step: step, in: InterfaceZoom.available(in: Zoom.screenArea, base: Zoom.base)) }

    func applyTheme() { Socle.apply(config.app.theme == .dark ? .dark : config.app.theme == .sand ? .light : .system) }

    func setService(_ on: Bool) {
        guard !preview else { return }
        if on { ServiceAgent.install(keepAlive: config.app.keepAlive, hidden: config.app.startHidden) } else { ServiceAgent.uninstall() }
        serviceInstalled = ServiceAgent.isInstalled
    }

    // MARK: Logi Options+

    func refreshLogi() {
        if preview { logi = LogiBlocker.state(); return }
        guard !logiBusy else { return }
        DispatchQueue.global(qos: .utility).async {
            let s = LogiBlocker.state()
            DispatchQueue.main.async { if Model.shared.logi != s { Model.shared.logi = s } }
        }
    }
    private func logiWork(_ work: @escaping @Sendable () -> Void) {
        guard !preview, !logiBusy else { return }
        logiBusy = true
        DispatchQueue.global(qos: .userInitiated).async {
            work()
            let s = LogiBlocker.state()
            DispatchQueue.main.async { Model.shared.logi = s; Model.shared.logiBusy = false }
        }
    }
    func blockLogi() { logiWork { LogiBlocker.block() } }
    func unblockLogi() {
        // Rétablir à la main suspend le blocage automatique, sinon il reprendrait aussitôt.
        config.app.logiWhen = .manual
        logiWork { LogiBlocker.unblock() }
    }
    private func reconcileLogi() {
        guard config.app.setupDone, !logiBusy else { return }
        let connected = mice.contains { $0.connected && $0.isLogitechMouse }
        guard let block = LogiBlocker.decision(when: config.app.logiWhen, logiMouseConnected: connected, running: logi.running, blockedByUs: logi.blockedByUs) else { return }
        logiWork { block ? LogiBlocker.block() : LogiBlocker.unblock() }
    }

    func shutdown() {
        guard !preview else { return }
        EventTap.shared.stop()
        HIDServices.shared.applyPointer(nil)
        FocusFollow.shared.set(false)
        LogiHub.shared.release()
        if LogiBlocker.state().blockedByUs { LogiBlocker.unblock() }
    }

    // MARK: Test en direct, détection et commandes

    func record(_ e: LiveEvent) {
        let line: LogLine
        switch e {
        case let .seen(s): lightUp(s); return
        case let .control(s, a):
            lightUp(s)
            if recording { return }
            line = LogLine(source: label(s), result: a.kind == .original ? L.t("act.original") : actionName(a))
        case let .scroll(v, h, pixels):
            let value = v != 0 ? v : h
            line = LogLine(source: L.t(v != 0 ? (value > 0 ? "log.wheelUp" : "log.wheelDown") : "log.wheelSide"),
                           result: L.t(pixels ? "log.pixels" : (v != 0 ? (abs(value) == 1 ? "log.line" : "log.lines") : "log.columns"), abs(value)))
        case let .zoom(d): line = LogLine(source: L.t("log.wheelZoom"), result: L.t(d > 0 ? "log.zoomIn" : "log.zoomOut"))
        }
        log.insert(line, at: 0); if log.count > 7 { log.removeLast() }
    }

    /// Commandes de la souris affichée : celles qu'on a détectées, sinon les boutons habituels.
    var deviceKey: String { current?.identifier ?? "" }
    var learned: Bool { !(config.devices[deviceKey] ?? []).isEmpty }
    var controls: [Signal] { learned ? config.devices[deviceKey]! : Signal.defaults }

    /// Commande ouverte dans l'éditeur : celle choisie, ou la première de la liste si elle n'en fait pas partie.
    var edited: Signal { controls.contains(selected) ? selected : controls.first ?? selected }
    func action(_ s: Signal, _ trigger: Trigger = .short, modifiers: UInt64 = 0) -> ButtonAction { profile.action(s.actionKey(deviceKey), trigger, modifiers: modifiers) }
    func setAction(_ s: Signal, _ a: ButtonAction, _ trigger: Trigger = .short, modifiers: UInt64 = 0) { profile.set(s.actionKey(deviceKey), a, trigger, modifiers: modifiers) }
    /// Action réglée dans l'éditeur (déclencheur et touches choisis).
    var editorAction: ButtonAction { action(edited, trigger, modifiers: combo) }
    func setEditorAction(_ a: ButtonAction) { setAction(edited, a, trigger, modifiers: combo) }

    /// Attend la prochaine combinaison de touches et la donne à `receive`.
    func recordKeys(_ receive: @escaping (ButtonAction) -> Void) { onRecord = receive; recording = true }
    func stopRecording() { recording = false; onRecord = nil }

    /// Un clic sans appareil connu revient à la souris affichée.
    nonisolated static func owner(_ signal: Signal, device: String, shown: String) -> String {
        device.isEmpty && signal.kind == .button ? shown : device
    }
    func learn(_ signal: Signal, from sender: String) {
        let device = Self.owner(signal, device: sender, shown: deviceKey)
        guard detecting, !device.isEmpty else { return }
        if let mouse = mice.first(where: { $0.identifier == device }) { selection = mouse.name }
        var list = config.devices[device] ?? []
        if !list.contains(signal) { list.append(signal); config.devices[device] = list; detected += 1 }
        selected = signal; tab = .buttons
    }

    /// Commande lue directement sur la souris (macOS n'en fait rien).
    func direct(_ signal: Signal, from device: String) {
        if detecting { learn(signal, from: device); return }
        guard active, trusted else { return }
        let a = effective(device).action(signal.actionKey(device))
        record(.control(signal, a))
        Actions.run(a, at: CGEvent(source: nil)?.location ?? .zero)
    }

    func forget(_ signal: Signal) {
        profile.clear(signal.actionKey(deviceKey))
        editLayout { $0.places?[signal.id] = nil; $0.names?[signal.id] = nil }
        config.devices[deviceKey]?.removeAll { $0 == signal }
        selected = controls.first ?? .button(2)
    }

    // MARK: Dessin, emplacements et noms

    var layout: DeviceLayout { config.layout[deviceKey] ?? DeviceLayout() }
    private func editLayout(_ change: (inout DeviceLayout) -> Void) {
        guard !deviceKey.isEmpty else { return }
        var l = layout; change(&l)
        if l.places?.isEmpty == true { l.places = nil }
        if l.names?.isEmpty == true { l.names = nil }
        config.layout[deviceKey] = l == DeviceLayout() ? nil : l
    }
    var automaticDrawing: Drawing { Drawings.match(current?.name ?? "", vendor: current?.vendorID ?? 0, product: current?.productID ?? 0) }
    var drawing: Drawing { Drawings.find(layout.shape) ?? automaticDrawing }
    func setShape(_ id: String?) { editLayout { $0.shape = id } }

    /// Place choisie à la main, sinon celle que le dessin connaît pour ce signal.
    nonisolated static func place(_ s: Signal, in d: Drawing, layout: DeviceLayout) -> Place? {
        if let p = layout.places?[s.id] {
            if p.v.isEmpty { return nil }
            guard let id = p.spot else { return p }
            return d.spot(id).map { Place(spot: $0.id, v: $0.v, x: $0.x, y: $0.y) }     // le repère suit la forme choisie
        }
        guard let id = d.signals[s.id] ?? (s.kind == .button ? Drawings.standard[s.code] : nil), let spot = d.spot(id),
              layout.places?.values.contains(where: { $0.spot == id }) != true else { return nil }
        return Place(spot: spot.id, v: spot.v, x: spot.x, y: spot.y)
    }
    func place(_ s: Signal) -> Place? { Self.place(s, in: drawing, layout: layout) }

    /// Pose une commande à un endroit du dessin : sur le repère libre le plus proche, sinon à l'endroit même.
    func put(_ s: Signal, view: String, at p: CGPoint) {
        let taken = Set(controls.filter { $0 != s }.compactMap { place($0)?.spot })
        func distance(_ spot: Drawing.Spot) -> Double { hypot(spot.x - p.x, spot.y - p.y) }
        let near = drawing.spots.filter { $0.v == view && $0.id != "lc" && !taken.contains($0.id) && distance($0) < 11 }.min { distance($0) < distance($1) }
        let free = Self.freePoint(view, p)
        let new = near.map { Place(spot: $0.id, v: view, x: $0.x, y: $0.y) } ?? Place(v: view, x: free.x.rounded(), y: free.y.rounded())
        editLayout { var all = $0.places ?? [:]; all[s.id] = new; $0.places = all }
    }
    /// Un point libre reste près de la souris, hors des colonnes de numéros.
    nonisolated static func freePoint(_ view: String, _ p: CGPoint) -> CGPoint {
        view == "top" ? CGPoint(x: min(max(p.x, 108), 214), y: min(max(p.y, 14), 190)) : CGPoint(x: min(max(p.x, 62), 262), y: min(max(p.y, 80), 160))
    }
    /// Emplacement choisi dans la liste ; la commande qui l'occupait redevient « à placer ».
    func setSpot(_ s: Signal, _ id: String) {
        guard let spot = drawing.spot(id) else { return }
        let others = controls.filter { $0 != s && place($0)?.spot == id }
        editLayout { l in
            var all = l.places ?? [:]
            for o in others { all[o.id] = Place() }
            all[s.id] = Place(spot: id, v: spot.v, x: spot.x, y: spot.y); l.places = all
        }
    }
    func unplace(_ s: Signal) { editLayout { var all = $0.places ?? [:]; all[s.id] = Place(); $0.places = all } }

    /// Nom proposé d'après la place : celui du repère, « Bouton n » ailleurs, ce que la souris envoie tant qu'elle n'est pas placée.
    func proposedLabel(_ s: Signal) -> String {
        guard let p = place(s) else { return signalName(s) }
        return drawing.spot(p.spot)?.title ?? L.t("spot.free", (controls.firstIndex(of: s) ?? 0) + 2)
    }
    func label(_ s: Signal) -> String { layout.names?[s.id] ?? proposedLabel(s) }
    func setName(_ s: Signal, _ name: String) { editLayout { var n = $0.names ?? [:]; n[s.id] = name.isEmpty ? nil : name; $0.names = n } }
    func isNew(_ s: Signal) -> Bool { learned && place(s) == nil }

    func lightUp(_ s: Signal) {
        guard controls.contains(s) else { return }
        pressed = s
        if isNew(s) { selected = s }
        pressTask?.cancel()
        pressTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 900_000_000)
            if !Task.isCancelled { self?.pressed = nil }
        }
    }

    func setDetecting(_ on: Bool) {
        guard on != detecting else { return }
        detecting = on; detected = 0
        EventTap.shared.setCapturing(on)
        applyEngine()
    }

    // MARK: Souris Logitech

    func logitech(_ id: String, _ state: LogiMouseState?) {
        hardwareState[id] = state
        guard let state else { return }
        LowBattery.check(id, name: mice.first { $0.identifier == id }?.name ?? id, level: state.battery, wanted: config.hardware[id]?.warnLow ?? true)
    }
    func logitechButton(_ id: String, _ cid: Int) {
        guard active, let a = config.hardware[id]?.controls[String(format: "%04X", cid)] else { return }
        log.insert(LogLine(source: logiControlName(cid), result: a.kind == .nextDPI ? L.t("act.nextDPI") : actionName(a)), at: 0)
        if log.count > 7 { log.removeLast() }
        // L'action elle-même est déjà partie du fil HID++ (`LogiHub`) ; il ne reste que le palier de résolution, qui change les réglages.
        if a.kind == .nextDPI { nextResolution(id) }
    }
    func nextResolution(_ id: String) {
        guard let state = hardwareState[id] else { return }
        var s = config.hardware[id] ?? Hardware()
        s.dpi = LogiMouse.next(after: s.dpi ?? state.dpi ?? 0, accepted: state.resolutions)
        config.hardware[id] = s
    }

    // MARK: Gestes

    /// Commandes qu'on peut maintenir : la molette, les boutons du pouce et les autres commandes détectées.
    var holdable: [Signal] { controls.filter { $0 != .button(1) && $0.kind != .pan && $0.kind != .consumer } }
    var gestureSignal: Signal? { holdable.indices.contains(gestureButton) ? holdable[gestureButton] : holdable.first }

    func setDrag(_ s: Signal, _ way: Direction, _ a: ButtonAction) {
        var all = profile.gestures.drag[s.actionKey(deviceKey)] ?? [:]
        all[way.rawValue] = a.kind == .none || a.kind == .original ? nil : a
        profile.gestures.drag[s.actionKey(deviceKey)] = all.isEmpty ? nil : all
    }
    func setWheel(_ s: Signal, _ g: WheelGesture) { profile.gestures.wheel[s.actionKey(deviceKey)] = g == .none ? nil : g }

    /// Combinaisons affichées : les deux habituelles, puis celles qu'on a ajoutées.
    var chordRows: [Chord] {
        var rows = [Chord(a: "3", b: "4"), Chord(a: "2", b: "1")]
        for c in profile.gestures.chords {
            if let i = rows.firstIndex(where: { $0.joins(c.a, c.b) }) { rows[i] = c } else { rows.append(c) }
        }
        return rows
    }
    func setChord(_ chord: Chord) {
        var all = profile.gestures.chords.filter { !$0.joins(chord.a, chord.b) }
        if chord.action.kind != .none { all.append(chord) }
        profile.gestures.chords = all
    }

    // MARK: Profils d'appli

    var appProfile: AppProfile? { config.apps.first { $0.id == appSelection } }
    func editApp(_ change: (inout AppProfile) -> Void) {
        guard let i = config.apps.firstIndex(where: { $0.id == appSelection }) else { return }
        var p = config.apps[i]
        change(&p)
        // Un seul profil par appli, souris et écran.
        guard !config.apps.indices.contains(where: { $0 != i && config.apps[$0].id == p.id }) else { return }
        config.apps[i] = p
        appSelection = p.id
    }
    func addApp(_ app: String, name: String) {
        if !config.apps.contains(where: { $0.app == app }) { config.apps.append(AppProfile(app: app, name: name)) }
        openApp(config.apps.first { $0.app == app }?.id)
    }
    func openApp(_ id: String?) { setDetecting(false); stopRecording(); showSettings = false; appSelection = id }
    func removeApp() { config.apps.removeAll { $0.id == appSelection }; appSelection = nil }

    func importConfig(from url: URL) -> Bool {
        guard let d = try? Data(contentsOf: url), var c = Config.decode(d) else { return false }
        // L'import ne déclenche ni blocage ni installation : les choix propres à ce Mac restent.
        c.app.setupDone = config.app.setupDone; c.app.logiWhen = config.app.logiWhen
        config = c
        appSelection = nil
        return true
    }
}
