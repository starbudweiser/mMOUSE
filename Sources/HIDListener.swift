// mMOUSE — commandes que macOS ne transforme en aucun événement (« Précédent » multimédia, touches propres à un modèle) :
// elles sont lues directement sur la souris, ce qui demande la Surveillance de la saisie. Seules les souris sont écoutées.
import Foundation
import IOKit.hid

@MainActor
final class HIDListener {
    static let shared = HIDListener()
    private var manager: IOHIDManager?
    private var watched: Set<String> = []
    var onSignal: ((Signal, String) -> Void)?
    private var tracker: IOHIDManager?

    /// Note quelle souris vient d'enfoncer un bouton (boutons seulement, pas les déplacements).
    func track(_ on: Bool) {
        let wanted = on && IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
        guard wanted != (tracker != nil) else { return }
        if let m = tracker {
            IOHIDManagerUnscheduleFromRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            IOHIDManagerClose(m, IOOptionBits(kIOHIDOptionsTypeNone)); tracker = nil
            return
        }
        let m = IOHIDManagerCreate(kCFAllocatorDefault, 0)
        IOHIDManagerSetDeviceMatching(m, [kIOHIDDeviceUsagePageKey: 1, kIOHIDDeviceUsageKey: 2] as CFDictionary)
        IOHIDManagerSetInputValueMatching(m, [kIOHIDElementUsagePageKey: 9] as CFDictionary)
        IOHIDManagerRegisterInputValueCallback(m, { _, _, _, value in
            guard IOHIDValueGetIntegerValue(value) == 1 else { return }
            let device = IOHIDElementGetDevice(IOHIDValueGetElement(value))
            let v = IOHIDDeviceGetProperty(device, kIOHIDVendorIDKey as CFString) as? Int ?? 0
            let p = IOHIDDeviceGetProperty(device, kIOHIDProductIDKey as CFString) as? Int ?? 0
            EventTap.shared.active(device: String(format: "%04X:%04X", v, p))
        }, nil)
        IOHIDManagerScheduleWithRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerOpen(m, IOOptionBits(kIOHIDOptionsTypeNone))
        tracker = m
    }

    /// Usages « Consumer » que macOS gère déjà (volume, lecture, luminosité, défilement horizontal) : laissés au reste du moteur.
    nonisolated static let handledByMacOS: Set<Int> = [0x30, 0x32, 0x6F, 0x70, 0xB0, 0xB1, 0xB3, 0xB4, 0xB5, 0xB6, 0xB7, 0xB8, 0xCD, 0xE2, 0xE9, 0xEA, 0x238]

    /// `mice` : identifiants « VVVV:PPPP » à écouter ; vide pour arrêter.
    func watch(_ mice: Set<String>) {
        let allowed = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
        let wanted = allowed ? mice : []
        guard wanted != watched else { return }
        if let m = manager {
            IOHIDManagerUnscheduleFromRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            IOHIDManagerClose(m, IOOptionBits(kIOHIDOptionsTypeNone)); manager = nil
        }
        watched = wanted
        let matches: [[String: Int]] = wanted.compactMap { id in
            let p = id.split(separator: ":").compactMap { Int($0, radix: 16) }
            return p.count == 2 ? [kIOHIDVendorIDKey: p[0], kIOHIDProductIDKey: p[1]] : nil
        }
        guard !matches.isEmpty else { return }
        let m = IOHIDManagerCreate(kCFAllocatorDefault, 0)
        IOHIDManagerSetDeviceMatchingMultiple(m, matches as CFArray)
        IOHIDManagerRegisterInputValueCallback(m, { _, _, sender, value in
            let element = IOHIDValueGetElement(value)
            guard IOHIDElementGetUsagePage(element) == 0x0C, IOHIDValueGetIntegerValue(value) == 1 else { return }
            let usage = Int(Int32(bitPattern: IOHIDElementGetUsage(element)))
            guard usage > 0, !HIDListener.handledByMacOS.contains(usage) else { return }
            let device = IOHIDElementGetDevice(element)
            let v = IOHIDDeviceGetProperty(device, kIOHIDVendorIDKey as CFString) as? Int ?? 0
            let p = IOHIDDeviceGetProperty(device, kIOHIDProductIDKey as CFString) as? Int ?? 0
            let id = String(format: "%04X:%04X", v, p)
            MainActor.assumeIsolated { HIDListener.shared.onSignal?(Signal(kind: .consumer, code: usage), id) }
        }, nil)
        IOHIDManagerScheduleWithRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerOpen(m, IOOptionBits(kIOHIDOptionsTypeNone))
        manager = m
    }
}
