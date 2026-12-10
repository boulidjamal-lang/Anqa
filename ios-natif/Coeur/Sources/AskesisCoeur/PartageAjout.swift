import Foundation

/// Ce que devient un aliment qu'on vient de noter : rejoint-il les aliments partagés (pour que le prochain ne le
/// retape pas), et sous quelle source (`addItemToMeal` : `partager`, `source`). Il n'y rejoint que s'il n'y est pas déjà
/// (`enregistrerAlimentDansBase` le vérifie, une fois par aliment) ; une valeur hors de l'ordinaire attend qu'on la garde.
public struct PartageAjout: Equatable, Sendable {
    public var partager: Bool
    public var source: String

    public init(partager: Bool, source: String) {
        self.partager = partager
        self.source = source
    }

    /// Rien à partager : une portion de recette.
    public static let aucun = PartageAjout(partager: false, source: "manuel")
    /// Un aliment déjà mangé, noté d'un toucher.
    public static let historique = PartageAjout(partager: true, source: "historique")

    /// Un aliment de la recherche (`specProduit`) : ceux de notre base n'ont rien à y ajouter.
    static func produit(_ p: Produit) -> PartageAjout {
        PartageAjout(partager: !["base", "perso", "partage"].contains(p.source), source: p.source == "usda" ? "usda" : "manuel")
    }

    /// Un produit scanné (`ajouterAlimentBarcode`).
    static func scan(_ p: ProduitScanne) -> PartageAjout {
        PartageAjout(partager: !p.dansNotreBase, source: "scan")
    }

    /// Une saisie détaillée (`validerAjoutManuel`) : l'aliment d'où elle part (sa source, son nom) ; changé de nom, ou saisi
    /// de zéro, il est un nouvel aliment.
    static func saisie(_ s: Repas.Saisie) -> PartageAjout {
        let dejaEnBase = ["base", "perso", "partage"].contains(s.origine)
            && Calculs.normaliserRecherche(.texte(Repas.rogner(s.nom))) == Calculs.normaliserRecherche(.texte(s.nomOrigine))
        return PartageAjout(partager: !dejaEnBase, source: s.origine == "usda" ? "usda" : s.origine == "historique" ? "historique" : "manuel")
    }
}

extension Application {
    /// L'aliment noté rejoint les aliments partagés, sans attendre et sans rien dire (`enregistrerAlimentDansBase`).
    func partagerAlimentNote(_ aliment: JSONValeur, _ partage: PartageAjout) {
        guard partage.partager else { return }
        Task { await self.partagerAliment(aliment, source: partage.source) }
    }
}
