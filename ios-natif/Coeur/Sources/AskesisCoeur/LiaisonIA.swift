import Foundation

/// La liaison entre la réponse de l'IA (Gemma ou Apple Intelligence) et ce que l'app compte, refaite d'après un banc
/// d'essai : les réponses du Gemma de l'app à 295 repas photographiés aux valeurs connues (`ia-entrainement/liaison/`).
///
/// - Le poids compté est celui que l'IA estime. Le compter « au haut de la marge d'erreur » ne baissait pas l'erreur
///   (+3 kcal en moyenne, écart non significatif) et la rendait bien plus forte en proportion (93 % au lieu de 74 %).
/// - Les valeurs pour 100 g : un aliment de ta base au nom identique, aux valeurs plausibles ; sinon la table CIQUAL de
///   l'Anses quand l'aliment y est trouvé avec certitude ; sinon celles de l'IA. Pour le Gemma entraîné, ses valeurs
///   sont aussi justes que celles de CIQUAL (−3 kcal en moyenne avec CIQUAL, non significatif) ; CIQUAL reste le
///   garde-fou d'une IA qui n'a pas appris les valeurs (Apple Intelligence).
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
            let refs = (reference?.chercher(nomIA, nombre: 3) ?? [])
            let entreesRef = refs.map { r in
                EntreeIA(nom: r.aliment.nom, kcal100: MathJS.arrondi(r.aliment.kcal), p100: AnalyseIA.arrondi1(r.aliment.p),
                         c100: AnalyseIA.arrondi1(r.aliment.c), f100: AnalyseIA.arrondi1(r.aliment.f),
                         source: Self.sourceReference, enLigne: false, dansTaBase: false)
            }
            let trouvees = enLigne[aliments[i].id] ?? []
            aliments[i].propositions = Array((entreesRef + trouvees).prefix(8))
            let cle = Calculs.normaliserRecherche(.texte(nomIA))
            let estime = aliments[i].estimeIA?.kcal100 ?? 0
            if let e = trouvees.first(where: { $0.dansTaBase && Calculs.normaliserRecherche(.texte($0.nom)) == cle && Self.plausible($0.kcal100, estime) }) {
                aliments[i].appliquer(e)
            } else if let r = refs.first, r.score >= Self.seuilReference, let e = entreesRef.first,
                      !(r.cru && !TableReference.cuissonPrecisee(nomIA) && !Self.plausible(e.kcal100, estime)) {
                // Sans cuisson dans le nom, une entrée crue aux calories trop loin de l'estimation n'est pas prise :
                // « quinoa » vu dans une assiette est cuit (149 kcal), pas cru (358).
                aliments[i].appliquerReference(e, nomIA: nomIA)
            } else {
                aliments[i].creerDepuisEstimation()
            }
        }
        terminerRecherche()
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
