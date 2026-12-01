import AppKit

let args = CommandLine.arguments
// Essais sans fenêtre : `--selftest`, `--hidpp-probe` (lecture seule), `--capture écran thème fichier.png`.
if args.contains("--selftest") { exit(SelfTest.run()) }
if args.contains("--hidpp-probe") { exit(HIDPPProbe.run()) }
if let i = args.firstIndex(of: "--capture"), i + 3 < args.count {
    exit(MainActor.assumeIsolated { Capture.run(screen: args[i + 1], theme: args[i + 2], path: args[i + 3]) })
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
