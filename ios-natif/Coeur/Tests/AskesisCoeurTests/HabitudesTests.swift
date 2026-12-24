import XCTest
@testable import AskesisCoeur

/// Ce qu'on a l'habitude de manger, comme l'appli web le tire des repas notés (Tests/generer-habitudes.js) : « Déjà
/// mangé », les habituels de chaque repas, les repas à reprendre, une portion à une autre quantité.
final class HabitudesTests: XCTestCase {
    private static var lu: JSONValeur?

    private func releve() throws -> JSONValeur {
        if let r = HabitudesTests.lu { return r }
        let url = try XCTUnwrap(Bundle.module.url(forResource: "habitudes", withExtension: "json", subdirectory: "Vecteurs"))
        let r = try JSONValeur(donnees: Data(contentsOf: url))
        HabitudesTests.lu = r
        return r
    }

    private func mondes() throws -> [JSONValeur] {
        let m = try XCTUnwrap(releve()["mondes"]?.liste)
        XCTAssertGreaterThanOrEqual(m.count, 40)
        return m
    }

    static func nomsParCode(_ monde: JSONValeur) -> [(code: String, nom: String)] {
        (monde["nomsParCode"]?.liste ?? []).map { (code: $0.liste?.first?.texte ?? "", nom: $0.liste?.last?.chaineJS ?? "") }
    }

    private func habitudes(_ monde: JSONValeur) -> Habitudes {
        Habitudes(journees: monde["journees"]?.objet ?? [:], profil: monde["profil"]?.objet ?? [:], nomsParCode: HabitudesTests.nomsParCode(monde))
    }

    /// Un aliment connu, sous la forme où l'appli web le rend.
    private func formeWeb(_ e: AlimentConnu) -> JSONValeur {
        var o: [String: JSONValeur] = [
            "cle": .texte(e.cle), "nom": .texte(e.nom), "fois": .nombre(Double(e.fois)), "repas": .objet(e.repas.mapValues { .nombre(Double($0)) }),
            "dernierJour": .texte(e.dernierJour), "dernier": e.dernier, "derniers": .objet(e.derniers), "joursRepas": .objet(e.joursRepas.mapValues { .texte($0) }),
            "grammes": .nombre(e.grammes), "kcal100": .nombre(e.kcal100), "p100": .nombre(e.p100), "c100": .nombre(e.c100), "f100": .nombre(e.f100)
        ]
        if let u = e.unite { o["unite"] = u }
        if let c = e.code { o["code"] = .texte(c) }
        return .objet(o)
    }

    func testCeQuiADejaEteMange() throws {
        var aliments = 0, egalites = 0
        for m in try mondes() {
            let attendu = try XCTUnwrap(m["historique"]?.liste)
            let rendu = habitudes(m).aliments
            XCTAssertEqual(rendu.map(\.cle), attendu.map { $0["cle"]?.texte ?? "?" }, "compte \(m["graine"]?.canonique ?? "?") : l'ordre")
            for (r, a) in zip(rendu, attendu) {
                XCTAssertEqual(formeWeb(r).canonique, a.canonique, "compte \(m["graine"]?.canonique ?? "?"), « \(r.cle) »")
            }
            aliments += attendu.count
            for (a, b) in zip(attendu, attendu.dropFirst()) where a["fois"] == b["fois"] && a["dernierJour"] == b["dernierJour"] { egalites += 1 }
        }
        XCTAssertGreaterThan(aliments, 400)
        XCTAssertGreaterThan(egalites, 50, "des aliments à égalité parfaite, pour que l'ordre entre eux soit vérifié")
    }

    func testLesHabituelsDeChaqueRepas() throws {
        var listes = 0, duRepas = 0
        for m in try mondes() {
            let h = habitudes(m)
            for (repas, attendu) in m["habituels"]?.objet ?? [:] {
                let (titre, liste) = h.habituels(repas: repas, n: 12)
                XCTAssertEqual(titre, attendu["titre"]?.texte, "compte \(m["graine"]?.canonique ?? "?"), \(repas)")
                XCTAssertEqual(liste.map(\.cle), (attendu["cles"]?.liste ?? []).map { $0.texte ?? "?" }, "compte \(m["graine"]?.canonique ?? "?"), \(repas)")
                listes += 1
                if titre.hasPrefix("Souvent") { duRepas += 1 }
            }
        }
        XCTAssertGreaterThan(listes, 150)
        XCTAssertGreaterThan(duRepas, 80)
    }

