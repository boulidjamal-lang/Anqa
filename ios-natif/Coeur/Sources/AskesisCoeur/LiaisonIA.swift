import Foundation

/// La liaison entre la réponse de l'IA (Gemma ou Apple Intelligence) et ce que l'app compte, refaite d'après un banc
/// d'essai : les réponses du Gemma de l'app à 295 repas photographiés aux valeurs connues (`ia-entrainement/liaison/`).
///
/// - Le poids compté est celui que l'IA estime. Le compter « au haut de la marge d'erreur » ne baissait pas l'erreur
///   (+2 kcal en moyenne, écart non significatif) et la rendait bien plus forte en proportion (85 % au lieu de 70 %).
/// - Les valeurs pour 100 g : un aliment de ta base au nom identique, aux valeurs plausibles ; sinon la table CIQUAL de
///   l'Anses quand c'est sûrement le même aliment (`ReferenceTrouvee.meme`) ; sinon celles de l'IA. Pour le Gemma entraîné,
///   ses valeurs sont aussi justes que celles de CIQUAL (écart non significatif) ; CIQUAL reste le garde-fou d'une IA qui
///   n'a pas appris les valeurs (Apple Intelligence). Une entrée seulement proche faisait l'inverse : « pain de viande »
///   compté comme du pain, « patate douce » comme des pommes de terre, « thé » comme des feuilles de thé.
///   Sans cuisson dans le nom, une entrée crue aux calories à plus d'un facteur 2 de l'estimation n'est pas prise.
/// - Plus de second appel à l'IA pour choisir une entrée de la base : il ne rendait pas les valeurs plus justes, prenait
///   plusieurs secondes et pouvait se tromper d'aliment (une souris d'agneau pour du poulet). Les autres entrées
///   restent proposées, à un toucher.
extension RepasDetecte {
    /// Le score à partir duquel un aliment de CIQUAL est pris pour l'aliment reconnu (réglé sur le banc d'essai).
    public static let seuilReference = 0.7
    /// Un aliment de ta base au même nom n'est pris que si ses calories restent à moins d'un facteur 2 de l'estimation.
    public static let ecartMaxBase = 2.0

    /// Les valeurs de chaque aliment : ta base au même nom, CIQUAL, ou l'IA ; et les autres entrées proposées.
    /// - Parameters:
    ///   - reference: la table CIQUAL (absente : seulement ta base et l'IA).
    ///   - enLigne: pour chaque aliment (par son numéro), ce que la recherche a trouvé (ta base, aliments partagés, déjà
    ///     mangé, USDA, Open Food Facts).
    public mutating func lier(reference: TableReference?, enLigne: [Int: [EntreeIA]]) {
        poidsEstimes = true
        preparerRecherche()
        for i in aliments.indices {
            if !aliments[i].ramene { aliments[i].grammes = aliments[i].estime }
            let nomIA = aliments[i].nomIA ?? aliments[i].nom
            // Les trois entrées les plus proches sont proposées ; seule celle qui est sûrement le même aliment est prise d'office.
            let proches = reference?.chercher(nomIA, nombre: 5) ?? []
            let sure = proches.first { $0.score >= Self.seuilReference && $0.meme }
            var entreesRef = proches.prefix(3).map(Self.entree)
            if let sure, !proches.prefix(3).contains(sure) { entreesRef.append(Self.entree(sure)) }
            let trouvees = enLigne[aliments[i].id] ?? []
            aliments[i].propositions = Array((entreesRef + trouvees).prefix(8))
            let cle = Calculs.normaliserRecherche(.texte(nomIA))
            let estime = aliments[i].estimeIA?.kcal100 ?? 0
            if let e = trouvees.first(where: { $0.dansTaBase && Calculs.normaliserRecherche(.texte($0.nom)) == cle && Self.plausible($0.kcal100, estime) }) {
                aliments[i].appliquer(e)
            } else if let sure, !(sure.cru && !TableReference.cuissonPrecisee(nomIA) && !Self.plausible(sure.aliment.kcal, estime)) {
                // Sans cuisson dans le nom, une entrée crue aux calories trop loin de l'estimation n'est pas prise :
                // des carottes à 100 kcal sont glacées, pas crues (40).
                aliments[i].appliquerReference(Self.entree(sure), nomIA: nomIA)
            } else {
                aliments[i].creerDepuisEstimation()
            }
        }
        terminerRecherche()
    }

    /// Un aliment de CIQUAL parmi les entrées proposées.
    private static func entree(_ r: ReferenceTrouvee) -> EntreeIA {
        EntreeIA(nom: r.aliment.nom, kcal100: MathJS.arrondi(r.aliment.kcal), p100: AnalyseIA.arrondi1(r.aliment.p),
                 c100: AnalyseIA.arrondi1(r.aliment.c), f100: AnalyseIA.arrondi1(r.aliment.f),
                 source: sourceReference, enLigne: false, dansTaBase: false)
    }

    /// D'où viennent les valeurs prises dans CIQUAL, en clair.
    public static let sourceReference = "CIQUAL (Anses)"

    /// Des calories à moins d'un facteur 2 l'une de l'autre (ou une estimation absente).
    static func plausible(_ kcal: Double, _ estime: Double) -> Bool {
        guard estime > 0, kcal > 0 else { return true }
        return kcal / estime <= ecartMaxBase && estime / kcal <= ecartMaxBase
    }
}

extension AlimentDetecte {
    /// Les valeurs d'un aliment de CIQUAL ; le nom reste celui de l'IA (« cuisse de poulet grillée » plutôt que
    /// « Poulet, cuisse, viande et peau, rôtie/cuite au four »). Il sera créé dans ta base, avec ces valeurs.
    mutating func appliquerReference(_ e: EntreeIA, nomIA: String) {
        nom = nomIA
        kcal100 = e.kcal100
        p100 = e.p100
        c100 = e.c100
        f100 = e.f100
        source = e.source
        enLigne = false
        dejaEnBase = false
        nouveau = true
        choisi = e.nom
    }
}
