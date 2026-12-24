import Foundation

/// Un aliment proposé par la recherche en ligne — la base d'aliments, ceux créés par les utilisateurs, la base
/// publique USDA : son nom et ses valeurs pour 100 g.
public struct Produit: Equatable, Sendable {
    public var nom: String
    /// « base », « perso » (un aliment que j'ai ajouté à la base), « partage » (créé par un utilisateur), « usda ».
    public var source: String
    /// Son code-barres, tel que la source le donne (texte ou nombre) ; un texte vide s'il n'en a pas.
    public var code: JSONValeur
    /// Pour un aliment d'utilisateur : c'est le mien ; il a été validé.
    public var estMien: Bool?
    public var valide: Bool?
    /// La marque, quand la source en donne une (OpenFoodFacts) ; vide sinon.
    public var marque = ""
    /// Valeurs pour 100 g, sous les noms d'OpenFoodFacts : `energy-kcal_100g`, `proteins_100g`,
    /// `carbohydrates_100g`, `fat_100g`, et s'ils sont connus `fiber_100g`, `sugars_100g`, `salt_100g`,
    /// `saturated-fat_100g`.
    public var nutriments: [String: Double]

    public init(nom: String, source: String, code: JSONValeur = "", estMien: Bool? = nil, valide: Bool? = nil, nutriments: [String: Double]) {
        self.nom = nom
        self.source = source
        self.code = code
        self.estMien = estMien
        self.valide = valide
        self.nutriments = nutriments
    }

    /// Le code-barres, sans espaces autour ; vide s'il n'y en a pas.
    public var codeBarres: String { code.estVraiJS ? Repas.rogner(code.chaineJS) : "" }
    public var kcal100: Double { nutriments["energy-kcal_100g"] ?? 0 }
}

/// Les colonnes d'une table d'aliments, reconnues à leur nom (`detecterSchemaAliments`). La table peut exister avec
/// ses propres noms (ceux de la table CIQUAL, par exemple) : l'app s'y adapte au lieu d'imposer les siens.
public struct SchemaAliments: Equatable, Sendable {
    /// La table n'a aucune ligne : rien à reconnaître.
    public var vide: Bool
    public var colonnes: [String]
    public var nom: String?, kcal: String?, prot: String?, gluc: String?, lip: String?
    /// Le nom sans accents ni ponctuation, s'il y a une colonne pour : la recherche s'y fait.
    public var recherche: String?
    public var codeBarre: String?, cle: String?, source: String?
    public var fib: String?, suc: String?, sel: String?, sodium: String?, ags: String?

    /// - Parameter colonnes: les colonnes de la première ligne de la table, dans l'ordre ; `nil` si elle n'en a pas.
    public init(colonnes: [String]?) {
        guard let c = colonnes else {
            vide = true
            self.colonnes = []
            return
        }
        vide = false
        self.colonnes = c
        func choisir(_ motifs: [String], sauf: [String] = []) -> String? { SchemaAliments.choisirColonne(c, motifs, sauf: sauf) }
        nom = choisir(["alim nom fr", "nom fr", "libelle", "aliment", "produit", "nom", "name", "titre"])
        // « energie_kj » exclue : 1 kcal = 4,184 kJ, la confusion multiplierait toutes les journées par quatre.
        kcal = choisir(["energie reglement", "energie kcal", "kcal", "calorie", "energie"], sauf: ["kj", "joule"])
        prot = choisir(["proteine", "protein", "prot"])
        gluc = choisir(["glucide", "carbohydrate", "carbo", "gluc"])
        lip = choisir(["lipide", "fat", "lip"])
        recherche = choisir(["recherche", "search", "normalise", "slug"])
        // « code_barre » contient « code » : il est reconnu AVANT la clé, qui sinon pointerait sur le code-barres.
        codeBarre = choisir(["code barre", "codebarre", "barcode", "ean", "gencod"])
        cle = choisir(["code", "id"], sauf: ["barre", "barcode", "ean", "gencod"])
        source = choisir(["source", "origine"])
        fib = choisir(["fibre", "fiber"])
        suc = choisir(["sucre", "sugar"])
        sel = choisir(["sel chlorure", "sel ", "salt"], sauf: ["selen"])
        sodium = choisir(["sodium"])
        ags = choisir(["ag satur", "satur"])
    }

