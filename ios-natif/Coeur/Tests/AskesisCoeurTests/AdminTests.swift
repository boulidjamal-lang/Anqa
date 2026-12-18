import XCTest
@testable import AskesisCoeur

/// L'Administration du cœur Swift est celle de l'appli web (Tests/generer-admin.js) : « il y a … », noms et étiquettes
/// des comptes, liste filtrée et triée, erreurs regroupées et leur résumé, détail du journal, doublons d'aliments,
/// fichier importé.
final class AdminTests: XCTestCase {
    private func releve() throws -> JSONValeur {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "admin", withExtension: "json", subdirectory: "Vecteurs"))
        return try JSONValeur(donnees: Data(contentsOf: url))
    }

    private func fuseau(_ v: JSONValeur) -> TimeZone { TimeZone(identifier: v["fuseau"]?.texte ?? "UTC") ?? TimeZone(identifier: "UTC")! }

    func testIlYA() throws {
        let v = try releve()
        let maintenant = MathJS.nombre(v["maintenant"], ou: 0), tz = fuseau(v)
        for c in v["depuis"]?.liste ?? [] {
            XCTAssertEqual(Admin.depuis(c["t"], maintenant: maintenant, fuseau: tz), c["attendu"]?.texte, "\(c["t"] ?? .nul)")
        }
        for c in v["versions"]?.liste ?? [] {
            let s = c["v"]?.texte ?? ""
            XCTAssertEqual(Admin.libelleVersion(s, court: true), c["court"]?.texte, s)
            XCTAssertEqual(Admin.libelleVersion(s, court: false), c["long"]?.texte, s)
        }
    }

    func testLesComptes() throws {
        let v = try releve()
        let maintenant = MathJS.nombre(v["maintenant"], ou: 0)
        for (k, cas) in (v["comptes"]?.liste ?? []).enumerated() {
            let comptes = (cas["comptes"]?.liste ?? []).map { l -> CompteAdmin in
                var c = CompteAdmin(ligne: l)!
                c.pseudo = l["pseudo"]?.texte
                return c
            }
            let moi = cas["moi"]?.texte ?? ""
            XCTAssertEqual(comptes.map(\.nom), (cas["noms"]?.liste ?? []).compactMap(\.texte), "cas \(k) : noms")
            XCTAssertEqual(comptes.map { Admin.estInactif($0, maintenant: maintenant) }, (cas["inactifs"]?.liste ?? []).compactMap(\.bool), "cas \(k) : inactifs")
            let signales = (cas["signales"]?.objet ?? [:]).mapValues { Int(MathJS.nombre($0, ou: 0)) }
            let enSeance = Set((cas["enSeance"]?.liste ?? []).compactMap(\.texte))
            for (i, c) in comptes.enumerated() {
                let e = Admin.etiquette(c, moi: c.id == moi, signalements: signales[c.id] ?? 0, enSeance: enSeance, maintenant: maintenant)
                let attendu = cas["etiquettes"]?.liste?[i]
                XCTAssertEqual(e.texte, attendu?["texte"]?.texte, "cas \(k), compte \(i) : étiquette")
                let sorte: String
                switch e {
                case .inactif, .depuis: sorte = "droite"
                case .signale: sorte = "alerte"
                case .suspendu: sorte = "attention"
                case .enSeance: sorte = "direct"
                default: sorte = ""
                }
                XCTAssertEqual(sorte, attendu?["sorte"]?.texte, "cas \(k), compte \(i) : sorte d'étiquette")
            }
            // La liste : le filtre, la recherche, le tri, les six premiers ou tous.
            let filtre = FiltreComptes(rawValue: cas["filtre"]?.texte ?? "tous") ?? .tous
            let recherche = cas["recherche"]?.texte ?? ""
            let retenus = Admin.comptesRetenus(comptes, filtre: filtre, recherche: recherche, moi: moi, maintenant: maintenant)
            let toutVoir = cas["complete"] == .bool(true) || !recherche.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || filtre != .tous
            let montres = toutVoir ? retenus : Array(retenus.prefix(Admin.comptesMontres))
            XCTAssertEqual(montres.map(\.id), (cas["montres"]?.liste ?? []).compactMap(\.texte), "cas \(k) : comptes montrés")
            XCTAssertEqual(montres.count < retenus.count ? "Voir les \(retenus.count) comptes" : nil, cas["voir"]?.texte, "cas \(k) : voir tout")
            let etat = comptes.isEmpty ? "Aucun compte trouvé." : retenus.isEmpty ? "Aucun compte ne correspond." : ""
            XCTAssertEqual(etat, cas["etat"]?.texte, "cas \(k) : phrase")
        }
    }

    func testLesErreurs() throws {
        let v = try releve()
        let maintenant = MathJS.nombre(v["maintenant"], ou: 0), tz = fuseau(v)
        let ids = ["c0-0000-4000-8000-000000000000", "c1-0000-4000-8000-000000000001", "c2-0000-4000-8000-000000000002"]
        var comptes: [String: CompteAdmin] = [:]
        for (i, id) in ids.enumerated() { comptes[id] = CompteAdmin(id: id, email: "compte\(i)@exemple.fr", pseudo: i == 1 ? "tom_fit" : nil) }
        for (k, cas) in (v["erreurs"]?.liste ?? []).enumerated() {
            let lignes = cas["lignes"]?.liste ?? []
            let groupes = Admin.groupesErreurs(lignes)
            let attendus = cas["groupes"]?.liste ?? []
            XCTAssertEqual(groupes.map(\.type), attendus.compactMap { $0["type"]?.texte }, "cas \(k) : sortes")
            XCTAssertEqual(groupes.map(\.message), attendus.compactMap { $0["message"]?.texte }, "cas \(k) : messages")
            XCTAssertEqual(groupes.map { $0.ouvertes.map { $0["id"]?.chaineJS ?? "" } }, attendus.map { ($0["ouvertes"]?.liste ?? []).map(\.chaineJS) }, "cas \(k) : occurrences")
            XCTAssertEqual(Admin.resumeErreurs(lignes, maintenant: maintenant, fuseau: tz), cas["resume"]?.texte, "cas \(k) : résumé")
            if let g = groupes.first { XCTAssertEqual(Admin.detailErreurs(g, comptes: comptes, fuseau: tz), cas["detail"]?.texte, "cas \(k) : détail copié") }
        }
    }

    func testLeJournal() throws {
        let v = try releve()
        let tz = fuseau(v)
        let comptes = ["c0-0000-4000-8000-000000000000": CompteAdmin(id: "c0-0000-4000-8000-000000000000", email: "lea@exemple.fr")]
        for (k, cas) in (v["journal"]?.liste ?? []).enumerated() {
            let brut = cas["entree"] ?? .nul
            let e = EntreeJournal(id: "\(k)", brut: brut, origine: brut["origine"]?.texte ?? "admin")
            let lignes = Admin.lignesDetail(e, comptes: comptes, fuseau: tz)
            let attendues = (cas["lignes"]?.liste ?? []).map { ($0.liste?[0].texte ?? "", $0.liste?[1].texte ?? "") }
            XCTAssertEqual(lignes.map(\.0), attendues.map(\.0), "cas \(k) : libellés")
            XCTAssertEqual(lignes.map(\.1), attendues.map(\.1), "cas \(k) : valeurs")
            XCTAssertEqual(Admin.dateJournal(Admin.millisecondes(brut["fait_le"]), fuseau: tz), cas["date"]?.texte, "cas \(k) : date")
            XCTAssertEqual(Admin.libelleAction(e.action), cas["titre"]?.texte, "cas \(k) : titre")
        }
    }

    func testLesDoublonsDAliments() throws {
        let v = try releve()
        for (k, cas) in (v["doublons"]?.liste ?? []).enumerated() {
            let lignes = (cas["lignes"]?.liste ?? []).map { l in
                LigneDoublon(table: l["table"]?.texte ?? "", cle: l["id"] ?? .nul, nom: l["nom"]?.texte ?? "", code: l["code"]?.texte ?? "",
                             kcal: MathJS.nombre(l["kcal"], ou: 0), p: MathJS.nombre(l["p"], ou: 0), c: MathJS.nombre(l["c"], ou: 0), f: MathJS.nombre(l["f"], ou: 0),
                             valide: l["valide"]?.bool, creeLe: l["cree_le"]?.texte ?? "")
            }
            XCTAssertEqual(lignes.map { AdminAliments.cleProche($0.nom) }, (cas["cles"]?.liste ?? []).compactMap(\.texte), "cas \(k) : clés proches")
            let groupes = AdminAliments.analyser(lignes)
            let attendus = cas["groupes"]?.liste ?? []
            XCTAssertEqual(groupes.map(\.type), attendus.compactMap { $0["type"]?.texte }, "cas \(k) : sortes de familles")
            XCTAssertEqual(groupes.map(\.identiques), attendus.compactMap { $0["identiques"]?.bool }, "cas \(k) : valeurs identiques")
            XCTAssertEqual(groupes.map { $0.lignes.map(\.id) }, attendus.map { ($0["lignes"]?.liste ?? []).compactMap(\.texte) }, "cas \(k) : lignes et ordre")
            XCTAssertEqual(AdminAliments.aRetirer(groupes).map(\.id), (cas["aRetirer"]?.liste ?? []).compactMap(\.texte), "cas \(k) : à retirer")
        }
    }

    func testUnFichierImporte() throws {
        let v = try releve()
        for (k, cas) in (v["import"]?.liste ?? []).enumerated() {
            let app = cas["appData"]
            XCTAssertEqual(Admin.structureValide(app), cas["valide"]?.bool, "cas \(k) : structure")
            guard let assainies = cas["assainies"]?.objet, let jours = app?.objet else { continue }
            for (jour, attendue) in assainies {
                XCTAssertEqual(Admin.assainirJourneeImport(jours[jour] ?? .nul).canonique, attendue.canonique, "cas \(k), \(jour)")
            }
        }
    }

    /// Les dates du serveur : avec ou sans fraction, décalage ou « Z », sans heure.
    func testLesDatesDuServeur() {
        XCTAssertEqual(Admin.dateISO("2026-12-08T10:15:00Z"), 1_796_724_900_000)
        XCTAssertEqual(Admin.dateISO("2026-12-08T10:15:00.123456+00:00") ?? 0, 1_796_724_900_123.456, accuracy: 0.001)
        XCTAssertEqual(Admin.dateISO("2026-12-08 12:15:00+02"), 1_796_724_900_000)
        XCTAssertEqual(Admin.dateISO("2026-12-08"), 1_796_688_000_000)
        XCTAssertNil(Admin.dateISO("demain"))
    }

    /// Une liste « in » : entre guillemets ce qui contient une virgule ou une parenthèse.
    func testLaListeIn() {
        XCTAssertEqual(ServeurSupabase.listeIn(["a", "b, c", "d(e)", "f\"g"]), "(a,\"b, c\",\"d(e)\",\"f\\\"g\")")
        XCTAssertEqual(FauxSupabase.valeursIn("a,\"b, c\",\"d(e)\",\"f\\\"g\""), ["a", "b, c", "d(e)", "f\"g"])
    }
}
