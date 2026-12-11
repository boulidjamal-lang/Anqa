import Foundation

/// L'icône d'un aliment : un emoji tiré de son nom (`iconeAlimentAuto`), ou celui que la personne a choisi pour ce nom
/// (`profil.iconesAliments`, `iconeAliment`). La liste de mots-clés est celle de l'appli web (IconesAlimentsTable.swift,
/// générée par Tests/generer-icones.js).
public enum IconesAliments {
    public static let parDefaut = "🍽️"

    private struct Regle {
        let re: NSRegularExpression
        let icone: String
        let faible: Bool
    }

    private static let regles: [Regle] = IconesAlimentsTable.regles.compactMap { source, icone, faible in
        // Le texte cherché est normalisé (a-z, 0-9, espaces) : `\b` est le même en JavaScript et ici.
        (try? NSRegularExpression(pattern: source)).map { Regle(re: $0, icone: icone, faible: faible) }
    }

    /// La clé sous laquelle l'icône d'un aliment est retenue (`cleIconeAliment`) : son nom normalisé, espaces simples.
    public static func cle(_ nom: String) -> String {
        Calculs.normaliserRecherche(.texte(nom)).split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
    }

    /// L'icône tirée du nom (`iconeAlimentAuto`) : parmi les mots-clés trouvés, celui qui vient le plus tôt dans le nom
    /// l'emporte ; à égalité, le plus long (« pain au chocolat » plutôt que « pain »), puis l'ordre de la liste. Un mot
    /// « faible » (boulettes, crème…) ne décide que si rien d'autre n'est reconnu.
    /// Les icônes déjà trouvées, par nom : la recherche passe toutes les règles en revue (le coach la demande pour chaque ingrédient).
    private final class Memoire: @unchecked Sendable {
        let verrou = NSLock()
        var trouvees: [String: String] = [:]
    }
    private static let memoire = Memoire()

    public static func auto(_ nom: String) -> String {
        memoire.verrou.lock()
        let connue = memoire.trouvees[nom]
        memoire.verrou.unlock()
        if let connue { return connue }
        let icone = chercher(nom)
        memoire.verrou.lock()
        if memoire.trouvees.count > 20000 { memoire.trouvees.removeAll() }
        memoire.trouvees[nom] = icone
        memoire.verrou.unlock()
        return icone
    }

    private static func chercher(_ nom: String) -> String {
        let n = Calculs.normaliserRecherche(.texte(nom))
        if n.isEmpty { return parDefaut }
        let plage = NSRange(location: 0, length: (n as NSString).length)
        var mieux: (pos: Int, long: Int, rang: Int, icone: String)?
        for (rang, r) in regles.enumerated() {
            guard let m = r.re.matches(in: n, range: plage).first(where: { $0.range.length > 0 }) else { continue }
            let c = (pos: m.range.location + (r.faible ? 10000 : 0), long: m.range.length, rang: rang, icone: r.icone)
            if let b = mieux {
                if c.pos < b.pos || (c.pos == b.pos && (c.long > b.long || (c.long == b.long && c.rang < b.rang))) { mieux = c }
            } else {
                mieux = c
            }
        }
        return mieux?.icone ?? parDefaut
    }

    /// L'icône à montrer : celle choisie pour ce nom, sinon l'automatique (`iconeAliment`).
    public static func de(_ nom: String, profil: [String: JSONValeur]) -> String {
        if let perso = profil["iconesAliments"]?[cle(nom)], perso.estVraiJS, let t = perso.texte { return t }
        return auto(nom)
    }

    /// Toutes les icônes proposées au choix : celles de la liste, dans l'ordre, puis l'assiette (`ICONES_ALIMENTS_CHOIX`).
    public static let choix: [String] = {
        var vus = Set<String>(), liste: [String] = []
        for (_, i, _) in IconesAlimentsTable.regles + [("", parDefaut, false)] where vus.insert(i).inserted { liste.append(i) }
        return liste
    }()
}

extension Depot {
    /// Retient l'icône d'un aliment pour ce nom, partout dans l'appli (`choisirIconeAliment`) ; l'icône automatique efface le choix.
    public func choisirIconeAliment(_ nom: String, _ icone: String) {
        let cle = IconesAliments.cle(nom)
        guard !cle.isEmpty else { return }
        let auto = IconesAliments.auto(nom)
        modifierProfil { p in
            var l = p["iconesAliments"]?.objet ?? [:]
            if icone == auto { l.removeValue(forKey: cle) } else { l[cle] = .texte(icone) }
            p["iconesAliments"] = l.isEmpty ? nil : .objet(l)
        }
    }
}
