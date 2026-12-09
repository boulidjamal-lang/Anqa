import XCTest
@testable import AskesisCoeur

/// Le cardio : les séances hors musculation, l'objectif de la semaine, la fenêtre « Séance cardio » — comme l'appli
/// web (Tests/generer-cardio.js).
final class CardioTests: XCTestCase {
    private static var garde: JSONValeur?
    private func releve() throws -> JSONValeur {
        if let r = CardioTests.garde { return r }
        let url = try XCTUnwrap(Bundle.module.url(forResource: "cardio", withExtension: "json", subdirectory: "Vecteurs"))
        let r = try JSONValeur(donnees: Data(contentsOf: url))
        CardioTests.garde = r
        return r
    }

    /// Les textes relevés à l'écran de l'appli web ont leurs espaces réunis en une seule : même traitement des deux côtés.
    private func lisse(_ t: String) -> String {
        var s = "", blanc = false
        for u in t.unicodeScalars {
            if JSONValeur.estBlancJS(u) { blanc = true } else {
                if blanc && !s.isEmpty { s.append(" ") }
                blanc = false
                s.unicodeScalars.append(u)
            }
        }
        return s
    }
    private func textes(_ v: JSONValeur?) -> [String] { (v?.liste ?? []).map { $0.texte ?? "?" } }
    private func ouNul(_ v: JSONValeur?) -> JSONValeur? { v.flatMap { $0.estNul ? nil : $0 } }
    private func coffre(_ c: JSONValeur) -> Coffre {
        var k = Coffre()
        k.journees = c["journees"]?.objet ?? [:]
        k.profil = c["profil"]?.objet ?? [:]
        return k
    }

    func testLesTablesDuCardio() throws {
        let t = try XCTUnwrap(releve()["tables"])
        func chaines(_ c: String) -> [String: String] { (t[c]?.objet ?? [:]).compactMapValues(\.texte) }
        XCTAssertEqual(Cardio.types, textes(t["types"]))
        XCTAssertEqual(Cardio.noms, chaines("noms"))
        XCTAssertEqual(Cardio.unites, chaines("unites"))
        XCTAssertEqual(Cardio.intensites, ["1", "2", "3"].map { t["intensites"]?[$0]?.texte ?? "?" })
        XCTAssertEqual(Cardio.aides, ["1", "2", "3"].map { t["aides"]?[$0]?.texte ?? "?" })
        XCTAssertEqual([Cardio.objectif.min, Cardio.objectif.cible, Cardio.objectif.haut, Cardio.objectif.fin], ["min", "cible", "haut", "fin"].map { t["objectif"]?[$0]?.nombre ?? -1 })
        XCTAssertEqual(Cardio.dureeMax, t["dureeMax"]?.nombre)
        XCTAssertEqual(Cardio.vitessesMax, (t["vitesses"]?.objet ?? [:]).compactMapValues(\.nombre))
        XCTAssertEqual(Cardio.couleurs, chaines("couleurs"))
        XCTAssertEqual((1...4).map { Cardio.nomIntensite(Double($0)) }, ["Facile", "Modérée", "Intense", nil])
    }

