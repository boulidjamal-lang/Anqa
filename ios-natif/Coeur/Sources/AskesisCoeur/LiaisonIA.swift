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
///   Un aliment ajouté par son nom et une carte d'Hector suivent la même règle.
/// - Des valeurs impossibles (« poulet rôti » à 480 kcal et 64 g de glucides) ne sont jamais comptées, ni celles de l'IA, ni celles
///   d'un aliment de ta base créé avec elles : c'est l'entrée de CIQUAL (`TableReference.corriger`).
/// - Le poids d'un plat entier que Gemma récite au lieu de le voir (`platsEntiers`) : une portion ordinaire à la place.
/// - Plus de second appel à l'IA pour choisir une entrée de la base : il ne rendait pas les valeurs plus justes, prenait
///   plusieurs secondes et pouvait se tromper d'aliment (une souris d'agneau pour du poulet). Les autres entrées
///   restent proposées, à un toucher.
extension RepasDetecte {
    /// Le score à partir duquel un aliment de CIQUAL est pris pour l'aliment reconnu (réglé sur le banc d'essai).
    public static let seuilReference = TableReference.seuil
    /// Un aliment de ta base au même nom n'est pris que si ses calories restent à moins d'un facteur 2 de l'estimation.
    public static let ecartMaxBase = 2.0
    /// Les plats entiers que Gemma récite au lieu de les voir : une collection de photos d'entraînement montrait toujours le même poulet
    /// de 525 g et le même pain de viande de 701 g. Il redonne ce poids, ou son double, au gramme près, sur la photo de n'importe quelle
    /// assiette (1 402 g pour une tranche de 126 g). À retirer quand un entraînement ne le fera plus.
    static let platsEntiers: [(nom: String, poids: Double, portion: Double)] = [("poulet roti", 525, 200), ("pain de viande", 701, 150)]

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
            let nomIA = aliments[i].nomIA ?? aliments[i].nom, dites = aliments[i].estimeIA ?? ValeursIA(kcal100: 0, p100: 0, c100: 0, f100: 0)
            let juste = reference?.corriger(nomIA, dites)
            aliments[i].estimeImpossible = juste != nil
            let estime = juste?.aliment.kcal ?? dites.kcal100
            let trouvees = enLigne[aliments[i].id] ?? []
            aliments[i].propositions = Self.aProposer(nomIA, kcal: estime, reference: reference, trouvees: trouvees)
            if let e = trouvees.first(where: { $0.dansTaBase && Self.memeNom($0, nomIA, reference) && Self.plausible($0.kcal100, estime) }) {
                aliments[i].appliquer(e)
            } else if let sure = reference?.compter(nomIA, dites) {
                aliments[i].appliquerReference(Self.entree(sure), nomIA: nomIA)
            } else {
                aliments[i].creerDepuisEstimation()
            }
        }
        terminerRecherche()
    }

    /// Un aliment à toi au même nom, et qui n'a pas les valeurs d'un autre (« poulet rôti » à 480 kcal, créé d'après une réponse fausse).
    static func memeNom(_ e: EntreeIA, _ nom: String, _ reference: TableReference?) -> Bool {
        Calculs.normaliserRecherche(.texte(e.nom)) == Calculs.normaliserRecherche(.texte(nom)) && reference?.dUnAutre(e.nom, e.valeurs) != true
    }

    /// Les entrées à proposer sous un aliment, de la plus utile à la moins utile : le tien qui lui ressemble le plus (l'écran n'en
    /// montre que trois : derrière ceux de CIQUAL, il ne s'y voyait jamais), les trois de CIQUAL qui vont le mieux, puis le reste
    /// de la recherche. Jamais une entrée aux valeurs d'un autre aliment.
    static func aProposer(_ nom: String, kcal: Double, reference: TableReference?, trouvees: [EntreeIA]) -> [EntreeIA] {
        let trouvees = trouvees.filter { reference?.dUnAutre($0.nom, $0.valeurs) != true }
        let miens = trouvees.filter { $0.aToi && AnalyseIA.proche(nom, $0.nom) >= 0.5 && plausible($0.kcal100, kcal) }
        func ecart(_ e: EntreeIA) -> Double { kcal > 0 && e.kcal100 > 0 ? abs(log2(e.kcal100 / kcal)) : 0 }
        let mien = miens.enumerated().min { a, b in
            let pa = AnalyseIA.proche(nom, a.element.nom), pb = AnalyseIA.proche(nom, b.element.nom)
            if pa != pb { return pa > pb }
            return ecart(a.element) != ecart(b.element) ? ecart(a.element) < ecart(b.element) : a.offset < b.offset
        }?.element
        var table = reference?.proposer(nom, kcal: kcal) ?? []
        if let sure = reference?.prendre(nom), !table.contains(sure) { table.append(sure) }
        var vus: Set<String> = []
        return Array(((mien.map { [$0] } ?? []) + table.map(entree) + trouvees)
            .filter { vus.insert("\(Calculs.normaliserRecherche(.texte($0.nom))) \($0.kcal100)").inserted }.prefix(8))
    }

    /// Un aliment de CIQUAL parmi les entrées proposées.
    static func entree(_ r: ReferenceTrouvee) -> EntreeIA {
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

extension EntreeIA {
    var valeurs: ValeursIA { ValeursIA(kcal100: kcal100, p100: p100, c100: c100, f100: f100) }
    /// Un aliment à toi : de ta base, ou déjà mangé.
    var aToi: Bool { ["perso", "historique"].contains { source.hasPrefix(AnalyseIA.sourcesLisibles[$0] ?? "—") } }
}

extension AlimentDetecte {
    /// Le poids d'un plat entier récité par l'IA (`platsEntiers`) devient une portion ordinaire, à large marge ; pas celui que la personne
    /// a écrit.
    mutating func remettreEnPortion(description: String) {
        let cle = Calculs.normaliserRecherche(.texte(nom))
        guard calcul.isEmpty, estime > 0, !description.contains(JSONValeur.texteJS(estime)),
              let plat = RepasDetecte.platsEntiers.first(where: { $0.nom == cle && estime.truncatingRemainder(dividingBy: $0.poids) == 0 }) else { return }
        estime = plat.portion
        marge = AnalyseIA.margeMax
        grammes = MathJS.arrondi(estime * (1 + marge / 100))
        calcul = "portion ordinaire"
    }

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
