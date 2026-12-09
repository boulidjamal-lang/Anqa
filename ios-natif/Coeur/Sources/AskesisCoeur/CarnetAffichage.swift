import Foundation

/// Ce que l'onglet Séance montre des programmes et des séances passées — les mêmes textes que l'appli web.
extension Carnet {
    /// La carte d'un programme (`vignetteProgramme`).
    public struct CarteProgramme: Equatable, Sendable, Identifiable {
        public let id: String
        public let rang: Int
        public let nom: String
        /// « 5 exercices ».
        public let exercices: String
        /// « Dernière : hier », « Jamais faite ».
        public let derniere: String
        /// Les groupes musculaires travaillés, du plus au moins présent.
        public let groupes: [String]
        public let series: Int
    }

    public func carte(programme rang: Int, aujourdHui: String) -> CarteProgramme {
        let p = programmes[rang]
        let n = Carnet.exercices(p).count
        let der = derniereSeance(programme: p["id"])
        let g = groupes(p).enumerated().sorted { a, b in a.element.n != b.element.n ? a.element.n > b.element.n : a.offset < b.offset }.map { Bibliotheque.nomGroupe($0.element.groupe) }
        return CarteProgramme(id: p["id"]?.texte ?? MathJS.cle(p["id"]), rang: rang, nom: MathJS.cle(p["nom"]), exercices: "\(n) exercice\(n > 1 ? "s" : "")",
                              derniere: der.map { "Dernière : " + DatesFr.proche($0["date"]?.texte ?? MathJS.cle($0["date"]), aujourdHui: aujourdHui).lowercased() } ?? "Jamais faite",
                              groupes: g, series: Carnet.exercices(p).reduce(0) { $0 + Carnet.seriesProgramme($1).count })
    }

    /// L'aperçu d'un programme avant de le démarrer (`apercuProgramme`).
    public struct ApercuProgramme: Equatable, Sendable, Identifiable {
        public struct Ligne: Equatable, Sendable, Identifiable {
            public var id: Int { rang }
            public let rang: Int
            public let exerciceId: String
            public let nom: String
            public let groupe: String
            /// « Pectoraux · 3 × 8–12 · 60 kg ».
            public let detail: String
        }
        public let id: String
        /// Le rang du programme dans la liste (sa couleur).
        public let rang: Int
        /// « Dernière fois hier », « Première fois ».
        public let surtitre: String
        public let titre: String
        /// Les quatre groupes musculaires les plus présents.
        public let groupes: String
        /// « 5 exercices », « 15 séries », « ≈ 38 min ».
        public let puces: [String]
        public let lignes: [Ligne]
    }

    public func apercu(programme rang: Int, aujourdHui: String) -> ApercuProgramme {
        let p = programmes[rang]
        let exos = Carnet.exercices(p)
        let derniere = derniereSeance(programme: p["id"])
        let cles = groupes(p).enumerated().sorted { a, b in a.element.n != b.element.n ? a.element.n > b.element.n : a.offset < b.offset }.map { Bibliotheque.nomGroupe($0.element.groupe) }
        let series = exos.reduce(0) { $0 + Carnet.seriesProgramme($1).count }
        let lignes: [ApercuProgramme.Ligne] = exos.enumerated().compactMap { i, pe in
            guard let exo = trouver(pe["exerciceId"]) else { return nil }
            let l = Carnet.seriesProgramme(pe), mesure = Mesure(exo)
            var reps = Series.textePlage(pe["plage"])
            if reps.isEmpty, let premier = l.first, MathJS.vrai(premier["reps"]) { reps = premier["reps"]!.chaineJS }
            let charges = l.map { MathJS.nombre($0["poids"]) }.filter { $0 > 0 }
            let meta = ["\(l.count) × " + (reps.isEmpty ? "—" : reps + (mesure.temps ? " s" : "")),
                        charges.isEmpty ? "" : (mesure.sansCharge ? "+" : "") + JSONValeur.nombreFr(charges.reduce(-.infinity, MathJS.max)) + " kg"].filter { !$0.isEmpty }.joined(separator: " · ")
            return ApercuProgramme.Ligne(rang: i, exerciceId: exo.id, nom: exo.nom, groupe: exo.groupe, detail: "\(Bibliotheque.nomsGroupes[exo.groupe] ?? "") · \(meta)")
        }
        return ApercuProgramme(id: p["id"]?.texte ?? MathJS.cle(p["id"]), rang: rang,
                               surtitre: derniere.map { "Dernière fois " + DatesFr.proche($0["date"]?.texte ?? MathJS.cle($0["date"]), aujourdHui: aujourdHui).lowercased() } ?? "Première fois",
                               titre: MathJS.cle(p["nom"]), groupes: cles.prefix(4).joined(separator: ", "),
                               puces: ["\(exos.count) exercice\(exos.count > 1 ? "s" : "")", "\(series) série\(series > 1 ? "s" : "")", "≈ \(JSONValeur.chaineJS(MathJS.arrondi(Double(series) * 2.5))) min"], lignes: lignes)
    }

