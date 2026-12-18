// mMOUSE — souris du Mac (services HID, Bluetooth appairé) et réglages du pointeur par appareil.
import Foundation

struct Mouse: Identifiable, Equatable {
    var id: String { name }
    var name: String
    var connected = false
    var battery: Int? = nil
    var vendorID = 0
    var productID = 0
    var transport: String? = nil
    var identifier: String { vendorID == 0 ? "—" : String(format: "%04X:%04X", vendorID, productID) }
    var isLogitech: Bool { vendorID == 0x046D }
    /// Seules celles-ci font bloquer Logi Options+. Le MX Dialpad (BC00) se déclare comme une souris sans en être
    /// une : le prendre en compte priverait le clavier et lui-même de leurs réglages Logitech.
    var isLogitechMouse: Bool { isLogitech && productID != 0xBC00 && !name.localizedCaseInsensitiveContains("dialpad") }
}

/// Accès aux services HID (`IOHIDEventSystemClient`, API privée, vérifiée sur macOS 27).
final class HIDServices: @unchecked Sendable {
    static let shared = HIDServices()
    private typealias Create = @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
    private typealias Services = @convention(c) (AnyObject) -> Unmanaged<CFArray>?
    private typealias CopyP = @convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?
    private typealias SetP = @convention(c) (AnyObject, CFString, AnyObject) -> Bool
    private typealias Conforms = @convention(c) (AnyObject, UInt32, UInt32) -> UInt32
    private typealias RegID = @convention(c) (AnyObject) -> Unmanaged<AnyObject>?

    private static func sym<T>(_ n: String, _ t: T.Type) -> T? { dlsym(UnsafeMutableRawPointer(bitPattern: -2), n).map { unsafeBitCast($0, to: t) } }
    private let copyServices = sym("IOHIDEventSystemClientCopyServices", Services.self)
    private let copyProperty = sym("IOHIDServiceClientCopyProperty", CopyP.self)
    private let setProperty = sym("IOHIDServiceClientSetProperty", SetP.self)
    private let conforms = sym("IOHIDServiceClientConformsTo", Conforms.self)
    private let registryID = sym("IOHIDServiceClientGetRegistryID", RegID.self)

    /// `client` garde la connexion en vie : sans lui, toute lecture sur `ref` plante.
    struct Service { let client: AnyObject; let ref: AnyObject; let id: String; let mouse: Mouse }

    private func value(_ s: AnyObject, _ k: String) -> AnyObject? { copyProperty?(s, k as CFString)?.takeRetainedValue() }

    private let cacheLock = NSLock()
    private var cached: (time: Double, list: [Service])?

    /// Relevé récent réutilisé : un tour de minuterie en demandait trois (liste, vitesse, pointeur), chacun avec un nouveau client.
    func mice(maxAge: Double = 0.5) -> [Service] {
        let now = Double(DispatchTime.now().uptimeNanoseconds) / 1e9
        if let c = cacheLock.withLock({ cached }), now - c.time < maxAge { return c.list }
        let list = fetchMice()
        cacheLock.withLock { cached = (now, list) }
        return list
    }

    private func fetchMice() -> [Service] {
        // Nouveau client à chaque relevé : la liste suit les branchements.
        guard let create = Self.sym("IOHIDEventSystemClientCreate", Create.self), let client = create(kCFAllocatorDefault)?.takeRetainedValue(),
              let list = copyServices?(client)?.takeRetainedValue() as? [AnyObject] else { return [] }
        return list.compactMap { s in
            guard conforms?(s, 1, 2) ?? 0 != 0, value(s, "HIDPointerAccelerationType") as? String == "HIDMouseAcceleration",
                  let name = value(s, "Product") as? String, !name.localizedCaseInsensitiveContains("trackpad"),
                  value(s, "Built-In") as? Bool != true else { return nil }
            var m = Mouse(name: name, connected: true)
            m.vendorID = value(s, "VendorID") as? Int ?? 0
            m.productID = value(s, "ProductID") as? Int ?? 0
            m.transport = value(s, "Transport") as? String
            let id = "\(registryID?(s)?.takeUnretainedValue() ?? name as AnyObject)"
            return Service(client: client, ref: s, id: id, mouse: m)
        }
    }

