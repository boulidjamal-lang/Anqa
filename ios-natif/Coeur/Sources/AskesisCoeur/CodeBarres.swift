import Foundation

/// Un produit trouvé par son code-barres (`currentScannedFood`).
public struct ProduitScanne: Equatable, Sendable {
    public var nom: String
    public let code: String
    public var marque: String
    /// Les valeurs pour 100 g (ou 100 ml).
    public let kcal100: Double
    public let p100: Double
    public let c100: Double
    public let f100: Double
    /// « g » ou « ml » ; rien quand la source ne le dit pas (la base d'aliments) : c'est alors « g ».
    public let unite: String?
    /// La fiche n'indique aucune calorie (à ne pas confondre avec 0 kcal, vrai pour une eau) : à compléter à la main.
    public let sansDonnees: Bool
    /// « ta base », « ta base perso », « OpenFoodFacts », « ton historique ».
    public let source: String
    /// Déjà dans notre base : rien à y envoyer.
    public let dansNotreBase: Bool
    /// Une portion d'après l'étiquette (« 30 g »), quand OpenFoodFacts la donne.
    public var portion: Double? = nil

    /// Le nom montré : avec la marque, quand il y en a une.
    public var titre: String { nom + (marque.isEmpty ? "" : " — " + marque) }
    public var uniteMontree: String { unite == "ml" ? "ml" : "g" }
    public var provenance: String { source.isEmpty ? "" : "Trouvé dans : " + source }
}

/// Un code-barres tapé dans la recherche (`codeBarreComplet`, `majRechercheAjout`).
public enum CodeBarre {
    /// Le code complet : 8, 12, 13 ou 14 chiffres (le reste est ignoré) dont la clé de contrôle est juste ; `nil` sinon.
    public static func complet(_ v: String) -> String? {
        let chiffres = v.unicodeScalars.filter { $0.value >= 48 && $0.value <= 57 }.map { Int($0.value) - 48 }
        guard [8, 12, 13, 14].contains(chiffres.count), let cle = chiffres.last else { return nil }
        var somme = 0
        for (i, d) in chiffres.dropLast().reversed().enumerated() { somme += d * (i % 2 == 0 ? 3 : 1) }
        return (10 - somme % 10) % 10 == cle ? String(chiffres.map { Character(String($0)) }) : nil
    }

    /// Que des chiffres (et des blancs), 8 à 14 chiffres : sans doute un code-barres, à chercher d'un toucher ; ses chiffres.
    public static func ressemble(_ q: String) -> String? {
        let sansBlancs = String(q.filter { !$0.isWhitespace })
        guard (8...14).contains(sansBlancs.count), sansBlancs.unicodeScalars.allSatisfy({ $0.value >= 48 && $0.value <= 57 }) else { return nil }
        return sansBlancs
    }

    /// À chercher tout de suite (`majRechercheAjout`) : que des chiffres et des blancs, et un code complet.
    public static func aChercherToutDeSuite(_ q: String) -> String? {
        let t = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, t.allSatisfy({ $0.isWhitespace || ("0"..."9").contains($0) }) else { return nil }
        return complet(t)
    }
}

/// Ce que donne la recherche d'un code-barres.
public enum SuiteCode: Equatable, Sendable {
    case trouve(ProduitScanne)
    /// Rien nulle part : la question à poser avant de proposer la saisie à la main, avec ce code-barres.
    case introuvable(question: String)
}

/// Ce que devient un produit scanné qu'on ajoute au repas.
public enum SuiteAjoutScanne: Equatable, Sendable {
    case ajoute
    /// La fiche n'indique aucune calorie : la saisie à la main, remplie du nom, de la quantité et du code-barres.
    case aCompleter(Repas.Saisie)
}

extension RechercheAliments {
    static let questionIntrouvable = "Produit introuvable (OpenFoodFacts et tes aliments déjà enregistrés). Le saisir à la main, avec ce code-barres ?"
    static let questionSansReseau = "Pas de réseau : ce produit n'a pas pu être cherché, et tu ne l'as pas encore mangé avec ce code-barres. Le saisir à la main ?"
    public static let questionSansCalories = "Cette fiche OpenFoodFacts n'indique aucune calorie : complète-la à la main."
    static let colonnesPartages = "nom,kcal100,p100,c100,f100,code_barre,valide,createur_id,supprime"