    func testLesRepasAReprendre() throws {
        var trouves = 0
        for m in try mondes() {
            let h = habitudes(m)
            for (repas, vues) in m["reprises"]?.objet ?? [:] {
                for v in vues.liste ?? [] {
                    let rendu = h.repasAReprendre(repas, jour: v["jour"]?.texte ?? "", n: Int(v["n"]?.nombre ?? 3))
                    let forme = JSONValeur.liste(rendu.map { ["date": .texte($0.date), "aliments": .liste($0.aliments)] })
                    XCTAssertEqual(forme.canonique, v["rendu"]?.canonique, "compte \(m["graine"]?.canonique ?? "?"), \(repas), vu du \(v["jour"]?.texte ?? "?")")
                    trouves += rendu.count
                }
            }
        }
        XCTAssertGreaterThan(trouves, 200)
    }

    func testUnAlimentAUneAutreQuantite() throws {
        var cas = 0, recettes = 0
        for m in try mondes() {
            for c in m["quantites"]?.liste ?? [] {
                let ref = try XCTUnwrap(c["ref"])
                XCTAssertEqual(Habitudes.aLaQuantite(ref, c["q"]?.nombre ?? .nan).canonique, c["rendu"]?.canonique, c.canonique)
                cas += 1
                if ref["ingredients"] != nil { recettes += 1 }
            }
        }
        XCTAssertGreaterThan(cas, 200)
        XCTAssertGreaterThan(recettes, 5)
    }

    func testLesQuantitesProposeesEtLePas() throws {
        let seules = try XCTUnwrap(releve()["seules"])
        let autour = try XCTUnwrap(seules["autour"]?.liste), pas = try XCTUnwrap(seules["pas"]?.liste)
        XCTAssertGreaterThanOrEqual(autour.count, 20)
        for c in autour {
            XCTAssertEqual(Habitudes.quantitesAutour(c["q"]?.nombre ?? .nan), (c["rendu"]?.liste ?? []).map { $0.nombre ?? .nan }, c.canonique)
        }
        for c in pas {
            XCTAssertEqual(Habitudes.pas(c["q"]?.nombre ?? .nan, unite: c["unite"]?.texte ?? "g"), c["rendu"]?.nombre, c.canonique)
        }
    }

    /// « Modifier les valeurs » : la saisie détaillée s'ouvre remplie comme celle de l'appli web (le nom, la quantité
    /// réglée, les valeurs pour 100 g de la dernière fois, l'unité, le code-barres).
    func testLaSaisieDetailleeRemplie() throws {
        var cas = 0, sansCalories = 0, avecCode = 0, enMl = 0
        for m in try mondes() {
            let parCle = Dictionary(habitudes(m).aliments.map { ($0.cle, $0) }, uniquingKeysWith: { a, _ in a })
            for c in m["saisies"]?.liste ?? [] {
                let e = try XCTUnwrap(parCle[c["cle"]?.texte ?? ""], c.canonique)
                var p = Portion(e, repas: c["repas"]?.texte ?? "")
                p.choisir(c["q"]?.nombre ?? 0)
                let s = p.saisie
                let ou = "compte \(m["graine"]?.canonique ?? "?"), « \(e.cle) »"
                XCTAssertEqual(s.nom, c["nom"]?.texte, ou)
                XCTAssertEqual(s.unite, c["unite"]?.texte, ou)
                XCTAssertEqual(s.code.texte, c["code"]?.texte, ou)
                for (champ, cle) in [(s.quantite, "quantite"), (s.kcal100, "kcal100"), (s.proteines100, "p100"), (s.glucides100, "c100"), (s.lipides100, "f100"),
                                     (s.fibres100, "fib100"), (s.sucres100, "suc100"), (s.sel100, "sel100"), (s.grasSatures100, "ags100")] {
                    XCTAssertEqual(champ.replacingOccurrences(of: ",", with: "."), c[cle]?.texte, ou + " : \(cle)")
                }
                cas += 1
                if s.kcal100.isEmpty { sansCalories += 1 }
                if s.code.estVraiJS { avecCode += 1 }
                if s.unite == "ml" { enMl += 1 }
            }
        }
        XCTAssertGreaterThan(cas, 150)
        XCTAssertGreaterThan(sansCalories, 8)
        XCTAssertGreaterThan(avecCode, 30)
        XCTAssertGreaterThan(enMl, 20)
    }

