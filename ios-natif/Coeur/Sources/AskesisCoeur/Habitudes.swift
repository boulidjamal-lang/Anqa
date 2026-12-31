import Foundation

/// Un aliment déjà mangé, tel que la feuille d'ajout le propose (`construireHistorique`) : ramené à 100 g, avec sa
/// dernière portion — en tout et à chaque repas — pour le renoter d'un toucher.
public struct AlimentConnu: Equatable, Sendable {
    /// « code:3017620422003 » pour un produit à code-barres, sinon son nom en minuscules. C'est sous cette clé qu'on
    /// l'épingle (favori) ou qu'on le retire de la liste.
    public var cle: String
    /// Son nom actuel : celui de la dernière fois, ou celui que la base lui donne aujourd'hui.
    public var nom: String
    public var fois = 0
    /// Combien de fois à chaque repas.
    public var repas: [String: Int] = [:]
    public var dernierJour = ""
    /// Tel qu'il a été noté la dernière fois, puis la dernière fois à chaque repas, et quel jour.
    public var dernier: JSONValeur = .nul
    public var derniers: [String: JSONValeur] = [:]
    public var joursRepas: [String: String] = [:]
    /// La dernière quantité, et les valeurs pour 100 g qu'elle donne.
    public var grammes = 0.0
    public var kcal100 = 0.0, p100 = 0.0, c100 = 0.0, f100 = 0.0
    public var unite: JSONValeur?
    public var code: String?
}

/// Un repas déjà pris, à reprendre tel quel (`repasAReprendre`).
public struct RepasPasse: Equatable, Sendable {
    public var date: String
    /// Ses aliments (ceux qui ont un nom).
    public var aliments: [JSONValeur]
}

/// Ce qu'on a l'habitude de manger, tiré des repas notés — jamais gardé à part : un aliment retiré d'un repas passé
/// disparaît de lui-même des propositions. Mêmes règles que l'appli web (« Déjà mangé », les habituels d'un repas,
/// les repas à reprendre, la portion à une autre quantité).
public struct Habitudes: Sendable {
    /// Tout ce qui a été mangé (`historique()`) : le plus souvent d'abord ; à fréquence égale, le plus récent.
    public let aliments: [AlimentConnu]
    private let favoris: Set<String>
    private let journees: [String: JSONValeur]

    static let auRepas: [String: String] = ["breakfast": "au petit-déjeuner", "lunch": "au déjeuner", "snack": "en collation", "dinner": "au dîner"]

    /// - Parameter nomsParCode: le nom actuel d'un produit, par code-barres (gardé sur l'appareil), dans l'ordre où
    ///   JavaScript énumère les clés de l'objet.
    public init(journees: [String: JSONValeur], profil: [String: JSONValeur], nomsParCode: [(code: String, nom: String)] = []) {
        self.journees = journees
        favoris = Set((profil["alimentsFavoris"]?.liste ?? []).compactMap(\.texte))
        aliments = Habitudes.construire(journees: journees, profil: profil, nomsParCode: nomsParCode)
    }

    public init(coffre: Coffre, nomsParCode: [(code: String, nom: String)] = []) {
        self.init(journees: coffre.journees, profil: coffre.profil, nomsParCode: nomsParCode)
    }

    /// Les repas d'une journée dans l'ordre où on les mange, puis ceux d'un autre nom (anciennes données).
    static func ordreDesRepas(_ repas: [String: JSONValeur]) -> [String] {
        Repas.ordre.filter { repas[$0] != nil } + repas.keys.filter { !Repas.ordre.contains($0) }.sorted(by: MathJS.avant)
    }

    private static func nom(_ aliment: JSONValeur) -> String {
        guard let n = aliment["name"], n.estVraiJS else { return "" }
        return Repas.rogner(n.chaineJS)
    }

    /// `a <= b` de JavaScript entre un jour et la valeur gardée pour un aliment masqué.
    private static func auPlusTard(_ jour: String, _ limite: JSONValeur) -> Bool {
        switch limite {
        case .texte(let t): return !MathJS.avant(t, jour)
        case .liste, .objet: return !MathJS.avant(limite.chaineJS, jour)
        default: return JSONValeur.texte(jour).nombreJS <= limite.nombreJS
        }
    }

