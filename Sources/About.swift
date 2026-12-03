// mMOUSE — fenêtre « À propos » : modèle Socle (swift/AboutWindow.swift).
// Contenu dans l'ordre : icône 84px, nom, version, description, auteurs, licence, avertissement, origine, collection, soutien.
import AppKit
import SwiftUI

private final class FillView: NSView {
    let fill: NSColor
    init(_ fill: NSColor) { self.fill = fill; super.init(frame: .zero); wantsLayer = true }
    required init?(coder: NSCoder) { fatalError() }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() { effectiveAppearance.performAsCurrentDrawingAppearance { layer?.backgroundColor = fill.cgColor } }
    override func viewDidChangeEffectiveAppearance() { needsDisplay = true }
}

@MainActor
enum About {
    private static var window: NSWindow?
    private static var language = ""
    private static let sideMargin: CGFloat = 28
    private static let textWidth: CGFloat = 300
    private final class SupportOpener: NSObject { @objc func go() { NSWorkspace.shared.open(URL(string: "https://github.com/sponsors/starbudweiser")!) } }
    private static let opener = SupportOpener()

    /// La prochaine ouverture refait la fenêtre (taille d'interface changée).
    static func reset() { window?.close(); window = nil }

    static func show() {
        if window == nil || language != L.code { window?.close(); window = makeWindow(); language = L.code }
        guard let w = window else { return }
        if let host = NSApp.windows.first(where: { $0 !== w && $0.isVisible && $0.canBecomeMain }) {
            w.setFrameOrigin(NSPoint(x: host.frame.midX - w.frame.width / 2, y: host.frame.midY - w.frame.height / 2))
        } else { w.socleCenter() }
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }

    private static func label(_ text: String, size: CGFloat = 12, bold: Bool = false, secondary: Bool = false) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        let paragraph = NSMutableParagraphStyle(); paragraph.alignment = .center
        let color = secondary ? NSColor(Socle.C.textMuted) : (bold ? NSColor(Socle.C.textStrong) : NSColor(Socle.C.text))
        let attr = NSMutableAttributedString(string: text, attributes: [.font: Fonts.ns(size, bold ? .bold : .regular), .paragraphStyle: paragraph, .foregroundColor: color])
        var search = text.startIndex..<text.endIndex
        while let r = text.range(of: Brand.name, range: search) {   // lettre minuscule colorée
            attr.addAttribute(.foregroundColor, value: NSColor(Brand.pink), range: NSRange(r.lowerBound ..< text.index(after: r.lowerBound), in: text))
            search = r.upperBound..<text.endIndex
        }
        field.attributedStringValue = attr
        field.alignment = .center; field.preferredMaxLayoutWidth = textWidth; field.isSelectable = false
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(lessThanOrEqualToConstant: textWidth).isActive = true
        return field
    }

    static func makeWindow() -> NSWindow {
        let info = Bundle.main.infoDictionary ?? [:]
        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown; icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 84).isActive = true; icon.heightAnchor.constraint(equalToConstant: 84).isActive = true
        let link = NSButton(title: "", target: opener, action: #selector(SupportOpener.go))
        link.isBordered = false
        link.attributedTitle = NSAttributedString(string: "♥ " + L.t("about.support"), attributes: [
            .font: Fonts.ns(12, .medium), .foregroundColor: NSColor(Socle.C.text), .underlineStyle: NSUnderlineStyle.single.rawValue])
        let views: [NSView] = [icon, label(Brand.name, size: 17, bold: true),
                               label(L.t("about.version", info["CFBundleShortVersionString"] as? String ?? "?", info["CFBundleVersion"] as? String ?? "?"), secondary: true),
                               label(L.t("about.tagline")), label("Starbudweiser & Claude Code (Anthropic)", bold: true), label(L.t("about.license")),
                               label(L.t("about.disclaimer"), secondary: true), label(L.t("about.credit"), secondary: true), label(L.t("about.collection"), secondary: true), link]
        let stack = NSStackView(views: views)
        stack.orientation = .vertical; stack.alignment = .centerX; stack.spacing = 12
        stack.setCustomSpacing(6, after: views[1]); stack.setCustomSpacing(18, after: views[2])
        stack.edgeInsets = NSEdgeInsets(top: 28, left: sideMargin, bottom: 28, right: sideMargin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: textWidth + 2 * sideMargin).isActive = true

        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = L.t("menu.about"); window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true; window.titleVisibility = .hidden
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.backgroundColor = NSColor(Socle.C.bg)
        let content = FillView(NSColor(Socle.C.bg))
        let bar = FillView(NSColor(Socle.C.surfaceRaised)); bar.translatesAutoresizingMaskIntoConstraints = false
        let rule = FillView(NSColor(Socle.C.border)); rule.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack); content.addSubview(bar); bar.addSubview(rule)
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: content.topAnchor), bar.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: content.trailingAnchor), bar.heightAnchor.constraint(equalToConstant: 30),
            rule.leadingAnchor.constraint(equalTo: bar.leadingAnchor), rule.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            rule.bottomAnchor.constraint(equalTo: bar.bottomAnchor), rule.heightAnchor.constraint(equalToConstant: 1),
            stack.topAnchor.constraint(equalTo: bar.bottomAnchor), stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor), stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        content.layoutSubtreeIfNeeded(); content.layoutSubtreeIfNeeded()
        let zoom = CGFloat(InterfaceZoom.fitting(Model.shared.config.app.zoom, in: Zoom.screenArea, base: Zoom.base)), size = content.fittingSize
        content.frame = NSRect(origin: .zero, size: size)
        window.contentView = ZoomView(content, zoom: zoom)
        window.setContentSize(NSSize(width: size.width * zoom, height: size.height * zoom))
        return window
    }
}
