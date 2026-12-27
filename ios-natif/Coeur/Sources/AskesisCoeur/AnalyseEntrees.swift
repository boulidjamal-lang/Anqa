import Foundation

/// Après la reconnaissance des aliments : leurs vraies valeurs. Pour chacun, les entrées de la base qui lui ressemblent
/// (ta base, les aliments partagés, ce que tu as déjà mangé, USDA, Open Food Facts), puis le choix de l'IA parmi elles —
/// ou la création de l'aliment avec son estimation. Mêmes règles que l'appli web (`candidatsIA`, `choisirValeursIA`).
extension AnalyseIA {
    /// `\b` de JavaScript : la frontière d'un mot fait de lettres ASCII, de chiffres et de « _ » (« é » n'en est pas une).
    static let frontiereJS = "(?:(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])|(?<![A-Za-z0-9_])(?=[A-Za-z0-9_]))"

    /// L'eau, le thé, la tisane, le café : les seuls aliments qui peuvent n'avoir aucune calorie. (En JavaScript, « thé »
    /// n'est pas reconnu seul : le « é » n'est pas une lettre de mot, `\b` n'y trouve pas sa frontière.)
    private static let sansCalories: NSRegularExpression = {
        // swiftlint:disable:next force_try
        try! NSRegularExpression(pattern: frontiereJS + "(eaux?|th[ée]s?|tisanes?|caf[ée]s?)" + frontiereJS, options: [.caseInsensitive])
    }()

    // MARK: Des valeurs qui tiennent debout

    /// Des valeurs pour 100 g qui tiennent debout (`valeursCoherentes`) : pas plus de 100 g de nutriments, et des
    /// calories qui collent aux macros (4 / 4 / 9 kcal par gramme, à 25 % près : fibres, alcool, arrondis). Écarte par
    /// exemple un « poulet » estimé par l'IA à 62 g de protéines pour 232 kcal.
    public static func valeursCoherentes(_ kcal: Double, _ p: Double, _ c: Double, _ f: Double, nom: String) -> Bool {
        guard [kcal, p, c, f].allSatisfy({ $0.isFinite && $0 >= 0 }) else { return false }
        // Tout à zéro : une estimation vide, sauf pour l'eau, le thé, le café.
        if kcal + p + c + f == 0 {
            return sansCalories.firstMatch(in: nom, options: [], range: NSRange(nom.startIndex..., in: nom)) != nil
        }
        if kcal > 900 || p + c + f > 100.5 { return false }
        return abs(4 * p + 4 * c + 9 * f - kcal) <= MathJS.max(40, 0.25 * kcal)
    }

    static func nutrimentsCoherents(_ n: [String: Double], nom: String) -> Bool {
        valeursCoherentes(n["energy-kcal_100g"] ?? .nan, n["proteins_100g"] ?? .nan, n["carbohydrates_100g"] ?? .nan, n["fat_100g"] ?? .nan, nom: nom)
    }

    // MARK: Les entrées possibles

    /// D'où viennent les valeurs d'un aliment, en clair (`SOURCES_VALEURS_IA`).
    static let sourcesLisibles = ["historique": "Déjà mangé", "base": "Ta base", "perso": "Ta base", "partage": "Aliments partagés", "usda": "USDA", "off": "Open Food Facts"]
    /// Ta base d'abord, puis ce qui est partagé, déjà mangé, USDA, Open Food Facts (`ORDRE_SOURCES_IA`).
    static let ordreSources = ["perso", "base", "partage", "historique", "usda", "off"]

    static func libelleSource(_ p: Produit) -> String {
        (p.source == "partage" && p.estMien == true ? "Ta base" : sourcesLisibles[p.source] ?? "Ta base") + (p.marque.isEmpty ? "" : " · " + p.marque)
    }

    /// À quel point deux noms se ressemblent, de 0 à 1 : leurs mots communs sur tous leurs mots (`procheIA`).
    static func proche(_ nom: String, _ autre: String) -> Double {
        let a = Set(RechercheAliments.cleProche(nom).split(separator: " ").map(String.init))
        let b = Set(RechercheAliments.cleProche(autre).split(separator: " ").map(String.init))
        if a.isEmpty || b.isEmpty { return 0 }
        return Double(a.intersection(b).count) / Double(a.count + b.count - a.intersection(b).count)
    }