    /// Les colonnes d'une lecture, telles que la bibliothèque du serveur les envoie : sans aucun blanc (hors guillemets).
    static func colonnesSansBlancs(_ colonnes: String) -> String {
        var entreGuillemets = false
        var s = String.UnicodeScalarView()
        for c in colonnes.unicodeScalars {
            if JSONValeur.estBlancJS(c) && !entreGuillemets { continue }
            if c == "\"" { entreGuillemets.toggle() }
            s.append(c)
        }
        return String(s)
    }

    /// Un code-barres déjà chez nous, dans les aliments des utilisateurs (`chercherPartageParCode`) : validé, ou à moi
    /// en attente ; jamais un produit retiré. Le validé passe devant.
    static func partageParCode(_ lignes: [JSONValeur], code: String, moi: String) -> ProduitScanne? {
        let visibles = lignes.filter { !MathJS.vrai($0["supprime"]) && (MathJS.vrai($0["valide"]) || MathJS.cle($0["createur_id"]) == moi) }
        guard let a = visibles.first(where: { MathJS.vrai($0["valide"]) }) ?? visibles.first, let nom = a["nom"], nom.estVraiJS else { return nil }
        let n = nom.chaineJS
        return ProduitScanne(nom: n, code: code, marque: "", kcal100: MathJS.arrondi(MathJS.nombre(a["kcal100"], ou: 0)), p100: MathJS.nombre(a["p100"], ou: 0), c100: MathJS.nombre(a["c100"], ou: 0),
                             f100: MathJS.nombre(a["f100"], ou: 0), unite: Repas.uniteProbable(n), sansDonnees: false, source: "ta base", dansNotreBase: true)
    }

    /// Les colonnes à lire dans la base d'aliments pour un code-barres (`chercherBaseParCode`), ou rien si la table
    /// n'a pas de colonne de code-barres ou de nom.
    static func demandeBaseParCode(_ s: SchemaAliments) -> (colonnes: String, codeBarre: String)? {
        guard !s.vide, let codeBarre = s.codeBarre, let nom = s.nom else { return nil }
        return (colonnesSansBlancs(([nom] + [s.kcal, s.prot, s.gluc, s.lip].compactMap { $0 }).joined(separator: ",")), codeBarre)
    }

    /// La ligne de la base d'aliments pour ce code-barres, en produit.
    static func baseParCode(_ ligne: JSONValeur, _ s: SchemaAliments, code: String) -> ProduitScanne {
        func valeur(_ colonne: String?) -> Double { nombreSouple(colonne.flatMap { ligne[$0] }) }
        let nom = s.nom.flatMap { ligne[$0] }.flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "Produit " + code
        return ProduitScanne(nom: nom, code: code, marque: "", kcal100: MathJS.arrondi(valeur(s.kcal)), p100: valeur(s.prot), c100: valeur(s.gluc), f100: valeur(s.lip), unite: nil, sansDonnees: false,
                             source: "ta base perso", dansNotreBase: true)
    }

    /// L'unité d'un produit d'OpenFoodFacts (`uniteProbable`) : ses nutriments sont toujours dits « pour 100 g », même
    /// pour un liquide. Trois signaux, du plus au moins direct : l'unité déclarée, les catégories, puis un « ml »,
    /// « cl » ou « l » dans la portion ou la quantité.
    static func uniteOFF(_ produit: JSONValeur?) -> String {
        guard let p = produit, p.estVraiJS else { return "g" }
        if Regles.natives { return uniteEtiquette(p) }
        if p["product_quantity_unit"] == .texte("ml") { return "ml" }
        let categories = (p["categories_tags"].flatMap { $0.estVraiJS ? $0.liste : nil } ?? []).map(\.chaineJS).joined(separator: " ").lowercased()
        for mot in ["beverage", "drink", "water", "juice", "soda", "milk", "beer", "wine", "smoothie", "nectar", "eau", "boisson"] where categories.contains(mot) { return "ml" }
        let texte = [p["serving_size"], p["quantity"]].compactMap { $0 }.filter(\.estVraiJS).map(\.chaineJS).joined(separator: " ")
        return texte.range(of: volume, options: [.regularExpression, .caseInsensitive]) != nil ? "ml" : "g"
    }