    private static let keys = ["HIDMouseAcceleration", "HIDPointerResolution", "HIDUseLinearScalingMouseAcceleration"]

    /// Applique à chaque souris son réglage, ou rend les valeurs d'origine quand `settings` est nul.
    @MainActor func applyPointer(_ settings: ((String) -> PointerSettings)?) {
        let defaults = UserDefaults.standard
        let list = mice()
        defer { withExtendedLifetime(list) {} }
        for s in list {
            let saveKey = "pointer.original." + s.id
            if let p = settings?(s.mouse.identifier), p.custom {
                if defaults.dictionary(forKey: saveKey) == nil {
                    var original: [String: Int] = [:]
                    for k in Self.keys { if let v = value(s.ref, k) as? Int { original[k] = v } }
                    defaults.set(original, forKey: saveKey)
                }
                let wanted = [Int(max(0, min(3, p.speed)) * 65536), Engine.resolution(forSensitivity: p.sensitivity), p.disableAcceleration ? 1 : 0]
                for (k, v) in zip(Self.keys, wanted) where value(s.ref, k) as? Int != v { _ = setProperty?(s.ref, k as CFString, v as NSNumber) }
            } else if let original = defaults.dictionary(forKey: saveKey) as? [String: Int] {
                for (k, v) in original { _ = setProperty?(s.ref, k as CFString, v as NSNumber) }
                defaults.removeObject(forKey: saveKey)
            }
        }
    }

    /// Vitesse actuelle de macOS pour la première souris (point de départ des réglages).
    func currentSpeed() -> Double? {
        let list = mice()
        return withExtendedLifetime(list) { list.compactMap { value($0.ref, "HIDMouseAcceleration") as? Int }.first.map { Double($0) / 65536 } }
    }
}

enum Bluetooth {
    /// Souris appairées (connectées ou non), avec batterie. Lent : à appeler hors du fil principal.
    static func pairedMice() -> [Mouse] {
        let r = Shell.run("/usr/sbin/system_profiler", ["SPBluetoothDataType", "-json"])
        return parse(Data(r.out.utf8))
    }
    static func parse(_ data: Data) -> [Mouse] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sections = root["SPBluetoothDataType"] as? [[String: Any]] else { return [] }
        var out: [Mouse] = []
        for section in sections {
            for (key, connected) in [("device_connected", true), ("device_not_connected", false)] {
                for entry in section[key] as? [[String: Any]] ?? [] {
                    for (name, raw) in entry {
                        guard let d = raw as? [String: Any], d["device_minorType"] as? String == "Mouse" else { continue }
                        var m = Mouse(name: name, connected: connected)
                        m.battery = (d["device_batteryLevelMain"] as? String).flatMap { Int($0.filter(\.isNumber)) }
                        func hex(_ k: String) -> Int { (d[k] as? String).flatMap { Int($0.replacingOccurrences(of: "0x", with: ""), radix: 16) } ?? 0 }
                        m.vendorID = hex("device_vendorID"); m.productID = hex("device_productID")
                        out.append(m)
                    }
                }
            }
        }
        return out
    }

    /// Liste affichée : les services HID disent qui est branché, le Bluetooth ajoute batterie et souris hors ligne.
    static func merge(live: [Mouse], paired: [Mouse]) -> [Mouse] {
        var out = live.reduce(into: [Mouse]()) { r, m in if !r.contains(where: { $0.name == m.name }) { r.append(m) } }
        for i in out.indices { if let p = paired.first(where: { $0.name == out[i].name }) { out[i].battery = p.battery } }
        for p in paired where !out.contains(where: { $0.name == p.name }) { var m = p; m.connected = false; m.battery = nil; out.append(m) }
        return out.sorted { ($0.connected ? 0 : 1, $0.name) < ($1.connected ? 0 : 1, $1.name) }
    }
}

enum Shell {
    @discardableResult
    static func run(_ path: String, _ args: [String]) -> (status: Int32, out: String) {
        let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = args
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return (-1, "") }
        let data = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        return (p.terminationStatus, String(data: data, encoding: .utf8) ?? "")
    }
}