    // MARK: La feuille « Ajouter », geste par geste

    /// L'app connectée au compte d'un relevé : ses journées et son profil sont ceux que l'appli web avait.
    @MainActor
    private func app(_ monde: JSONValeur, dossier: URL) async -> Application {
        let faux = FauxSupabase()
        await faux.ajouterCompte("habitudes@exemple.test", "mot-de-passe-du-banc", id: "u1")
        var profil = monde["profil"]?.objet ?? [:]
        profil["maj"] = 10
        await faux.poser("profil", [["utilisateur": "u1", "donnees": .objet(profil), "maj": 10]])
        await faux.poser("journees", (monde["journees"]?.objet ?? [:]).map { ["utilisateur": "u1", "jour": .texte($0.key), "donnees": $0.value, "maj": 10] })
        var r = Reglages(serveur: URL(string: "https://banc.invalid")!, clePublique: "cle-publique", dossier: dossier)
        r.delaiEnvoi = .seconds(3600)   // rien ne part pendant les gestes : seules les règles de la feuille sont jugées
        let a = Application(reglages: r, transport: faux, garde: nil, maintenant: { 1_796_724_000 })
        let jour = monde["aujourdHui"]?.texte ?? ""
        a.aujourdHui = { jour }
        let refus = await a.connecter(email: "habitudes@exemple.test", motDePasse: "mot-de-passe-du-banc")
        XCTAssertNil(refus)
        // Les noms retenus par code-barres sont ceux de l'appareil pour ce compte : posés une fois le compte ouvert.
        a.nomsParCode = HabitudesTests.nomsParCode(monde)
        return a
    }

    private func sansVersion(_ v: [String: JSONValeur]) -> String {
        var o = v
        o["maj"] = nil
        return JSONValeur.objet(o).canonique
    }

    /// Après un geste : la journée, le profil et ce que la feuille affiche sont ceux de l'appli web.
    @MainActor
    /// - Parameter coches: les lignes dont la coche est jugée. L'appli web ne remet à jour que le bouton touché : celui
    ///   d'une autre ligne du même aliment (« Œufs » et « Oeufs ») garde son dessin jusqu'au prochain dessin de la
    ///   liste, alors qu'un toucher y ferait déjà autre chose. L'app, elle, montre toujours ce que le toucher fera.
    private func comparer(_ a: Application, _ modele: ModeleAjout, _ attendu: JSONValeur?, _ ou: String, coches: [Int]? = nil) {
        let coffre = a.depot?.coffre ?? Coffre()
        XCTAssertEqual(sansVersion(Coffre.journeeOuverte(coffre.journees[modele.jour])), sansVersion(attendu?["journee"]?.objet ?? [:]), ou + " : la journée")
        func ouRien(_ v: JSONValeur?) -> String { v.flatMap { $0.estNul ? nil : $0.canonique } ?? "rien" }
        XCTAssertEqual(ouRien(coffre.profil["alimentsFavoris"]), ouRien(attendu?["favoris"]), ou + " : les favoris")
        XCTAssertEqual(ouRien(coffre.profil["dejaMangeMasques"]), ouRien(attendu?["masques"]), ou + " : les aliments retirés de la liste")

        let vue = attendu?["vue"]
        XCTAssertEqual(modele.repas, vue?["repas"]?.texte, ou + " : le repas")
        XCTAssertEqual(modele.reprises.map { [$0.meta, $0.noms] }, (vue?["reprises"]?.liste ?? []).map { [$0["meta"]?.texte ?? "?", $0["noms"]?.texte ?? "?"] }, ou + " : les repas à reprendre")
        XCTAssertEqual(modele.titre, vue?["titre"]?.texte, ou + " : le titre de la liste")
        let gestion = vue?["gestion"] == true
        XCTAssertEqual(modele.gestion, gestion, ou + " : le mode « Modifier »")
        let lignes = vue?["lignes"]?.liste ?? []
        XCTAssertEqual(modele.lignes.map { ($0.favori ? "★ " : "") + $0.nom + " — " + $0.meta }, lignes.map { ($0["nom"]?.texte ?? "?") + " — " + ($0["meta"]?.texte ?? "?") }, ou + " : les lignes")
        if !gestion, modele.lignes.count == lignes.count {
            for i in coches ?? Array(lignes.indices) {
                XCTAssertEqual(modele.lignes[i].ajoute, lignes[i]["ajoute"] == true, ou + " : la coche de la ligne \(i)")
            }
        }
        let pied = vue?["pied"]
        XCTAssertEqual(modele.pied.titre, pied?["titre"]?.texte, ou + " : le pied")
        XCTAssertEqual(modele.pied.detail, pied?["reste"]?.texte, ou + " : ce qu'il reste")
        XCTAssertEqual("\(Int(MathJS.arrondi(modele.pied.part * 100)))%", pied?["jauge"]?.texte, ou + " : la jauge")
        XCTAssertEqual(modele.pied.depasse, pied?["depasse"]?.bool, ou + " : la jauge dépassée")
        XCTAssertEqual(modele.pied.annulable, pied?["annuler"]?.bool, ou + " : « Annuler le dernier »")
    }