    func testLesCalculsDUneSeanceCardio() throws {
        let c = try XCTUnwrap(releve()["calculs"])
        // Ce qui est du cardio, son intensité, les minutes qui comptent.
        let seances = try XCTUnwrap(c["seances"]?.liste)
        XCTAssertGreaterThanOrEqual(seances.count, 19)
        var doubles = 0
        for s in seances {
            let w = s["w"], ou = s.canonique
            XCTAssertEqual(Cardio.estCardio(w), s["cardio"]?.bool, ou)
            XCTAssertEqual(Cardio.intensite(w), s["intensite"]?.nombre, ou)
            if let w, !w.estNul {
                XCTAssertEqual(Cardio.minutesEquiv(w), s["equiv"]?.nombre, ou)
                if Cardio.minutesEquiv(w) > MathJS.nombre(w["time"], ou: 0) { doubles += 1 }
            }
        }
        XCTAssertGreaterThan(doubles, 0, "une minute intense compte double")

        // L'allure, dans l'unité de chaque sport, et la distance écrite.
        let allures = try XCTUnwrap(c["allures"]?.liste)
        XCTAssertGreaterThanOrEqual(allures.count, 300)
        var rendues = 0, unites = Set<String>()
        for a in allures {
            let ou = a.canonique
            let r = Cardio.allure(type: a["type"]?.texte, minutes: a["minutes"], km: a["km"])
            if let attendu = ouNul(a["rendu"]) {
                rendues += 1
                XCTAssertEqual(r?.valeur, attendu["valeur"]?.nombre, ou)
                XCTAssertEqual(r?.texte, attendu["texte"]?.texte, ou)
                XCTAssertEqual(r?.unite, attendu["unite"]?.texte, ou)
                XCTAssertEqual(r?.plusPetitMieux, attendu["plusPetitMieux"]?.bool, ou)
                unites.insert(r?.unite ?? "?")
            } else { XCTAssertNil(r, ou) }
            XCTAssertEqual(Cardio.texteDistance(type: a["type"]?.texte, km: a["km"]), a["distance"]?.texte, ou)
        }
        XCTAssertGreaterThan(rendues, 80)
        XCTAssertEqual(unites, ["/km", "km/h", "/100 m", "/500 m"])

        let durees = try XCTUnwrap(c["minSec"]?.liste)
        XCTAssertGreaterThanOrEqual(durees.count, 15)
        for p in durees { XCTAssertEqual(Cardio.texteMinSec(p.liste?.first?.nombre ?? -1), p.liste?.last?.texte, p.canonique) }

        let resumes = try XCTUnwrap(c["resumes"]?.liste)
        XCTAssertGreaterThanOrEqual(resumes.count, 36)
        for r in resumes {
            XCTAssertEqual(Cardio.resume(try XCTUnwrap(r["w"]), sansAllure: r["sansAllure"] == .bool(true), sansDistance: r["sansDistance"] == .bool(true)), r["rendu"]?.texte, r.canonique)
        }

        // Les garde-fous : une durée très longue, une vitesse impossible.
        let alertes = try XCTUnwrap(c["alertes"]?.liste)
        XCTAssertGreaterThanOrEqual(alertes.count, 200)
        var longues = 0, rapides = 0
        for a in alertes {
            let dit = Cardio.alerte(type: a["type"]?.texte ?? "", minutes: a["minutes"]?.nombre ?? 0, km: a["km"]?.nombre)
            XCTAssertEqual(dit, ouNul(a["rendu"])?.texte, a.canonique)
            if dit?.contains("très long") == true { longues += 1 }
            if dit?.contains("trop rapide") == true { rapides += 1 }
        }
        XCTAssertGreaterThan(longues, 20)
        XCTAssertGreaterThan(rapides, 20)

        let semaines = try XCTUnwrap(c["semaines"]?.liste)
        XCTAssertGreaterThanOrEqual(semaines.count, 12)
        for s in semaines {
            let l = textes(s)
            XCTAssertEqual([Cardio.libelleSemaine(l[0]), Calculs.lundiDe(l[0])], [l[1], l[2]], s.canonique)
        }
    }

    private func comparerBilan(_ b: Calculs.BilanCardio, _ attendu: JSONValeur?, _ ou: String) {
        XCTAssertEqual(b.equiv, attendu?["equiv"]?.nombre, ou)
        XCTAssertEqual(b.parIntensite, ["1", "2", "3"].map { attendu?["parInt"]?[$0]?.nombre ?? -1 }, ou)
        XCTAssertEqual(b.total, attendu?["total"]?.nombre, ou)
    }

