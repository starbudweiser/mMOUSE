// mMOUSE — dialogue HID++ 2.0 avec un appareil Logitech, et relevé en lecture seule : `mMOUSE --hidpp-probe`.
import Foundation
import IOKit.hid

/// Ce qu'il faut pour parler HID++ à un appareil (remplaçable par un faux dans les essais).
protocol HIDPPLink: AnyObject {
    func request(feature: UInt8, function: UInt8, _ params: [UInt8]) -> [UInt8]?
}
extension HIDPPLink {
    func featureIndex(_ id: UInt16) -> UInt8? {
        guard let r = request(feature: 0, function: 0, [UInt8(id >> 8), UInt8(id & 0xFF)]), r[0] != 0 else { return nil }
        return r[0]
    }
}

final class HIDPPDevice: HIDPPLink {
    /// Annonce spontanée de l'appareil (fonction, événement, 16 octets).
    var onNotification: ((UInt8, UInt8, [UInt8]) -> Void)?
    static let softwareID: UInt8 = 0x0B
    let device: IOHIDDevice
    let name: String
    let productID: Int
    private let input = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
    private var replies: [[UInt8]] = []

    init(_ device: IOHIDDevice) {
        self.device = device
        name = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String ?? "?"
        productID = IOHIDDeviceGetProperty(device, kIOHIDProductIDKey as CFString) as? Int ?? 0
    }
    deinit { input.deallocate() }

    func open() -> IOReturn {
        let r = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
        guard r == kIOReturnSuccess else { return r }
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(device, input, 64, { ctx, _, _, _, id, report, length in
            guard let ctx, id == 0x11 || id == 0x10 else { return }
            let me = Unmanaged<HIDPPDevice>.fromOpaque(ctx).takeUnretainedValue()
            let bytes = Array(UnsafeBufferPointer(start: report, count: length))
            // Identifiant logiciel nul : ce n'est pas une réponse à une requête, mais une annonce.
            if bytes.count >= 4, bytes[1] == 0xFF, bytes[2] != 0xFF, bytes[3] & 0x0F == 0 { me.onNotification?(bytes[2], bytes[3] >> 4, Array(bytes.dropFirst(4))); return }
            // Les réponses destinées à d'autres logiciels ne servent à personne : on n'en garde que quelques-unes.
            if me.replies.count >= 16 { me.replies.removeFirst() }
            me.replies.append(bytes)
        }, context)
        IOHIDDeviceScheduleWithRunLoop(device, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
        return r
    }
    func close() {
        // Le rappel garde un pointeur vers cet objet : on le retire avant de fermer.
        IOHIDDeviceRegisterInputReportCallback(device, input, 64, nil, nil)
        IOHIDDeviceUnscheduleFromRunLoop(device, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    /// Requête longue (0x11) vers l'appareil Bluetooth lui-même (index 0xFF). Rend les 16 octets de réponse.
    func request(feature: UInt8, function: UInt8, _ params: [UInt8] = []) -> [UInt8]? {
        var frame = [UInt8](repeating: 0, count: 20)
        let fn = (function << 4) | Self.softwareID
        frame[0] = 0x11; frame[1] = 0xFF; frame[2] = feature; frame[3] = fn
        for (i, b) in params.prefix(16).enumerated() { frame[4 + i] = b }
        replies.removeAll()
        guard IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 0x11, frame, frame.count) == kIOReturnSuccess else { return nil }
        let end = Date().addingTimeInterval(1.0)
        while Date() < end {
            CFRunLoopRunInMode(.defaultMode, 0.05, true)
            for r in replies where r.count >= 7 && r[1] == 0xFF {
                if r[2] == feature && r[3] == fn { return Array(r.dropFirst(4)) }
                if r[2] == 0xFF && r[3] == feature && r[4] == fn { return nil }   // erreur HID++ 2.0
            }
        }
        return nil
    }
}

enum HIDPPProbe {
    static let features: [(UInt16, String)] = [
        (0x0005, "nom"), (0x1004, "batterie"), (0x1000, "batterie (ancienne)"), (0x1B04, "boutons reprogrammables"),
        (0x2121, "molette haute résolution"), (0x2201, "résolution réglable"), (0x2110, "SmartShift"), (0x2150, "molette de pouce"),
    ]

    static func run() -> Int32 {
        // Vérifié avant toute ouverture : pas de demande d'autorisation surprise.
        guard IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted else {
            print("Surveillance de la saisie non accordée à ce processus : essai impossible (rien n'a été ouvert)."); return 2
        }
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
        IOHIDManagerSetDeviceMatching(manager, [kIOHIDVendorIDKey: 0x046D, kIOHIDDeviceUsagePageKey: 0xFF43] as CFDictionary)
        defer { withExtendedLifetime(manager) {} }
        let found = (IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>) ?? []
        if found.isEmpty { print("Aucun appareil Logitech HID++ connecté."); return 1 }
        for d in found {
            let h = HIDPPDevice(d)
            print("\n== \(h.name)  046D:\(String(h.productID, radix: 16, uppercase: true))")
            let r = h.open()
            guard r == kIOReturnSuccess else { print("ouverture impossible : 0x\(String(UInt32(bitPattern: r), radix: 16))"); continue }
            defer { h.close() }
            var indexes: [UInt16: UInt8] = [:]
            var trips: [Double] = []           // aller-retour d'une requête, en millisecondes
            for (id, label) in features {
                let start = DispatchTime.now().uptimeNanoseconds
                let i = h.featureIndex(id); indexes[id] = i
                if i != nil { trips.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6) }
                print(String(format: "0x%04X %@ : %@", id, label, i.map { "index \($0)" } ?? "absente"))
            }
            if !trips.isEmpty {
                let sorted = trips.sorted()
                print(String(format: "aller-retour : médian %.1f ms, maximum %.1f ms (%d requêtes)", sorted[sorted.count / 2], sorted.last!, sorted.count))
            }
            if let f = indexes[0x1B04], let count = h.request(feature: f, function: 0)?.first {
                print("boutons déclarés : \(count)")
                for i in 0..<count {
                    let start = DispatchTime.now().uptimeNanoseconds
                    let reply = h.request(feature: f, function: 1, [i])
                    if reply != nil { trips.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6) }
                    guard let info = reply else { continue }
                    let cid = [info[0], info[1]]
                    let state = h.request(feature: f, function: 2, cid)
                    print(String(format: "  cid 0x%02X%02X  tâche 0x%02X%02X  options 0x%02X  détourné : %@", cid[0], cid[1], info[2], info[3], info[4],
                                 state.map { ($0[2] & 0x01) != 0 ? "oui" : "non" } ?? "?"))
                }
            }
            if trips.count > 3 {
                let sorted = trips.sorted()
                print(String(format: "aller-retour (avec les boutons) : médian %.1f ms, 90 %% sous %.1f ms, maximum %.1f ms (%d requêtes)", sorted[sorted.count / 2], sorted[sorted.count * 9 / 10], sorted.last!, sorted.count))
            }
            if let f = indexes[0x2121], let mode = h.request(feature: f, function: 1)?.first {
                print("molette : cible \((mode & 1) != 0 ? "HID++ (détournée)" : "HID (d'origine)"), haute résolution \((mode & 2) != 0 ? "oui" : "non")")
            }
        }
        return 0
    }
}
