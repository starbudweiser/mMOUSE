// mMOUSE — taille de l'interface : le système est celui de Socle (`InterfaceZoom.swift`) ; ici, ce qui est propre à l'appli.
import AppKit
import SwiftUI

enum Zoom {
    /// Fenêtre à la taille normale.
    static let base = NSSize(width: 1200, height: 760)

    @MainActor static var screenArea: NSSize {
        (AppDelegate.shared?.window?.screen ?? NSScreen.main)?.visibleFrame.size ?? base
    }
}

struct ZoomedRoot: View {
    @ObservedObject var m = Model.shared
    var body: some View { ZoomedContent(zoom: CGFloat(m.shownZoom)) { RootView() } }
}