    static func arrondi1(_ x: Double) -> Double {
        let r = MathJS.arrondi(x * 10) / 10
        return r.isNaN || r == 0 ? 0 : r
    }

    /// Une entrée proposée (`entreeIA`).
    static func entree(_ p: Produit) -> EntreeIA {
        let n = p.nutriments
        return EntreeIA(nom: p.nom, kcal100: MathJS.arrondi(n["energy-kcal_100g"] ?? .nan), p100: arrondi1(n["proteins_100g"] ?? .nan),
                        c100: arrondi1(n["carbohydrates_100g"] ?? .nan), f100: arrondi1(n["fat_100g"] ?? .nan),
                        source: libelleSource(p), enLigne: p.source != "historique", dansTaBase: p.source != "off")
    }

    /// Les entrées possibles pour un aliment reconnu (`candidatsIA`) : celles de ta base, de tes aliments partagés, de ce
    /// que tu as déjà mangé et d'USDA (puis d'Open Food Facts s'il y en a trop peu), aux valeurs plausibles. Les 8
    /// meilleures : ta base d'abord, puis les noms les plus proches.
    public static func candidats(nom: String, deja: [Produit], suite: [Produit], off: () async -> [Produit]) async -> [EntreeIA] {
        var liste = (deja + suite).filter { !$0.nom.isEmpty && nutrimentsCoherents($0.nutriments, nom: $0.nom) && proche(nom, $0.nom) > 0 }
        if liste.count < 3 {
            liste += await off().filter { nutrimentsCoherents($0.nutriments, nom: "") && proche(nom, $0.nom + " " + $0.marque) > 0 }
        }
        let classes = liste.enumerated().map { (p: $0.element, i: $0.offset, rang: ordreSources.firstIndex(of: $0.element.source) ?? -1, proche: proche(nom, $0.element.nom)) }
        let triees = classes.sorted { a, b in
            let ga = a.proche >= 0.99, gb = b.proche >= 0.99
            if ga != gb { return ga }
            if a.rang != b.rang { return a.rang < b.rang }
            if a.proche != b.proche { return a.proche > b.proche }
            return a.i < b.i
        }
        var vus: Set<String> = []
        return triees.filter { vus.insert(Calculs.normaliserRecherche(.texte($0.p.nom))).inserted }.prefix(8).map { entree($0.p) }
    }

    /// Ce qu'un aliment déjà mangé propose (`entreeVersProduit`).
    public static func produit(deja e: AlimentConnu) -> Produit {
        Produit(nom: e.nom, source: "historique", nutriments: ["energy-kcal_100g": e.kcal100, "proteins_100g": e.p100, "carbohydrates_100g": e.c100, "fat_100g": e.f100])
    }

    /// Les produits qu'Open Food Facts rend pour un nom (`chercherOpenFoodFactsNom`) : ceux qui ont un nom et des calories.
    /// Une réponse illisible ou une liste qui n'en est pas une : aucun.
    static func produitsOFF(_ reponse: JSONValeur) -> [Produit] {
        var liste: [JSONValeur] = []
        if let brut = reponse["products"], brut.estVraiJS {
            guard let l = brut.liste else { return [] }
            liste = l
        }
        // Un produit « null » fait échouer toute la lecture (JavaScript lit `null.product_name_fr`).
        if liste.contains(where: \.estNul) { return [] }
        func texte(_ v: JSONValeur?) -> String? { v.flatMap { $0.estVraiJS ? $0.chaineJS : nil } }
        return liste.compactMap { p in
            let nom = Repas.rogner(texte(p["product_name_fr"]) ?? texte(p["product_name"]) ?? "")
            let marque = Repas.rogner((texte(p["brands"]) ?? "").components(separatedBy: ",").first ?? "")
            let n = p["nutriments"].flatMap { $0.estVraiJS ? $0 : nil } ?? .objet([:])
            guard !nom.isEmpty, (n["energy-kcal_100g"]?.nombreJS ?? .nan) > 0 else { return nil }
            var valeurs: [String: Double] = [:]
            for c in ["energy-kcal_100g", "proteins_100g", "carbohydrates_100g", "fat_100g"] { if let v = n[c] { valeurs[c] = v.nombreJS } }
            var produit = Produit(nom: nom, source: "off", nutriments: valeurs)
            produit.marque = marque
            return produit
        }
    }

