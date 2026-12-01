// mMOUSE — services du système : blocage réversible de Logi Options+ et agent de session de mMOUSE.
import Foundation

enum LogiBlocker {
    static let label = "com.logi.cp-dev-mgr"
    static let plist = "/Library/LaunchAgents/com.logi.optionsplus.plist"
    private static let flag = "logi.blockedByUs"
    private static var domain: String { "gui/\(getuid())" }

    struct State: Equatable { var installed = false; var running = false; var blockedByUs = false; var version = "" }

    static func state() -> State {
        var s = State()
        s.installed = FileManager.default.fileExists(atPath: plist)
        s.running = s.installed && Shell.run("/bin/launchctl", ["print", "\(domain)/\(label)"]).out.contains("state = running")
        s.blockedByUs = UserDefaults.standard.bool(forKey: flag)
        let info = NSDictionary(contentsOfFile: "/Applications/logioptionsplus.app/Contents/Info.plist")
        s.version = info?["CFBundleShortVersionString"] as? String ?? ""
        return s
    }
    /// Arrête l'agent et l'empêche de redémarrer. Rien n'est désinstallé ni modifié sur le disque.
    static func block() {
        guard FileManager.default.fileExists(atPath: plist) else { return }
        UserDefaults.standard.set(true, forKey: flag)
        Shell.run("/bin/launchctl", ["disable", "\(domain)/\(label)"])
        Shell.run("/bin/launchctl", ["bootout", "\(domain)/\(label)"])
    }
    static func unblock() {
        Shell.run("/bin/launchctl", ["enable", "\(domain)/\(label)"])
        for attempt in 0..<4 {
            if Shell.run("/bin/launchctl", ["bootstrap", domain, plist]).status == 0
                || Shell.run("/bin/launchctl", ["print", "\(domain)/\(label)"]).status == 0 { break }
            Thread.sleep(forTimeInterval: 0.4 * Double(attempt + 1))
        }
        UserDefaults.standard.set(false, forKey: flag)
    }
    /// Ce qu'il faut faire d'après les réglages : bloquer, rétablir, ou rien.
    static func decision(when: LogiWhen, logiMouseConnected: Bool, running: Bool, blockedByUs: Bool) -> Bool? {
        let wanted: Bool
        switch when {
        case .manual: return nil
        case .whileRunning: wanted = true
        case .mouseConnected: wanted = logiMouseConnected
        }
        if wanted { return running ? true : nil }
        return blockedByUs ? false : nil
    }
}

/// Agent de session (`~/Library/LaunchAgents`, sans droits administrateur) : lance mMOUSE à l'ouverture de session et le relance après un plantage.
enum ServiceAgent {
    static var bundleID: String { Bundle.main.bundleIdentifier ?? "fr.stephan.mmouse" }
    static var label: String { bundleID + ".agent" }
    static var plistURL: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/\(label).plist") }
    private static var domain: String { "gui/\(getuid())" }

    static var isInstalled: Bool { FileManager.default.fileExists(atPath: plistURL.path) }
    static var isLoaded: Bool { Shell.run("/bin/launchctl", ["print", "\(domain)/\(label)"]).status == 0 }

    static func plist(executable: String, keepAlive: Bool, hidden: Bool) -> [String: Any] {
        var args = [executable, "--service"]
        if !hidden { args.append("--window") }
        var d: [String: Any] = ["Label": label, "ProgramArguments": args, "RunAtLoad": true, "ProcessType": "Interactive"]
        if keepAlive { d["KeepAlive"] = ["SuccessfulExit": false] }
        return d
    }
    /// Écrit l'agent. Il sera pris en compte tout de suite s'il n'était pas chargé, sinon à la prochaine ouverture de session.
    @discardableResult
    static func install(keepAlive: Bool, hidden: Bool) -> Bool {
        guard let exe = Bundle.main.executablePath,
              let data = try? PropertyListSerialization.data(fromPropertyList: plist(executable: exe, keepAlive: keepAlive, hidden: hidden), format: .xml, options: 0)
        else { return false }
        do {
            try FileManager.default.createDirectory(at: plistURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: plistURL, options: .atomic)
        } catch { return false }
        Shell.run("/bin/launchctl", ["enable", "\(domain)/\(label)"])
        if !isLoaded { Shell.run("/bin/launchctl", ["bootstrap", domain, plistURL.path]) }
        return true
    }
    static var isCurrentProcess: Bool { CommandLine.arguments.contains("--service") }
    static func uninstall() {
        try? FileManager.default.removeItem(at: plistURL)
        // Décharger l'agent qui nous fait tourner nous arrêterait : il disparaîtra à la fin de la session.
        if !isCurrentProcess { Shell.run("/bin/launchctl", ["bootout", "\(domain)/\(label)"]) }
    }
    /// Redémarre mMOUSE par launchd (ou le relance directement s'il n'est pas géré par lui).
    static func restart() {
        if isCurrentProcess, isLoaded { Shell.run("/bin/launchctl", ["kickstart", "-k", "\(domain)/\(label)"]); return }
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "while kill -0 \(getpid()) 2>/dev/null; do sleep 0.2; done; /usr/bin/open \"$0\"", Bundle.main.bundlePath]
        try? p.run()
        exit(0)
    }
}
