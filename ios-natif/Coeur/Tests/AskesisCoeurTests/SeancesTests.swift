import XCTest
@testable import AskesisCoeur

/// La musculation : la bibliothèque, les calculs d'une série, la séance — comme l'appli web (Tests/generer-seances.js).
final class SeancesTests: XCTestCase {
    private static var garde: JSONValeur?
    private func releve() throws -> JSONValeur {
        if let r = SeancesTests.garde { return r }
        let url = try XCTUnwrap(Bundle.module.url(forResource: "seances", withExtension: "json", subdirectory: "Vecteurs"))
        let r = try JSONValeur(donnees: Data(contentsOf: url))
        SeancesTests.garde = r
        return r
    }

    /// Un exercice écrit dans les vecteurs (fiche de la bibliothèque, exercice perso, ou rien).
    private func exercice(_ v: JSONValeur?) -> Exercice? {
        guard let o = v?.objet else { return nil }
        return Exercice(id: o["id"]?.texte ?? "", nom: o["nom"]?.texte ?? "", nomEn: o["nomEn"]?.texte ?? "", groupe: o["groupe"]?.texte ?? "", secondaires: (o["secondaires"]?.liste ?? []).compactMap(\.texte),
                        materiel: o["materiel"]?.texte ?? "", charge: o["charge"]?.bool, temps: o["temps"] == .bool(true))
    }

    func testLaBibliothequeEmbarquee() throws {
        let b = try XCTUnwrap(releve()["bibliotheque"])
        XCTAssertEqual(Double(Bibliotheque.base.count), b["n"]?.nombre)
        XCTAssertEqual(Double(Bibliotheque.retires.count), b["retires"]?.nombre)
        XCTAssertGreaterThan(Bibliotheque.base.count, 1000)
        XCTAssertEqual(JSONValeur.objet(Bibliotheque.fusions.mapValues { .texte($0) }).canonique, b["redirections"]?.canonique)
        XCTAssertEqual(Bibliotheque.groupes.map { [$0.cle, $0.nom] }, b["groupes"]?.liste?.map { ($0.liste ?? []).compactMap(\.texte) })
        XCTAssertEqual(Bibliotheque.materiels.map { [$0.cle, $0.nom] }, b["materiels"]?.liste?.map { ($0.liste ?? []).compactMap(\.texte) })
        for m in Bibliotheque.materiels { XCTAssertEqual(m.increment, b["increments"]?[m.cle]?.nombre, m.cle) }
        XCTAssertEqual(Series.techniques.map { [$0.cle, $0.nom, $0.lettre] }, b["techniques"]?.liste?.map { ($0.liste ?? []).compactMap(\.texte) })
        XCTAssertEqual(Bibliotheque.phares.sorted { $0.value < $1.value }.map(\.key), (b["phares"]?.liste ?? []).compactMap(\.texte))
        XCTAssertEqual(Set(Bibliotheque.base.map(\.ordre)).count, Bibliotheque.base.count)
        // Chaque exercice : ce qu'on note pour une série.
        let mesures = try XCTUnwrap(b["mesures"]?.objet)
        XCTAssertEqual(mesures.count, Set((Bibliotheque.base + Bibliotheque.retires).map(\.id)).count)
        let biblio = Bibliotheque()
        for e in Bibliotheque.base + Bibliotheque.retires {
            let m = e.mesure
            XCTAssertEqual([m.sansCharge, m.temps, m.lest, m.aPart].map { $0 ? "1" : "0" }.joined(), mesures[e.id]?.texte, e.id)
            XCTAssertNotNil(biblio.trouver(e.id), e.id)
        }
        // Un exercice sur neuf, champ par champ.
        let noms = try XCTUnwrap(b["noms"]?.objet)
        XCTAssertGreaterThan(noms.count, 100)
        for (id, attendu) in noms {
            let e = try XCTUnwrap(biblio.trouver(id), id)
            XCTAssertEqual([e.nom, e.nomEn, e.groupe, e.secondaires.joined(separator: ","), e.materiel].joined(separator: "|"), attendu.texte, id)
        }
        // Un exercice fusionné n'est plus proposé, mais reste connu ; il mène à celui qui est gardé.
        XCTAssertEqual(biblio.exercices.count, Bibliotheque.base.count)
        for (source, cible) in Bibliotheque.fusions {
            XCTAssertFalse(biblio.exercices.contains { $0.id == source }, source)
            XCTAssertNotNil(biblio.trouver(source), source)
            XCTAssertEqual(biblio.cible(source), biblio.cible(cible), source)
            XCTAssertNotNil(biblio.trouver(biblio.cible(source)), source)
        }
        XCTAssertEqual(Set((b["supprimes"]?.liste ?? []).compactMap(\.texte)), biblio.supprimes)
        XCTAssertNil(biblio.trouver("inconnu"))
        XCTAssertNil(biblio.trouver(nil))
    }

    func testLesCalculsDUneSerie() throws {
        let c = try XCTUnwrap(releve()["calculs"])
        for x in try XCTUnwrap(c["unRm"]?.liste) { XCTAssertEqual(Series.unRm(x["p"]?.nombre ?? .nan, x["r"]?.nombre ?? .nan), x["rendu"]?.nombre, x.canonique) }
        for x in try XCTUnwrap(c["durees"]?.liste) { XCTAssertEqual(Series.texteDuree(x["s"]), x["rendu"]?.texte, x.canonique) }
        for x in try XCTUnwrap(c["lectures"]?.liste) {
            let t = x["t"].flatMap { $0.estNul ? nil : $0.chaineJS }
            XCTAssertEqual(Series.lireDuree(t), x["rendu"].flatMap { $0.estNul ? nil : $0.nombre }, x.canonique)
        }
        for x in try XCTUnwrap(c["plages"]?.liste) {
            XCTAssertEqual(Series.normaliserPlage(x["v"]), x["normale"].flatMap { $0.estNul ? nil : $0.texte }, x.canonique)
            let lue = Series.plage(x["v"])
            XCTAssertEqual(lue?.min, x["lue"]?["min"]?.nombre, x.canonique)
            XCTAssertEqual(lue?.max, x["lue"]?["max"]?.nombre, x.canonique)
            XCTAssertEqual(Series.textePlage(x["v"]), x["texte"]?.texte, x.canonique)
        }
        for x in try XCTUnwrap(c["tempos"]?.liste) {
            let t = Series.normaliserTempo(x["v"])
            XCTAssertEqual(t, x["normal"].flatMap { $0.estNul ? nil : $0.texte }, x.canonique)
            if let t, !t.isEmpty {
                XCTAssertEqual(Series.resumeTempo(t), x["resume"]?.texte, x.canonique)
                XCTAssertEqual(Series.dureeRepTempo(t), x["duree"]?.nombre, x.canonique)
            }
        }
        for x in try XCTUnwrap(c["disques"]?.liste) {
            let b = Series.barre(x["v"])
            XCTAssertEqual(b.texte, x["texte"]?.texte, x.canonique)
            XCTAssertEqual(b.disques, (x["disques"]?.liste ?? []).compactMap(\.texte), x.canonique)
        }
        for x in try XCTUnwrap(c["repos"]?.liste) { XCTAssertEqual(Series.texteRepos(x["sec"]?.nombre ?? 0, cible: x["cible"]?.nombre ?? 0), x["rendu"]?.texte, x.canonique) }
        let series = try XCTUnwrap(c["series"]?.liste)
        XCTAssertGreaterThan(series.count, 500)
        var sortes = Set<String>()
        for x in series {
            let e = exercice(x["exo"])
            let m = Mesure(e)
            XCTAssertEqual(m.sansCharge, x["mesure"]?["sansCharge"]?.bool, x.canonique)
            XCTAssertEqual(m.temps, x["mesure"]?["temps"]?.bool, x.canonique)
            XCTAssertEqual(m.lest, x["mesure"]?["lest"]?.bool, x.canonique)
            XCTAssertEqual(m.aPart, x["mesure"]?["aPart"]?.bool, x.canonique)
            XCTAssertEqual(Series.texte(e, poids: x["poids"], reps: x["reps"]), x["texte"]?.texte, x.canonique)
            XCTAssertEqual(Series.valeur(e, poids: x["poids"], reps: x["reps"]), x["valeur"]?.nombre, x.canonique)
            sortes.insert("\(m.sansCharge)\(m.temps)\(m.lest)")
        }
        XCTAssertGreaterThanOrEqual(sortes.count, 5)
        for x in try XCTUnwrap(c["increments"]?.liste) {
            var profil: [String: JSONValeur] = [:]
            if let p = x["perso"], !p.estNul { profil["incrementsCharge"] = p }
            XCTAssertEqual(Bibliotheque.increment(x["materiel"].flatMap { $0.estNul ? nil : $0.texte }, profil: profil), x["rendu"]?.nombre, x.canonique)
        }
    }
}

// MARK: Les comptes et les séances entières

extension SeancesTests {
    /// Le compte d'un relevé : ses programmes, ses séances, ses exercices, ses réglages.
    private func coffre(_ monde: JSONValeur) -> Coffre {
        var c = Coffre()
        c.programmes = monde["programmes"]?.liste ?? []
        c.seances = monde["historique"]?.liste ?? []
        c.exercicesPerso = monde["perso"]?.liste ?? []
        for (k, v) in monde["reglages"]?.objet ?? [:] { c.profil[k] = v }
        for (jour, poids) in monde["pesees"]?.objet ?? [:] { c.journees[jour] = ["weight": poids] }
        return c
    }