    private func comparer(_ p: Portion, _ attendu: JSONValeur?, _ ou: String) {
        XCTAssertEqual(p.champ, attendu?["champ"]?.texte, ou + " : le champ")
        XCTAssertEqual(p.unite, attendu?["unite"]?.texte, ou + " : l'unité")
        XCTAssertEqual(p.kcal, attendu?["kcal"]?.texte, ou + " : les calories")
        XCTAssertEqual(p.macros, attendu?["macros"]?.texte, ou + " : les macros")
        let choix = attendu?["choix"]?.liste ?? []
        XCTAssertEqual(p.choix, choix.map { $0["q"]?.nombre ?? .nan }, ou + " : les quantités proposées")
        XCTAssertEqual(p.choix.map(p.libelle), choix.map { $0["texte"]?.texte ?? "?" }, ou + " : leur libellé")
        XCTAssertEqual(p.choix.map { $0 == p.quantite }, choix.map { $0["actif"] == true }, ou + " : celle qui est choisie")
        XCTAssertEqual(p.possible, attendu?["possible"]?.bool, ou + " : « Ajouter » possible")
    }

    /// Les gestes faits dans la feuille de l'appli web, refaits sur le modèle : mêmes données à l'arrivée, même feuille.
    @MainActor
    func testLesGestesDansLaFeuille() async throws {
        let racine = FileManager.default.temporaryDirectory.appendingPathComponent("askesis-habitudes-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: racine) }
        var parSorte: [String: Int] = [:], details = 0, annules = 0, renommes = 0
        for m in try mondes() {
            XCTAssertEqual(m["accesPro"], true, "le relevé suppose l'accès complet (l'ajustement à la balance en dépend)")
            let graine = m["graine"]?.canonique ?? "?"
            let a = await app(m, dossier: racine.appendingPathComponent(graine))
            let jour = m["aujourdHui"]?.texte ?? ""
            for (o, ouverture) in (m["ouvertures"]?.liste ?? []).enumerated() {
                var modele = ModeleAjout(application: a, jour: jour, repas: ouverture["repas"]?.texte ?? "?")
                comparer(a, modele, ouverture["depart"], "compte \(graine), ouverture \(o), au départ")
                for (n, g) in (ouverture["gestes"]?.liste ?? []).enumerated() {
                    let sorte = g["geste"]?.texte ?? "?", ou = "compte \(graine), ouverture \(o), geste \(n) (\(sorte))"
                    let ligne = Int(g["ligne"]?.nombre ?? -1)
                    parSorte[sorte, default: 0] += 1
                    // Les coches jugées après ce geste : toutes quand la liste vient d'être dessinée, sinon celle de
                    // la ligne touchée.
                    var coches: [Int]?
                    switch sorte {
                    case "plus":
                        modele.basculer(try XCTUnwrap(modele.lignes.indices.contains(ligne) ? modele.lignes[ligne].id : nil, ou))
                        coches = [ligne]
                    case "portion":
                        var p = try XCTUnwrap(modele.lignes.indices.contains(ligne) ? modele.portion(modele.lignes[ligne].id) : nil, ou)
                        comparer(p, g["ouverte"], ou + ", portion ouverte")
                        for (k, r) in (g["reglages"]?.liste ?? []).enumerated() {
                            if let sens = r["pas"]?.nombre { p.pas(Int(sens)) }
                            else if let c = r["choix"]?.nombre { p.choisir(p.choix[Int(c)]) }
                            else { p.saisir(r["saisie"]?.texte ?? "") }
                            comparer(p, r["rendu"], ou + ", réglage \(k)")
                        }
                        coches = g["valide"] == true && p.possible ? [ligne] : []
                        if g["valide"] == true { modele.ajouter(p) }
                        else if let d = g["detail"] {
                            if !modele.enRecherche { coches = nil }
                            // « Modifier les valeurs » : la saisie détaillée est remplie comme celle de l'appli web.
                            var s = p.saisie
                            // Le nom a pu être retouché dans la fenêtre avant de valider (la quantité aussi, plus bas).
                            if let nom = d["nom"]?.texte, nom != s.nom, nom.hasPrefix(s.nom) {
                                s.nom = nom
                                if s.code.estVraiJS { renommes += 1 }
                            }
                            XCTAssertEqual(s.nom, d["nom"]?.texte, ou + " : le nom")
                            XCTAssertEqual(s.unite, d["unite"]?.texte, ou + " : l'unité")
                            XCTAssertEqual(s.code.texte, d["code"]?.texte, ou + " : le code-barres")
                            for (champ, cle) in [(s.kcal100, "kcal100"), (s.proteines100, "p100"), (s.glucides100, "c100"), (s.lipides100, "f100"),
                                                 (s.fibres100, "fib100"), (s.sucres100, "suc100"), (s.sel100, "sel100"), (s.grasSatures100, "ags100")] {
                                XCTAssertEqual(champ.replacingOccurrences(of: ",", with: "."), d[cle]?.texte, ou + " : \(cle)")
                            }
                            // La quantité a pu être retouchée dans la fenêtre avant de valider.
                            if s.quantite.replacingOccurrences(of: ",", with: ".") != d["quantite"]?.texte { s.quantite = d["quantite"]?.texte ?? "" }
                            XCTAssertNil(modele.noter(s), ou)
                            details += 1
                        }
                    case "reprendre":
                        let rang = Int(g["rang"]?.nombre ?? -1)
                        let annulation = try XCTUnwrap(modele.reprises.indices.contains(rang) ? modele.reprendre(modele.reprises[rang].id) : nil, ou)
                        XCTAssertEqual(annulation.texte, g["bandeau"]?.texte, ou + " : le bandeau")
                        XCTAssertEqual(sansVersion(Coffre.journeeOuverte(a.depot?.coffre.journees[jour])), sansVersion(g["apres"]?.objet ?? [:]), ou + " : la journée après la reprise")
                        // La feuille se ferme ; l'écran Repas propose d'annuler.
                        let ecran = ModeleRepas(application: a)
                        ecran.proposer(annulation)
                        if g["annule"] == true {
                            ecran.annuler()
                            annules += 1
                        }
                        modele = ModeleAjout(application: a, jour: jour, repas: modele.repas)
                    case "annulerDernier":
                        modele.annulerDernier()
                    case "favori", "masquer":
                        if !modele.gestion { modele.gerer(true) }
                        let cle = try XCTUnwrap(modele.lignes.indices.contains(ligne) ? modele.lignes[ligne].id : nil, ou)
                        if sorte == "favori" { modele.basculerFavori(cle) } else { modele.masquer(cle) }
                        if g["fini"] == true { modele.gerer(false) }
                    case "repas":
                        // Le même repas rechoisi : rien ne se redessine, d'un côté comme de l'autre.
                        if g["repas"]?.texte == modele.repas { coches = [] }
                        modele.choisirRepas(g["repas"]?.texte ?? "?")
                    case "recherche":
                        if modele.gestion { modele.gerer(false) }
                        modele.chercher(g["texte"]?.texte ?? "")
                    default:
                        XCTFail(ou + " : geste inconnu")
                    }
                    // Une valeur hors de l'ordinaire : le banc de l'appli web répond « Garder ».
                    modele.repondre(garder: true)
                    comparer(a, modele, g["rendu"], ou, coches: coches)
                }
            }
            await a.deconnecter()
        }
        XCTAssertGreaterThan(parSorte["plus"] ?? 0, 100)
        XCTAssertGreaterThan(parSorte["portion"] ?? 0, 100)
        XCTAssertGreaterThan(parSorte["reprendre"] ?? 0, 20)
        XCTAssertGreaterThan(parSorte["recherche"] ?? 0, 50)
        XCTAssertGreaterThan(details, 40)
        XCTAssertGreaterThan(renommes, 4, "des produits notés sous un autre nom : leur ligne se coche par le code-barres")
        XCTAssertGreaterThan(annules, 8)
    }
}