    /// Un chiffre suivi de « ml », « cl » ou « l » en fin de mot (les mots au sens de JavaScript : lettres sans accent,
    /// chiffres, tiret bas).
    private static let volume: String = {
        let blanc = "[\\t\\n\\u000B\\f\\r \\u00A0\\u1680\\u2000-\\u200A\\u2028\\u2029\\u202F\\u205F\\u3000\\uFEFF]*"
        return "[0-9]" + blanc + "(?:ml|cl|l)(?![A-Za-z0-9_])"
    }()

    /// La fiche d'OpenFoodFacts pour ce code (`chercherOFFParCode`), ou rien s'il ne connaît pas le produit.
    static func produitOFF(_ reponse: JSONValeur, code: String) -> ProduitScanne? {
        guard reponse["status"] == .nombre(1) else { return nil }
        let p = reponse["product"] ?? .nul
        let n = p["nutriments"].flatMap { $0.estVraiJS ? $0 : nil } ?? .objet([:])
        // Sans énergie du tout : une fiche sans données. À 0 : vraiment zéro calorie (une eau).
        var kcal: JSONValeur?
        if let k = n["energy-kcal_100g"] { kcal = k } else if let kj = n["energy_100g"] { kcal = .nombre(kj.nombreJS / 4.184) }
        func nombre(_ cle: String) -> Double { MathJS.nombre(n[cle], ou: 0) }
        let nom = p["product_name"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "Produit " + code
        let marques = p["brands"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? ""
        let marque = Repas.rogner(marques.components(separatedBy: ",").first ?? "")
        return ProduitScanne(nom: nom, code: code, marque: marque, kcal100: kcal.map { $0.estVraiJS ? MathJS.arrondi($0.nombreJS) : 0 } ?? 0, p100: nombre("proteins_100g"),
                             c100: nombre("carbohydrates_100g"), f100: nombre("fat_100g"), unite: uniteOFF(p), sansDonnees: kcal == nil, source: "OpenFoodFacts", dansNotreBase: false, portion: Regles.natives ? portionOFF(p) : nil)
    }

    /// La portion que l'étiquette conseille, en g ou en ml (`serving_quantity`), si elle est plausible.
    static func portionOFF(_ p: JSONValeur) -> Double? {
        let q = p["serving_quantity"].map { $0.texte.map(JSONValeur.nombreDepuisTexte) ?? $0.nombreJS } ?? .nan
        return q >= 5 && q <= 1000 ? MathJS.arrondi(q) : nil
    }

    /// Ce qu'on a déjà mangé avec ce code-barres (`chercherHistoriqueParCode`) : le plus rapide, et sans réseau.
    static func historiqueParCode(_ h: AlimentConnu, code: String) -> ProduitScanne {
        func ou0(_ x: Double) -> Double { x.isNaN ? 0 : x }
        let unite = h.unite.flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "g"
        return ProduitScanne(nom: h.nom, code: code, marque: "", kcal100: ou0(h.kcal100), p100: ou0(h.p100), c100: ou0(h.c100), f100: ou0(h.f100), unite: unite, sansDonnees: false,
                             source: "ton historique", dansNotreBase: false)
    }

    /// L'aliment à noter pour un produit scanné (`ajouterAlimentBarcode`) : la quantité tapée (100 si rien), l'unité
    /// du produit, son code-barres ; une boisson sans alcool compte dans l'eau bue.
    static func alimentScanne(_ p: ProduitScanne, quantite: Double) -> JSONValeur {
        let f = quantite / 100, unite = p.unite ?? "g"
        var a: [String: JSONValeur] = ["name": .texte(p.nom), "grams": .nombre(quantite), "unite": .texte(unite),
                                       "kcal": .nombre(p.kcal100 * f), "p": .nombre(p.p100 * f), "c": .nombre(p.c100 * f), "f": .nombre(p.f100 * f)]
        if !p.code.isEmpty { a["code"] = .texte(p.code) }
        if unite == "ml" && !Repas.estAlcool(p.nom) { a["eauMl"] = .nombre(MathJS.arrondi(quantite)) }
        return .objet(a)
    }
}

extension RechercheEnLigne {
    static let adresseOFF = URL(string: "https://world.openfoodfacts.org")!
    /// Chaque source a son délai — 6 s pour nos tables, 8 s pour OpenFoodFacts : sur le réseau d'un magasin, les
    /// attentes ne s'ajoutent pas sans fin.
    static let delaiNosTables = 6.0
    static let delaiOFF = 8.0

    /// Cherche un produit par son code-barres (`chercherProduitOFFParCode`) : d'abord chez nous — les aliments des
    /// utilisateurs et la base d'aliments, ensemble : un produit qu'on a déjà s'affiche sous notre nom —, sinon
    /// OpenFoodFacts, sinon ce qui a déjà été mangé avec ce code. Trouvé chez nous, le produit donne son nom aux
    /// repas déjà notés avec ce code.
    public func chercherCode(_ lu: String) async -> SuiteCode {
        guard let application, let depot = application.depot else { return .introuvable(question: RechercheAliments.questionSansReseau) }
        let code = Repas.rogner(lu)
        async let chezLesUtilisateurs = partageParCode(code)
        async let dansLaBase = baseParCode(code)
        let (partage, base) = await (chezLesUtilisateurs, dansLaBase)
        guard application.depot === depot else { return .introuvable(question: RechercheAliments.questionSansReseau) }
        var trouve = partage ?? base
        if let t = trouve, !code.isEmpty, !Repas.rogner(t.nom).isEmpty {
            application.retenirNom(code: code, nom: Repas.rogner(t.nom))
            depot.renommerProduit(code: code, nouveauNom: Repas.rogner(t.nom))
        }
        var sansReseau = false
        if trouve == nil {
            switch await offParCode(code) {
            case .some(let fiche): trouve = fiche
            case .none: sansReseau = true
            }
            guard application.depot === depot else { return .introuvable(question: RechercheAliments.questionSansReseau) }
        }
        let deja = Habitudes(coffre: depot.coffre, nomsParCode: application.nomsParCode).aliments.first { $0.code == code }
        // Trouvé dans OpenFoodFacts mais déjà connu sous un autre nom (renommé chez nous) : notre nom gagne.
        if var t = trouve, t.source == "OpenFoodFacts" {
            if let notre = application.nomsParCode.first(where: { $0.code == code })?.nom ?? deja?.nom, !notre.isEmpty {
                t.nom = notre
                t.marque = ""
                trouve = t
            }
        }
        if trouve == nil, let deja { trouve = RechercheAliments.historiqueParCode(deja, code: code) }
        if let trouve { return .trouve(trouve) }
        return .introuvable(question: sansReseau ? RechercheAliments.questionSansReseau : RechercheAliments.questionIntrouvable)
    }

    private func partageParCode(_ code: String) async -> ProduitScanne? {
        guard let application else { return nil }
        do {
            let serveur = try await application.compte.serveur()
            let lignes = try await serveur.lignes("aliments_partages", colonnes: RechercheAliments.colonnesPartages, ou: "code_barre", vaut: code, limite: 10, delai: Self.delaiNosTables)
            return RechercheAliments.partageParCode(lignes, code: code, moi: serveur.utilisateur)
        } catch {
            return nil
        }
    }

    private func baseParCode(_ code: String) async -> ProduitScanne? {
        guard let application else { return nil }
        do {
            let serveur = try await application.compte.serveur()
            let s = try await schemaDeLaBase(serveur)
            guard let demande = RechercheAliments.demandeBaseParCode(s) else { return nil }
            let lignes = try await serveur.lignes(Self.table, colonnes: demande.colonnes, ou: demande.codeBarre, vaut: code, limite: 1, delai: Self.delaiNosTables)
            return lignes.first.map { RechercheAliments.baseParCode($0, s, code: code) }
        } catch {
            return nil
        }
    }

    /// OpenFoodFacts : sa fiche ; `.some(nil)` s'il ne connaît pas le produit ; `nil` s'il n'a pas répondu (pas de
    /// réseau, service en panne, réponse illisible).
    private func offParCode(_ code: String) async -> ProduitScanne?? {
        do {
            let url = try Adresse.url(Self.adresseOFF, "/api/v0/product/" + Adresse.coderComposant(code) + ".json")
            let r = try await transport.envoyer(Demande(methode: "GET", url: url, delai: Self.delaiOFF))
            return .some(RechercheAliments.produitOFF(try JSONValeur(donnees: r.corps), code: code))
        } catch {
            return nil
        }
    }
}
