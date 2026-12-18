// mMOUSE — réglages enregistrés dans les souris Logitech (HID++ 2.0) : résolution, molette, boutons, batterie.
// Seules les souris sont ouvertes, et rien n'y est écrit tant qu'un réglage n'a pas été choisi.
import AppKit
import IOKit.hid
import UserNotifications

/// Ce que la souris annonce et son état actuel.
struct LogiMouseState: Equatable {
    var resolutions: [Int] = []          // valeurs acceptées, croissantes
    var dpi: Int? = nil
    var hasWheel = false
    var canInvert = false
    var hiRes = false
    var invert = false
    var controls: [Int] = []             // commandes que la souris sait confier à un logiciel
    var battery: Int? = nil
}

/// Échanges HID++ avec une souris : fonctions 0x2201 (résolution), 0x2121 (molette), 0x1B04 (boutons), 0x1004 / 0x1000 (batterie).
final class LogiMouse {
    private let link: HIDPPLink
    private(set) var dpiIndex: UInt8?, wheelIndex: UInt8?, buttonsIndex: UInt8?
    private var unifiedBattery: UInt8?, battery: UInt8?
    private(set) var diverted = Set<Int>()

    init(_ link: HIDPPLink) {
        self.link = link
        dpiIndex = link.featureIndex(0x2201)
        wheelIndex = link.featureIndex(0x2121)
        buttonsIndex = link.featureIndex(0x1B04)
        unifiedBattery = link.featureIndex(0x1004)
        if unifiedBattery == nil { battery = link.featureIndex(0x1000) }
    }

    /// Gauche et droit restent à la souris.
    static let offered: Set<Int> = [0x52, 0x53, 0x56, 0xC3, 0xC4, 0xD0, 0xED, 0xFD]

    /// Liste annoncée par la souris : valeurs, ou « début, pas (marqué 0xE000), fin ».
    static func resolutions(_ bytes: [UInt8]) -> [Int] {
        var out: [Int] = [], step = 0, i = 0
        while i + 1 < bytes.count {
            let v = Int(bytes[i]) << 8 | Int(bytes[i + 1])
            i += 2
            if v == 0 { break }
            if v & 0xE000 == 0xE000 { step = v & 0x1FFF; continue }
            if step > 0, let last = out.last, v > last { out += stride(from: last + step, through: v, by: step); step = 0 }
            else { out.append(v) }
        }
        return out
    }

    func read() -> LogiMouseState {
        var s = LogiMouseState()
        if let f = dpiIndex {
            if let list = link.request(feature: f, function: 1, [0]) { s.resolutions = Self.resolutions(Array(list.dropFirst())) }
            if let r = link.request(feature: f, function: 2, [0]), r.count >= 5 {
                let current = Int(r[1]) << 8 | Int(r[2])
                s.dpi = current != 0 ? current : Int(r[3]) << 8 | Int(r[4])
            }
        }
        if let f = wheelIndex {
            s.hasWheel = true
            if let r = link.request(feature: f, function: 0, []), r.count >= 2 { s.canInvert = r[1] & 0x08 != 0 }
            if let mode = link.request(feature: f, function: 1, [])?.first { s.hiRes = mode & 0x02 != 0; s.invert = mode & 0x04 != 0 }
        }
        if let f = buttonsIndex, let count = link.request(feature: f, function: 0, [])?.first {
            for i in 0..<count {
                guard let info = link.request(feature: f, function: 1, [i]), info.count >= 5 else { continue }
                let cid = Int(info[0]) << 8 | Int(info[1])
                if info[4] & 0x20 != 0, Self.offered.contains(cid) { s.controls.append(cid) }
            }
        }
        s.battery = readBattery()
        return s
    }
    func readBattery() -> Int? {
        let level: UInt8?
        if let f = unifiedBattery { level = link.request(feature: f, function: 1, [])?.first }
        else if let f = battery { level = link.request(feature: f, function: 0, [])?.first }
        else { return nil }
        return level.flatMap { $0 > 0 && $0 <= 100 ? Int($0) : nil }
    }