    private func ouNul(_ v: JSONValeur?) -> String { v.flatMap { $0.estNul ? nil : $0.canonique } ?? "null" }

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
    private func lisse(_ v: JSONValeur) -> JSONValeur {
        switch v {
        case .texte(let t): return .texte(lisse(t))
        case .liste(let l): return .liste(l.map(lisse))
        case .objet(let o): return .objet(o.mapValues(lisse))
        default: return v
        }
    }
    private func texte(_ t: String?) -> JSONValeur { t.map { .texte($0) } ?? .nul }

    func testCeQuOnLitDUnCompte() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        XCTAssertGreaterThanOrEqual(comptes.count, 30)
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        var programmes = 0, seances = 0, records = 0, suggestions = 0, horsTravail = 0
        var titres = Set<String>()
        var choisis = 0, enSecondaire = 0, badges = 0, jauges = 0
        for monde in comptes {
            let carnet = Carnet(coffre: coffre(monde)), auj = monde["aujourdHui"]?.texte ?? ""
            let L = try XCTUnwrap(monde["lectures"]), ou = "compte \(monde["graine"]?.canonique ?? "?")"
            for x in L["dernieres"]?.liste ?? [] {
                let d = carnet.dernierePerf(x.liste?[0])
                let rendu: JSONValeur = d.map { ["date": $0.date ?? .nul, "series": .liste($0.series), "plage": $0.plage] } ?? .nul
                XCTAssertEqual(rendu.canonique, ouNul(x.liste?[1]), "\(ou), dernière fois sur \(x.liste?[0].texte ?? "?")")
            }
            for x in L["meilleurs"]?.liste ?? [] {
                let m = carnet.meilleur(x.liste?[0])
                var rendu: JSONValeur = .nul
                if let m {
                    var o: [String: JSONValeur] = ["valeur": .nombre(m.valeur)]
                    if let p = m.poids { o["poids"] = p }
                    if let r = m.reps { o["reps"] = r }
                    if let d = m.date { o["date"] = d }
                    rendu = .objet(o)
                }
                XCTAssertEqual(rendu.canonique, ouNul(x.liste?[1]), "\(ou), meilleure série de \(x.liste?[0].texte ?? "?")")
            }
            for x in L["notes"]?.liste ?? [] {
                let n = carnet.derniereNote(x.liste?[0])
                let rendu: JSONValeur = n.map { ["date": $0.date ?? .nul, "texte": .texte($0.texte)] } ?? .nul
                XCTAssertEqual(rendu.canonique, ouNul(x.liste?[1]), "\(ou), dernière note de \(x.liste?[0].texte ?? "?")")
            }
            for x in L["references"]?.liste ?? [] { XCTAssertEqual(carnet.reference1RM(x.liste?[0], jour: auj), x.liste?[1].nombre, "\(ou), repère de \(x.liste?[0].texte ?? "?")") }

            // Les programmes : la séance qu'on en bâtit, leurs groupes, leur carte.
            for (i, p) in (L["programmes"]?.liste ?? []).enumerated() {
                programmes += 1
                let prog = carnet.programmes[i]
                XCTAssertEqual(JSONValeur.liste(carnet.exercicesDeSeance(prog)).canonique, p["exercices"]?.canonique, "\(ou), séance du programme \(i)")
                XCTAssertEqual(carnet.groupes(prog).map { "\($0.groupe)=\($0.n)" }, (p["groupes"]?.liste ?? []).map { "\($0.liste?[0].texte ?? "?")=\($0.liste?[1].canonique ?? "?")" }, "\(ou), groupes du programme \(i)")
                XCTAssertEqual(carnet.derniereSeance(programme: prog["id"])?["id"]?.texte, p["derniere"]?.texte, "\(ou), dernière séance du programme \(i)")
                XCTAssertEqual(Carnet.exercices(prog).map { Double(Carnet.seriesProgramme($0).count) }, (p["series"]?.liste ?? []).compactMap(\.nombre), "\(ou), séries du programme \(i)")
                let ap = carnet.apercu(programme: i, aujourdHui: auj), wa = try XCTUnwrap(p["apercu"])
                XCTAssertEqual([ap.surtitre, ap.titre, ap.groupes].map(lisse), [wa["surtitre"]?.texte ?? "?", wa["titre"]?.texte ?? "?", wa["groupes"]?.texte ?? "?"], "\(ou), aperçu du programme \(i)")
                XCTAssertEqual(ap.puces.map(lisse), (wa["puces"]?.liste ?? []).compactMap(\.texte), "\(ou), puces du programme \(i)")
                XCTAssertEqual(ap.lignes.map { [lisse($0.nom), lisse($0.detail)] }, (wa["lignes"]?.liste ?? []).map { ($0.liste ?? []).compactMap(\.texte) }, "\(ou), exercices de l'aperçu du programme \(i)")
                let carte = carnet.carte(programme: i, aujourdHui: auj)
                XCTAssertEqual([carte.exercices, carte.nom, carte.derniere].map(lisse), [p["carte"]?["tag"]?.texte ?? "?", p["carte"]?["nom"]?.texte ?? "?", p["carte"]?["sous"]?.texte ?? "?"], "\(ou), carte du programme \(i)")
            }

            // Les séances passées : volume, records, carte, détail.
            for (i, x) in (L["seances"]?.liste ?? []).enumerated() {
                seances += 1
                let h = carnet.historique[i]
                XCTAssertEqual(Carnet.volume(h), x["volume"]?.nombre, "\(ou), volume de la séance \(i)")
                let exos = Carnet.exercices(h)
                XCTAssertEqual(exos.map { carnet.records(seance: i, exercice: $0) }, (x["records"]?.liste ?? []).map { ($0.liste ?? []).compactMap(\.texte) }, "\(ou), records de la séance \(i)")
                records += exos.reduce(0) { $0 + carnet.records(seance: i, exercice: $1).count }
                for (j, c) in (x["chiffres"]?.liste ?? []).enumerated() {
                    let m = Carnet.chiffres(exos[j])
                    XCTAssertEqual([m.un, m.poids, m.reps, m.vol, Double(m.n)], ["un", "poids", "reps", "vol", "n"].map { c[$0]?.nombre ?? .nan }, "\(ou), chiffres de l'exercice \(j) de la séance \(i)")
                }
                let carte = carnet.carte(seance: i, aujourdHui: auj)
                XCTAssertEqual([carte.nom, carte.date, carte.meta].map(lisse), (x["carte"]?.liste ?? []).compactMap(\.texte), "\(ou), carte de la séance \(i)")
                let d = carnet.detail(seance: i, fuseau: utc), a = try XCTUnwrap(x["detail"])
                XCTAssertEqual(d.surtitre.isEmpty ? nil : lisse(d.surtitre), a["surtitre"]?.texte, "\(ou), surtitre de la séance \(i)")
                XCTAssertEqual(lisse(d.titre), a["titre"]?.texte, "\(ou), titre de la séance \(i)")
                XCTAssertEqual(lisse(d.date), a["date"]?.texte, "\(ou), date de la séance \(i)")
                XCTAssertEqual(lisse(d.temps), a["resume"]?["Temps"]?.texte, "\(ou), temps de la séance \(i)")
                XCTAssertEqual(String(d.series), a["resume"]?["Séries"]?.texte, "\(ou), séries de la séance \(i)")
                XCTAssertEqual(lisse(d.volume), a["resume"]?["Volume total"]?.texte, "\(ou), volume affiché de la séance \(i)")
                XCTAssertEqual(String(d.records), a["resume"]?["Records"]?.texte, "\(ou), nombre de records de la séance \(i)")
                XCTAssertEqual(d.note.map { lisse("Note de séance : " + $0) }, a["note"]?.texte, "\(ou), note de la séance \(i)")
                var rendus: [JSONValeur] = []
                for b in d.blocs {
                    if b.superset { rendus.append("SUPERSET") }
                    for e in b.exercices {
                        rendus.append(["nom": .texte(e.nom), "badges": .liste(e.records.map { .texte($0) }), "tempo": texte(e.tempo.map { "TEMPO " + $0 }), "entete": .liste(e.colonnes.map { .texte($0) }),
                                       "lignes": .liste(e.lignes.map { ["cellules": .liste($0.cellules.map { .texte($0) }), "fait": .bool($0.fait), "top": .bool($0.top)] }), "note": texte(e.note.map { "Note : " + $0 })])
                    }
                }
                XCTAssertEqual(lisse(.liste(rendus)).canonique, a["blocs"]?.canonique, "\(ou), exercices de la séance \(i)")
            }
            for x in L["travail"]?.liste ?? [] {
                let serie = Carnet.series(Carnet.exercices(carnet.historique[Int(x["seance"]?.nombre ?? 0)])[Int(x["exercice"]?.nombre ?? 0)])[Int(x["serie"]?.nombre ?? 0)]
                let h = carnet.historique[Int(x["seance"]?.nombre ?? 0)]
                let e = Carnet.exercices(h)[Int(x["exercice"]?.nombre ?? 0)]
                XCTAssertEqual(carnet.reference1RM(e["exerciceId"], jour: h["date"]?.texte ?? ""), x["repere"]?.nombre, "\(ou), repère \(x.canonique)")
                XCTAssertEqual(Carnet.estSerieDeTravail(serie, repere: x["repere"]?.nombre ?? 0), x["rendu"]?.bool, "\(ou), série de travail \(x.canonique) \(serie.canonique)")
                if x["rendu"] == false { horsTravail += 1 }
            }
            for x in L["suggestions"]?.liste ?? [] {
                let sug = carnet.suggestion(x["exo"] ?? .nul)
                let rendu: JSONValeur = sug.map { ["increment": .nombre($0.increment), "max": .nombre($0.max), "parRir": .bool($0.parRir), "temps": .bool($0.temps)] } ?? .nul
                XCTAssertEqual(rendu.canonique, ouNul(x["rendu"]), "\(ou), charge proposée \(x["exo"]?.canonique ?? "?")")
                if sug != nil { suggestions += 1 }
            }
            // La bibliothèque : ce que montre la fenêtre « Exercices », dans le même ordre.
            let poidsCorps = Calculs(coffre: coffre(monde), aujourdHui: auj, fuseau: utc).dernierPoidsConnu(auj)
            for x in L["choix"]?.liste ?? [] {
                let onglet = Carnet.ChoixExercices.Onglet(rawValue: x["onglet"]?.texte ?? "") ?? .tous
                let c = carnet.choix(recherche: x["q"]?.texte ?? "", groupe: x["groupe"]?.texte ?? "", materiel: x["materiel"]?.texte ?? "", onglet: onglet, aujourdHui: auj, poidsCorps: poidsCorps)
                let ouChoix = "\(ou), bibliothèque « \(x["q"]?.texte ?? "") » \(x["groupe"]?.texte ?? "") \(x["materiel"]?.texte ?? "") \(x["onglet"]?.texte ?? "")"
                XCTAssertEqual(lisse(c.compte), x["compte"]?.texte, ouChoix)
                XCTAssertEqual(c.vide, x["vide"].flatMap { $0.estNul ? nil : $0.texte }, ouChoix)
                // L'appli web ne dessine d'abord que les 40 premières lignes. Les six premières sont relevées en entier,
                // et toutes celles qui disent un niveau de force : à côté du nom, ou en jauge dans l'onglet « Niveau ».
                let lignes: [JSONValeur] = (c.principaux + c.secondaires).prefix(40).enumerated().map { rang, l in
                    guard rang < 6 || l.niveau != nil || l.jauge != nil else { return [.texte(l.id)] }
                    let badge: JSONValeur = l.niveau.map { [.texte($0.nom), .nombre(Double($0.rang))] } ?? .nul
                    let jauge: JSONValeur = l.jauge.map { [$0.position.flatMap { Double(MathJS.fixe($0, 0)) }.map { .nombre($0) } ?? .nul, .nombre(Double($0.rang)), .texte(lisse($0.texte))] } ?? .nul
                    if l.niveau != nil { badges += 1 }
                    if l.jauge?.position != nil { jauges += 1 }
                    return [.texte(l.id), .texte(l.nom), .texte(lisse(l.muscles)), .texte(lisse(l.sousTitre)), badge, jauge]
                }
                XCTAssertEqual(JSONValeur.liste(lignes).canonique, x["lignes"]?.canonique, ouChoix)
                let titres: [[String]] = c.secondaires.isEmpty || c.principaux.count >= 40 ? [] : [[String(c.principaux.count), c.titreSecondaires]]
                XCTAssertEqual(titres, (x["titres"]?.liste ?? []).map { [$0.liste?[0].canonique ?? "?", $0.liste?[1].texte ?? "?"] }, ouChoix)
                choisis += lignes.count
                if !c.secondaires.isEmpty { enSecondaire += 1 }
            }
            for x in L["similaires"]?.liste ?? [] {
                XCTAssertEqual(carnet.similaires(x.liste?[0].texte ?? "").map(\.id), (x.liste?[1].liste ?? []).compactMap(\.texte), "\(ou), exercices proches de \(x.liste?[0].texte ?? "?")")
            }
            // La carte « Séance du jour ».
            let proposee = Calculs(coffre: coffre(monde), aujourdHui: auj, fuseau: utc).seanceAAfficher()
            let carteDuJour: JSONValeur = proposee.map { ["id": carnet.programmes[$0.rang]["id"] ?? .nul, "d": .texte($0.derniere), "titre": .texte($0.titre)] } ?? .nul
            XCTAssertEqual(carteDuJour.canonique, ouNul(L["aAfficher"]), "\(ou), la séance du jour")
            if let t = proposee?.titre { titres.insert(t.hasPrefix("Prochaine") ? "prochaine" : t) }
            for x in L["dates"]?.liste ?? [] {
                let j = x["j"]?.texte ?? ""
                XCTAssertEqual(lisse(DatesFr.proche(j, aujourdHui: auj)), x["proche"]?.texte, j)
                XCTAssertEqual(lisse(DatesFr.longue(j)), x["longue"]?.texte, j)
            }
        }
        XCTAssertGreaterThan(badges, 15)
        XCTAssertGreaterThan(jauges, 15)
        XCTAssertGreaterThan(programmes, 40)
        XCTAssertGreaterThan(seances, 120)
        XCTAssertGreaterThan(records, 100)
        XCTAssertGreaterThan(suggestions, 40)
        XCTAssertGreaterThan(horsTravail, 100)
        XCTAssertEqual(titres, ["Séance du jour", "prochaine"])
        XCTAssertGreaterThan(choisis, 4000)
        XCTAssertGreaterThan(enSecondaire, 60)
    }

    /// Dans le relevé de l'écran, ce qui est vide ou faux n'est pas écrit.
    private func leger(_ v: JSONValeur) -> JSONValeur {
        switch v {
        case .liste(let l): return .liste(l.map(leger))
        case .objet(let o): return .objet(o.filter { $0.value != .nul && $0.value != .bool(false) }.mapValues(leger))
        default: return v
        }
    }

    @MainActor
    private func vue(_ e: Entrainement) -> JSONValeur { leger(vueEntiere(e)) }

    /// Ce que l'écran de la séance montre, écrit comme le relevé de l'appli web.
    @MainActor
    private func vueEntiere(_ e: Entrainement) -> JSONValeur {
        guard let v = e.vue() else { return .nul }
        func suite(_ s: Entrainement.VueSerie) -> JSONValeur {
            ["record": texte(s.record), "rir": texte(s.choixRir.map { $0.map { $0.choisi ? "[\($0.libelle)]" : $0.libelle }.joined(separator: " ") }), "legere": .bool(s.legere),
             "repos": s.repos.map { [.texte($0.libelle), .texte($0.chrono)] } ?? .nul, "paliers": texte(s.paliers),
             "ouverts": s.paliersOuverts.map { .liste($0.map { .liste($0.map { .texte($0) }) }) } ?? .nul]
        }
        let exercices: [JSONValeur] = v.exercices.map { x in
            if x.replie { return ["nom": .texte(x.nom), "replie": true, "progression": .texte(x.progression), "fini": .bool(x.fini)] }
            let series: [JSONValeur] = x.series.map { s in
                if let p = s.pave {
                    return ["pave": true, "titre": .texte(p.titre), "prec": texte(p.prec), "poids": texte(p.poids), "reps": .texte(p.reps), "unite": .texte(p.unite),
                            "libelles": .liste(([p.libellePoids, p.libelleReps] as [String?]).compactMap { $0 }.map { .texte($0) }), "disques": texte(p.disques?.texte), "lest": .bool(p.lest),
                            "chrono": texte(p.chrono), "valider": .texte(p.valider), "suite": suite(s)]
                }
                return ["num": .texte(s.numero), "rir": texte(s.rir), "prec": .texte(s.prec), "poids": texte(s.poids), "reps": .texte(s.reps), "attente": .texte(s.attente), "faite": .bool(s.faite), "suite": suite(s)]
            }
            return ["nom": .texte(x.nom), "replie": false, "bandeau": x.bandeau.map { [.texte($0.texte), .bool($0.fait), .bool($0.proposition)] } ?? .nul,
                    "entete": .liste(x.colonnes.map { .texte($0) }), "tempo": x.tempo.map { [.texte($0.valeur), .texte($0.resume)] } ?? .nul,
                    "objectif": [.texte(x.objectif.valeur), .texte(x.objectif.exemple)], "note": x.note.map { [.texte($0.valeur), .texte($0.exemple)] } ?? .nul, "series": .liste(series)]
        }
        return ["titre": .texte(v.titre), "progression": .texte(v.progression), "chrono": .texte(v.chrono), "notes": .texte(v.notes), "supersets": .liste(v.blocs.map { .nombre(Double($0)) }),
                "exercices": .liste(exercices)]
    }

    /// Des séances entières jouées dans l'appli web, rejouées ici geste par geste : même séance en cours après chaque
    /// geste, mêmes minuteurs de repos, mêmes questions, même écran, et à la fin la même séance rangée.
    @MainActor
    func testDesSeancesGesteParGeste() async throws {
        let scenarios = try XCTUnwrap(releve()["scenarios"]?.liste)
        XCTAssertGreaterThanOrEqual(scenarios.count, 60)
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        var gestes = 0, terminees = 0, fetes = 0, questions = 0
        for (k, sc) in scenarios.enumerated() {
            let depot = Depot(coffre: coffre(sc))
            var horloge = sc["depart"]?.nombre ?? 0, jour = sc["aujourdHui"]?.texte ?? ""
            depot.maintenant = { horloge }
            depot.aujourdHui = { jour }
            var e = Entrainement(depot: depot)
            e.fuseau = utc
            var precedent: (exos: [JSONValeur], vues: [JSONValeur]) = ([], [])
            var annulation: Entrainement.Annulation?
            for (i, etape) in (sc["etapes"]?.liste ?? []).enumerated() {
                let g = try XCTUnwrap(etape["geste"]), quoi = g["quoi"]?.texte ?? "?"
                let ou = "scénario \(k), geste \(i) (\(g.canonique))"
                horloge = etape["t"]?.nombre ?? horloge
                jour = etape["aujourdHui"]?.texte ?? jour
                XCTAssertEqual(DatesFr.jour(horloge, fuseau: utc), jour, ou)
                gestes += 1
                func entier(_ c: String) -> Int { Int(g[c]?.nombre ?? -1) }
                let ei = entier("ei"), si = entier("si"), reponse = g["reponse"] == true
                let champ = Entrainement.Champ(rawValue: g["champ"]?.texte ?? "") ?? .poids
                func nombreTape(_ v: JSONValeur?) -> Double? { v?.texte.flatMap { $0.isEmpty ? nil : JSONValeur.nombreDepuisTexte($0) } }
                var dit: (questions: [JSONValeur], annulations: [String], fetes: [JSONValeur], alertes: [String]) = ([], [], [], [])
                func question(_ t: String, _ ok: String?, _ refus: String?) { dit.questions.append(["texte": .texte(t), "ok": texte(ok), "annuler": texte(refus)]) }
                func coche(_ suite: Entrainement.SuiteCoche) {
                    var s = suite
                    if case .question(let t, let exercice) = s {
                        question(t, "Valider la série", "Corriger")
                        s = reponse ? e.confirmerInhabituel(ei, si, exercice: exercice) : .rien
                    }
                    if case .faite(let record, _) = s, let record { dit.fetes.append([.texte(record.titre), .texte(record.detail)]) }
                }
                var bilan: Entrainement.Bilan?
                func finir(_ suite: Entrainement.SuiteFin) {
                    var s = suite
                    if case .question(let t) = s {
                        question(t, "Terminer", nil)
                        s = reponse ? e.terminer(verifie: true) : .rien
                    }
                    if case .terminee(let b) = s { bilan = b }
                }
                e.tic()
                switch quoi {
                case "demarrer": XCTAssertTrue(e.demarrer(programme: g["programme"]?.texte ?? ""), ou)
                case "libre": e.demarrerLibre()
                case "demarrerAutre":
                    if let q = e.questionDejaEnCours { question(q, "Démarrer la nouvelle", nil) }
                    if reponse { if let p = g["programme"]?.texte { e.demarrer(programme: p) } else { e.demarrerLibre() } }
                case "oubliee":
                    let o = try XCTUnwrap(e.seanceOubliee(), ou)
                    question(o.question, o.ok, o.refus)
                    if !reponse { e.reprendre() } else if o.termine { finir(e.terminer()) } else { e.abandonner() }
                case "annuler": if let a = annulation { e.annuler(a) }; annulation = nil
                case "ajouterExercice": e.ajouterExercice(g["id"]?.texte ?? "")
                case "remplacer": e.remplacerExercice(ei, par: g["id"]?.texte ?? "")
                case "valider": coche(e.valider(ei, si))
                case "basculer": coche(e.basculer(ei, si))
                case "ajuster": e.ajuster(ei, si, champ, g["delta"]?.nombre ?? 0)
                case "saisir": e.saisir(ei, si, champ, g["texte"]?.texte ?? "")
                case "modifier": e.modifier(ei, si, champ, nombreTape(g["valeur"]))
                case "ajouterSerie": e.ajouterSerie(ei)
                case "retirerSerie": if let a = e.retirerSerie(ei, si) { annulation = a; dit.annulations.append(a.message) }
                case "retirerExercice": if let a = e.retirerExercice(ei) { annulation = a; dit.annulations.append(a.message) }
                case "repli": e.basculerRepli(ei)
                case "replierTous": e.replierTous(g["replier"] == true)
                case "basculerNote": e.basculerNote(ei)
                case "noter": e.noter(ei, g["texte"]?.texte ?? "")
                case "noterSeance": e.noterSeance(g["texte"]?.texte ?? "")
                case "reprendre": e.reprendrePrecedente(ei, si)
                case "technique": e.choisirTechnique(ei, si, g["technique"]?.texte)
                case "rir": e.choisirRir(ei, si, g["valeur"].flatMap { $0.estNul ? nil : $0.nombre })
                case "ouvrirRir": e.ouvrirRir(ei, si)
                case "fermerRir": e.fermerRir()
                case "ajouterPalier": e.ajouterPalier(ei, si)
                case "modifierPalier": e.modifierPalier(ei, si, entier("pi"), champ, nombreTape(g["valeur"]))
                case "retirerPalier": e.retirerPalier(ei, si, entier("pi"))
                case "basculerPaliers": e.basculerPaliers(ei, si)
                case "chrono": e.basculerChrono(ei, si)
                case "lest": e.ajouterLest(ei)
                case "arreterRepos": e.arreterRepos(ei, si)
                case "ajusterRepos": e.ajusterRepos(ei, g["delta"]?.nombre ?? 0)
                case "appliquerSuggestion": e.appliquerSuggestion(ei)
                case "ignorerSuggestion": e.ignorerSuggestion(ei)
                case "tempo": if let m = e.changerTempo(ei, g["texte"]?.texte ?? "") { dit.alertes.append(m) }
                case "plage": if let m = e.changerPlage(ei, g["texte"]?.texte ?? "") { dit.alertes.append(m) }
                case "deplacer": e.deplacerExercice(ei, Int(g["delta"]?.nombre ?? 0))
                case "tic": break
                case "relancer":
                    // L'app fermée puis rouverte : un moteur neuf relit la séance gardée sur l'appareil.
                    e = Entrainement(depot: depot)
                    e.fuseau = utc
                    e.tic()
                    annulation = nil
                case "abandonner": e.abandonner()
                case "terminer": finir(e.terminer())
                default: XCTFail("geste inconnu : \(quoi)")
                }

                // L'état après le geste.
                let etat = try XCTUnwrap(etape["etat"])
                let attendus: [JSONValeur] = (etat["s"]?["exercices"]?.liste ?? []).map { x in x.nombre.map { precedent.exos[Int($0)] } ?? x }
                var attendu = etat["s"]?.objet
                attendu?["exercices"] = .liste(attendus)
                let ici = e.seance?.json.canonique ?? "null", web = attendu.map { JSONValeur.objet($0).canonique } ?? "null"
                if ici != web {
                    // Pour s'y retrouver : l'exercice qui diffère, sinon le reste de la séance.
                    let miens = e.seance?.exercices.map(\.json) ?? []
                    if let x = zip(miens, attendus).enumerated().first(where: { $0.element.0 != $0.element.1 }) {
                        XCTFail("\(ou) : la séance, exercice \(x.offset)\n  ici : \(x.element.0.canonique)\n  web : \(x.element.1.canonique)")
                    } else {
                        var a = e.seance?.champs ?? [:], b = attendu ?? [:]
                        a["exercices"] = nil
                        b["exercices"] = nil
                        XCTFail("\(ou) : la séance (\(miens.count) exercices ici, \(attendus.count) dans l'appli web)\n  ici : \(JSONValeur.objet(a).canonique)\n  web : \(JSONValeur.objet(b).canonique)")
                    }
                }
                XCTAssertEqual(JSONValeur.objet(e.repos.mapValues { .nombre($0) }).canonique, etat["repos"]?.canonique, "\(ou) : les repos")
                XCTAssertEqual(e.rirDemande.map { [$0.ei, $0.si] }, etat["rir"]?.liste?.map { Int($0.nombre ?? -1) }, "\(ou) : la demande de RIR")
                XCTAssertEqual(e.paliersOuverts.sorted(), (etat["paliers"]?.liste ?? []).compactMap(\.texte), "\(ou) : les paliers dépliés")
                XCTAssertEqual(JSONValeur.liste(dit.questions).canonique, etat["dit"]?["questions"]?.canonique, "\(ou) : les questions")
                XCTAssertEqual(dit.annulations, (etat["dit"]?["annulations"]?.liste ?? []).compactMap(\.texte), "\(ou) : ce qui peut s'annuler")
                XCTAssertEqual(JSONValeur.liste(dit.fetes).canonique, etat["dit"]?["fetes"]?.canonique, "\(ou) : les records fêtés")
                XCTAssertEqual(dit.alertes, (etat["dit"]?["alertes"]?.liste ?? []).compactMap(\.texte), "\(ou) : les refus")
                fetes += dit.fetes.count
                questions += dit.questions.count
                // L'écran.
                var vueAttendue = etat["vue"]?.objet
                let vuesAttendues: [JSONValeur] = (etat["vue"]?["exercices"]?.liste ?? []).map { x in x.nombre.map { precedent.vues[Int($0)] } ?? x }
                vueAttendue?["exercices"] = .liste(vuesAttendues)
                let rendue = lisse(vue(e))
                if let va = vueAttendue {
                    let a = lisse(JSONValeur.objet(va))
                    if rendue.canonique != a.canonique {
                        // Pour s'y retrouver : l'exercice qui diffère.
                        for (x, (r, w)) in zip(rendue["exercices"]?.liste ?? [], a["exercices"]?.liste ?? []).enumerated() where r != w {
                            XCTFail("\(ou) : l'écran, exercice \(x)\n  ici : \(r.canonique)\n  web : \(w.canonique)")
                            break
                        }
                        var r = rendue.objet ?? [:], w = a.objet ?? [:]
                        r["exercices"] = nil
                        w["exercices"] = nil
                        XCTAssertEqual(JSONValeur.objet(r).canonique, JSONValeur.objet(w).canonique, "\(ou) : l'en-tête de l'écran")
                        XCTAssertEqual(rendue["exercices"]?.liste?.count, a["exercices"]?.liste?.count, "\(ou) : le nombre d'exercices à l'écran")
                    }
                } else { XCTAssertEqual(rendue, .nul, "\(ou) : plus d'écran de séance") }
                precedent = e.seance == nil ? ([], []) : (attendus, vuesAttendues)
                if let p = etape["programmes"] { XCTAssertEqual(JSONValeur.liste(depot.coffre.programmes).canonique, p.canonique, "\(ou) : les programmes") }

                // La séance rangée.
                if let fin = g["fin"] {
                    terminees += 1
                    let b = try XCTUnwrap(bilan, ou)
                    var rangee = depot.coffre.seances.first?.objet ?? [:], web = fin["entree"]?.objet ?? [:]
                    let id = rangee["id"]?.texte ?? ""
                    XCTAssertTrue(id.hasPrefix("hist_") && id.count == (web["id"]?.texte ?? "").count, "\(ou) : l'identifiant \(id)")
                    rangee["id"] = nil
                    web["id"] = nil
                    XCTAssertEqual(JSONValeur.objet(rangee).canonique, JSONValeur.objet(web).canonique, "\(ou) : la séance rangée")
                    XCTAssertEqual(Double(depot.coffre.seances.count), fin["historique"]?.nombre, "\(ou) : l'historique")
                    XCTAssertEqual(depot.coffre.journees[web["date"]?.texte ?? ""]?.canonique, fin["journee"]?.canonique, "\(ou) : le sport du jour")
                    XCTAssertEqual(b.libre, fin["libre"] == true, "\(ou) : séance libre à proposer en programme")
                    let wb = try XCTUnwrap(fin["bilan"])
                    XCTAssertEqual(lisse(b.titre), wb["titre"]?.texte, "\(ou) : le titre du bilan")
                    XCTAssertEqual([lisse(b.tonnage), b.unite], [wb["geant"]?.texte ?? "?", wb["unite"]?.texte ?? "?"], "\(ou) : le tonnage")
                    XCTAssertEqual(b.ecart, wb["ecart"]?.texte, "\(ou) : l'écart")
                    XCTAssertEqual(b.hausse, wb["hausse"] == true, "\(ou) : hausse")
                    let tuiles: [[String]] = [[b.duree, "min", "Durée"], [lisse(JSONValeur.nombreFr(Double(b.series), decimales: 0)), b.libelleSeries, "Faites"], [String(b.records.count), b.libelleRecords, b.titreRecords]]
                    XCTAssertEqual(tuiles, (wb["tuiles"]?.liste ?? []).map { ($0.liste ?? []).compactMap(\.texte) }, "\(ou) : les tuiles du bilan")
                    XCTAssertEqual(b.records.map { [lisse($0.nom), lisse($0.texte)] }, (wb["records"]?.liste ?? []).map { ($0.liste ?? []).compactMap(\.texte) }, "\(ou) : les records du bilan")
                }
                if testRun?.failureCount ?? 0 > 12 { return }
            }
        }
        XCTAssertGreaterThan(gestes, 1800)
        XCTAssertGreaterThan(terminees, 50)
        XCTAssertGreaterThan(fetes, 8)
        XCTAssertGreaterThan(questions, 60)
    }

    /// L'éditeur de programmes de l'appli web, rejoué geste par geste : même programme en édition, même écran, mêmes
    /// refus, et les mêmes programmes enregistrés, dupliqués, supprimés.
    @MainActor
    func testLEditeurDeProgrammes() async throws {
        let scenarios = try XCTUnwrap(releve()["editions"]?.liste)
        XCTAssertGreaterThanOrEqual(scenarios.count, 30)
        var gestes = 0, enregistres = 0, refus = 0
        for (k, sc) in scenarios.enumerated() {
            let depot = Depot(coffre: coffre(sc))
            var horloge = sc["depart"]?.nombre ?? 0
            depot.maintenant = { horloge }
            depot.aujourdHui = { sc["aujourdHui"]?.texte ?? "" }
            let e = Entrainement(depot: depot)
            var annulation: Entrainement.AnnulationProgramme?
            var precedent: (exos: [JSONValeur], vues: [JSONValeur]) = ([], [])
            /// Un programme créé pendant le scénario n'a pas le même identifiant des deux côtés : celui de l'appli web → le nôtre.
            var ids: [String: String] = [:]
            func mien(_ id: String?) -> String { id.map { ids[$0] ?? $0 } ?? "" }
            for (i, etape) in (sc["etapes"]?.liste ?? []).enumerated() {
                let g = try XCTUnwrap(etape["geste"]), quoi = g["quoi"]?.texte ?? "?"
                let ou = "édition \(k), geste \(i) (\(g.canonique))"
                horloge = etape["t"]?.nombre ?? horloge
                gestes += 1
                func entier(_ c: String) -> Int { Int(g[c]?.nombre ?? -1) }
                let rang = entier("i"), si = entier("si"), reponse = g["reponse"] == true
                let champ = Entrainement.Champ(rawValue: g["champ"]?.texte ?? "") ?? .poids
                var questions: [JSONValeur] = [], annulations: [String] = [], alertes: [String] = []
                switch quoi {
                case "ouvrir": XCTAssertTrue(e.modifierProgramme(mien(g["id"]?.texte)), ou)
                case "dupliquer": e.dupliquerProgramme(mien(g["id"]?.texte))
                case "supprimer":
                    questions.append(["texte": .texte(Entrainement.questionSuppressionProgramme), "ok": "Supprimer", "annuler": .nul])
                    if reponse { e.supprimerProgramme(mien(g["id"]?.texte)) }
                case "depuisSeance":
                    questions.append(["texte": .texte(Entrainement.questionProgrammeDepuisSeance), "ok": "Créer le programme", "annuler": "Non merci"])
                    if reponse { e.creerProgramme(depuis: depot.coffre.seances[entier("seance")]) }
                case "creer": e.creerProgramme()
                case "annuler": if let a = annulation { e.annuler(a) }; annulation = nil
                case "ajouterExercice": e.ajouterAuProgramme(g["id"]?.texte ?? "")
                case "remplacer": e.remplacerDansProgramme(rang, par: g["id"]?.texte ?? "")
                case "nom": e.nommerProgramme(g["texte"]?.texte ?? "")
                case "modifierSerie": e.modifierSerieDuProgramme(rang, si, champ, g["valeur"]?.texte.flatMap { $0.isEmpty ? nil : JSONValeur.nombreDepuisTexte($0) })
                case "ajouterSerie": e.ajouterSerieAuProgramme(rang)
                case "retirerSerie": if let a = e.retirerSerieDuProgramme(rang, si) { annulation = a; annulations.append(a.message) }
                case "superset": e.basculerSuperset(rang)
                case "retirerExercice": if let a = e.retirerDuProgramme(rang) { annulation = a; annulations.append(a.message) }
                case "deplacer": e.deplacerDansProgramme(rang, Int(g["delta"]?.nombre ?? 0))
                case "technique": e.choisirTechniqueDuProgramme(rang, si, g["technique"]?.texte)
                case "tempo": if let m = e.changerTempoDuProgramme(rang, g["texte"]?.texte ?? "") { alertes.append(m) }
                case "plage": if let m = e.changerPlageDuProgramme(rang, g["texte"]?.texte ?? "") { alertes.append(m) }
                case "lest": e.ajouterLestAuProgramme(rang)
                case "fermer": e.fermerEdition(); annulation = nil
                case "enregistrer":
                    if let m = e.enregistrerProgramme() { alertes.append(m) } else { annulation = nil; enregistres += 1 }
                default: XCTFail("geste inconnu : \(quoi)")
                }
                refus += alertes.count
                let etat = try XCTUnwrap(etape["etat"])
                // Un exercice resté identique est noté, dans le relevé, par son rang au geste d'avant.
                var attendu = etat["e"]?.objet
                let exosAttendus: [JSONValeur] = (etat["e"]?["exercices"]?.liste ?? []).map { x in x.nombre.map { precedent.exos[Int($0)] } ?? x }
                attendu?["exercices"] = .liste(exosAttendus)
                if let id = attendu?["id"]?.texte { attendu?["id"] = .texte(mien(id)) }
                XCTAssertEqual(e.edition?.json.canonique ?? "null", attendu.map { JSONValeur.objet($0).canonique } ?? "null", "\(ou) : le programme en édition")
                var vueAttendue = etat["vue"]?.objet
                let vuesAttendues: [JSONValeur] = (etat["vue"]?["exercices"]?.liste ?? []).map { x in x.nombre.map { precedent.vues[Int($0)] } ?? x }
                if vueAttendue != nil { vueAttendue?["exercices"] = .liste(vuesAttendues) }
                precedent = attendu == nil ? ([], []) : (exosAttendus, vuesAttendues)
                XCTAssertEqual(JSONValeur.liste(questions).canonique, etat["dit"]?["questions"]?.canonique, "\(ou) : les questions")
                XCTAssertEqual(annulations, (etat["dit"]?["annulations"]?.liste ?? []).compactMap(\.texte), "\(ou) : ce qui peut s'annuler")
                XCTAssertEqual(alertes, (etat["dit"]?["alertes"]?.liste ?? []).compactMap(\.texte), "\(ou) : les refus")
                // L'écran de l'éditeur.
                var rendue: JSONValeur = .nul
                if let v = e.vueEdition() {
                    rendue = leger(["surtitre": .texte(v.surtitre), "nom": .texte(v.nom), "groupes": .texte(v.groupes), "puces": .liste(v.puces.map { .texte($0) }),
                                    "exercices": .liste(v.exercices.map { x in
                                        ["nom": .texte(x.nom), "groupe": texte(x.groupe), "materiel": .texte(x.materiel), "superset": texte(x.superset.map { $0 ? "oui" : "non" }),
                                         "tempo": x.tempo.map { [.texte($0), .texte(x.resumeTempo)] } ?? .nul, "objectif": [.texte(x.objectif), .texte(x.exempleObjectif)],
                                         "entete": .liste(x.colonnes.map { .texte($0) }),
                                         "series": .liste(x.series.map { s in .liste(([s.numero, s.poids, s.reps] as [String?]).compactMap { $0 }.map { .texte($0) }) }), "lest": .bool(x.lest)]
                                    })])
                }
                XCTAssertEqual(lisse(rendue).canonique, lisse(vueAttendue.map { .objet($0) } ?? .nul).canonique, "\(ou) : l'écran de l'éditeur")
                // Les programmes enregistrés : les mêmes, à l'identifiant près pour ceux qui viennent d'être créés.
                if let web = etape["programmes"]?.liste {
                    let miens = depot.coffre.programmes
                    XCTAssertEqual(miens.count, web.count, "\(ou) : le nombre de programmes")
                    for (a, b) in zip(miens, web) {
                        var x = a.objet ?? [:], y = b.objet ?? [:]
                        let idWeb = y["id"]?.texte ?? "", idIci = x["id"]?.texte ?? ""
                        if idWeb != idIci {
                            XCTAssertTrue(idIci.hasPrefix("prog_") && idIci.count == idWeb.count && (ids[idWeb] == nil || ids[idWeb] == idIci), "\(ou) : l'identifiant \(idIci) face à \(idWeb)")
                            ids[idWeb] = idIci
                        }
                        x["id"] = nil
                        y["id"] = nil
                        XCTAssertEqual(JSONValeur.objet(x).canonique, JSONValeur.objet(y).canonique, "\(ou) : le programme \(idWeb)")
                    }
                }
                XCTAssertEqual((depot.coffre.tombes["programmes_musculation"] ?? [:]).keys.sorted(), (etape["tombes"]?.liste ?? []).compactMap { $0.texte }.map { mien($0) }.sorted(), "\(ou) : les suppressions à envoyer")
                if testRun?.failureCount ?? 0 > 12 { return }
            }
        }
        XCTAssertGreaterThan(gestes, 900)
        XCTAssertGreaterThan(enregistres, 30)
        XCTAssertGreaterThan(refus, 15)
    }

    /// Un exercice personnalisé créé ou modifié : la même fiche que dans la fenêtre de l'appli web.
    /// La fiche d'un exercice : comment le faire, le résumé (chiffres, records, niveau de force), l'historique, la courbe.
    func testLaFicheDUnExercice() throws {
        let comptes = try XCTUnwrap(releve()["comptes"]?.liste)
        var fiches = 0, avecSeances = 0, avecNiveau = 0, sansRepere = 0, courbes = 0, avecPhotos = 0, inconnus = 0, modifiables = 0, aPart = 0, periodesVides = 0
        func textes(_ v: JSONValeur?) -> [String] { (v?.liste ?? []).compactMap(\.texte) }
        for monde in comptes {
            let c = coffre(monde), carnet = Carnet(coffre: c), auj = monde["aujourdHui"]?.texte ?? ""
            let pc = Calculs(coffre: c, aujourdHui: auj).dernierPoidsConnu(auj)
            for x in monde["lectures"]?["fiches"]?.liste ?? [] {
                let id = x.liste?[0].texte ?? "", web = x.liste?[1] ?? .nul, ou = "compte \(monde["graine"]?.canonique ?? "?"), fiche de \(id)"
                guard let f = carnet.fiche(id, aujourdHui: auj, poidsCorps: pc) else {
                    XCTAssertTrue(web.estNul, "\(ou) : l'appli web l'ouvre")
                    inconnus += 1
                    continue
                }
                guard web.objet != nil else { XCTFail("\(ou) : l'appli web ne l'ouvre pas"); continue }
                fiches += 1
                // Instructions.
                XCTAssertEqual(lisse(f.nom), web["titre"]?.texte, ou)
                XCTAssertEqual([f.principal] + f.secondaires, textes(web["muscles"]), ou)
                XCTAssertEqual(f.coiffe.map { "Coiffe des rotateurs : \($0)." }, web["coiffe"]?.texte, ou)
                XCTAssertEqual(JSONValeur.liste(f.faisceaux.map { [.texte($0.groupe), .liste($0.puces.map { .texte(($0.principal ? "*" : "") + $0.nom) })] }).canonique, web["faisceaux"]?.canonique, ou)
                XCTAssertEqual(f.faisceauxEstimes, web["estimes"] == true, ou)
                XCTAssertEqual(f.materiel, web["materiel"]?.texte, ou)
                XCTAssertEqual(f.modifiable, web["modifiable"] == true, ou)
                XCTAssertEqual(f.consignes.map(lisse), textes(web["consignes"]), ou)
                XCTAssertEqual(f.photos, textes(web["images"]), ou)
                if let photo = f.photos.first, photo.contains("/free-exercise-db@") {
                    // Un dépôt que l'appli web ne reconnaît pas quand il est suivi de sa version : l'app le nomme.
                    XCTAssertEqual(f.provenance?.texte, "Photo : free-exercise-db (domaine public)", ou)
                } else {
                    XCTAssertEqual(f.provenance?.texte, web["source"]?.texte, ou)
                }
                if !f.photos.isEmpty { avecPhotos += 1 }
                if f.modifiable { modifiables += 1 }
                // Résumé.
                XCTAssertEqual(JSONValeur.liste([["Séances", .texte(String(f.seances))], ["Séries", .texte(String(f.series))], ["Dernière fois", .texte(f.derniere)]]).canonique, web["kpis"]?.canonique, ou)
                XCTAssertEqual(f.seances == 0, web["vide"]?.texte != nil, ou)
                if let vide = web["vide"]?.texte { XCTAssertEqual(vide, Carnet.FicheExercice.sansSeance, ou) }
                XCTAssertEqual(JSONValeur.liste(f.records.map { [.texte($0.titre), .texte(lisse($0.valeur)), $0.detail.map { .texte(lisse($0)) } ?? .nul] }).canonique, web["records"]?.canonique, ou)
                if f.mesures.count < 4 { aPart += 1 }
                let niveau = web["niveau"] ?? .nul
                if niveau.estNul {
                    XCTAssertNil(f.jauge, ou)
                    XCTAssertFalse(f.sansRepere, ou)
                } else if let sans = niveau["sans"]?.texte {
                    XCTAssertNil(f.jauge, ou)
                    XCTAssertTrue(f.sansRepere, ou)
                    XCTAssertEqual(sans, Carnet.FicheExercice.sansRepereDeForce, ou)
                    sansRepere += 1
                } else {
                    let j = try XCTUnwrap(f.jauge, ou)
                    avecNiveau += 1
                    XCTAssertEqual(JSONValeur.liste(j.paliers.map { [.texte($0.nom), .texte(lisse($0.charge))] }).canonique, niveau["legende"]?.canonique, ou)
                    XCTAssertEqual(j.position.flatMap { Double(MathJS.fixe($0, 1)) }, niveau["marqueur"]?.texte.flatMap { Double($0.dropLast()) }, ou)
                    XCTAssertEqual(j.titre.map(lisse), niveau["titre"]?.texte, ou)
                    XCTAssertEqual(lisse(j.note), niveau["note"]?.texte, ou)
                    XCTAssertEqual(j.position, niveau["brut"]?["position"]?.nombre, ou)
                    XCTAssertEqual(j.rang.map(Double.init), niveau["brut"]?["indexNiveau"]?.nombre, ou)
                }
                // Historique : toutes les séances, la plus récente en tête.
                let passes = web["historique"]?.liste ?? []
                XCTAssertEqual(f.passages.count, passes.count, ou)
                XCTAssertEqual(f.passages.isEmpty, web["jamais"]?.texte != nil, ou)
                for (p, w) in zip(f.passages, passes) {
                    XCTAssertEqual(p.seance, w["id"]?.texte, ou)
                    XCTAssertEqual(c.seances[p.rang]["id"]?.texte, w["id"]?.texte, ou)
                    XCTAssertEqual(lisse(p.nom), w["nom"]?.texte, ou)
                    XCTAssertEqual(p.date + " ›", w["date"]?.texte, ou)
                    XCTAssertEqual(p.colonnes, textes(w["entete"]), ou)
                    XCTAssertEqual(JSONValeur.liste(p.lignes.map { ["cellules": .liste($0.cellules.map { .texte(lisse($0)) }), "fait": .bool($0.fait), "top": .bool($0.top)] }).canonique, w["lignes"]?.canonique, "\(ou), séance \(p.seance ?? "?")")
                    XCTAssertEqual(p.note.map { lisse("Note : " + $0) }, w["note"]?.texte, ou)
                }
                if !f.passages.isEmpty { avecSeances += 1 }
                // La courbe : les mesures proposées, celles cochées d'office, et les points de chaque période.
                if f.seances > 0 {
                    XCTAssertEqual(JSONValeur.liste(f.mesures.map { [.texte($0.nom), .bool(Carnet.FicheExercice.mesuresCochees.contains($0.cle))] }).canonique, web["puces"]?.canonique, ou)
                    for periode in Carnet.Periode.allCases {
                        var w = try XCTUnwrap(web["courbes"]?[periode.rawValue], "\(ou), période \(periode.rawValue)")
                        if let renvoi = w.texte { w = try XCTUnwrap(web["courbes"]?[String(renvoi.dropFirst("comme ".count))], ou) }
                        let courbe = carnet.courbe(id, periode: periode, aujourdHui: auj)
                        XCTAssertEqual(courbe.dates, textes(w["dates"]), "\(ou), période \(periode.rawValue)")
                        XCTAssertEqual(courbe.dates.isEmpty, w["vide"] == true, "\(ou), période \(periode.rawValue)")
                        XCTAssertEqual(JSONValeur.liste(courbe.series.map { [.texte($0.nom), .liste($0.points.map { $0.map { .nombre($0) } ?? .nul })] }).canonique, w["series"]?.canonique, "\(ou), période \(periode.rawValue)")
                        courbes += 1
                        if courbe.dates.isEmpty { periodesVides += 1 }
                    }
                } else {
                    XCTAssertEqual(web["courbes"]?.objet?.count, 0, ou)
                }
            }
        }
        XCTAssertGreaterThan(fiches, 200)
        XCTAssertGreaterThan(avecSeances, 80)
        XCTAssertGreaterThan(avecNiveau, 20)
        XCTAssertGreaterThan(sansRepere, 20)
        XCTAssertGreaterThan(aPart, 20)
        XCTAssertGreaterThan(courbes, 300)
        XCTAssertGreaterThan(periodesVides, 5)
        XCTAssertGreaterThan(avecPhotos, 10)
        XCTAssertGreaterThan(modifiables, 10)
        XCTAssertGreaterThan(inconnus, 3)
    }

    @MainActor
    func testLesExercicesPersonnalises() async throws {
        let cas = try XCTUnwrap(releve()["persos"]?.liste)
        XCTAssertGreaterThanOrEqual(cas.count, 50)
        var crees = 0, modifies = 0, refuses = 0
        for (k, c) in cas.enumerated() {
            var coffre = Coffre()
            coffre.exercicesPerso = c["avant"]?.liste ?? []
            let depot = Depot(coffre: coffre)
            depot.maintenant = { 1_796_751_004_242 }
            let e = Entrainement(depot: depot)
            let modifie = c["modifie"].flatMap { $0.estNul ? nil : $0.texte }
            // Le lien de la photo : tapé, ou laissé comme la fenêtre l'a rempli (celui de l'exercice qu'on modifie).
            let avant = coffre.exercicesPerso.first { $0["id"]?.texte == modifie }
            let photo = c["photo"]?.texte ?? avant?["img"]?.liste?.first?.texte ?? ""
            if c["photo"]?.texte == nil { XCTAssertEqual(photo, c["photoAffichee"]?.texte, "cas \(k) : le lien proposé") }
            let message = e.enregistrerExercice(modifie, nom: c["nom"]?.texte ?? "", groupe: c["groupe"]?.texte ?? "", secondaires: (c["secondaires"]?.liste ?? []).compactMap(\.texte),
                                                materiel: c["materiel"]?.texte ?? "", auTemps: c["temps"] == true, photo: photo)
            XCTAssertEqual(message.map { [$0] } ?? [], (c["dit"]?.liste ?? []).compactMap(\.texte), "cas \(k)")
            XCTAssertEqual(Entrainement.secondairesProposes(c["groupe"]?.texte ?? ""), (c["proposes"]?.liste ?? []).compactMap(\.texte), "cas \(k)")
            // La même liste d'exercices, à l'identifiant près pour celui qui vient d'être créé.
            let miens = depot.coffre.exercicesPerso, web = c["apres"]?.liste ?? []
            XCTAssertEqual(miens.count, web.count, "cas \(k)")
            for (a, b) in zip(miens, web) {
                var x = a.objet ?? [:], y = b.objet ?? [:]
                if x["id"] != y["id"] {
                    XCTAssertTrue((x["id"]?.texte ?? "").hasPrefix("perso_") && x["id"]?.texte?.count == y["id"]?.texte?.count, "cas \(k) : l'identifiant")
                    x["id"] = nil
                    y["id"] = nil
                }
                XCTAssertEqual(JSONValeur.objet(x).canonique, JSONValeur.objet(y).canonique, "cas \(k) (\(c.canonique))")
            }
            if message != nil { refuses += 1 } else if modifie != nil { modifies += 1 } else { crees += 1 }
            // L'exercice créé est dans la bibliothèque, à sa place alphabétique, avec ce qu'on note pour ses séries.
            if message == nil, let fiche = miens.last, modifie == nil {
                let biblio = Bibliotheque(perso: miens)
                let exo = try XCTUnwrap(biblio.trouver(fiche["id"]?.texte), "cas \(k)")
                XCTAssertTrue(exo.perso)
                XCTAssertEqual(exo.mesure.temps, c["temps"] == true)
                XCTAssertEqual(biblio.exercices.count, Bibliotheque.base.count + miens.count)
            }
        }
        XCTAssertGreaterThan(crees, 15)
        XCTAssertGreaterThan(modifies, 8)
        XCTAssertGreaterThan(refuses, 8)
    }

    /// Les exercices fusionnés de la bibliothèque : programmes, séances passées et séance en cours passent sur
    /// l'exercice gardé, comme dans l'appli web.
    /// Un exercice dans la forme du relevé des bibliothèques corrigées.
    private func ficheDeBibliotheque(_ e: Exercice) -> JSONValeur {
        ["id": .texte(e.id), "nom": .texte(e.nom), "nomEn": .texte(e.nomEn), "groupe": .texte(e.groupe), "secondaires": .liste(e.secondaires.map { .texte($0) }), "materiel": .texte(e.materiel),
         "charge": e.charge.map { .bool($0) } ?? .nul, "temps": .bool(e.temps), "img": .liste(e.photos.map { .texte($0) }), "ins": .liste(e.consignes.map { .texte($0) }), "faisceaux": e.faisceaux ?? .nul]
    }

    /// Les corrections de la bibliothèque décidées dans Administration (exercice renommé, retiré, fusionné, restauré) et
    /// les exercices créés par les autres comptes : la bibliothèque qui en résulte, et le compte qui suit.
    @MainActor
    func testLaBibliothequeCorrigee() async throws {
        let cas = try XCTUnwrap(releve()["corrections"]?.liste)
        XCTAssertGreaterThanOrEqual(cas.count, 60)
        let origine: [String: Exercice] = Bibliotheque.base.reduce(into: [:]) { $0[$1.id] = $1 }
        var retouches = 0, revenus = 0, persoRetires = 0, reecrits = 0, renommes = 0, desAutres = 0, fichesDesAutres = 0
        for (k, m) in cas.enumerated() {
            let ou = "cas \(k)", apres = try XCTUnwrap(m["apres"], ou)
            // Les deux lectures que l'appli web fait : ce sont celles du client (`DemandesTests`).
            XCTAssertEqual(apres["demandes"]?.canonique, #"[["exercices_base_overrides","id,donnees,maj"],["exercices_perso_musculation","id,utilisateur,donnees"]]"#, ou)
            let lignes = m["lignes"]?.liste ?? []

            // La bibliothèque d'origine une fois corrigée.
            var etat = Bibliotheque.Etat()
            etat.appliquer(lignes)
            XCTAssertEqual(Double(etat.base.count), apres["base"]?.nombre, ou)
            XCTAssertEqual(Double(etat.retires.count), apres["retires"]?.nombre, ou)
            let ids = Set(etat.base.map(\.id))
            XCTAssertEqual(Bibliotheque.base.map(\.id).filter { !ids.contains($0) }, (apres["sortis"]?.liste ?? []).compactMap(\.texte), "\(ou) : les exercices sortis")
            XCTAssertEqual(etat.base.map(\.id).filter { origine[$0] == nil }, (apres["entres"]?.liste ?? []).compactMap(\.texte), "\(ou) : les exercices revenus")
            XCTAssertEqual(JSONValeur.objet(etat.redirections.mapValues { .texte($0) }).canonique, apres["redirections"]?.canonique, ou)
            XCTAssertEqual(etat.supprimes.sorted { MathJS.avant($0, $1) }, (apres["supprimes"]?.liste ?? []).compactMap(\.texte), ou)
            // Les exercices retouchés : les mêmes, avec les mêmes champs.
            let web = apres["corriges"]?.liste ?? []
            for w in web {
                let e = try XCTUnwrap(etat.base.first { $0.id == w["id"]?.texte }, "\(ou) : \(w["id"]?.texte ?? "?")")
                XCTAssertEqual(ficheDeBibliotheque(e).canonique, w.canonique, ou)
            }
            for e in etat.base where origine[e.id].map({ ficheDeBibliotheque($0) != ficheDeBibliotheque(e) }) ?? true {
                XCTAssertTrue(web.contains { $0["id"]?.texte == e.id }, "\(ou) : \(e.id) retouché ici seulement")
            }
            retouches += web.count
            revenus += (apres["entres"]?.liste ?? []).count

            // Le compte : ce qu'il garde, et ce qui est réécrit.
            var coffre = self.coffre(m)
            if let s = m["seance"], !s.estNul { coffre.seanceEnCours = s }
            let depot = Depot(coffre: coffre)
            depot.maintenant = { 1_796_751_777_000 }
            depot.recevoirCorrections(lignes)
            depot.recevoirCommunaute(Bibliotheque.communaute(m["tous"]?.liste ?? [], moi: m["moi"]?.texte ?? ""))
            XCTAssertEqual(JSONValeur.liste(depot.coffre.programmes).canonique, apres["programmes"]?.canonique, "\(ou) : les programmes")
            XCTAssertEqual(JSONValeur.liste(depot.coffre.seances).canonique, apres["historique"]?.canonique, "\(ou) : les séances passées")
            XCTAssertEqual(depot.coffre.seanceEnCours?.canonique ?? "null", ouNul(apres["seance"]), "\(ou) : la séance en cours")
            XCTAssertEqual(JSONValeur.liste(depot.coffre.exercicesPerso).canonique, apres["perso"]?.canonique, "\(ou) : ses exercices")
            XCTAssertEqual(JSONValeur.liste(depot.coffre.communaute).canonique, apres["communaute"]?.canonique, "\(ou) : les exercices des autres")
            XCTAssertEqual((depot.coffre.tombes["exercices_perso_musculation"] ?? [:]).keys.sorted { MathJS.avant($0, $1) }, (apres["tombes"]?.liste ?? []).compactMap(\.texte), "\(ou) : les exercices à retirer du serveur")
            XCTAssertEqual(depot.coffre.exercicesSupprimes, etat.supprimes, ou)
            if !(apres["tombes"]?.liste ?? []).isEmpty { persoRetires += 1 }
            if JSONValeur.liste(depot.coffre.programmes).canonique != m["programmes"]?.canonique || JSONValeur.liste(depot.coffre.seances).canonique != m["historique"]?.canonique { reecrits += 1 }
            // Une seconde passe ne change plus rien au compte ; elle écarte seulement, parmi les exercices des autres
            // comptes lus depuis, ceux que l'administration a retirés (comme l'appli web à sa passe suivante).
            var attendu = depot.coffre
            attendu.communaute.removeAll { ($0["id"]?.texte).map(etat.supprimes.contains) ?? false }
            XCTAssertFalse(depot.appliquerBibliotheque(), "\(ou), seconde passe")
            XCTAssertEqual(depot.coffre, attendu, "\(ou), seconde passe")

            // La bibliothèque que le compte voit.
            let biblio = depot.bibliotheque
            XCTAssertEqual(Double(biblio.exercices.count), apres["proposes"]?.nombre, ou)
            XCTAssertEqual(biblio.exercices.filter { origine[$0.id] == nil || $0.perso }.map(\.id), (apres["autres"]?.liste ?? []).compactMap(\.texte), "\(ou) : les exercices qui ne sont pas d'origine")
            for x in apres["trouves"]?.liste ?? [] {
                let id = x.liste?[0].texte ?? "", ici = "\(ou), exercice \(id)"
                XCTAssertEqual(biblio.trouver(id).map { ficheDeBibliotheque($0).canonique } ?? "null", ouNul(x.liste?[1]), ici)
                XCTAssertEqual(biblio.exercices.contains { $0.id == id }, x.liste?[2] == true, ici)
                XCTAssertEqual(biblio.cible(id), x.liste?[3].texte, ici)
            }
            // Dans la bibliothèque à l'écran : les exercices renommés et ceux des autres comptes, à leur place.
            let carnet = Carnet(coffre: depot.coffre)
            // La fiche de ses exercices et de ceux des autres comptes : seul le créateur peut modifier le sien.
            for x in apres["fiches"]?.liste ?? [] {
                let id = x.liste?[0].texte ?? "", ici = "\(ou), fiche de \(id)"
                let f = try XCTUnwrap(carnet.fiche(id, aujourdHui: "2026-12-08", poidsCorps: 70), ici)
                XCTAssertEqual(lisse(f.nom), x.liste?[1].texte, ici)
                XCTAssertEqual(f.modifiable, x.liste?[2] == true, ici)
                XCTAssertEqual(f.dUnAutre ? Carnet.FicheExercice.creeParUnAutre : nil, x.liste?[3].texte, ici)
                if f.dUnAutre { fichesDesAutres += 1 }
            }
            for (q, attendu) in zip(["nouveau nom", "des autres", "corrigee"], apres["choix"]?.liste ?? []) {
                let c = carnet.choix(recherche: q, groupe: "", materiel: "", pratiques: false, aujourdHui: "2026-12-08")
                XCTAssertEqual((c.principaux + c.secondaires).map(\.id), (attendu.liste ?? []).compactMap(\.texte), "\(ou), recherche « \(q) »")
                if q == "nouveau nom" && c.principaux.count > 1 { renommes += 1 }
                if q == "des autres" && !c.principaux.isEmpty { desAutres += 1 }
            }
        }
        XCTAssertGreaterThan(retouches, 30)
        XCTAssertGreaterThan(revenus, 2)
        XCTAssertGreaterThan(persoRetires, 2)
        XCTAssertGreaterThan(reecrits, 20)
        XCTAssertGreaterThan(renommes, 1)
        XCTAssertGreaterThan(desAutres, 20)
        XCTAssertGreaterThan(fichesDesAutres, 40)
    }

    @MainActor
    func testLesExercicesFusionnes() async throws {
        let cas = try XCTUnwrap(releve()["redirections"]?.liste)
        XCTAssertGreaterThanOrEqual(cas.count, 30)
        var reecrits = 0
        for (k, m) in cas.enumerated() {
            var c = coffre(m)
            if let s = m["seance"], !s.estNul { c.seanceEnCours = s }
            let depot = Depot(coffre: c)
            depot.maintenant = { 1_796_751_000_000 }
            var envois = 0
            depot.auChangementLocal = { envois += 1 }
            let touche = depot.appliquerRedirections(Bibliotheque())
            /// Sans les versions (l'heure du relevé), ni l'action notée par l'appli web sur la séance en cours.
            func sans(_ v: JSONValeur?, _ cles: [String]) -> String {
                guard var o = v?.objet else { return "null" }
                for cle in cles { o[cle] = nil }
                return JSONValeur.objet(o).canonique
            }
            let apres = try XCTUnwrap(m["apres"])
            for (table, miens, avant) in [("programmes", depot.coffre.programmes, c.programmes), ("historique", depot.coffre.seances, c.seances)] {
                let web = apres[table]?.liste ?? []
                XCTAssertEqual(miens.map { sans($0, ["maj"]) }, web.map { sans($0, ["maj"]) }, "cas \(k), \(table)")
                // Ce qui a changé prend la version de maintenant ; le reste garde la sienne.
                for (i, x) in miens.enumerated() {
                    let change = sans(x, ["maj"]) != sans(avant[i], ["maj"])
                    XCTAssertEqual(x["maj"]?.nombre, change ? 1_796_751_000_000 : avant[i]["maj"]?.nombre, "cas \(k), \(table) \(i)")
                    XCTAssertEqual(web[i]["maj"]?.nombre != avant[i]["maj"]?.nombre, change, "cas \(k), \(table) \(i) dans l'appli web")
                    if change { reecrits += 1 }
                }
            }
            XCTAssertEqual(sans(depot.coffre.seanceEnCours, ["tempsMort", "derniereAction"]), sans(apres["seance"], ["tempsMort", "derniereAction"]), "cas \(k), la séance en cours")
            let change = depot.coffre.programmes != c.programmes || depot.coffre.seances != c.seances
            XCTAssertEqual(envois > 0, change, "cas \(k) : un envoi est prévu si quelque chose a changé")
            XCTAssertEqual(touche, change || depot.coffre.seanceEnCours != c.seanceEnCours, "cas \(k)")
            // Une seconde passe ne change plus rien.
            XCTAssertFalse(depot.appliquerRedirections(Bibliotheque()), "cas \(k), seconde passe")
        }
        XCTAssertGreaterThan(reecrits, 40)
    }
}