    /// « 1 séance », « 3 séances » (`accord`).
    static func accord(_ n: Double, _ mot: String) -> String { JSONValeur.nombreFr(n) + " " + (abs(n) >= 2 ? mot + "s" : mot) }

    /// La carte d'une séance passée (`renderHistoriqueSeances`).
    public struct CarteSeance: Equatable, Sendable, Identifiable {
        public let id: String
        public let rang: Int
        public let nom: String
        public let date: String
        /// « 4 exercices · 14 séries · 52 min ».
        public let meta: String
    }

    public func carte(seance rang: Int, aujourdHui: String) -> CarteSeance {
        let h = historique[rang]
        let exos = Carnet.exercices(h)
        let nbSeries = exos.reduce(0) { $0 + Carnet.series($1).count }
        return CarteSeance(id: h["id"]?.texte ?? "\(rang)", rang: rang, nom: MathJS.vrai(h["programmeNom"]) ? h["programmeNom"]!.chaineJS : "Séance libre",
                           date: DatesFr.proche(h["date"]?.texte ?? MathJS.cle(h["date"]), aujourdHui: aujourdHui),
                           meta: "\(Carnet.accord(Double(exos.count), "exercice")) · \(Carnet.accord(Double(nbSeries), "série")) · \(MathJS.cle(h["dureeMin"])) min")
    }

    /// Le détail d'une séance passée (`voirDetailHistorique`).
    public struct DetailSeance: Equatable, Sendable {
        public struct Ligne: Equatable, Sendable, Identifiable {
            public var id: Int { rang }
            public let rang: Int
            /// Le numéro de la série (ou la lettre de son type), puis ses chiffres.
            public let cellules: [String]
            public let fait: Bool
            /// La meilleure série de l'exercice.
            public let top: Bool
        }

        public struct Exercice: Equatable, Sendable, Identifiable {
            public var id: Int { rang }
            public let rang: Int
            public let exerciceId: String?
            public let nom: String
            /// « 1RM », « POIDS », « VOL », « RÉPS », « DURÉE », « LEST ».
            public let records: [String]
            public let tempo: String?
            public let colonnes: [String]
            public let lignes: [Ligne]
            public let note: String?
        }

        public struct Bloc: Equatable, Sendable, Identifiable {
            public var id: Int { exercices.first?.rang ?? 0 }
            public let superset: Bool
            public let exercices: [Exercice]
        }

        public let id: String?
        /// « Programme - Jour » : le programme en surtitre, le jour en titre.
        public let surtitre: String
        public let titre: String
        /// « lun. 7 décembre 2026 · 17:30–18:22 ».
        public let date: String
        public let temps: String
        public let series: Int
        public let volume: String
        public let records: Int
        public let blocs: [Bloc]
        public let note: String?
        /// Les groupes musculaires travaillés.
        public let groupes: [String]
    }

    /// `formatNombreFr` : comme `nombreFr`, avec l'espace fine entre les milliers.
    static func nombreFin(_ x: Double, _ decimales: Int = 1) -> String {
        JSONValeur.nombreFr(x, decimales: decimales).replacingOccurrences(of: "\u{a0}", with: "\u{202f}")
    }

