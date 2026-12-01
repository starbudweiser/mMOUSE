# mMOUSE architecture

Swift, SwiftUI and AppKit, built with `swiftc` as a universal binary for macOS 14 or later. Bundle identifiers: `fr.stephan.mmouse`, and `fr.stephan.mmouse.dev` for the development edition, which keeps its data apart.

## One process

The same process runs the service and the interface, so a single Accessibility permission is enough. "Start at login" writes a user LaunchAgent (`~/Library/LaunchAgents/<bundle id>.agent.plist`) with `RunAtLoad` and `KeepAlive` limited to unsuccessful exits. Launched with `--service`, mMOUSE opens no window. It works inside the user session, not on the login screen.

## Sources

| File | Role |
| --- | --- |
| `App`, `Presence`, `About` | lifecycle, window, menu bar icon and menu, ⌃⌥⌘M, About window |
| `Model` | application state, applies every change at once |
| `Config` | versioned JSON in `~/Library/Application Support/mMOUSE/` |
| `Engine` | pure scrolling computations, covered by `--selftest` |
| `EventTap` | `CGEventTap` on its own thread for the wheel and the buttons; the left button is never intercepted |
| `Controls` | what a mouse sends (`Signal`), and which device an event comes from |
| `HIDListener` | commands macOS ignores, read from the mouse itself (Input Monitoring) |
| `Actions` | synthetic keys, media keys, Mission Control and desktops |
| `Devices` | mice from the HID event system and from Bluetooth, pointer settings per service |
| `System` | Logi Options+ block and restore, LaunchAgent |
| `HIDPP` | read-only Logitech HID++ 2.0 probe (`--hidpp-probe`) |
| `Capture` | off-screen window captures for visual checks |

## Things that can break

Pointer settings and Mission Control rely on private macOS interfaces. A HID service reference is only valid while its event system client is alive.

## Adapting to the mouse

Many mice send keystrokes from their side buttons. During detection the event tap also reads key and media events, keeps only those whose sender is a mouse (`CGEventCopyIOHIDEvent`), and stores them per device. Outside detection, keys are read only when one of these controls has been reassigned. A control handled inside the mouse (resolution, device switch) sends nothing and cannot be seen.

## Logi Options+

mMOUSE disables and unloads the user agent `com.logi.cp-dev-mgr` with `launchctl`, then enables and loads it again to restore it. Nothing is uninstalled and no administrator password is needed. It only restores what it blocked itself, and nothing is blocked unless the user asks for it.

## Planned

Per-app, per-mouse and per-display profiles, long press and gestures, smooth scrolling, Logitech hardware settings, and a block limited to mice.