    /// L'adresse où Open Food Facts cherche un produit par son nom (`chercherOpenFoodFactsNom`).
    static func adresseOFF(nom: String) -> String {
        "https://world.openfoodfacts.org/cgi/search.pl?search_simple=1&json=1&page_size=8&fields=product_name,product_name_fr,brands,nutriments&search_terms=" + Adresse.coderComposant(nom)
    }

    /// Open Food Facts, cherché par le nom : six secondes au plus ; sans réponse, une réponse en erreur ou illisible : rien.
    static func chercherOFF(_ nom: String, transport: any Transport) async -> [Produit] {
        guard let url = URL(string: adresseOFF(nom: nom)) else { return [] }
        do {
            let r = try await transport.envoyer(Demande(methode: "GET", url: url, delai: RechercheEnLigne.delaiUSDA))
            guard (200..<300).contains(r.statut) else { return [] }
            return produitsOFF(try JSONValeur(donnees: r.corps))
        } catch {
            return []
        }
    }

    // MARK: Le choix de l'IA

    /// Le choix parmi les entrées : un nom identique dans ta base est pris tout de suite ; sinon l'IA choisit, d'après ce
    /// qu'elle a vu et ce que tu as écrit (cuit ou cru, morceau, marque), le numéro d'une entrée, ou aucune. Elle ne peut
    /// pas inventer de valeurs. Aucune : l'aliment est créé avec son estimation, si elle tient debout (`consigneChoixIA`).
    public static func consigneChoix(_ aliments: [AlimentDetecte], description: String) -> String {
        let lignes = aliments.enumerated().map { i, it in
            "Aliment \(i + 1) : \(it.nom) (\(JSONValeur.texteJS(MathJS.arrondi(it.grammes))) g)\n"
                + it.propositions.enumerated().map { k, e in
                    "  \(k + 1)) \(String(decoding: Array(e.nom.utf16.prefix(70)), as: UTF16.self)) · \(JSONValeur.texteJS(e.kcal100)) kcal, \(JSONValeur.texteJS(e.p100)) g prot., \(JSONValeur.texteJS(e.c100)) g gluc., \(JSONValeur.texteJS(e.f100)) g lip. pour 100 g"
                }.joined(separator: "\n")
        }
        return "Pour chaque aliment reconnu dans un repas, choisis l'entrée de la base qui est EXACTEMENT le même aliment : "
            + "dans le même état (cuit ou cru, comme il a été mangé), le même morceau, la même marque si elle est connue. Règles : "
            + "un seul mot en commun ne suffit pas (« Powerade bleu » n'est pas « Cordon bleu », « pain » n'est pas « pain au chocolat ») ; "
            + "une préparation ou un plat (salade de lentilles, soupe, mouliné, plat cuisiné) ne convient pas à un ingrédient simple (« salade » est de la salade verte) ; "
            + "une boisson ne correspond qu'à une boisson ; une entrée crue ne convient pas à un aliment cuit (et inversement) si une meilleure existe. "
            + "En cas de doute, réponds 0 : l'aliment sera créé avec son estimation, ce qui vaut mieux qu'une mauvaise entrée."
            + (description.isEmpty ? "" : " L'utilisateur a décrit son repas ainsi : « \(description) ».") + "\n\n" + lignes.joined(separator: "\n\n")
    }

    /// Ce qu'on ajoute à la consigne du choix pour que l'IA réponde au format attendu (`demanderChoixIA`).
    public static let formatChoix = "\n\nRéponds UNIQUEMENT avec un objet JSON de la forme {\"choix\": [{\"aliment\": 1, \"entree\": 2}]} (entree 0 si aucune ne convient)."
}