    /// La première colonne qui porte l'un des motifs, pris dans l'ordre de préférence (`choisirColonne`).
    static func choisirColonne(_ colonnes: [String], _ motifs: [String], sauf: [String] = []) -> String? {
        for motif in motifs {
            for col in colonnes {
                let c = Calculs.normaliserRecherche(.texte(col))
                if !c.contains(motif) { continue }
                if sauf.contains(where: { c.contains($0) }) { continue }
                return col
            }
        }
        return nil
    }
}

/// Ce qu'une recherche rend (`rechercherTousAliments`).
public struct ResultatRecherche: Equatable, Sendable {
    /// Ce qui a déjà été mangé et porte ces mots : les favoris d'abord, puis le plus souvent.
    public var deja: [AlimentConnu] = []
    /// Les autres aliments, sans doublon : ceux des utilisateurs, puis la base, puis USDA.
    public var suite: [Produit] = []
    /// Pourquoi la base d'aliments n'a rien donné (hors ligne, base injoignable…) ; vide sinon.
    public var probleme = ""
}

/// Les règles de la recherche d'aliments, à l'identique de l'appli web : reconnaître les colonnes de la base, lire
/// ses lignes, celles des aliments d'utilisateurs et celles d'USDA, réunir le tout sans doublon.
public enum RechercheAliments {
    public static let horsLigne = "Hors ligne : seuls tes aliments déjà mangés sont disponibles. Tu peux saisir les valeurs à la main."
    public static let baseMuette = "La base d'aliments ne répond pas pour l'instant. Tes aliments déjà mangés restent proposés, et tu peux saisir les valeurs à la main."
    public static let sansAccentsRequis = "Aucun résultat : vérifie l'orthographe et les accents (« crème » plutôt que « creme »)."

    /// `parseFloat` : le nombre que porte le début d'un texte (« 12abc » vaut 12), ou NaN.
    static func debutNombre(_ texte: String) -> Double {
        let u = Array(texte.unicodeScalars.drop(while: JSONValeur.estBlancJS))
        var i = 0
        func chiffre(_ k: Int) -> Bool { k < u.count && u[k].value >= 0x30 && u[k].value <= 0x39 }
        if i < u.count, u[i] == "+" || u[i] == "-" { i += 1 }
        if String(String.UnicodeScalarView(u[i...])).hasPrefix("Infinity") { return u.first == "-" ? -.infinity : .infinity }
        let debut = i
        while chiffre(i) { i += 1 }
        var chiffres = i - debut
        if i < u.count, u[i] == "." {
            var j = i + 1
            while chiffre(j) { j += 1 }
            chiffres += j - i - 1
            // « 5. » se lit 5 ; « . » seul n'est pas un nombre.
            if chiffres > 0 { i = j }
        }
        if chiffres == 0 { return .nan }
        if i < u.count, u[i] == "e" || u[i] == "E" {
            var j = i + 1
            if j < u.count, u[j] == "+" || u[j] == "-" { j += 1 }
            if chiffre(j) {
                while chiffre(j) { j += 1 }
                i = j
            }
        }
        var lu = String(String.UnicodeScalarView(u[..<i])).replacingOccurrences(of: ".e", with: "e").replacingOccurrences(of: ".E", with: "E")
        if lu.hasSuffix(".") { lu.removeLast() }
        if lu.hasPrefix("+") { lu.removeFirst() }
        if lu.hasPrefix(".") { lu = "0" + lu } else if lu.hasPrefix("-.") { lu = "-0" + lu.dropFirst() }
        return Double(lu) ?? .nan
    }

    /// Une valeur de la table peut arriver en texte (« 12,5 », « < 0,5 », « traces ») : `nombreSouple`.
    static func nombreSouple(_ v: JSONValeur?) -> Double {
        if case .nombre(let n)? = v { return n.isFinite ? n : 0 }
        guard let v, !v.estNul else { return 0 }
        var s = String(String.UnicodeScalarView(v.chaineJS.unicodeScalars.filter { $0 != "<" && !JSONValeur.estBlancJS($0) }))
        if let virgule = s.firstIndex(of: ",") { s.replaceSubrange(virgule...virgule, with: ".") }
        let n = debutNombre(s)
        return n.isFinite ? n : 0
    }

