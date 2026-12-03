// mMOUSE — option « Police très lisible » : Atkinson Hyperlegible Next (licence OFL), police du système par défaut.
import AppKit
import CoreText

enum Fonts {
    static let family = "Atkinson Hyperlegible Next"
    nonisolated(unsafe) static var legible = false

    private static let registered: Bool = {
        guard let url = Bundle.main.url(forResource: "AtkinsonHyperlegibleNext", withExtension: "ttf", subdirectory: "fonts") else { return false }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return NSFontManager.shared.availableMembers(ofFontFamily: family)?.isEmpty == false
    }()

    /// La police du système reste en place si l'autre ne peut pas être chargée.
    static func apply(_ on: Bool) { legible = on && registered }

    static func ns(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let system = NSFont.systemFont(ofSize: size, weight: weight)
        guard legible else { return system }
        let traits: [NSFontDescriptor.TraitKey: Any] = [.weight: weight]
        let d = NSFontDescriptor(fontAttributes: [.family: family, .traits: traits])
        return NSFont(descriptor: d, size: size) ?? system
    }
}
