// mMOUSE — taille de l'interface : la fenêtre entière est agrandie ou réduite d'un bloc (⌥ + et ⌥ −, ou les réglages).
// Les proportions ne changent pas : aucun texte ne peut déborder à une taille sans déborder à toutes.
// La fenêtre SwiftUI passe par `scaleEffect` (agrandir les « bounds » d'une NSView décale les clics de SwiftUI) ;
// les fenêtres purement AppKit passent par `ZoomView`.
import AppKit
import SwiftUI

enum Zoom {
    static let levels: [Double] = [0.9, 1.0, 1.15, 1.3, 1.5]
    /// Fenêtre à la taille normale.
    static let base = NSSize(width: 1200, height: 760)

    /// Tailles qui tiennent dans l'écran ; la normale reste toujours proposée.
    static func available(in area: NSSize) -> [Double] {
        levels.filter { $0 <= 1 || (base.width * $0 <= area.width && base.height * $0 <= area.height) }
    }
    /// La taille voulue, ou la plus grande qui tienne sur cet écran.
    static func fitting(_ level: Double, in area: NSSize) -> Double { available(in: area).last { $0 <= level + 0.001 } ?? 1 }
    /// Taille suivante (`step` +1 ou −1), ou la normale (0).
    static func next(from current: Double, step: Int, in allowed: [Double]) -> Double {
        if step == 0 { return 1 }
        return (step > 0 ? allowed.first { $0 > current + 0.001 } : allowed.last { $0 < current - 0.001 }) ?? current
    }
    /// +1, −1 ou 0 d'après la touche, quelle que soit la disposition du clavier (`plain` : sans modificateur, `shifted` : avec ⇧).
    static func step(plain: String, shifted: String) -> Int? {
        if plain == "+" || plain == "=" || shifted == "+" { return 1 }
        if plain == "-" || plain == "−" { return -1 }
        if plain == "0" || shifted == "0" { return 0 }
        return nil
    }
    static func step(of e: NSEvent) -> Int? {
        let modifiers = e.modifierFlags.intersection([.command, .option, .control])
        guard modifiers == .option || modifiers == .command else { return nil }
        return step(plain: e.characters(byApplyingModifiers: []) ?? "", shifted: e.characters(byApplyingModifiers: .shift) ?? "")
    }

    @MainActor static var screenArea: NSSize {
        (AppDelegate.shared?.window?.screen ?? NSScreen.main)?.visibleFrame.size ?? base
    }
}

/// Contenu AppKit montré à l'échelle voulue : il garde ses mesures, AppKit les agrandit d'un bloc, clics compris.
final class ZoomView: NSView {
    private let content: NSView
    var zoom: CGFloat { didSet { fit() } }

    init(_ content: NSView, zoom: CGFloat) {
        self.content = content
        self.zoom = zoom
        super.init(frame: NSRect(origin: .zero, size: NSSize(width: content.frame.width * zoom, height: content.frame.height * zoom)))
        content.translatesAutoresizingMaskIntoConstraints = true
        content.autoresizingMask = []
        addSubview(content)
        fit()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func setFrameSize(_ size: NSSize) { super.setFrameSize(size); fit() }
    private func fit() {
        setBoundsSize(NSSize(width: frame.width / zoom, height: frame.height / zoom))
        content.frame = bounds
        needsDisplay = true
    }
}

/// La fenêtre principale à l'échelle choisie : SwiftUI agrandit lui-même, les clics suivent.
struct ZoomedRoot: View {
    @ObservedObject var m = Model.shared
    var body: some View {
        let zoom = CGFloat(m.shownZoom)
        GeometryReader { g in
            RootView()
                .frame(width: g.size.width / zoom, height: g.size.height / zoom)
                .scaleEffect(zoom, anchor: .topLeading)
        }.ignoresSafeArea(.container, edges: .top)
    }
}