    /// La colonne où chercher et les mots à y trouver (quatre au plus), ou `nil` quand il n'y a rien à demander.
    /// Avec une colonne sans accents, on y cherche les mots sans accents ; sinon, les mots tels qu'ils sont tapés,
    /// dans le nom.
    static func demandeBase(_ q: String, _ schema: SchemaAliments) -> (colonne: String, mots: [String])? {
        guard let colonne = schema.recherche ?? schema.nom else { return nil }
        let texte = schema.recherche != nil ? Calculs.normaliserRecherche(.texte(q)) : Repas.rogner(q.lowercased())
        let mots = texte.unicodeScalars.split(whereSeparator: JSONValeur.estBlancJS).map { String(String.UnicodeScalarView($0)) }
        return (colonne, Array(mots.prefix(4)))
    }

    /// Fibres, sucres, sel et gras saturés d'une ligne de la table, en g pour 100 g, pour les colonnes qu'elle a
    /// (`detailsNutriDeLigne`) ; le sodium, en mg dans la table CIQUAL, devient du sel.
    static func details(_ s: SchemaAliments, _ a: JSONValeur) -> [String: Double] {
        func valeur(_ col: String?) -> Double? {
            guard let col, let v = a[col], !v.estNul, v != .texte(""), v != .texte("-") else { return nil }
            return nombreSouple(v)
        }
        var d: [String: Double] = [:]
        var sel = valeur(s.sel)
        if sel == nil, let colonne = s.sodium, let na = valeur(colonne) {
            sel = colonne.range(of: "mg", options: .caseInsensitive) != nil ? na * 2.5 / 1000 : na * 2.5
        }
        if let fib = valeur(s.fib) { d["fiber_100g"] = fib }
        if let suc = valeur(s.suc) { d["sugars_100g"] = suc }
        if let sel { d["salt_100g"] = MathJS.arrondi(sel * 1000) / 1000 }
        if let ags = valeur(s.ags) { d["saturated-fat_100g"] = ags }
        return d
    }

    /// Les aliments de lignes de la base (`chercherAlimentsSupabase`) ; une ligne sans nom n'en est pas un.
    static func produitsBase(_ lignes: [JSONValeur], _ s: SchemaAliments) -> [Produit] {
        lignes.compactMap { a in
            let nom = s.nom.flatMap { a[$0] }.flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? ""
            if nom.isEmpty { return nil }
            var n: [String: Double] = [
                "energy-kcal_100g": s.kcal.map { nombreSouple(a[$0]) } ?? 0, "proteins_100g": s.prot.map { nombreSouple(a[$0]) } ?? 0,
                "carbohydrates_100g": s.gluc.map { nombreSouple(a[$0]) } ?? 0, "fat_100g": s.lip.map { nombreSouple(a[$0]) } ?? 0
            ]
            for (cle, v) in details(s, a) { n[cle] = v }
            // Un aliment que j'ai ajouté moi-même se distingue de la référence.
            let perso = s.source.map { a[$0] == .texte("perso") } ?? false
            let code = s.codeBarre.flatMap { a[$0] }.flatMap { $0.estVraiJS ? $0 : nil } ?? ""
            return Produit(nom: nom, source: perso ? "perso" : "base", code: code, nutriments: n)
        }
    }