    static func construire(journees: [String: JSONValeur], profil: [String: JSONValeur], nomsParCode: [(code: String, nom: String)]) -> [AlimentConnu] {
        let jours = journees.keys.sorted(by: MathJS.avant)   // du plus ancien au plus récent

        // Un même produit noté tantôt avec son code-barres, tantôt à la main sous le même nom : les saisies sans code
        // se rattachent à ce code. Le nom actuel retenu pour un code compte aussi (aliment renommé).
        var nomActuel: [String: String] = [:], codeParNom: [String: String] = [:]
        for (code, nom) in nomsParCode { nomActuel[code] = nom }
        // Dans l'ordre où JavaScript énumère les clés d'un objet : deux codes au même nom, le dernier l'emporte.
        for code in MathJS.ordreDesCles(nomsParCode.map(\.code)) {
            if let nom = nomActuel[code] { codeParNom[Repas.rogner(nom).lowercased()] = code }
        }
        for jour in jours {
            guard let repas = journees[jour]?["meals"]?.objet else { continue }
            for m in ordreDesRepas(repas) {
                for a in repas[m]?.liste ?? [] {
                    let n = nom(a).lowercased()
                    if !n.isEmpty, let code = a["code"], code.estVraiJS, codeParNom[n] == nil { codeParNom[n] = Repas.rogner(code.chaineJS) }
                }
            }
        }

        var parCle: [String: AlimentConnu] = [:], rangs: [String: Int] = [:]
        for jour in jours {
            guard let repas = journees[jour]?["meals"]?.objet else { continue }
            for m in ordreDesRepas(repas) {
                for a in repas[m]?.liste ?? [] {
                    let n = nom(a), g = MathJS.nombre(a["grams"])
                    if n.isEmpty || !(g > 0) { continue }   // sans quantité, impossible de ramener à 100 g
                    // Même code-barres = même produit, quel que soit le nom qu'il portait.
                    let code = MathJS.vrai(a["code"]) ? Repas.rogner(a["code"]!.chaineJS) : (codeParNom[n.lowercased()] ?? "")
                    let cle = code.isEmpty ? n.lowercased() : "code:" + code
                    let f = 100 / g
                    if rangs[cle] == nil { rangs[cle] = rangs.count }
                    var e = parCle[cle] ?? AlimentConnu(cle: cle, nom: n)
                    e.nom = (code.isEmpty ? nil : nomActuel[code].flatMap { $0.isEmpty ? nil : $0 }) ?? n
                    e.fois += 1
                    e.repas[m, default: 0] += 1
                    e.dernierJour = jour
                    e.dernier = a
                    e.derniers[m] = a
                    e.joursRepas[m] = jour
                    e.grammes = MathJS.arrondi(g * 10) / 10
                    e.kcal100 = MathJS.arrondi(MathJS.nombre(a["kcal"], ou: 0) * f)
                    e.p100 = MathJS.arrondi(MathJS.nombre(a["p"], ou: 0) * f * 10) / 10
                    e.c100 = MathJS.arrondi(MathJS.nombre(a["c"], ou: 0) * f * 10) / 10
                    e.f100 = MathJS.arrondi(MathJS.nombre(a["f"], ou: 0) * f * 10) / 10
                    if let u = a["unite"], u.estVraiJS { e.unite = u }
                    if !code.isEmpty { e.code = code }
                    parCle[cle] = e
                }
            }
        }

        // Retirés de « Déjà mangé » : ils reviennent d'eux-mêmes s'ils sont remangés ensuite.
        let masques = profil["dejaMangeMasques"]?.objet ?? [:]
        let gardes = parCle.values.filter { e in
            guard let limite = masques[e.cle], limite.estVraiJS else { return true }
            return !auPlusTard(e.dernierJour, limite)
        }
        // D'abord ce qui revient le plus souvent, puis ce qui a été mangé récemment ; à égalité parfaite, le dernier
        // apparu passe devant (c'est l'ordre que donne le tri de l'appli web).
        return gardes.sorted { a, b in
            if a.fois != b.fois { return a.fois > b.fois }
            if a.dernierJour != b.dernierJour { return MathJS.avant(b.dernierJour, a.dernierJour) }
            return rangs[a.cle]! > rangs[b.cle]!
        }
    }

