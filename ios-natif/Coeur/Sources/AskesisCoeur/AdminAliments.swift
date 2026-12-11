import Foundation
import Observation

/// Un aliment créé par un utilisateur, en attente de validation (`admin_aliments`).
public struct AlimentAValider: Equatable, Sendable, Identifiable {
    public let id: String
    public var brut: JSONValeur
    public var nom: String { brut["nom"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? "" }
    public var codeBarre: String { brut["code_barre"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? "" }
    public var createur: String? { brut["createur"]?.texte.flatMap { $0.isEmpty ? nil : $0 } }
    public var kcal100: Double { MathJS.nombre(brut["kcal100"], ou: 0) }
    public var p100: Double { MathJS.nombre(brut["p100"], ou: 0) }
    public var c100: Double { MathJS.nombre(brut["c100"], ou: 0) }
    public var f100: Double { MathJS.nombre(brut["f100"], ou: 0) }
    public var valide: Bool? { brut["valide"]?.bool }
    public var supprime: Bool? { brut["supprime"]?.bool }
    public var idJSON: JSONValeur { brut["id"] ?? .texte(id) }

    public init(_ l: JSONValeur) {
        brut = l
        id = l["id"].map { $0.chaineJS } ?? UUID().uuidString
    }
}

/// Un aliment de la base commune, tel que l'Administration le montre (`chercherBaseAlimentsAdmin`).
public struct AlimentBase: Equatable, Sendable, Identifiable {
    public var id: String { cle.chaineJS + "|" + nom }
    public let cle: JSONValeur
    public let nom: String
    public let kcal100: Double, p100: Double, c100: Double, f100: Double
    public let codeBarre: String
    public let perso: Bool
    /// `false` : USDA, en consultation.
    public let modifiable: Bool
}

/// Une ligne lue pour l'analyse des doublons : de la base ou des aliments partagés.
public struct LigneDoublon: Equatable, Sendable, Identifiable {
    public var id: String { table + ":" + cle.chaineJS }
    /// « base » ou « partage ».
    public let table: String
    public let cle: JSONValeur
    public let nom: String
    public let code: String
    public let kcal: Double, p: Double, c: Double, f: Double
    /// Pour un aliment partagé : validé ou en attente ; `nil` pour la base.
    public let valide: Bool?
    public let creeLe: String

    public init(table: String, cle: JSONValeur, nom: String, code: String, kcal: Double, p: Double, c: Double, f: Double, valide: Bool?, creeLe: String) {
        self.table = table; self.cle = cle; self.nom = nom; self.code = code
        self.kcal = kcal; self.p = p; self.c = c; self.f = f; self.valide = valide; self.creeLe = creeLe
    }
}

/// Une famille de doublons : même nom, même code-barres, ou noms proches ; la ligne gardée d'abord.
public struct GroupeDoublons: Equatable, Sendable, Identifiable {
    public var id: String { type + ":" + lignes.map(\.id).joined(separator: ",") }
    /// « nom », « code » ou « proche ».
    public let type: String
    public var lignes: [LigneDoublon]
    /// Les valeurs sont les mêmes (5 kcal ou 5 %, 1,5 g ou 10 % par macro) : l'un suffit.
    public var identiques: Bool
}

/// Les règles des aliments de l'Administration : validation, fusion des doublons en attente, analyse des doublons de
/// toute la base (`analyserDoublons`).
public enum AdminAliments {
    static let motsVides: Set<String> = ["de", "du", "des", "d", "la", "le", "les", "l", "au", "aux", "a", "et", "en", "un", "une", "pour"]

    /// `cleProcheAliment` : les mots significatifs, sans pluriel, dans l'ordre alphabétique.
    public static func cleProche(_ nom: String) -> String {
        var vus: [String] = []
        for m in Calculs.normaliserRecherche(.texte(nom)).split(separator: " ").map(String.init) where !m.isEmpty && !motsVides.contains(m) {
            let mot = m.count > 3 && (m.hasSuffix("s") || m.hasSuffix("x")) ? String(m.dropLast()) : m
            if !vus.contains(mot) { vus.append(mot) }
        }
        return vus.sorted { $0.utf16.lexicographicallyPrecedes($1.utf16) }.joined(separator: " ")
    }

    /// `valeursProches`.
    public static func valeursProches(_ a: LigneDoublon, _ b: LigneDoublon) -> Bool {
        func pres(_ x: Double, _ y: Double, _ abs: Double, _ rel: Double) -> Bool { Swift.abs(x - y) <= Swift.max(abs, rel * Swift.max(Swift.abs(x), Swift.abs(y))) }
        return pres(a.kcal, b.kcal, 5, 0.05) && pres(a.p, b.p, 1.5, 0.1) && pres(a.c, b.c, 1.5, 0.1) && pres(a.f, b.f, 1.5, 0.1)
    }

    /// `ordreAGarder` : la base avant les aliments partagés, un validé avant un en attente, celui qui a un code-barres,
    /// le plus ancien.
    public static func avant(_ a: LigneDoublon, _ b: LigneDoublon) -> Bool {
        let ta = a.table == "base" ? 0 : 1, tb = b.table == "base" ? 0 : 1
        if ta != tb { return ta < tb }
        let va = a.valide == false ? 1 : 0, vb = b.valide == false ? 1 : 0
        if va != vb { return va < vb }
        let ca = a.code.isEmpty ? 1 : 0, cb = b.code.isEmpty ? 1 : 0
        if ca != cb { return ca < cb }
        if a.creeLe != b.creeLe { return a.creeLe.compare(b.creeLe, locale: Locale(identifier: "fr")) == .orderedAscending }
        return a.cle.chaineJS.compare(b.cle.chaineJS, options: .numeric, locale: Locale(identifier: "fr")) == .orderedAscending
    }

    private static func trier(_ l: [LigneDoublon]) -> [LigneDoublon] {
        l.enumerated().sorted { x, y in
            if avant(x.element, y.element) { return true }
            if avant(y.element, x.element) { return false }
            return x.offset < y.offset
        }.map(\.element)
    }

    /// `analyserDoublons` : les familles (même nom ou même code-barres), puis les noms proches entre familles.
    public static func analyser(_ lignes: [LigneDoublon]) -> [GroupeDoublons] {
        var parent = Array(lignes.indices)
        func racine(_ i: Int) -> Int {
            var r = i
            while parent[r] != r { r = parent[r] }
            var j = i
            while parent[j] != r { let suivant = parent[j]; parent[j] = r; j = suivant }
            return r
        }
        var premier: [String: Int] = [:]
        for (i, l) in lignes.enumerated() {
            for k in ["n:" + Calculs.normaliserRecherche(.texte(l.nom)), l.code.isEmpty ? "" : "c:" + l.code] where !k.isEmpty {
                if let p = premier[k] {
                    let a = racine(p), b = racine(i)
                    if a != b { parent[b] = a }
                } else { premier[k] = i }
            }
        }
        var ordre: [Int] = [], classes: [Int: [LigneDoublon]] = [:]
        for (i, l) in lignes.enumerated() {
            let r = racine(i)
            if classes[r] == nil { ordre.append(r) }
            classes[r, default: []].append(l)
        }
        func identiques(_ g: [LigneDoublon]) -> Bool { g.allSatisfy { valeursProches($0, g[0]) } }
        var groupes: [GroupeDoublons] = []
        var representants: [LigneDoublon] = []
        for r in ordre {
            let g = trier(classes[r]!)
            representants.append(g[0])
            if g.count < 2 { continue }
            let memesNoms = Set(g.map { Calculs.normaliserRecherche(.texte($0.nom)) }).count == 1
            groupes.append(GroupeDoublons(type: memesNoms ? "nom" : "code", lignes: g, identiques: identiques(g)))
        }
        var ordreCles: [String] = [], parCle: [String: [LigneDoublon]] = [:]
        for l in representants {
            let k = cleProche(l.nom)
            if k.isEmpty { continue }
            if parCle[k] == nil { ordreCles.append(k) }
            parCle[k, default: []].append(l)
        }
        for k in ordreCles {
            let g = parCle[k]!
            if g.count < 2 { continue }
            let t = trier(g)
            groupes.append(GroupeDoublons(type: "proche", lignes: t, identiques: identiques(t)))
        }
        return groupes
    }

    /// `doublonsARetirer` : les familles aux mêmes valeurs qui se touchent n'en font qu'une, un seul aliment gardé.
    /// Restent à la main : une ligne de la base dont le nom n'est que proche, une ligne au code-barres différent.
    public static func aRetirer(_ groupes: [GroupeDoublons]) -> [LigneDoublon] {
        var parent: [String: String] = [:], ligne: [String: LigneDoublon] = [:], ordre: [String] = []
        func racine(_ k: String) -> String {
            var k = k
            while parent[k] != k { parent[k] = parent[parent[k]!]; k = parent[k]! }
            return k
        }
        for g in groupes where g.identiques {
            for (i, l) in g.lignes.enumerated() {
                if i > 0 && g.type == "proche" && l.table == "base" { continue }
                let k = l.id
                if parent[k] == nil { parent[k] = k; ligne[k] = l; ordre.append(k) }
                let a = racine(g.lignes[0].id), b = racine(k)
                if a != b { parent[b] = a }
            }
        }
        var ordreEnsembles: [String] = [], ensembles: [String: [LigneDoublon]] = [:]
        for k in ordre {
            let r = racine(k)
            if ensembles[r] == nil { ordreEnsembles.append(r) }
            ensembles[r, default: []].append(ligne[k]!)
        }
        var sortie: [LigneDoublon] = []
        for r in ordreEnsembles {
            let e = trier(ensembles[r]!)
            for l in e.dropFirst() where l.code.isEmpty || l.code == e[0].code { sortie.append(l) }
        }
        return sortie
    }

    /// Les familles, rangées comme le rapport : mêmes noms ou codes (valeurs égales, puis à vérifier), noms proches.
    public static func familles(_ groupes: [GroupeDoublons]) -> [(titre: String, groupes: [GroupeDoublons])] {
        [("Même nom ou même code-barres, mêmes valeurs", groupes.filter { $0.type != "proche" && $0.identiques }),
         ("Même nom ou même code-barres, valeurs différentes : à vérifier", groupes.filter { $0.type != "proche" && !$0.identiques }),
         ("Noms proches, mêmes valeurs", groupes.filter { $0.type == "proche" && $0.identiques }),
         ("Noms proches, valeurs différentes : à vérifier", groupes.filter { $0.type == "proche" && !$0.identiques })].filter { !$0.1.isEmpty }
    }

    /// « Base d’aliments · 130 kcal · P 2,7 · G 28 · L 0,3 · 3017760000017 · gardé ».
    public static func meta(_ l: LigneDoublon, gardee: Bool) -> String {
        (l.table == "base" ? "Base d’aliments" : "Partagé" + (l.valide == false ? ", en attente" : ""))
            + " · " + JSONValeur.nombreFr(l.kcal, decimales: 0) + " kcal · P " + JSONValeur.nombreFr(l.p) + " · G " + JSONValeur.nombreFr(l.c) + " · L " + JSONValeur.nombreFr(l.f)
            + (l.code.isEmpty ? "" : " · " + l.code) + (gardee ? " · gardé" : "")
    }

    // MARK: Les demandes

    /// La fusion des aliments en attente qui font doublon (`fusionnerDoublonsAliments`) : déjà dans la base ou déjà
    /// validé → retirés ; sinon le plus ancien est gardé (il récupère un code-barres s'il n'en avait pas). Seuls des
    /// aliments en attente sont retirés, jamais un validé. Rend le nombre de doublons retirés.
    @MainActor static func fusionnerEnAttente(_ s: ServeurSupabase, qui: String, maintenant: Double) async throws -> Int {
        let champs = "id,nom,code_barre,valide,cree_le"
        let pasRetire = "(supprime.is.null,supprime.eq.false)"
        let enAttente = try await s.lignesAdmin("aliments_partages", [("select", champs), ("valide", "eq.false"), ("or", pasRetire), ("limit", "1000")])
            .filter { $0["id"] != nil && !($0["id"]!.estNul) }
        if enAttente.isEmpty { return 0 }
        func code(_ a: JSONValeur) -> String { (a["code_barre"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        func nom(_ a: JSONValeur) -> String { a["nom"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? "" }
        func uniques(_ l: [String]) -> [String] { var v: [String] = []; for x in l where !x.isEmpty && !v.contains(x) { v.append(x) }; return v }
        let codes = uniques(enAttente.map(code))
        let noms = uniques(enAttente.map { nom($0).trimmingCharacters(in: .whitespacesAndNewlines) })
        var valides: [JSONValeur] = []
        for (colonne, valeurs) in [("code_barre", codes), ("nom", noms)] where !valeurs.isEmpty {
            if let r = try? await s.lignesAdmin("aliments_partages", [("select", champs), ("valide", "eq.true"), ("or", pasRetire), (colonne, "in." + ServeurSupabase.listeIn(valeurs))]) {
                valides += r.filter { $0["id"] != nil && !($0["id"]!.estNul) }
            }
        }
        var baseCodes: Set<String> = [], baseNoms: Set<String> = []
        let table = RechercheEnLigne.table
        let schema = SchemaAliments(colonnes: try? await s.colonnes(table))
        if !schema.vide, let colNom = schema.nom {
            for (colonne, valeurs) in [(schema.codeBarre, codes), (colNom, noms)] {
                guard let colonne, !valeurs.isEmpty else { continue }
                let r = (try? await s.lignesAdmin(table, [("select", schema.codeBarre.map { colNom + "," + $0 } ?? colNom), (colonne, "in." + ServeurSupabase.listeIn(valeurs))])) ?? []
                for x in r {
                    if let cb = schema.codeBarre, let v = x[cb], v.estVraiJS { baseCodes.insert(v.chaineJS.trimmingCharacters(in: .whitespacesAndNewlines)) }
                    if let v = x[colNom], v.estVraiJS { baseNoms.insert(Calculs.normaliserRecherche(v)) }
                }
            }
        }
        let idsAttente = Set(enAttente.map { $0["id"]!.chaineJS })
        let lignes = enAttente + valides.filter { !idsAttente.contains($0["id"]!.chaineJS) }
        var parent = Array(lignes.indices)
        func racine(_ i: Int) -> Int { var r = i; while parent[r] != r { r = parent[r] }; return r }
        var premier: [String: Int] = [:]
        for (i, a) in lignes.enumerated() {
            let cles = [code(a).isEmpty ? nil : "c:" + code(a), nom(a).isEmpty ? nil : "n:" + Calculs.normaliserRecherche(.texte(nom(a)))].compactMap { $0 }
            for k in cles {
                if let p = premier[k] { parent[racine(i)] = racine(p) } else { premier[k] = i }
            }
        }
        var ordre: [Int] = [], groupes: [Int: [JSONValeur]] = [:]
        for (i, a) in lignes.enumerated() {
            let r = racine(i)
            if groupes[r] == nil { ordre.append(r) }
            groupes[r, default: []].append(a)
        }
        var retirer: [JSONValeur] = [], codesAGarder: [(id: String, code: String)] = []
        func date(_ a: JSONValeur) -> String { a["cree_le"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? "" }
        for r in ordre {
            let g = groupes[r]!
            let attente = g.filter { !($0["valide"]?.estVraiJS ?? false) }.enumerated().sorted { x, y in
                date(x.element) != date(y.element) ? date(x.element).utf16.lexicographicallyPrecedes(date(y.element).utf16) : x.offset < y.offset
            }.map(\.element)
            if attente.isEmpty { continue }
            let dansBase = g.contains { a in (!code(a).isEmpty && baseCodes.contains(code(a))) || baseNoms.contains(Calculs.normaliserRecherche(.texte(nom(a)))) }
            if dansBase || g.contains(where: { $0["valide"]?.estVraiJS ?? false }) { retirer += attente; continue }
            if attente.count < 2 { continue }
            let garde = attente[0]
            retirer += attente.dropFirst()
            if code(garde).isEmpty, let c = attente.dropFirst().map(code).first(where: { !$0.isEmpty }) { codesAGarder.append((garde["id"]!.chaineJS, c)) }
        }
        if retirer.isEmpty { return 0 }
        try await s.modifierAdmin("aliments_partages", ["supprime": true, "supprime_par": .texte(qui), "supprime_le": .texte(ServeurSupabase.iso(maintenant))],
                                  [("id", "in." + ServeurSupabase.listeIn(retirer.map { $0["id"]!.chaineJS }))])
        for (id, c) in codesAGarder { _ = try? await s.modifierAdmin("aliments_partages", ["code_barre": .texte(c)], [("id", "eq." + id)]) }
        await s.adminConsigner("aliments_fusionnes", libelle: Admin.accord(retirer.count, "doublon fusionné", "doublons fusionnés"), detail: .texte(retirer.map(nom).joined(separator: ", ")))
        return retirer.count
    }

    /// Ajoute un aliment validé à la base commune (`insererDansBaseAliments`) : « existe » s'il y était déjà (même
    /// code-barres, ou même nom), « ajoute » sinon.
    @MainActor static func insererDansBase(_ s: ServeurSupabase, nom brut: String, code brutCode: String, kcal: Double, p: Double, c: Double, f: Double) async throws -> String {
        let table = RechercheEnLigne.table
        let sc = SchemaAliments(colonnes: try await s.colonnes(table))
        guard let colNom = sc.nom, let cle = sc.cle else { throw MessageAdmin("colonnes de la base d'aliments non reconnues") }
        let nom = brut.trimmingCharacters(in: .whitespacesAndNewlines)
        let code = brutCode.trimmingCharacters(in: .whitespacesAndNewlines)
        let norme = Calculs.normaliserRecherche(.texte(nom))
        if !code.isEmpty, let cb = sc.codeBarre {
            if let r = try? await s.lignesAdmin(table, [("select", cle), (cb, "eq." + code), ("limit", "1")]), !r.isEmpty { return "existe" }
        }
        let colonne = sc.recherche ?? colNom
        if let r = try? await s.lignesAdmin(table, [("select", cle), (colonne, "eq." + (sc.recherche != nil ? norme : nom)), ("limit", "1")]), !r.isEmpty { return "existe" }
        var ligne: [String: JSONValeur] = [:]
        let valeurCle = code.isEmpty ? "mc-" + String(decoding: Array(norme.replacingOccurrences(of: " ", with: "-").utf16.prefix(48)), as: UTF16.self) : code
        ligne[cle] = .texte(valeurCle)
        ligne[colNom] = .texte(nom)
        if let k = sc.kcal { ligne[k] = .nombre(kcal) }
        if let k = sc.prot { ligne[k] = .nombre(p) }
        if let k = sc.gluc { ligne[k] = .nombre(c) }
        if let k = sc.lip { ligne[k] = .nombre(f) }
        if let cb = sc.codeBarre, !code.isEmpty { ligne[cb] = .texte(code) }
        if let src = sc.source { ligne[src] = "perso" }
        try await s.insererAdmin(table, .objet(ligne))
        // La colonne de recherche est calculée par Postgres en principe ; restée vide, elle est remplie.
        if let r = sc.recherche {
            let v = try? await s.lignesAdmin(table, [("select", cle), (r, "eq." + norme), ("limit", "1")])
            if let v, v.isEmpty { _ = try? await s.modifierAdmin(table, [r: .texte(norme)], [(cle, "eq." + valeurCle)]) }
        }
        return "ajoute"
    }

    /// Retire de la recherche partagée un aliment passé dans la base (`retirerAlimentPartageTransfere`).
    @MainActor static func retirerTransfere(_ s: ServeurSupabase, id: String, email: String, maintenant: Double) async throws {
        let iso = JSONValeur.texte(ServeurSupabase.iso(maintenant))
        try await s.modifierAdmin("aliments_partages", ["valide": true, "valide_par": .texte(email), "valide_le": iso,
                                                         "supprime": true, "supprime_par": .texte("transfere_base:" + email), "supprime_le": iso], [("id", "eq." + id)])
    }
}

/// « Aliments » de l'Administration : à valider (créés par les utilisateurs), et la base commune.
@MainActor
@Observable
public final class ModeleAlimentsAdmin {
    public let admin: ModeleAdmin
    public var nom = ""
    public var createur = ""
    public var date = ""
    public private(set) var aliments: [AlimentAValider] = []
    public private(set) var message: String? = "Chargement…"
    public private(set) var anciensValides: [JSONValeur] = []
    /// La recherche dans la base commune.
    public var rechercheBase = ""
    public private(set) var base: [AlimentBase] = []
    public private(set) var usda: [AlimentBase] = []
    public private(set) var messageBase: String?
    @ObservationIgnored private var numeroBase = 0
    @ObservationIgnored private var numero = 0

    public init(admin: ModeleAdmin, createur: String = "") {
        self.admin = admin
        self.createur = createur
    }

    var application: Application { admin.application }
    var email: String { application.email.isEmpty ? "inconnu" : application.email }

    /// Ceux qui restent à valider (ni validés ni retirés).
    public var aValider: [AlimentAValider] { aliments.filter { $0.valide != true && $0.supprime != true } }

    public var compteur: String {
        let n = aValider.count
        return Admin.accord(n, "aliment") + " à valider" + (n >= 100 ? " — affine les filtres pour en voir davantage" : "")
    }

    /// Recharge la liste (`chargerAlimentsAdmin`) : fusion des doublons, filtres appliqués par le serveur, 100 au plus.
    public func charger() async {
        guard let s = try? await application.serveurAdmin() else { message = Admin.horsLigne; return }
        numero += 1
        let n = numero
        if aliments.isEmpty { message = "Chargement…" }
        await admin.fusionnerDoublons(s, force: true)
        func f(_ t: String) -> JSONValeur { let v = t.trimmingCharacters(in: .whitespacesAndNewlines); return v.isEmpty ? .nul : .texte(v) }
        do {
            let v = try await s.appeler("admin_aliments", ["p_createur": f(createur), "p_nom": f(nom), "p_date": f(date), "p_offset": 0, "p_limite": 100])
            var liste = (v.liste ?? []).map(AlimentAValider.init)
            await completerStatuts(&liste, s)
            guard n == numero else { return }
            aliments = liste
            message = aValider.isEmpty ? "Aucun aliment à valider." : nil
        } catch {
            guard n == numero else { return }
            message = "Erreur : " + Messages.compte(error)
        }
        await compterAnciens(s)
        await admin.recompterAValider()
    }

    /// `admin_aliments` ne rend pas forcément `valide` et `supprime` : relus à part.
    private func completerStatuts(_ liste: inout [AlimentAValider], _ s: ServeurSupabase) async {
        guard !liste.isEmpty, !liste.allSatisfy({ $0.valide != nil && $0.brut["supprime"] != nil }) else { return }
        guard let r = try? await s.lignesAdmin("aliments_partages", [("select", "id,valide,supprime"), ("id", "in." + ServeurSupabase.listeIn(liste.map(\.id)))]) else { return }
        let statut = r.reduce(into: [String: JSONValeur]()) { $0[$1["id"]?.chaineJS ?? ""] = $1 }
        for i in liste.indices {
            guard let st = statut[liste[i].id], var o = liste[i].brut.objet else { continue }
            o["valide"] = st["valide"] ?? .nul
            o["supprime"] = st["supprime"] ?? .nul
            liste[i].brut = .objet(o)
        }
    }

    private func compterAnciens(_ s: ServeurSupabase) async {
        let r = (try? await s.lignesAdmin("aliments_partages", [("select", "id,nom,kcal100,p100,c100,f100,code_barre,createur,supprime"), ("valide", "eq.true"), ("limit", "1000")])) ?? []
        anciensValides = r.filter { !($0["supprime"]?.estVraiJS ?? false) }
    }

    public var texteAnciens: String? {
        let n = anciensValides.count
        guard n > 0 else { return nil }
        return "Transférer dans la base " + (n > 1 ? "les \(n) aliments déjà validés" : "l’aliment déjà validé")
    }

    /// « Valider « Skyr » ? Il rejoint la base d'aliments commune, visible par tous les utilisateurs. »
    public func questionValider(_ a: AlimentAValider) -> String { "Valider « \(a.nom) » ?\n\nIl rejoint la base d'aliments commune, visible par tous les utilisateurs." }

    /// Valide un aliment (`validerAlimentPartage`) : il passe dans la base commune et quitte les aliments partagés.
    /// Rend ce qu'il faut dire (déjà dans la base, erreur), ou `nil`.
    public func valider(_ a: AlimentAValider) async -> String? {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        do {
            let resultat = try await AdminAliments.insererDansBase(s, nom: a.nom, code: a.codeBarre, kcal: a.kcal100, p: a.p100, c: a.c100, f: a.f100)
            try await AdminAliments.retirerTransfere(s, id: a.id, email: email, maintenant: application.horloge())
            application.recherche?.oublier()
            await s.adminConsigner("aliment_valide_vers_base", cible: a.id, libelle: a.nom,
                                   detail: ["createur": a.createur.map { .texte($0) } ?? .nul, "resultat": .texte(resultat), "kcal100": a.brut["kcal100"] ?? .nul, "p100": a.brut["p100"] ?? .nul,
                                            "c100": a.brut["c100"] ?? .nul, "f100": a.brut["f100"] ?? .nul, "code_barre": a.codeBarre.isEmpty ? .nul : .texte(a.codeBarre)])
            await charger()
            return resultat == "existe" ? "« \(a.nom) » était déjà dans la base d'aliments : le doublon partagé est retiré." : nil
        } catch let e as MessageAdmin {
            return "Validation impossible : " + e.texte + "\n\nAs-tu bien exécuté le dernier SQL (Administration › SQL) ?"
        } catch {
            return "Validation impossible : " + Messages.compte(error) + "\n\nAs-tu bien exécuté le dernier SQL (Administration › SQL) ?"
        }
    }

    /// Transfère dans la base les aliments validés avant ce fonctionnement (`transfererAnciensValides`).
    public func transfererAnciens() async -> String {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        var faits = 0, echecs = 0
        for a in anciensValides {
            do {
                _ = try await AdminAliments.insererDansBase(s, nom: a["nom"]?.chaineJS ?? "", code: a["code_barre"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? "",
                                                            kcal: MathJS.nombre(a["kcal100"], ou: 0), p: MathJS.nombre(a["p100"], ou: 0), c: MathJS.nombre(a["c100"], ou: 0), f: MathJS.nombre(a["f100"], ou: 0))
                try await AdminAliments.retirerTransfere(s, id: a["id"]?.chaineJS ?? "", email: email, maintenant: application.horloge())
                faits += 1
            } catch { echecs += 1 }
        }
        application.recherche?.oublier()
        await s.adminConsigner("aliments_valides_transferes", libelle: "\(faits) aliments")
        await charger()
        return Admin.accord(faits, "aliment transféré", "aliments transférés") + " dans la base." + (echecs > 0 ? " " + Admin.accord(echecs, "échec") + "." : "")
    }

    public func questionTransfert() -> String {
        "Transférer " + Admin.accord(anciensValides.count, "aliment déjà validé", "aliments déjà validés") + " dans la base d'aliments commune ?\n\nIls y restent visibles par tous et disparaissent des aliments partagés."
    }

    /// Les valeurs d'un aliment modifié, bornées comme sur le site (2 000 kcal, 200 g par macro).
    public struct Edition: Equatable, Sendable {
        public var nom: String
        public var code: String
        public var kcal: String, p: String, c: String, f: String
        public init(nom: String, code: String, kcal: Double, p: Double, c: Double, f: Double) {
            self.nom = nom; self.code = code
            self.kcal = JSONValeur.chaineJS(kcal).replacingOccurrences(of: ".", with: ",")
            self.p = JSONValeur.chaineJS(p).replacingOccurrences(of: ".", with: ",")
            self.c = JSONValeur.chaineJS(c).replacingOccurrences(of: ".", with: ",")
            self.f = JSONValeur.chaineJS(f).replacingOccurrences(of: ".", with: ",")
        }
        static func nombre(_ t: String, _ max: Double) -> Double {
            let n = Double(t.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) ?? .nan
            if !n.isFinite || n < 0 { return 0 }
            return Swift.min(n, max)
        }
        var valeurs: (kcal: Double, p: Double, c: Double, f: Double) { (Self.nombre(kcal, 2000), Self.nombre(p, 200), Self.nombre(c, 200), Self.nombre(f, 200)) }
    }

    /// Enregistre la modification d'un aliment à valider (`sauvegarderEditionAliment`).
    public func modifier(_ a: AlimentAValider, _ e: Edition) async -> String? {
        let nom = e.nom.trimmingCharacters(in: .whitespacesAndNewlines)
        if nom.isEmpty { return "Le nom ne peut pas être vide." }
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        let v = e.valeurs, code = e.code.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try await s.modifierAdmin("aliments_partages", ["nom": .texte(nom), "code_barre": .texte(code), "kcal100": .nombre(v.kcal), "p100": .nombre(v.p), "c100": .nombre(v.c), "f100": .nombre(v.f),
                                                             "modifie_par": .texte(email), "modifie_le": .texte(ServeurSupabase.iso(application.horloge()))], [("id", "eq." + a.id)])
        } catch { return "Modification impossible : " + Messages.compte(error) }
        application.renommerDansHistorique(ancienNom: a.nom, codes: [a.codeBarre, e.code], nouveauNom: nom, nouveauCode: e.code)
        func choix(_ o: JSONValeur) -> JSONValeur {
            var r: [String: JSONValeur] = [:]
            for k in ["nom", "code_barre", "kcal100", "p100", "c100", "f100"] {
                let x = o[k] ?? .nul
                if x.estNul { r[k] = "" } else if case .nombre = x { r[k] = x } else if k != "nom" && k != "code_barre", let n = Double(x.chaineJS) { r[k] = .nombre(n) } else { r[k] = x }
            }
            return .objet(r)
        }
        await s.adminConsigner("aliment_modifie", cible: a.id, libelle: nom, detail: ["createur": a.createur.map { .texte($0) } ?? .nul, "avant": choix(a.brut),
                                                                                       "apres": ["nom": .texte(nom), "code_barre": .texte(code), "kcal100": .nombre(v.kcal), "p100": .nombre(v.p), "c100": .nombre(v.c), "f100": .nombre(v.f)]])
        application.recherche?.oublier()
        await charger()
        return nil
    }

    public func questionSupprimer(_ a: AlimentAValider) -> String { "Supprimer « " + (a.nom.isEmpty ? "cet aliment" : a.nom) + " » ?\n\nIl disparaîtra de la recherche pour tous les utilisateurs." }

    /// Refuse un aliment (`supprimerAlimentPartage`) : retiré, mais la ligne reste, traçable.
    public func supprimer(_ a: AlimentAValider) async -> String? {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        do {
            try await s.modifierAdmin("aliments_partages", ["supprime": true, "supprime_par": .texte(email), "supprime_le": .texte(ServeurSupabase.iso(application.horloge()))], [("id", "eq." + a.id)])
        } catch { return "Suppression impossible : " + Messages.compte(error) }
        application.recherche?.oublier()
        await s.adminConsigner("aliment_supprime", cible: a.id, libelle: a.nom, detail: ["createur": a.createur.map { .texte($0) } ?? .nul])
        await charger()
        return nil
    }

    // MARK: La base commune

    /// Cherche dans la base commune (40 au plus) et dans USDA (`chercherBaseAlimentsAdmin`).
    public func chercherBase() async {
        numeroBase += 1
        let n = numeroBase
        let q = rechercheBase
        if q.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 { base = []; usda = []; messageBase = nil; return }
        guard let s = try? await application.serveurAdmin() else { messageBase = Admin.horsLigne; return }
        messageBase = "Recherche…"
        do {
            let table = RechercheEnLigne.table
            let sc = SchemaAliments(colonnes: try await s.colonnes(table))
            guard let colNom = sc.nom else { throw MessageAdmin("base d'aliments non reconnue") }
            let colonne = sc.recherche ?? colNom
            let mots = (sc.recherche != nil ? Calculs.normaliserRecherche(.texte(q)) : q.lowercased().trimmingCharacters(in: .whitespacesAndNewlines))
                .split(whereSeparator: { $0.isWhitespace }).map(String.init).prefix(4)
            async let lignes = s.lignesAdmin(table, [("select", "*"), ("limit", "40")] + mots.map { (colonne, "ilike.%" + $0 + "%") })
            async let trouvesUSDA = application.recherche?.usda(q) ?? []
            let l = try await lignes
            let u = await trouvesUSDA
            guard n == numeroBase else { return }
            base = l.map { r in
                func n(_ c: String?) -> Double { c.map { RechercheAliments.nombreSouple(r[$0]) } ?? 0 }
                return AlimentBase(cle: sc.cle.flatMap { r[$0] } ?? .nul, nom: r[colNom].map { $0.estNul ? "" : $0.chaineJS } ?? "", kcal100: n(sc.kcal), p100: n(sc.prot), c100: n(sc.gluc), f100: n(sc.lip),
                                   codeBarre: sc.codeBarre.flatMap { r[$0] }.flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "", perso: sc.source.flatMap { r[$0] } == .texte("perso"), modifiable: true)
            }
            usda = u.map { p in AlimentBase(cle: .nul, nom: p.nom, kcal100: p.nutriments["energy-kcal_100g"] ?? 0, p100: p.nutriments["proteins_100g"] ?? 0,
                                            c100: p.nutriments["carbohydrates_100g"] ?? 0, f100: p.nutriments["fat_100g"] ?? 0, codeBarre: "", perso: false, modifiable: false) }
            messageBase = nil
        } catch {
            guard n == numeroBase else { return }
            messageBase = "Recherche impossible : " + ((error as? MessageAdmin)?.texte ?? Messages.compte(error))
        }
    }

    /// « 130 kcal · P 2,7 · G 28 · L 0,3 (pour 100 g) · 3017760000017 ».
    public static func metaBase(_ a: AlimentBase) -> String {
        "\(Int(MathJS.arrondi(a.kcal100))) kcal · P " + JSONValeur.nombreFr(MathJS.arrondi(a.p100 * 10) / 10) + " · G " + JSONValeur.nombreFr(MathJS.arrondi(a.c100 * 10) / 10)
            + " · L " + JSONValeur.nombreFr(MathJS.arrondi(a.f100 * 10) / 10) + " (pour 100 g)" + (a.codeBarre.isEmpty ? "" : " · " + a.codeBarre)
    }

    public var titreBase: String {
        "Base d'aliments — \(base.count)" + (base.count >= 40 ? "+" : "") + " résultat" + (base.count > 1 ? "s" : "")
    }
    public var titreUSDA: String { "USDA (consultation) — " + Admin.accord(usda.count, "résultat") }

    /// Modifie un aliment de la base commune (`sauvegarderAlimentBase`).
    public func modifierBase(_ a: AlimentBase, _ e: Edition) async -> String? {
        let nom = e.nom.trimmingCharacters(in: .whitespacesAndNewlines)
        if nom.isEmpty { return "Le nom ne peut pas être vide." }
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        let v = e.valeurs, code = e.code.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let table = RechercheEnLigne.table
            let sc = SchemaAliments(colonnes: try await s.colonnes(table))
            guard let colNom = sc.nom, let cle = sc.cle else { throw MessageAdmin("base d'aliments non reconnue") }
            var maj: [String: JSONValeur] = [colNom: .texte(nom)]
            if let k = sc.kcal { maj[k] = .nombre(v.kcal) }
            if let k = sc.prot { maj[k] = .nombre(v.p) }
            if let k = sc.gluc { maj[k] = .nombre(v.c) }
            if let k = sc.lip { maj[k] = .nombre(v.f) }
            if let k = sc.codeBarre { maj[k] = code.isEmpty ? .nul : .texte(code) }
            if let r = sc.recherche { maj[r] = .texte(Calculs.normaliserRecherche(.texte(nom))) }
            do { try await s.modifierAdmin(table, .objet(maj), [(cle, "eq." + a.cle.chaineJS)]) } catch {
                // Une colonne de recherche calculée par Postgres ne s'écrit pas : sans elle.
                guard let r = sc.recherche else { throw error }
                maj[r] = nil
                try await s.modifierAdmin(table, .objet(maj), [(cle, "eq." + a.cle.chaineJS)])
            }
        } catch {
            return "Modification impossible : " + ((error as? MessageAdmin)?.texte ?? Messages.compte(error))
        }
        application.recherche?.oublier()
        application.renommerDansHistorique(ancienNom: a.nom, codes: [a.codeBarre, e.code], nouveauNom: nom, nouveauCode: e.code)
        await s.adminConsigner("aliment_base_modifie", cible: a.cle.chaineJS, libelle: nom, detail: [
            "avant": ["nom": .texte(a.nom), "code_barre": .texte(a.codeBarre), "kcal100": .nombre(a.kcal100), "p100": .nombre(a.p100), "c100": .nombre(a.c100), "f100": .nombre(a.f100)],
            "apres": ["nom": .texte(nom), "code_barre": .texte(code), "kcal100": .nombre(v.kcal), "p100": .nombre(v.p), "c100": .nombre(v.c), "f100": .nombre(v.f)]])
        await chercherBase()
        return nil
    }

    public func questionSupprimerBase(_ a: AlimentBase) -> String { "Supprimer « \(a.nom) » de la base d'aliments ?\n\nIl disparaît de la recherche pour tous. Les repas déjà notés ne changent pas." }

    /// Supprime un aliment de la base commune (`supprimerAlimentBase`).
    public func supprimerBase(_ a: AlimentBase) async -> String? {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        do {
            let sc = SchemaAliments(colonnes: try await s.colonnes(RechercheEnLigne.table))
            guard let cle = sc.cle else { throw MessageAdmin("base d'aliments non reconnue") }
            try await s.effacerAdmin(RechercheEnLigne.table, [(cle, "eq." + a.cle.chaineJS)])
        } catch { return "Suppression impossible : " + ((error as? MessageAdmin)?.texte ?? Messages.compte(error)) }
        application.recherche?.oublier()
        await s.adminConsigner("aliment_base_supprime", cible: a.cle.chaineJS, libelle: a.nom, detail: ["avant": ["nom": .texte(a.nom), "code_barre": .texte(a.codeBarre), "kcal100": .nombre(a.kcal100),
                                                                                                                  "p100": .nombre(a.p100), "c100": .nombre(a.c100), "f100": .nombre(a.f100)]])
        await chercherBase()
        return nil
    }
}

/// « Analyser les doublons d'aliments » (Maintenance) : toute la base et les aliments partagés.
@MainActor
@Observable
public final class ModeleDoublonsAdmin {
    public let admin: ModeleAdmin
    public private(set) var etat = "Lecture des aliments…"
    public private(set) var groupes: [GroupeDoublons] = []
    public private(set) var base = 0
    public private(set) var partages = 0
    /// La base a une clé : ses lignes peuvent être effacées.
    public private(set) var cle = false
    public private(set) var lu = false

    public init(admin: ModeleAdmin) { self.admin = admin }

    var application: Application { admin.application }

    /// Lit tout (`lireAlimentsPourDoublons`) et analyse.
    public func analyser() async {
        guard let s = try? await application.serveurAdmin() else { etat = "Réservé à l'administrateur connecté."; return }
        etat = "Lecture des aliments…"
        do {
            var lignes: [LigneDoublon] = []
            let table = RechercheEnLigne.table
            let sc = SchemaAliments(colonnes: try await s.colonnes(table))
            var nbBase = 0, nbPartages = 0
            if !sc.vide, let colNom = sc.nom {
                var de = 0
                while de < 100_000 {
                    let page = try await s.lignesAdmin(table, [("select", "*"), ("limit", "1000"), ("offset", String(de))])
                    for a in page {
                        let nom = (a[colNom].map { $0.estNul ? "" : $0.chaineJS } ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        if nom.isEmpty { continue }
                        func n(_ c: String?) -> Double { c.map { RechercheAliments.nombreSouple(a[$0]) } ?? 0 }
                        lignes.append(LigneDoublon(table: "base", cle: sc.cle.flatMap { a[$0] } ?? .nul, nom: nom,
                                                   code: sc.codeBarre.flatMap { a[$0] }.map { ($0.estNul ? "" : $0.chaineJS).trimmingCharacters(in: .whitespacesAndNewlines) } ?? "",
                                                   kcal: n(sc.kcal), p: n(sc.prot), c: n(sc.gluc), f: n(sc.lip), valide: nil, creeLe: ""))
                        nbBase += 1
                    }
                    etat = "Lecture de la base d'aliments… " + JSONValeur.nombreFr(Double(nbBase), decimales: 0)
                    if page.count < 1000 { break }
                    de += 1000
                }
            }
            var de = 0
            while de < 100_000 {
                let page = try await s.lignesAdmin("aliments_partages", [("select", "id,nom,kcal100,p100,c100,f100,code_barre,valide,supprime,cree_le"), ("or", "(supprime.is.null,supprime.eq.false)"),
                                                                         ("limit", "1000"), ("offset", String(de))])
                for a in page {
                    let nom = (a["nom"].map { $0.estNul ? "" : $0.chaineJS } ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    if nom.isEmpty || a["supprime"] == .bool(true) { continue }
                    lignes.append(LigneDoublon(table: "partage", cle: a["id"] ?? .nul, nom: nom, code: (a["code_barre"].map { $0.estNul ? "" : $0.chaineJS } ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                                               kcal: RechercheAliments.nombreSouple(a["kcal100"]), p: RechercheAliments.nombreSouple(a["p100"]), c: RechercheAliments.nombreSouple(a["c100"]),
                                               f: RechercheAliments.nombreSouple(a["f100"]), valide: a["valide"] != .bool(false), creeLe: a["cree_le"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? ""))
                    nbPartages += 1
                }
                etat = "Lecture des aliments partagés… " + JSONValeur.nombreFr(Double(nbPartages), decimales: 0)
                if page.count < 1000 { break }
                de += 1000
            }
            groupes = AdminAliments.analyser(lignes)
            base = nbBase
            partages = nbPartages
            cle = sc.cle != nil
            lu = true
            etat = resume
        } catch {
            etat = "Analyse impossible : " + Messages.compte(error)
        }
    }

    public var resume: String {
        let enTrop = groupes.reduce(0) { $0 + $1.lignes.count - 1 }
        return Admin.accord(base, "aliment", "aliments") + " dans la base, " + Admin.accord(partages, "aliment partagé", "aliments partagés") + ". "
            + (groupes.isEmpty ? "Aucun doublon." : Admin.accord(groupes.count, "famille de doublons", "familles de doublons") + ", " + Admin.accord(enTrop, "ligne en trop", "lignes en trop") + ".")
    }

    public var surs: [LigneDoublon] { AdminAliments.aRetirer(groupes) }
    public var texteFusion: String { "Fusionner les doublons aux mêmes valeurs (" + Admin.accord(surs.count, "ligne retirée", "lignes retirées") + ")" }
    public static let noteFusion = "Un aliment est gardé par famille. Restent à retirer à la main : les valeurs différentes, les noms seulement proches dans la base d'aliments et les codes-barres différents."

    public func familles() -> [(titre: String, groupes: [GroupeDoublons])] {
        AdminAliments.familles(groupes).map { f in
            (f.titre + " — " + Admin.accord(f.groupes.count, "famille", "familles") + ", " + Admin.accord(f.groupes.reduce(0) { $0 + $1.lignes.count - 1 }, "en trop", "en trop"), f.groupes)
        }
    }

    /// Une ligne peut-elle être retirée à la main ? (pas la gardée ; une ligne de la base seulement si elle a une clé)
    public func retirable(_ l: LigneDoublon, dans g: GroupeDoublons) -> Bool { l != g.lignes.first && (l.table == "partage" || cle) }

    /// L'avertissement d'une ligne dont le code-barres ne vit nulle part ailleurs dans la famille.
    public func avertissement(_ l: LigneDoublon, dans g: GroupeDoublons) -> String {
        !l.code.isEmpty && !g.lignes.contains(where: { $0 != l && $0.code == l.code }) ? "Son code-barres (\(l.code)) ne sera plus reconnu au scan." : ""
    }

    /// La confirmation avant de retirer.
    public func question(_ lignes: [LigneDoublon], quoi: String, avertissement: String) -> String? {
        let p = lignes.filter { $0.table == "partage" && !$0.cle.estNul }.count
        let b = cle ? lignes.filter { $0.table == "base" && !$0.cle.estNul }.count : 0
        if p == 0 && b == 0 { return nil }
        return "Retirer " + quoi + " ?\n\n" + [p > 0 ? Admin.accord(p, "aliment partagé retiré (récupérable)", "aliments partagés retirés (récupérables)") : "",
                                               b > 0 ? Admin.accord(b, "ligne effacée de la base d’aliments", "lignes effacées de la base d’aliments") : ""].filter { !$0.isEmpty }.joined(separator: ", ")
            + ".\n" + (avertissement.isEmpty ? "" : avertissement + "\n") + "Les repas déjà notés ne changent pas."
    }

    /// Retire des lignes (`retirerDoublons`) : partagées → retirées (récupérables), base → effacées. Seules les
    /// lignes que le serveur dit avoir touchées quittent le rapport.
    public func retirer(_ lignes: [LigneDoublon]) async -> String? {
        guard let s = try? await application.serveurAdmin() else { return Admin.horsLigne }
        let partagesARetirer = lignes.filter { $0.table == "partage" && !$0.cle.estNul }
        let baseARetirer = cle ? lignes.filter { $0.table == "base" && !$0.cle.estNul } : []
        var faits: Set<String> = []
        var echec: String?
        do {
            let qui = "doublon (" + (application.email.isEmpty ? "admin" : application.email) + ")"
            var i = 0
            while i < partagesARetirer.count {
                let lot = partagesARetirer[i..<min(i + 200, partagesARetirer.count)]
                let r = try await s.modifierAdmin("aliments_partages", ["supprime": true, "supprime_par": .texte(qui), "supprime_le": .texte(ServeurSupabase.iso(application.horloge()))],
                                                  [("id", "in." + ServeurSupabase.listeIn(lot.map { $0.cle.chaineJS }))], rendre: "id")
                r.forEach { faits.insert("partage:" + ($0["id"]?.chaineJS ?? "")) }
                i += 200
            }
            if !baseARetirer.isEmpty {
                let sc = SchemaAliments(colonnes: try await s.colonnes(RechercheEnLigne.table))
                guard let colCle = sc.cle else { throw MessageAdmin("base d'aliments non reconnue") }
                var j = 0
                while j < baseARetirer.count {
                    let lot = baseARetirer[j..<min(j + 200, baseARetirer.count)]
                    let r = try await s.effacerAdmin(RechercheEnLigne.table, [(colCle, "in." + ServeurSupabase.listeIn(lot.map { $0.cle.chaineJS }))], rendre: colCle)
                    r.forEach { faits.insert("base:" + ($0[colCle]?.chaineJS ?? "")) }
                    j += 200
                }
            }
        } catch { echec = (error as? MessageAdmin)?.texte ?? Messages.compte(error) }
        let retirees = lignes.filter { faits.contains($0.id) }
        if !retirees.isEmpty {
            application.recherche?.oublier()
            groupes = groupes.map { g in GroupeDoublons(type: g.type, lignes: g.lignes.filter { !faits.contains($0.id) }, identiques: g.identiques) }
                .filter { $0.lignes.count > 1 }
                .map { g in GroupeDoublons(type: g.type, lignes: g.lignes, identiques: g.lignes.allSatisfy { AdminAliments.valeursProches($0, g.lignes[0]) }) }
            partages -= retirees.filter { $0.table == "partage" }.count
            base -= retirees.filter { $0.table == "base" }.count
            await s.adminConsigner("aliments_fusionnes", libelle: Admin.accord(retirees.count, "doublon retiré", "doublons retirés"), detail: .texte(retirees.prefix(40).map(\.nom).joined(separator: ", ")))
        }
        etat = resume
        let restees = partagesARetirer.count + baseARetirer.count - retirees.count
        if echec != nil || restees > 0 {
            return (retirees.isEmpty ? "" : Admin.accord(retirees.count, "ligne retirée", "lignes retirées") + ", ") + Admin.accord(restees, "ligne non retirée", "lignes non retirées") + " : "
                + (echec ?? "la base a refusé la modification (droits d’administration).")
        }
        return nil
    }
}