    @discardableResult
    func setResolution(_ dpi: Int) -> Bool {
        guard let f = dpiIndex else { return false }
        return link.request(feature: f, function: 3, [0, UInt8((dpi >> 8) & 0xFF), UInt8(dpi & 0xFF)]) != nil
    }
    /// Seuls les bits demandés changent ; la molette reste lue par macOS (bit 0 à zéro).
    func setWheel(hiRes: Bool?, invert: Bool?) {
        guard let f = wheelIndex, hiRes != nil || invert != nil, var mode = link.request(feature: f, function: 1, [])?.first else { return }
        let before = mode
        if let h = hiRes { mode = h ? mode | 0x02 : mode & ~0x02 }
        if let i = invert { mode = i ? mode | 0x04 : mode & ~0x04 }
        mode &= ~0x01
        if mode != before { _ = link.request(feature: f, function: 2, [mode]) }
    }
    /// Confie à mMOUSE les commandes voulues et rend les autres à la souris.
    func divert(_ wanted: Set<Int>) {
        guard let f = buttonsIndex else { return }
        for cid in wanted.subtracting(diverted).union(diverted.subtracting(wanted)) {
            let on = wanted.contains(cid)
            if link.request(feature: f, function: 3, [UInt8((cid >> 8) & 0xFF), UInt8(cid & 0xFF), on ? 0x03 : 0x02, 0, 0]) != nil {
                if on { diverted.insert(cid) } else { diverted.remove(cid) }
            }
        }
    }
    /// Commandes enfoncées d'après une annonce de la fonction « boutons ».
    static func pressed(_ bytes: [UInt8]) -> Set<Int> {
        Set(stride(from: 0, to: min(8, bytes.count - 1), by: 2).map { Int(bytes[$0]) << 8 | Int(bytes[$0 + 1]) }.filter { $0 != 0 })
    }
    /// Palier suivant parmi les cinq habituels que la souris accepte.
    static let presets = [800, 1200, 1600, 2400, 4000]
    static func next(after dpi: Int, accepted: [Int]) -> Int {
        let usable = presets.filter { accepted.isEmpty || ($0 >= accepted.first! && $0 <= accepted.last!) }
        return usable.first { $0 > dpi } ?? usable.first ?? dpi
    }
    /// Valeur acceptée la plus proche.
    static func closest(_ dpi: Int, in accepted: [Int]) -> Int { accepted.min { abs($0 - dpi) < abs($1 - dpi) } ?? dpi }
}

/// Les souris Logitech ouvertes, sur un fil à part (les échanges HID++ attendent la réponse de la souris).
final class LogiHub: @unchecked Sendable {
    static let shared = LogiHub()
    private final class Open {
        let device: HIDPPDevice, mouse: LogiMouse
        var state = LogiMouseState()
        var down = Set<Int>()
        var actions: [Int: ButtonAction] = [:]       // commande confiée → action, pour agir sans repasser par le fil principal
        let manager: IOHIDManager
        init(_ d: HIDPPDevice, _ m: IOHIDManager) { device = d; manager = m; mouse = LogiMouse(d) }
    }
    private var open: [String: Open] = [:]
    private var loop: CFRunLoop?
    private var waiting: [@Sendable () -> Void] = []     // fil HID++ seulement
    private var working = false
    private var failed: [String: Double] = [:]           // fil HID++ : souris sans HID++ utilisable, nouvel essai plus tard
    private let pendingLock = NSLock()
    private var pending: (mice: Set<String>, settings: [String: Hardware])?
    /// Une souris qui n'a pas répondu n'est pas redemandée avant ce délai (secondes), sauf si elle se débranche entre-temps.
    static let retryDelay = 60.0

    /// Le MX Dialpad (BC00) se déclare comme une souris sans en être une : il n'a rien à régler ici.
    static func handles(_ id: String) -> Bool { id.hasPrefix("046D:") && id.uppercased() != "046D:BC00" }
    /// Vrai si une souris déjà essayée en vain peut l'être de nouveau.
    static func mayRetry(failedAt: Double?, now: Double) -> Bool { failedAt.map { now - $0 >= retryDelay } ?? true }
    /// État d'une souris (identifiant) ; nil : elle n'est plus là.
    var onState: (@Sendable (String, LogiMouseState?) -> Void)?
    var onButton: (@Sendable (String, Int) -> Void)?

    private func perform(_ work: @escaping @Sendable () -> Void) {
        if loop == nil {
            let ready = DispatchSemaphore(value: 0)
            let thread = Thread { [self] in
                loop = CFRunLoopGetCurrent()
                // Une minuterie lointaine garde la boucle en vie.
                let keep = CFRunLoopTimerCreateWithHandler(nil, CFAbsoluteTimeGetCurrent() + 1e9, 0, 0, 0) { _ in }
                CFRunLoopAddTimer(loop, keep, .defaultMode)
                ready.signal()
                CFRunLoopRun()
            }
            thread.start()
            ready.wait()
        }
        // Une requête fait tourner la boucle en attendant la réponse : le travail suivant ne doit pas s'y glisser.
        CFRunLoopPerformBlock(loop, CFRunLoopMode.defaultMode.rawValue) { [self] in
            waiting.append(work)
            guard !working else { return }
            working = true
            while !waiting.isEmpty { waiting.removeFirst()() }
            working = false
        }
        CFRunLoopWakeUp(loop)
    }