    public func estFavori(_ cle: String) -> Bool { favoris.contains(cle) }

    /// Un tri qui garde l'ordre de départ entre deux éléments à égalité (`sort` de JavaScript).
    private static func trier(_ liste: [AlimentConnu], _ ecart: (AlimentConnu, AlimentConnu) -> Int) -> [AlimentConnu] {
        liste.enumerated().sorted { x, y in
            let e = ecart(x.element, y.element)
            return e != 0 ? e < 0 : x.offset < y.offset
        }.map(\.element)
    }

    /// Les aliments de ce repas, du plus habituel au moins habituel (`alimentsHabituels`) : les favoris d'abord, puis
    /// le nombre de fois à ce repas, puis le plus récent. Rien encore à ce repas : ceux de toute la journée.
    public func habituels(repas: String, n: Int = 12) -> (titre: String, liste: [AlimentConnu]) {
        func fav(_ e: AlimentConnu) -> Int { estFavori(e.cle) ? 1 : 0 }
        func ici(_ e: AlimentConnu) -> Int { e.repas[repas] ?? 0 }
        let duRepas = Habitudes.trier(aliments.filter { fav($0) == 1 || ici($0) > 0 }) { a, b in
            if fav(a) != fav(b) { return fav(b) - fav(a) }
            if ici(a) != ici(b) { return ici(b) - ici(a) }
            let ja = a.joursRepas[repas] ?? "", jb = b.joursRepas[repas] ?? ""
            return ja == jb ? 0 : MathJS.avant(jb, ja) ? -1 : 1
        }
        if duRepas.contains(where: { ici($0) > 0 }) { return ("Souvent " + (Habitudes.auRepas[repas] ?? "à ce repas"), Array(duRepas.prefix(n))) }
        return ("Tes aliments habituels", Array(aliments.prefix(n)))
    }

    /// « Déjà mangé » pour une recherche : chaque mot doit se retrouver dans le nom, sans accents ni ponctuation
    /// (« creme fraiche » trouve « Crème fraîche »). Favoris, puis habitués de ce repas, puis les plus fréquents.
    public func dejaMange(_ recherche: String, repas: String, n: Int = 25) -> [AlimentConnu] {
        let mots = Calculs.normaliserRecherche(.texte(recherche)).split(separator: " ").map(String.init)
        func fav(_ e: AlimentConnu) -> Int { estFavori(e.cle) ? 1 : 0 }
        func ici(_ e: AlimentConnu) -> Int { e.repas[repas] ?? 0 }
        let trouves = aliments.filter { e in
            let cible = Calculs.normaliserRecherche(.texte(e.nom))
            return mots.allSatisfy { cible.contains($0) }
        }
        return Array(Habitudes.trier(trouves) { a, b in
            if fav(a) != fav(b) { return fav(b) - fav(a) }
            if ici(a) != ici(b) { return ici(b) - ici(a) }
            return b.fois - a.fois
        }.prefix(n))
    }

    /// La portion de la dernière fois À CE REPAS, sinon la dernière tout court (`portionHabituelle`).
    public static func portionHabituelle(_ e: AlimentConnu, repas: String) -> JSONValeur {
        e.derniers[repas] ?? e.dernier
    }

    /// Le même repas les jours précédents (14 jours au plus), sans doublon : deux déjeuners identiques n'en font qu'un.
    public func repasAReprendre(_ repas: String, jour: String, n: Int = 3) -> [RepasPasse] {
        var vus: Set<String> = [], res: [RepasPasse] = []
        for k in 1...14 where res.count < n {
            let d = Jours.decaler(jour, -k)
            let aliments = (journees[d]?["meals"]?[repas]?.liste ?? []).filter { MathJS.vrai($0["name"]) }
            if aliments.isEmpty { continue }
            let signature = aliments.map { Calculs.normaliserRecherche($0["name"]) }.sorted(by: MathJS.avant).joined(separator: "|")
            if !vus.insert(signature).inserted { continue }
            res.append(RepasPasse(date: d, aliments: aliments))
        }
        return res
    }