extension AlimentDetecte {
    /// L'entrée choisie dans la base donne son nom et ses valeurs à l'aliment (`appliquerEntreeIA`).
    public mutating func appliquer(_ e: EntreeIA) {
        nom = e.nom
        kcal100 = e.kcal100
        p100 = e.p100
        c100 = e.c100
        f100 = e.f100
        source = e.source
        enLigne = e.enLigne
        dejaEnBase = e.dansTaBase
        nouveau = !e.dansTaBase
        choisi = e.nom
    }

    /// Aucune entrée ne convient : l'aliment est créé avec l'estimation de l'IA, si elle tient debout (`creerAlimentIA`).
    public mutating func creerDepuisEstimation() {
        guard let v = estimeIA else { return }
        let n = (nomIA?.isEmpty == false ? nomIA : nil) ?? nom
        nom = n
        kcal100 = v.kcal100
        p100 = v.p100
        c100 = v.c100
        f100 = v.f100
        source = nil
        enLigne = false
        dejaEnBase = false
        choisi = nil
        nouveau = AnalyseIA.valeursCoherentes(v.kcal100, v.p100, v.c100, v.f100, nom: n)
    }
}

extension RepasDetecte {
    /// Avant la recherche : le nom et les valeurs de l'IA sont gardés, pour y revenir.
    public mutating func preparerRecherche() {
        for i in aliments.indices {
            aliments[i].nomIA = aliments[i].nom
            aliments[i].estimeIA = ValeursIA(kcal100: aliments[i].kcal100, p100: aliments[i].p100, c100: aliments[i].c100, f100: aliments[i].f100)
        }
    }

    /// Un aliment trouvé sous le même nom dans ta base est pris tout de suite ; s'il y a des entrées, l'IA devra choisir ;
    /// sinon il est créé. Rend les aliments pour lesquels l'IA doit choisir.
    @discardableResult
    public mutating func trierEntrees() -> [Int] {
        var aChoisir: [Int] = []
        for i in aliments.indices {
            let it = aliments[i], cle = Calculs.normaliserRecherche(.texte(it.nom))
            if let e = it.propositions.first(where: { $0.dansTaBase && Calculs.normaliserRecherche(.texte($0.nom)) == cle }) {
                aliments[i].appliquer(e)
            } else if !it.propositions.isEmpty {
                aChoisir.append(it.id)
            } else {
                aliments[i].creerDepuisEstimation()
            }
        }
        return aChoisir
    }

    func aliments(_ ids: [Int]) -> [AlimentDetecte] { ids.compactMap { id in aliments.first { $0.id == id } } }

    /// Ce que l'IA a répondu : pour chaque aliment, le numéro de l'entrée (0 : aucune). Une réponse manquante ou
    /// illisible : l'aliment est créé.
    public mutating func appliquerChoix(_ ids: [Int], reponse: JSONValeur?) {
        let choix = reponse?["choix"]?.liste ?? []
        for (j, id) in ids.enumerated() {
            guard let i = aliments.firstIndex(where: { $0.id == id }) else { continue }
            let c = choix.first { ($0["aliment"]?.nombreJS ?? .nan) == Double(j + 1) }
            let k = c.map { MathJS.arrondi($0["entree"]?.nombreJS ?? .nan) } ?? 0
            if k >= 1 && k <= Double(aliments[i].propositions.count) {
                aliments[i].appliquer(aliments[i].propositions[Int(k) - 1])
            } else {
                aliments[i].creerDepuisEstimation()
            }
        }
    }

    public mutating func terminerRecherche() {
        for i in aliments.indices { aliments[i].cherche = true }
    }

