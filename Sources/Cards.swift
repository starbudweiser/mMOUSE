// mMOUSE — fiches des souris (Resources/mice.txt) : à partir de ce qu'une souris annonce, son dessin et ses commandes.
import Foundation

struct MouseCard {
    let names: [String]
    let vendor: Int                 // 0 : toutes marques
    let products: [Int]
    let drawing: String
    let missing: Set<String>        // commandes du dessin que le modèle n'a pas
    let keys: [String]              // noms ramenés à des mots entiers, pour la reconnaissance
    var title: String { names[0] }
}

enum Cards {
    /// Les quatre marques fichées : un nom de l'une ne désigne jamais la souris d'une autre.
    static let brands: Set<Int> = [0x046D, 0x1532, 0x1038, 0x1B1C]
    static let all: [MouseCard] = parse(Bundle.main.url(forResource: "mice", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")

    static func parse(_ text: String) -> [MouseCard] {
        var vendor = 0, out: [MouseCard] = []
        for line in text.split(whereSeparator: \.isNewline).map({ $0.trimmingCharacters(in: .whitespaces) }) where !line.isEmpty && !line.hasPrefix("#") {
            if line.hasPrefix("@") { vendor = Int(line.dropFirst(), radix: 16) ?? 0; continue }
            let f = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            guard f.count == 4 else { continue }
            let names = f[0].split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
            guard !names.isEmpty else { continue }
            out.append(MouseCard(names: names, vendor: vendor, products: f[1].split(separator: " ").compactMap { Int($0, radix: 16) }, drawing: f[2],
                                 missing: Set(f[3].split(separator: " ").map(String.init)), keys: names.map(words)))
        }
        return out
    }

    /// « Logi M650 L » → « logi m650 l » entre deux espaces : « m65 » ne s'y trouve pas.
    static func words(_ s: String) -> String {
        " " + s.lowercased().split { !($0.isLetter || $0.isNumber || $0 == "+") }.joined(separator: " ") + " "
    }

    /// Identifiant d'abord, puis le nom connu le plus long contenu dans le nom annoncé.
    static func find(name: String, vendor: Int = 0, product: Int = 0, in cards: [MouseCard] = all) -> MouseCard? {
        if product != 0, let card = cards.first(where: { $0.vendor == vendor && $0.products.contains(product) }) { return card }
        let announced = words(name)
        var best: MouseCard?, length = 0
        for card in cards where card.vendor == 0 || card.vendor == vendor || !brands.contains(vendor) {
            for key in card.keys where key.count > length && announced.contains(key) { best = card; length = key.count }
        }
        return best
    }
}
