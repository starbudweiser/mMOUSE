// mMOUSE — « la fenêtre survolée prend le focus » : quand le pointeur se pose sur une autre fenêtre, elle passe devant.
import AppKit
import ApplicationServices

@MainActor
final class FocusFollow {
    static let shared = FocusFollow()
    private var monitor: Any?
    private var pending: DispatchWorkItem?

    func set(_ on: Bool) {
        guard on != (monitor != nil) else { return }
        if !on {
            monitor.map(NSEvent.removeMonitor); monitor = nil
            pending?.cancel(); pending = nil
            return
        }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { _ in
            MainActor.assumeIsolated { FocusFollow.shared.moved() }
        }
    }

    private func moved() {
        pending?.cancel()
        let work = DispatchWorkItem { MainActor.assumeIsolated { FocusFollow.shared.raise() } }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    private func raise() {
        guard NSEvent.pressedMouseButtons == 0, let point = CGEvent(source: nil)?.location else { return }
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &element) == .success, let element else { return }
        func attribute(_ e: AXUIElement, _ name: String) -> CFTypeRef? {
            var value: CFTypeRef?
            return AXUIElementCopyAttributeValue(e, name as CFString, &value) == .success ? value : nil
        }
        // Menus, Dock et barre de menus n'ont pas de fenêtre : rien à faire.
        guard let found = attribute(element, kAXWindowAttribute) ?? (attribute(element, kAXRoleAttribute) as? String == kAXWindowRole ? element : nil) else { return }
        let window = found as! AXUIElement
        var pid: pid_t = 0
        guard AXUIElementGetPid(window, &pid) == .success, pid != getpid(), let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy == .regular else { return }
        if app.isActive && attribute(window, kAXMainAttribute) as? Bool == true { return }
        AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        app.activate()
    }
}