    /// Les aliments créés par les utilisateurs, tels que la fonction `chercher_aliments` les rend. Un aliment pas
    /// encore validé n'est proposé qu'à son créateur.
    static func produitsPartages(_ lignes: [JSONValeur]) -> [Produit] {
        lignes.compactMap { a in
            let mien = MathJS.vrai(a["est_mien"]), valide = a["valide"] != .bool(false)
            if !valide && !mien { return nil }
            return Produit(nom: a["nom"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? "", source: "partage",
                           code: a["code_barre"].flatMap { $0.estVraiJS ? $0 : nil } ?? "", estMien: mien, valide: valide,
                           nutriments: ["energy-kcal_100g": MathJS.nombre(a["kcal100"], ou: 0), "proteins_100g": MathJS.nombre(a["p100"], ou: 0),
                                        "carbohydrates_100g": MathJS.nombre(a["c100"], ou: 0), "fat_100g": MathJS.nombre(a["f100"], ou: 0)])
        }
    }

    /// Les aliments d'une réponse d'USDA (`chercherUSDA`) ; une fiche sans calories n'aide personne.
    static func produitsUSDA(_ reponse: JSONValeur, recherche q: String) -> [Produit] {
        (reponse["foods"]?.liste ?? []).compactMap { food in
            var kcal: JSONValeur?, p: JSONValeur?, c: JSONValeur?, f: JSONValeur?
            for n in food["foodNutrients"]?.liste ?? [] {
                let nom = n["nutrientName"].flatMap { $0.estVraiJS ? $0 : nil } ?? ""
                if nom == "Energy" && n["unitName"] == "KCAL" { kcal = n["value"] }
                else if nom == "Protein" { p = n["value"] }
                else if nom == "Carbohydrate, by difference" { c = n["value"] }
                else if nom == "Total lipid (fat)" { f = n["value"] }
            }
            func dixieme(_ v: JSONValeur?) -> Double { MathJS.arrondi(MathJS.nombre(v, ou: 0) * 10) / 10 }
            let kcal100 = MathJS.arrondi(MathJS.nombre(kcal, ou: 0))
            if !(kcal100 > 0) { return nil }
            return Produit(nom: food["description"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? q, source: "usda",
                           code: food["gtinUpc"].flatMap { $0.estVraiJS ? $0 : nil } ?? "", estMien: false, valide: true,
                           nutriments: ["energy-kcal_100g": kcal100, "proteins_100g": dixieme(p), "carbohydrates_100g": dixieme(c), "fat_100g": dixieme(f)])
        }
    }

    private static let motsVides: Set<String> = ["de", "du", "des", "d", "la", "le", "les", "l", "au", "aux", "a", "et", "en", "un", "une", "pour"]

    /// Un même aliment sous un autre nom — mots dans un autre ordre, pluriel, « de / au / la » — a la même clé
    /// (`cleProcheAliment`).
    static func cleProche(_ nom: String) -> String {
        var vus: Set<String> = [], mots: [String] = []
        for m in Calculs.normaliserRecherche(.texte(nom)).split(separator: " ").map(String.init) where !motsVides.contains(m) {
            let mot = m.utf16.count > 3 && (m.hasSuffix("s") || m.hasSuffix("x")) ? String(m.dropLast()) : m
            if vus.insert(mot).inserted { mots.append(mot) }
        }
        return mots.sorted(by: MathJS.avant).joined(separator: " ")
    }

    /// Deux fiches aux valeurs assez proches pour être le même aliment (`valeursProches`).
    static func valeursProches(_ a: [Double], _ b: [Double]) -> Bool {
        func pres(_ x: Double, _ y: Double, _ absolu: Double, _ relatif: Double) -> Bool {
            abs(x - y) <= Swift.max(absolu, relatif * Swift.max(abs(x), abs(y)))
        }
        return pres(a[0], b[0], 5, 0.05) && pres(a[1], b[1], 1.5, 0.1) && pres(a[2], b[2], 1.5, 0.1) && pres(a[3], b[3], 1.5, 0.1)
    }

    private static func valeurs(_ n: [String: Double]) -> [Double] {
        [n["energy-kcal_100g"] ?? 0, n["proteins_100g"] ?? 0, n["carbohydrates_100g"] ?? 0, n["fat_100g"] ?? 0]
    }

    /// Réunit les sources sans doublon : ce qui a déjà été mangé d'abord, puis les aliments des utilisateurs, la
    /// base, USDA en dernier recours. Un même nom, un même code-barres, ou un nom proche aux mêmes valeurs ne
    /// s'affiche qu'une fois : le premier venu.
    static func reunir(deja: [AlimentConnu], partages: [Produit], base: [Produit], usda: [Produit]) -> [Produit] {
        var vus = Set(deja.map { Calculs.normaliserRecherche(.texte($0.nom)) })
        let codesDeja = Set(deja.compactMap { $0.code.map(Repas.rogner) })
        var proches: [String: [[Double]]] = [:]
        for e in deja { proches[cleProche(e.nom), default: []].append([e.kcal100, e.p100, e.c100, e.f100]) }
        var suite: [Produit] = []
        for p in partages + base + usda {
            let nom = Calculs.normaliserRecherche(.texte(p.nom))
            if vus.contains(nom) { continue }
            // Même code-barres qu'un aliment déjà mangé : c'est le même produit.
            if p.code.estVraiJS && codesDeja.contains(p.codeBarres) { continue }
            let v = valeurs(p.nutriments)
            if (proches[cleProche(p.nom)] ?? []).contains(where: { valeursProches($0, v) }) { continue }
            vus.insert(nom)
            proches[cleProche(p.nom), default: []].append(v)
            suite.append(p)
        }
        return suite
    }

    /// Les noms à retenir par code-barres (`retenirNomParCode`) : un produit de la recherche dont le code-barres est
    /// connu de l'historique donne son nom actuel — celui des utilisateurs d'abord, la base ensuite, mon propre
    /// aliment l'emportant (le dernier de la liste gagne).
    static func nomsARetenir(codesConnus: Set<String>, partages: [Produit], base: [Produit]) -> [(code: String, nom: String)] {
        let ordonnes = partages + base.filter { $0.source != "perso" } + base.filter { $0.source == "perso" }
        return ordonnes.compactMap { p in
            let code = p.codeBarres, nom = Repas.rogner(p.nom)
            return !code.isEmpty && !nom.isEmpty && codesConnus.contains(code) ? (code, nom) : nil
        }
    }
}

extension Habitudes {
    /// Les aliments déjà mangés qui portent ces mots (`chercherDansHistorique`) : les favoris d'abord, sinon dans
    /// l'ordre habituel.
    public func suggestions(_ recherche: String, limite: Int = 40) -> [AlimentConnu] {
        let mots = Calculs.normaliserRecherche(.texte(recherche)).split(separator: " ").map(String.init)
        let trouves = mots.isEmpty ? aliments : aliments.filter { e in
            let cible = Calculs.normaliserRecherche(.texte(e.nom))
            return mots.allSatisfy { cible.contains($0) }
        }
        return Array((trouves.filter { estFavori($0.cle) } + trouves.filter { !estFavori($0.cle) }).prefix(limite))
    }
}

extension Depot {
    /// L'historique des repas suit la base (`renommerDansHistorique`) : un produit renommé prend son nouveau nom
    /// dans tous les repas déjà notés — ceux au même code-barres, et les saisies sans code-barres sous un nom déjà vu
    /// avec ce code (le même produit noté à la main), qui reçoivent alors le code-barres. Seul le nom change :
    /// calories, macros et poids restent ceux du jour où le repas a été noté. Rend le nombre d'aliments renommés.
    @discardableResult
    public func renommerProduit(code: String, nouveauNom: String) -> Int {
        let nom = Repas.rogner(nouveauNom), leCode = Repas.rogner(code)
        if nom.isEmpty || leCode.isEmpty { return 0 }
        func chaqueAliment(_ voir: (JSONValeur) -> Void) {
            for (_, j) in coffre.journees {
                for (_, liste) in j["meals"]?.objet ?? [:] {
                    for a in liste.liste ?? [] where a.estObjetSimple { voir(a) }
                }
            }
        }
        func codeDe(_ a: JSONValeur) -> String { a["code"].flatMap { $0.estVraiJS ? Repas.rogner($0.chaineJS) : nil } ?? "" }
        func nomDe(_ a: JSONValeur) -> String? { a["name"].flatMap { $0.estVraiJS ? Repas.rogner($0.chaineJS).lowercased() : nil } }
        // Les noms sous lesquels ce produit a été noté avec son code-barres.
        var nomsVus: Set<String> = []
        chaqueAliment { a in
            if codeDe(a) == leCode, let n = nomDe(a) { nomsVus.insert(n) }
        }
        func aRenommer(_ a: JSONValeur) -> Bool {
            let sonCode = codeDe(a)
            let parCode = sonCode == leCode
            let parNom = sonCode.isEmpty && (nomDe(a).map(nomsVus.contains) ?? false)
            if !parCode && !parNom { return false }
            return !(a["name"] == .texte(nom) && !sonCode.isEmpty)
        }
        var jours: [String] = []
        for (jour, j) in coffre.journees {
            let touche = (j["meals"]?.objet ?? [:]).values.contains { ($0.liste ?? []).contains { $0.estObjetSimple && aRenommer($0) } }
            if touche { jours.append(jour) }
        }
        var n = 0
        for jour in jours.sorted(by: MathJS.avant) {
            modifierJournee(jour, telleQuelle: true) { j in
                var repas = j["meals"]?.objet ?? [:]
                for (m, liste) in repas {
                    repas[m] = .liste((liste.liste ?? []).map { a in
                        guard a.estObjetSimple, aRenommer(a), var o = a.objet else { return a }
                        o["name"] = .texte(nom)
                        if codeDe(a).isEmpty { o["code"] = .texte(leCode) }
                        n += 1
                        return .objet(o)
                    })
                }
                j["meals"] = .objet(repas)
            }
        }
        return n
    }
}