    /// Les valeurs de chaque aliment, cherchées dans la base puis choisies (`choisirValeursIA`).
    /// - Parameters:
    ///   - candidats: les entrées possibles pour un nom, cherchées en même temps pour tous les aliments.
    ///   - demander: la réponse de l'IA à la consigne du choix ; `nil` si elle n'a pas répondu.
    ///   - apresChaque: appelé quand la recherche est faite, puis quand le choix l'est.
    public mutating func choisirValeurs(description: String,
                                        candidats: @escaping @MainActor @Sendable (String) async -> [EntreeIA],
                                        demander: @MainActor @Sendable (String) async -> JSONValeur?,
                                        apresChaque: (() -> Void)? = nil) async {
        preparerRecherche()
        let demandes = aliments.map { ($0.id, $0.nom) }
        var trouvees: [Int: [EntreeIA]] = [:]
        await withTaskGroup(of: (Int, [EntreeIA]).self) { groupe in
            for (id, nom) in demandes { groupe.addTask { @MainActor in (id, await candidats(nom)) } }
            for await (id, l) in groupe { trouvees[id] = l }
        }
        for i in aliments.indices { aliments[i].propositions = trouvees[aliments[i].id] ?? [] }
        let aChoisir = trierEntrees()
        if !aChoisir.isEmpty {
            apresChaque?()
            let reponse = await demander(AnalyseIA.consigneChoix(aliments(aChoisir), description: description))
            appliquerChoix(aChoisir, reponse: reponse)
        }
        terminerRecherche()
        apresChaque?()
    }

    /// Une autre entrée proposée, choisie d'un toucher ; ou retour à la création (`choisirPropositionIA`).
    public mutating func proposer(_ i: Int, _ k: Int) {
        guard aliments.indices.contains(i) else { return }
        if k < 0 { aliments[i].creerDepuisEstimation() } else if aliments[i].propositions.indices.contains(k) { aliments[i].appliquer(aliments[i].propositions[k]) }
    }

    /// Un oubli s'ajoute par son nom (`ajouterAlimentIA`) : l'aliment arrive tout de suite, à 100 g, le temps de chercher
    /// ses valeurs. Rend son numéro ; `nil` : rien n'a été tapé.
    public mutating func ajouterAttente(nom saisi: String) -> Int? {
        let nom = Repas.rogner(saisi)
        if nom.isEmpty { return nil }
        var a = AlimentDetecte(nom: nom, grammes: 100, estime: 0, marge: 0, calcul: "", nbEstimations: 0, fourchette: nil, kcal100: 0, p100: 0, c100: 0, f100: 0)
        a.id = prochainId
        prochainId += 1
        aliments.append(a)
        return a.id
    }

    /// Ajoute d'un toucher ce que l'IA ne voit pas, avec ses valeurs de la table CIQUAL : rien à chercher, rien à créer dans la base.
    public mutating func ajouter(_ o: OubliRepas) {
        guard let r = o.reference else { return }
        var a = AlimentDetecte(nom: o.nom, grammes: o.grammes, estime: o.grammes, marge: 0, calcul: "", nbEstimations: 0, fourchette: nil,
                               kcal100: MathJS.arrondi(r.kcal), p100: AnalyseIA.arrondi1(r.p), c100: AnalyseIA.arrondi1(r.c), f100: AnalyseIA.arrondi1(r.f))
        a.id = prochainId
        prochainId += 1
        a.source = Self.sourceReference
        a.cherche = true
        aliments.append(a)
    }

    /// Ce qui manque le plus souvent, moins ce qui est déjà dans la liste.
    public var oublis: [OubliRepas] {
        let mots = Set(aliments.flatMap { MotsAliment.mots($0.nom) + MotsAliment.mots($0.nomIA ?? "") })
        return OubliRepas.tous.filter { $0.reference != nil && mots.isDisjoint(with: $0.mots) }
    }