    /// Un aliment noté, à une autre quantité (`itemALaQuantite`) : tout suit — valeurs, détails, ingrédients d'une
    /// recette, eau d'une boisson, poids cuit.
    public static func aLaQuantite(_ ref: JSONValeur, _ q: Double) -> JSONValeur {
        guard var a = ref.objet else { return ref }
        let g0 = MathJS.nombre(a["grams"], ou: 0)
        if !(g0 > 0) || !(q > 0) { return ref }
        let f = q / g0
        if let ingredients = a["ingredients"]?.liste, !ingredients.isEmpty {
            let mis = ingredients.map { ing -> JSONValeur in
                guard var o = ing.objet else { return ing }
                o["grammes"] = .nombre(MathJS.arrondi(MathJS.nombre(o["grammes"], ou: 0) * f))
                return .objet(o)
            }
            a["ingredients"] = .liste(mis)
            // `recalculerItemDepuisIngredients` : le poids et les valeurs sont la somme des ingrédients.
            func somme(_ valeur: (JSONValeur) -> Double) -> Double { mis.reduce(0) { $0 + valeur($1) } }
            a["grams"] = .nombre(somme { MathJS.nombre($0["grammes"], ou: 0) })
            for (cle, pour100) in [("kcal", "kcal100"), ("p", "p100"), ("c", "c100"), ("f", "f100")] {
                a[cle] = .nombre(somme { MathJS.nombre($0["grammes"], ou: 0) / 100 * MathJS.nombre($0[pour100], ou: 0) })
            }
        } else {
            for cle in ["kcal", "p", "c", "f"] { a[cle] = .nombre(MathJS.nombre(a[cle], ou: 0) * f) }
            for cle in ["fib", "suc", "sel", "ags"] {
                if let v = a[cle], !v.estNul { a[cle] = .nombre(MathJS.arrondi(v.nombreJS * f * 100) / 100) }
            }
            a["grams"] = .nombre(MathJS.arrondi(q * 10) / 10)
        }
        if let cuit = a["cuit"], cuit.estVraiJS { a["cuit"] = .nombre(MathJS.arrondi(cuit.nombreJS * f)) }
        if let eau = a["eauMl"], eau.estVraiJS { a["eauMl"] = .nombre(MathJS.arrondi(eau.nombreJS * f)) }
        return .objet(a)
    }

    /// La quantité habituelle telle quelle, entourée de sa moitié, d'une fois et demie et du double, arrondis
    /// (`quantitesAutour`).
    public static func quantitesAutour(_ q0: Double) -> [Double] {
        func arrondi(_ v: Double) -> Double { MathJS.max(1, v < 100 ? MathJS.arrondi(v / 5) * 5 : MathJS.arrondi(v / 10) * 10) }
        var vus: [Double] = []
        for v in [arrondi(q0 / 2), MathJS.arrondi(q0), arrondi(q0 * 1.5), arrondi(q0 * 2)] where !vus.contains(v) { vus.append(v) }
        return vus.sorted()
    }

    /// De combien « − » et « + » changent la quantité (`pasQuantite`) : finement pour les petites quantités.
    public static func pas(_ q: Double, unite: String) -> Double {
        if unite == "ml" { return q < 100 ? 10 : q < 500 ? 25 : 50 }
        return q < 30 ? 5 : q < 300 ? 10 : 25
    }

    /// La quantité après un toucher sur « − » (`sens` −1) ou « + » (+1) : toujours un multiple du pas, jamais zéro.
    public static func suivante(_ q: Double, sens: Int, unite: String) -> Double {
        let p = pas(sens < 0 ? MathJS.max(0, q - 0.001) : q, unite: unite)
        return MathJS.max(p, MathJS.arrondi((q + Double(sens) * p) / p) * p)
    }
}
