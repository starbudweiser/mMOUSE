// mMOUSE — schémas des souris (Resources/drawings.json, généré depuis tools/drawings.js) : modèles dessinés un à un,
// gabarits par famille pour les autres, et tracés SVG simples convertis en `Path`. La fiche de la souris (Cards) choisit.
import SwiftUI

struct Drawing: Decodable {
    struct Element: Decodable { let c: String; let d: String; var rot: [Double]? }
    struct Spot: Decodable {
        let id, label, v: String
        let x, y: Double
        let part: [Element]
        var share: String?          // pièce partagée avec un autre repère (les deux sens d'une molette)
        var ridges: String?
        var grid: Bool?             // touche d'un pavé : le numéro s'écrit dessus
        var title: String { label == "spot.grid" ? L.t(label, Int(id.dropFirst()) ?? 0) : L.t(label) }
    }
    let id, name: String
    let model: Bool
    let signals: [String: String]   // signaux connus d'un modèle → repère
    let top, side: [Element]
    var spots: [Spot]
    var title: String { model ? name : L.t(name) }
    func spot(_ id: String?) -> Spot? { spots.first { $0.id == id } }
}

enum Drawings {
    static let width: Double = 323, height: Double = 210
    static let all: [Drawing] = load()
    private struct File: Decodable { let drawings: [Drawing] }
    private static func load() -> [Drawing] {
        guard let url = Bundle.main.url(forResource: "drawings", withExtension: "json"),
              let data = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(File.self, from: data) else { return [] }
        return f.drawings
    }
    static let empty = Drawing(id: "", name: "shape.right", model: false, signals: [:], top: [], side: [], spots: [])
    static func find(_ id: String?) -> Drawing? { all.first { $0.id == id } }
    /// Dessin de la fiche reconnue, sans les commandes que le modèle n'a pas ; droitière complète sinon.
    static func match(_ name: String, vendor: Int = 0, product: Int = 0) -> Drawing {
        guard let card = Cards.find(name: name, vendor: vendor, product: product), var d = find(card.drawing) else { return find("right") ?? empty }
        d.spots.removeAll { card.missing.contains($0.id) }
        return d
    }
    /// Boutons standard : numéro CGEvent → repère.
    static let standard = [1: "rc", 2: "mc", 3: "bwd", 4: "fwd"]
}

/// Tracé SVG réduit à ce qu'emploient les dessins : M L H V C Q Z, absolus ou relatifs, commandes répétées.
enum SVGPath {
    private static let token = try! NSRegularExpression(pattern: "[MmLlHhVvCcQqZz]|-?(?:\\d+\\.?\\d*|\\.\\d+)")
    static func parse(_ d: String) -> Path {
        let s = d as NSString
        let tokens = token.matches(in: d, range: NSRange(location: 0, length: s.length)).map { s.substring(with: $0.range) }
        var path = Path(), i = 0, command = " ", p = CGPoint.zero, start = CGPoint.zero
        while i < tokens.count {
            if let c = tokens[i].first, c.isLetter { command = tokens[i]; i += 1 }
            let kind = command.uppercased(), relative = command != kind
            if kind == "Z" { path.closeSubpath(); p = start; command = " "; continue }
            let count = ["M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "Q": 4][kind] ?? 0
            guard count > 0, i + count <= tokens.count else { break }
            let v = tokens[i ..< i + count].compactMap { Double($0) }
            guard v.count == count else { break }
            i += count
            func at(_ k: Int) -> CGPoint { CGPoint(x: v[k] + (relative ? p.x : 0), y: v[k + 1] + (relative ? p.y : 0)) }
            switch kind {
            case "M": p = at(0); start = p; path.move(to: p); command = relative ? "l" : "L"
            case "L": p = at(0); path.addLine(to: p)
            case "H": p.x = v[0] + (relative ? p.x : 0); path.addLine(to: p)
            case "V": p.y = v[0] + (relative ? p.y : 0); path.addLine(to: p)
            case "C": let a = at(0), b = at(2), e = at(4); path.addCurve(to: e, control1: a, control2: b); p = e
            default: let a = at(0), e = at(2); path.addQuadCurve(to: e, control: a); p = e
            }
        }
        return path
    }
    static func path(_ e: Drawing.Element) -> Path {
        let p = parse(e.d)
        guard let r = e.rot, r.count == 3 else { return p }
        return p.applying(CGAffineTransform(translationX: r[1], y: r[2]).rotated(by: r[0] * .pi / 180).translatedBy(x: -r[1], y: -r[2]))
    }
}