    /// `mice` : identifiants des souris connectées ; `settings` : ce qu'on a choisi pour chacune.
    func sync(mice: Set<String>, settings: [String: Hardware]) {
        let logitech = mice.filter(Self.handles)
        guard !logitech.isEmpty || loop != nil else { return }
        guard IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted else { return }
        // Un réglage glissé (curseur de résolution) envoie une rafale de demandes, chacune attendant la souris : seule la dernière
        // compte. Si un relevé attend déjà son tour, il prendra ces valeurs-ci.
        let first = pendingLock.withLock { () -> Bool in let idle = pending == nil; pending = (logitech, settings); return idle }
        guard first else { return }
        perform { [self] in
            guard let job = pendingLock.withLock({ () -> (mice: Set<String>, settings: [String: Hardware])? in let j = pending; pending = nil; return j }) else { return }
            let now = Double(DispatchTime.now().uptimeNanoseconds) / 1e9
            for id in open.keys where !job.mice.contains(id) { open[id]?.device.close(); open[id] = nil; onState?(id, nil) }
            for id in failed.keys where !job.mice.contains(id) { failed[id] = nil }
            for id in job.mice where open[id] == nil && Self.mayRetry(failedAt: failed[id], now: now) {
                if connect(id) { failed[id] = nil } else { failed[id] = now }
            }
            for (id, o) in open { apply(job.settings[id] ?? Hardware(), id, o) }
        }
    }
    /// Relit la batterie de chaque souris ouverte.
    func refreshBattery() {
        guard loop != nil else { return }
        perform { [self] in
            for (id, o) in open { let b = o.mouse.readBattery(); if b != nil, b != o.state.battery { o.state.battery = b; onState?(id, o.state) } }
        }
    }
    /// Rend leurs boutons aux souris (arrêt ou suspension).
    func release() {
        guard loop != nil else { return }
        let done = DispatchSemaphore(value: 0)
        perform { [self] in
            for (id, o) in open { o.mouse.divert([]); o.device.close(); onState?(id, nil) }
            open = [:]
            done.signal()
        }
        _ = done.wait(timeout: .now() + 3)
    }

    /// Vrai si la souris est ouverte et répond en HID++.
    @discardableResult
    private func connect(_ id: String) -> Bool {
        guard let product = Int(id.dropFirst(5), radix: 16) else { return true }
        let m = IOHIDManagerCreate(kCFAllocatorDefault, 0)
        IOHIDManagerSetDeviceMatchingMultiple(m, [0xFF43, 0xFF00].map { page in
            [kIOHIDVendorIDKey: 0x046D, kIOHIDProductIDKey: product, kIOHIDDeviceUsagePageKey: page]
        } as CFArray)
        for d in (IOHIDManagerCopyDevices(m) as? Set<IOHIDDevice>) ?? [] {
            let h = HIDPPDevice(d)
            guard h.open() == kIOReturnSuccess else { continue }
            let o = Open(h, m)
            guard o.mouse.dpiIndex != nil || o.mouse.buttonsIndex != nil || o.mouse.wheelIndex != nil else { h.close(); continue }
            h.onNotification = { [weak self, weak o] feature, event, bytes in
                guard let self, let o, feature == o.mouse.buttonsIndex, event == 0 else { return }
                let now = LogiMouse.pressed(bytes)
                for cid in now.subtracting(o.down) where o.mouse.diverted.contains(cid) {
                    // L'action part d'ici, sans attendre le fil principal ; celui-ci ne reçoit que de quoi tenir le journal.
                    if let a = o.actions[cid], a.kind != .nextDPI { Actions.runAsync(a, at: CGEvent(source: nil)?.location ?? .zero) }
                    self.onButton?(id, cid)
                }
                o.down = now
            }
            o.state = o.mouse.read()
            open[id] = o
            onState?(id, o.state)
            return true
        }
        return false
    }

    private func apply(_ s: Hardware, _ id: String, _ o: Open) {
        var changed = false
        if let wanted = s.dpi {
            let dpi = LogiMouse.closest(wanted, in: o.state.resolutions)
            if o.state.dpi != dpi, o.mouse.setResolution(dpi) { o.state.dpi = dpi; changed = true }
        }
        if (s.hiRes != nil && s.hiRes != o.state.hiRes) || (s.invert != nil && s.invert != o.state.invert) {
            o.mouse.setWheel(hiRes: s.hiRes, invert: s.invert)
            o.state.hiRes = s.hiRes ?? o.state.hiRes; o.state.invert = s.invert ?? o.state.invert; changed = true
        }
        let wanted = Set(s.controls.compactMap { key, a in a.kind == .original ? nil : Int(key, radix: 16) }).intersection(o.state.controls)
        o.actions = Dictionary(s.controls.compactMap { key, a in Int(key, radix: 16).map { ($0, a) } }, uniquingKeysWith: { a, _ in a })
        if wanted != o.mouse.diverted { o.mouse.divert(wanted) }
        if changed { onState?(id, o.state) }
    }
}

/// Avertissement de batterie faible, une fois par décharge.
@MainActor
enum LowBattery {
    private static var warned = Set<String>()
    static let threshold = 15
    static func check(_ id: String, name: String, level: Int?, wanted: Bool) {
        guard let level else { return }
        if level > threshold + 5 { warned.remove(id); return }
        guard wanted, level <= threshold, !warned.contains(id), Bundle.main.bundleIdentifier != nil else { return }
        warned.insert(id)
        let title = Brand.name, body = L.t("hw.lowText", name, level)
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent(); content.title = title; content.body = body
            center.add(UNNotificationRequest(identifier: "battery-\(id)", content: content, trigger: nil))
        }
    }
}