    public func detail(seance rang: Int, fuseau: TimeZone = .current) -> DetailSeance {
        let h = historique[rang]
        let nomComplet = MathJS.vrai(h["programmeNom"]) ? h["programmeNom"]!.chaineJS : "Séance libre"
        var surtitre = "", titre = nomComplet
        if let coupe = nomComplet.range(of: " - ", options: .backwards), coupe.lowerBound > nomComplet.startIndex {
            surtitre = String(nomComplet[..<coupe.lowerBound])
            titre = String(nomComplet[coupe.upperBound...])
        }
        let debut = DatesFr.heure(h["debut"], fuseau: fuseau), fin = DatesFr.heure(h["fin"], fuseau: fuseau)
        let exos = Carnet.exercices(h)
        let nbSeries = exos.reduce(0) { $0 + Carnet.series($1).filter(Carnet.fait).count }
        let records = exos.map { self.records(seance: rang, exercice: $0) }
        var groupes: [String] = []
        let cartes: [DetailSeance.Exercice] = exos.enumerated().map { i, e in
            let exo = trouver(e["exerciceId"]), mes = Mesure(exo)
            if let exo, Carnet.series(e).contains(where: Carnet.fait), !groupes.contains(exo.groupe) { groupes.append(exo.groupe) }
            let series = Carnet.series(e)
            var colonnes: [String], lignes: [DetailSeance.Ligne]
            func numero(_ x: JSONValeur, _ k: Int) -> String { Series.lettreTechnique(x["technique"]?.texte) ?? String(k + 1) }
            if mes.aPart {
                // Sans charge ou au temps : une seule colonne, la série telle qu'elle se dit.
                var top = -1, mieux = 0.0
                for (k, x) in series.enumerated() {
                    let v = Carnet.fait(x) ? Series.valeur(exo, poids: x["poids"], reps: x["reps"]) : 0
                    if v > mieux { mieux = v; top = k }
                }
                colonnes = ["Série", mes.temps ? "Durée" : "Répétitions"]
                lignes = series.enumerated().map { k, x in DetailSeance.Ligne(rang: k, cellules: [numero(x, k), Series.texte(exo, poids: x["poids"], reps: x["reps"])], fait: Carnet.fait(x), top: k == top) }
            } else {
                var top = -1, best = 0.0
                for (k, x) in series.enumerated() where Carnet.fait(x) {
                    let v = Series.unRm(MathJS.nombre(x["poids"], ou: 0), MathJS.nombre(x["reps"], ou: 0))
                    if v > best { best = v; top = k }
                }
                colonnes = ["Série", "kg × rép.", "1RM est.", "Volume"]
                lignes = series.enumerated().map { k, x in
                    let p = MathJS.nombre(x["poids"], ou: 0), r = MathJS.nombre(x["reps"], ou: 0), fait = Carnet.fait(x)
                    let un = fait ? Series.unRm(p, r) : 0, vol = fait ? p * r : 0
                    return DetailSeance.Ligne(rang: k, cellules: [numero(x, k), "\(Series.vide(x["poids"]) ? "—" : Carnet.nombreFin(p, 2)) × \(Series.vide(x["reps"]) ? "—" : JSONValeur.chaineJS(r))",
                                                                 un > 0 ? Carnet.nombreFin(un) : "–", vol > 0 ? Carnet.nombreFin(vol, 0) : "–"], fait: fait, top: k == top)
                }
            }
            return DetailSeance.Exercice(rang: i, exerciceId: e["exerciceId"]?.texte, nom: nom(e), records: records[i], tempo: MathJS.vrai(e["tempo"]) ? e["tempo"]!.chaineJS : nil,
                                         colonnes: colonnes, lignes: lignes, note: MathJS.vrai(e["notes"]) ? e["notes"]!.chaineJS : nil)
        }
        let jour = h["date"]?.texte ?? MathJS.cle(h["date"])
        return DetailSeance(id: h["id"]?.texte, surtitre: surtitre, titre: titre, date: DatesFr.longue(jour) + (debut.isEmpty ? "" : " · " + debut + (fin.isEmpty ? "" : "–" + fin)),
                            temps: MathJS.vrai(h["dureeMin"]) ? h["dureeMin"]!.chaineJS + " min" : "—", series: nbSeries, volume: Carnet.nombreFin(Carnet.volume(h), 0) + " kg",
                            records: records.reduce(0) { $0 + $1.count },
                            blocs: Carnet.blocs(exos).map { DetailSeance.Bloc(superset: $0.count > 1, exercices: $0.map { cartes[$0] }) },
                            note: MathJS.vrai(h["notes"]) ? h["notes"]!.chaineJS : nil, groupes: groupes)
    }
}