    /// Les entrées trouvées pour l'aliment ajouté : la première (ou celle au même nom dans ta base) lui donne ses valeurs ;
    /// aucune, et il est retiré. Rend le message à montrer quand rien n'a été trouvé.
    /// - Parameter reference: la table CIQUAL (l'app native) : sans aliment de ta base au même nom, l'entrée qui est sûrement cet aliment
    ///   lui donne ses valeurs, avant une entrée seulement proche (« fromage » n'est pas ton « fromage blanc 0 % »), et même sans
    ///   réseau. `nil` : les règles de l'appli web.
    public mutating func finirAjout(_ id: Int, propositions trouvees: [EntreeIA], reference: TableReference? = nil) -> String {
        guard let i = aliments.firstIndex(where: { $0.id == id }) else { return "" }
        let nom = aliments[i].nom, cle = Calculs.normaliserRecherche(.texte(nom))
        let propositions = reference == nil ? trouvees : Self.aProposer(nom, kcal: 0, reference: reference, trouvees: trouvees)
        if propositions.isEmpty {
            aliments.remove(at: i)
            return "Rien trouvé pour « \(nom) ». Essaie un autre nom."
        }
        aliments[i].propositions = propositions
        if let e = trouvees.first(where: { $0.dansTaBase && Calculs.normaliserRecherche(.texte($0.nom)) == cle }) {
            aliments[i].appliquer(e)
        } else if let sure = reference?.prendre(nom) {
            aliments[i].appliquerReference(Self.entree(sure), nomIA: nom)
            aliments[i].nouveau = false                             // il est dans la table : rien à créer dans ta base
        } else {
            aliments[i].appliquer(trouvees.first ?? propositions[0])
        }
        aliments[i].cherche = true
        return ""
    }

    /// Les aliments que la base ne connaissait pas, à y créer quand le repas est validé (`enregistrerAlimentDansBase`,
    /// source « ia »). Pour un repas noté : l'aliment tel qu'il est noté ; pour une recette : ses valeurs pour 100 g.
    public func alimentsACreer(recette: Bool) -> [JSONValeur] {
        if recette {
            return aliments.filter(\.nouveau).map { a in
                .objet(["name": .texte(a.nom), "grams": 100, "kcal": .nombre(a.kcal100), "p": .nombre(a.p100), "c": .nombre(a.c100), "f": .nombre(a.f100)])
            }
        }
        return zip(aliments, alimentsNotes).filter { $0.0.nouveau }.map { $0.1 }
    }
}

/// Ce qu'une photo ne montre pas : le gras de cuisson, la sauce, ce qui est à côté de l'assiette. Sur 295 repas aux valeurs connues,
/// l'IA cite un aliment sur trois et compte six calories sur dix : le reste s'ajoute d'un toucher.
public struct OubliRepas: Identifiable, Equatable, Sendable {
    public var id: String { nom }
    public let nom: String
    /// Une quantité ordinaire : une cuillère à soupe d'huile, une noix de beurre, un morceau de pain.
    public let grammes: Double
    let code: Int
    /// Les mots qui disent qu'il est déjà dans la liste.
    let mots: Set<String>

    var reference: AlimentReference? { TableReference.ciqual?.aliment(code) }
    public var kcal: Double { MathJS.arrondi((reference?.kcal ?? 0) * grammes / 100) }

    static let tous: [OubliRepas] = [
        ("Huile d'olive", 10, 17270, "huile"), ("Beurre", 10, 16400, "beurre"), ("Sauce", 30, 11184, "sauce mayonnaise ketchup pesto"),
        ("Vinaigrette", 15, 11110, "vinaigrette"), ("Pain", 50, 7001, "pain baguette tartine toast sandwich burger"),
        ("Fromage", 30, 12999, "fromage emmental comte mozzarella parmesan camembert chevre feta raclette")
    ].map { nom, g, code, mots in OubliRepas(nom: nom, grammes: g, code: code, mots: Set(MotsAliment.mots(mots))) }
}

extension RechercheEnLigne {
    /// Les entrées possibles pour un aliment reconnu : ce que la recherche trouve (ta base, aliments partagés, déjà mangé,
    /// USDA) et, s'il y en a trop peu, Open Food Facts (`candidatsIA`).
    public func candidats(_ nom: String) async -> [EntreeIA] {
        let r = await chercher(nom)
        let transport = self.transport
        return await AnalyseIA.candidats(nom: nom, deja: r.deja.map(AnalyseIA.produit(deja:)), suite: r.suite) { await AnalyseIA.chercherOFF(nom, transport: transport) }
    }
}