    /// Ce que l'appli web lit d'un compte (la liste des séances, la semaine en cours, la semaine d'avant) et son écran
    /// Séance › Cardio, tel qu'il est affiché.
    private func comparerLectures(_ calculs: Calculs, _ l: JSONValeur?, _ ou: String) {
        let liste = calculs.seancesCardio()
        XCTAssertEqual(JSONValeur.liste(liste.map { [.texte($0.jour), .nombre(Double($0.index))] }).canonique, l?["seances"]?.canonique, ou)
        let lundi = Calculs.lundiDe(calculs.aujourdHui)
        comparerBilan(calculs.bilanCardio(lundi: lundi), l?["bilan"], ou + ", la semaine")
        comparerBilan(calculs.bilanCardio(lundi: Jours.decaler(lundi, -7), seances: liste), l?["semainePassee"], ou + ", la semaine passée")

        let e = calculs.ecranCardio(), a = l?["ecran"]
        XCTAssertEqual(e.surtitre, a?["surtitre"]?.texte, ou)
        XCTAssertEqual(Calculs.EcranCardio.titre, a?["titre"]?.texte, ou)
        XCTAssertEqual(e.minutes, a?["minutes"]?.nombre, ou)
        XCTAssertEqual(e.conseil, a?["conseil"]?.texte, ou)
        // L'arc est relevé sur le tracé affiché, que le navigateur arrondit.
        XCTAssertEqual(e.part, a?["part"]?.nombre ?? -1, accuracy: 1e-4, ou)
        XCTAssertEqual(e.repere, 0.5, ou)
        XCTAssertEqual(e.puces.map { $0.nom + " " + $0.minutes }, textes(a?["puces"]), ou)
        XCTAssertEqual(lisse(e.phrase), a?["phrase"]?.texte, ou)
        XCTAssertEqual(e.vide, ouNul(a?["vide"])?.texte, ou)
        // La liste : un en-tête par mois, puis ses séances.
        var lignes: [JSONValeur] = []
        for x in e.lignes {
            if let m = x.mois { lignes.append(["mois": .texte(m), "total": .texte(x.totalMois ?? "?")]) }
            lignes.append(["ou": [.texte(x.jour), .nombre(Double(x.index))], "titre": .texte(lisse(x.titre)), "lignes": [.texte(lisse(x.resume)), .texte(x.date)], "valeur": .texte(lisse(x.valeur)),
                           "intensite": .texte(x.intensite), "couleur": .texte(x.couleur)])
        }
        XCTAssertEqual(JSONValeur.liste(lignes).canonique, a?["liste"]?.canonique, ou)
        XCTAssertEqual(e.lignes.isEmpty, e.vide != nil, ou)
        XCTAssertEqual(e.tuiles.map { [$0.titre, lisse($0.valeur + $0.unite), lisse($0.detail)] }, (a?["tuiles"]?.liste ?? []).map(textes), ou)
        // Les minutes de chaque jour : la lettre, la hauteur de la barre, le trait d'un jour sans séance.
        let barres = a?["barres"]?.liste ?? []
        XCTAssertEqual(e.barres.map(\.lettre), barres.map { $0.liste?.first?.texte ?? "?" }, ou)
        for (b, attendue) in zip(e.barres, barres) {
            let v = attendue.liste ?? []
            XCTAssertEqual(b.hauteur, v.count > 1 ? v[1].nombre ?? -1 : -1, accuracy: 1e-3, ou)
            XCTAssertEqual(b.minutes == 0, v.last?.bool, ou)
        }
    }

    func testCeQuOnLitDUnCompteCardio() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        XCTAssertGreaterThanOrEqual(comptes.count, 50)
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        var seances = 0, garnis = 0, vides = 0, atteints = 0, enTete = 0
        for (k, c) in comptes.enumerated() {
            let auj = c["aujourdHui"]?.texte ?? ""
            XCTAssertEqual(DatesFr.jour(c["t"]?.nombre ?? 0, fuseau: utc), auj)
            let calculs = Calculs(coffre: coffre(c), aujourdHui: auj, fuseau: utc)
            comparerLectures(calculs, c["lectures"], "compte \(k)")
            let e = calculs.ecranCardio()
            seances += calculs.seancesCardio().count
            if e.vide == nil { garnis += 1 } else { vides += 1 }
            if e.phrase.hasPrefix("Objectif atteint") || e.phrase.hasPrefix("Plus de") { atteints += 1 }
            enTete += e.lignes.filter { $0.mois != nil }.count
            XCTAssertLessThanOrEqual(e.lignes.count, 12)
            XCTAssertEqual(e.tuiles.count, e.vide == nil ? 2 : 0)
            XCTAssertEqual(e.barres.count, e.vide == nil ? 7 : 0)
        }
        XCTAssertGreaterThan(seances, 500)
        XCTAssertGreaterThan(garnis, 25)
        XCTAssertGreaterThan(vides, 3)
        XCTAssertGreaterThan(atteints, 5)
        XCTAssertGreaterThan(enTete, garnis, "des comptes ont des séances sur plusieurs mois")

        // Les comptes faits pour les seuils, que le hasard ne donne presque jamais.
        func ecran(_ nom: String) throws -> Calculs.EcranCardio {
            let c = try XCTUnwrap(comptes.first { ($0["dirige"]?.texte ?? "").hasPrefix(nom) }, nom)
            return Calculs(coffre: coffre(c), aujourdHui: c["aujourdHui"]?.texte ?? "", fuseau: utc).ecranCardio()
        }
        let fin = " Recommandé : 150 à 300 min par semaine, 1 min intense compte double."
        XCTAssertEqual(try ecran("300 minutes").phrase, "Plus de 300 min : excellent pour la santé et l'endurance. 0 % en facile : vise plutôt 80 % pour progresser en endurance." + fin)
        XCTAssertEqual(try ecran("300 minutes").part, 1)
        XCTAssertEqual(try ecran("150 minutes").phrase, "Objectif atteint. Jusqu'à 300 min, c'est encore mieux. 75 % en facile : bon équilibre pour progresser." + fin)
        XCTAssertEqual(try ecran("120 minutes").phrase, "Encore 30 min pour l'objectif de la semaine. 65 % en facile : bon équilibre pour progresser." + fin)
        XCTAssertEqual(try ecran("119 minutes").phrase, "Encore 31 min pour l'objectif de la semaine." + fin)
        XCTAssertEqual(try ecran("des minutes à virgule").phrase, "Encore 140 min pour l'objectif de la semaine." + fin)
        let allure = try XCTUnwrap(try ecran("la meilleure allure").tuiles.last)
        XCTAssertEqual([allure.titre, allure.valeur, allure.unite, allure.detail], ["Meilleure allure", "4:00", "/km", "Course · 1 km"])
        XCTAssertGreaterThanOrEqual(comptes.filter { $0["dirige"] != nil }.count, 7)
    }

    /// La fenêtre « Séance cardio », geste par geste : ce qu'elle montre, ce qu'elle dit, et les journées qui changent.
    @MainActor
    func testLaFenetreCardioGesteParGeste() async throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        var gestes = 0, notees = 0, modifiees = 0, deplacees = 0, refus = 0, questions = 0, supprimees = 0, remises = 0, ouvertes = 0
        for (k, c) in comptes.enumerated() {
            let depot = Depot(coffre: coffre(c))
            var horloge = c["t"]?.nombre ?? 0, auj = c["aujourdHui"]?.texte ?? ""
            depot.maintenant = { horloge }
            depot.aujourdHui = { auj }
            // Regarder l'écran ne change rien aux journées.
            XCTAssertEqual(c["depart"]?["jours"], [:], "compte \(k)")
            var saisie: SaisieCardio?, heros: Depot.HerosCardio?, annulation: Depot.AnnulationCardio?
            var avant = depot.coffre.journees
            for (i, etape) in (c["etapes"]?.liste ?? []).enumerated() {
                let g = try XCTUnwrap(etape["geste"]), quoi = g["quoi"]?.texte ?? "?", etat = try XCTUnwrap(etape["etat"])
                let ou = "compte \(k), geste \(i) (\(g.canonique))"
                horloge = etape["t"]?.nombre ?? horloge
                auj = etape["aujourdHui"]?.texte ?? auj
                XCTAssertEqual(DatesFr.jour(horloge, fuseau: utc), auj, ou)
                gestes += 1
                var dit = (questions: [JSONValeur](), alertes: [String](), annulations: [String]())
                // L'en-tête se recalcule quand un champ qui compte change — et la journée de la séance s'ouvre.
                func recalculer() {
                    guard let s = saisie else { return }
                    depot.preparer(s, aujourdHui: auj)
                    heros = depot.heros(s, aujourdHui: auj)
                }
                let valeur = g["valeur"]?.texte ?? ""
                switch quoi {
                case "annuler":
                    depot.annuler(try XCTUnwrap(annulation, ou))
                    annulation = nil
                    remises += 1
                case "ouvrir":
                    saisie = depot.ouvrirCardio(jour: g["jour"]?.texte, index: g["index"]?.nombre.map { Int($0) }, aujourdHui: auj)
                    if saisie?.edition != nil { ouvertes += 1 }
                    recalculer()
                case "nouvelle":
                    saisie = depot.ouvrirCardio(aujourdHui: auj)
                    recalculer()
                case "duree": saisie?.duree = valeur; recalculer()
                case "distance": saisie?.distance = valeur; recalculer()
                case "type": saisie?.choisir(type: g["type"]?.texte ?? ""); recalculer()
                case "intensite": saisie?.intensite = g["n"]?.nombre ?? 0; recalculer()
                case "jour": saisie?.jour = valeur; recalculer()
                case "note": saisie?.note = valeur
                case "fermer": saisie = nil
                case "supprimer":
                    if let a = depot.supprimerCardio(try XCTUnwrap(saisie, ou)) {
                        annulation = a
                        dit.annulations.append(a.texte)
                        supprimees += 1
                    }
                    saisie = nil
                case "enregistrer":
                    let s = try XCTUnwrap(saisie, ou)
                    var suite = depot.enregistrer(s, aujourdHui: auj)
                    if case .question(let t) = suite {
                        questions += 1
                        dit.questions.append(["texte": .texte(t), "ok": .texte(SaisieCardio.quandMeme), "annuler": .texte(SaisieCardio.corriger)])
                        if g["reponse"] == .bool(true) {
                            suite = depot.enregistrer(s, aujourdHui: auj, verifie: true)
                            XCTAssertEqual(suite, .faite, ou)
                        }
                    }
                    switch suite {
                    case .faite:
                        saisie = nil
                        if let e = s.edition {
                            modifiees += 1
                            if depot.coffre.journees[e.jour] != avant[e.jour], Set(depot.coffre.journees.keys.filter { depot.coffre.journees[$0] != avant[$0] }).count > 1 { deplacees += 1 }
                        } else { notees += 1 }
                    case .refus(let t):
                        refus += 1
                        dit.alertes.append(t)
                    case .question: break
                    }
                default: XCTFail("geste inconnu : " + ou)
                }

                // La fenêtre.
                if let f = ouNul(etat["fenetre"]) {
                    let s = try XCTUnwrap(saisie, ou), h = try XCTUnwrap(heros, ou)
                    XCTAssertEqual(s.titre, f["titre"]?.texte, ou)
                    XCTAssertEqual(h.surtitre, f["heros"]?["surtitre"]?.texte, ou)
                    XCTAssertEqual(h.titre, f["heros"]?["titre"]?.texte, ou)
                    XCTAssertEqual(lisse(h.depense == "—" ? "— kcal" : h.depense + "kcal"), f["heros"]?["geant"]?.texte, ou)
                    XCTAssertEqual(lisse(h.detail), f["heros"]?["sous"]?.texte, ou)
                    XCTAssertEqual(h.intensite.map { [$0] } ?? [], textes(f["heros"]?["puces"]), ou)
                    XCTAssertEqual(s.type, f["type"]?.texte, ou)
                    XCTAssertEqual(s.intensite, f["intensite"]?.nombre, ou)
                    XCTAssertEqual([s.duree, s.distance, s.jour, s.note], [f["duree"]?.texte ?? "?", f["distance"]?.texte ?? "?", f["jour"]?.texte ?? "?", f["note"]?.texte ?? "?"], ou)
                    XCTAssertEqual(s.unite, ouNul(f["unite"])?.texte, ou)
                    XCTAssertEqual(s.edition != nil, f["supprimable"]?.bool, ou)
                    XCTAssertEqual(zip(Cardio.intensites, Cardio.aides).map { [$0, $1] }, (f["aides"]?.liste ?? []).map(textes), ou)
                } else {
                    XCTAssertNil(saisie, ou)
                }
                // Ce qui est dit.
                XCTAssertEqual(JSONValeur.liste(dit.questions).canonique, etat["dit"]?["questions"]?.canonique, ou)
                XCTAssertEqual(dit.alertes, textes(etat["dit"]?["alertes"]), ou)
                XCTAssertEqual(dit.annulations, textes(etat["dit"]?["annulations"]), ou)
                // Les journées qui ont changé, et elles seules.
                let apres = depot.coffre.journees
                var changees: [String: JSONValeur] = [:]
                for j in Set(apres.keys).union(avant.keys) where apres[j] != avant[j] { changees[j] = apres[j] ?? .nul }
                XCTAssertEqual(JSONValeur.objet(changees).canonique, etat["jours"]?.canonique, ou)
                for j in changees.keys where apres[j]?["maj"] != avant[j]?["maj"] { XCTAssertNotNil(depot.coffre.marques[j], "la journée modifiée partira au serveur : " + ou) }
                avant = apres
            }
            // L'écran après tous ces gestes.
            comparerLectures(Calculs(coffre: depot.coffre, aujourdHui: auj, fuseau: utc), c["fin"], "compte \(k), à la fin")
        }
        XCTAssertGreaterThanOrEqual(gestes, 1500)
        XCTAssertGreaterThan(notees, 20)
        XCTAssertGreaterThan(modifiees, 10)
        XCTAssertGreaterThan(deplacees, 3)
        XCTAssertGreaterThan(refus, 50)
        XCTAssertGreaterThan(questions, 15)
        XCTAssertGreaterThan(supprimees, 15)
        XCTAssertGreaterThan(remises, 10)
        XCTAssertGreaterThan(ouvertes, 50)
    }
}
