import Foundation

// MARK: Photos et consignes

extension Bibliotheque {
    private static func table(_ t: String) -> [String: [String]] {
        t.split(separator: "\n", omittingEmptySubsequences: true).reduce(into: [:]) { d, ligne in
            let c = ligne.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            if let id = c.first { d[id] = Array(c.dropFirst()) }
        }
    }

    /// Les photos de la bibliothèque (départ, arrivée), par exercice.
    static let photosBase: [String: [String]] = table(FichesBase.photos)
    /// Les consignes de la bibliothèque, étape par étape, par exercice.
    static let consignesBase: [String: [String]] = table(FichesBase.consignes)
    static let consignesMachines: [String: [String]] = machines.reduce(into: [:]) { $0[$1.id] = $1.consignes }

    /// D'où vient une photo, et ce qu'on doit en dire.
    public struct Provenance: Equatable, Sendable {
        /// « Photo : free-exercise-db (domaine public) ».
        public let texte: String
        public let lien: String
    }

    private static let provenances: [(motif: String, provenance: Provenance)] = FichesBase.sources.split(separator: "\n", omittingEmptySubsequences: true).compactMap { ligne in
        let c = ligne.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        return c.count == 5 ? (c[0], Provenance(texte: "\(c[1]) : \(c[2])\(c[4])", lien: c[3])) : nil
    }

    /// La provenance à afficher sous une photo (`sourceImageExercice`), quand elle est connue. Un dépôt se reconnaît
    /// aussi suivi de sa version (« /free-exercise-db@main/ ») : l'appli web, elle, ne dit alors rien.
    public static func provenance(_ photo: String) -> Provenance? {
        provenances.first { photo.contains($0.motif) || ($0.motif.hasSuffix("/") && photo.contains($0.motif.dropLast() + "@")) }?.provenance
    }

    /// Une image que l'app ne montre pas (`mediaTiersInterdit`) : celles de sources qui ne le permettent pas.
    public static func interdite(_ adresse: String) -> Bool {
        // Comme l'expression de l'appli web : sans tenir compte de la casse, pour les lettres sans accent.
        let u = String(String.UnicodeScalarView(adresse.unicodeScalars.map { $0.value >= 0x41 && $0.value <= 0x5A ? Unicode.Scalar($0.value + 32)! : $0 }))
        return u.contains("smartworkout") || u.contains("smart-workout") || u.contains("exercisedb.dev") || u.contains("wger.de")
    }

    /// Les photos et les consignes d'un exercice (`mediaExercice`) : celles données avec un exercice créé par
    /// quelqu'un, sinon celles de la bibliothèque. Une photo d'une source interdite n'est pas montrée ; dans l'app, celles de
    /// free-exercise-db non plus (leur dépôt prévient qu'elles ne sont peut-être pas libres), ni celles de RepDB (leur licence demande
    /// une page de crédits, que l'app n'a pas).
    public static func media(_ exo: Exercice) -> (photos: [String], consignes: [String]) {
        if !exo.photos.isEmpty { return (exo.photos.contains(where: interdite) ? [] : exo.photos, exo.consignes) }
        let photos = photosBase[exo.id] ?? [], retirees = Regles.natives && photos.contains { $0.contains("/free-exercise-db") || $0.contains("/RepDB/") }
        // Les machines que l'app ajoute portent leurs consignes ; un exercice créé par quelqu'un, sans photo, n'en montre pas (comme l'appli web).
        var consignes = consignesBase[exo.id] ?? consignesMachines[exo.id] ?? []
        if Regles.natives, let dites = BibliothequeMachines.retouches[exo.id]?.consignes { consignes = dites }
        // L'extension derrière la nuque part de la poulie basse (son nom, sa vidéo et son geste le montrent) ; la consigne de l'appli web dit « haute ».
        if Regles.natives, exo.id == "e306" { consignes = consignes.map { $0.replacingOccurrences(of: "Dos à la poulie haute", with: "Dos à la poulie basse") } }
        return (retirees ? [] : photos, consignes)
    }
}

// MARK: Niveau de force

/// Le niveau de force : le 1RM estimé rapporté au poids du corps, comparé à des repères publiés (Débutant, Novice,
/// Intermédiaire, Avancé, Élite — à peu près les 5e, 20e, 50e, 80e et 95e centiles des pratiquants). Seuls les grands
/// mouvements ont un repère.
public enum NiveauForce {
    public static let noms = ["Débutant", "Novice", "Intermédiaire", "Avancé", "Élite"]
    static let centiles: [Double] = [5, 20, 50, 80, 95]

    /// Par repère : les cinq seuils d'un homme et ceux d'une femme, en multiples du poids du corps.
    static let standards: [String: (h: [Double], f: [Double])] = FichesBase.standards.split(separator: "\n", omittingEmptySubsequences: true).reduce(into: [:]) { d, ligne in
        let c = ligne.split(separator: "\t", omittingEmptySubsequences: false)
        guard c.count == 3 else { return }
        func seuils(_ t: Substring) -> [Double] { t.split(separator: ",").compactMap { Double($0) } }
        d[String(c[0])] = (seuils(c[1]), seuils(c[2]))
    }

    /// Exercice → repère (`STANDARD_PAR_EXERCICE`).
    static let parExercice: [String: String] = FichesBase.standardParExercice.split(separator: "\n", omittingEmptySubsequences: true).reduce(into: [:]) { d, ligne in
        let c = ligne.split(separator: "\t", omittingEmptySubsequences: false)
        if c.count == 2 { d[String(c[0])] = String(c[1]) }
    }

    /// `interpolerPalier` : la valeur lue sur une ligne brisée.
    static func interpoler(_ x: Double, _ xs: [Double], _ ys: [Double]) -> Double {
        if x <= xs[0] { return ys[0] }
        for i in 1..<xs.count where x <= xs[i] {
            return ys[i - 1] + (ys[i] - ys[i - 1]) * (x - xs[i - 1]) / (xs[i] - xs[i - 1])
        }
        return ys[ys.count - 1]
    }
}

extension Carnet {
    /// Où se situe quelqu'un sur un exercice (`niveauForceExercice`).
    public struct Niveau: Equatable, Sendable {
        /// Les cinq seuils, en kilos pour ce poids de corps.
        public let seuilsKg: [Double]
        public let poidsCorps: Double
        /// La meilleure série ; sans elle, seuls les repères sont connus.
        public let best: Meilleur?
        public let ratio: Double?
        /// La place sur la jauge, de 0 à 100.
        public let position: Double?
        public let centile: Double?
        /// Le rang du niveau atteint (0 : Débutant … 4 : Élite), −1 en dessous du premier seuil.
        public let rang: Int?
        public let nom: String?
    }

    /// Le niveau de force sur un exercice, s'il a un repère. `poidsCorps` : le dernier poids connu ; `genre` : celui du
    /// profil par défaut.
    public func niveauForce(_ exerciceId: String, poidsCorps pc: Double, genre: String? = nil, dans seances: [JSONValeur]? = nil) -> Niveau? {
        guard NiveauForce.parExercice[exerciceId] != nil else { return nil }
        return niveauForce(exerciceId, meilleure: meilleur(.texte(exerciceId), dans: seances), poidsCorps: pc, genre: genre)
    }

    /// Le niveau de force de chaque exercice qui a un repère, en un seul passage sur les séances (`niveauForceExercice`
    /// pour chacun) : de quoi garnir la bibliothèque sans relire tout l'historique à chaque ligne.
    func niveauxDeForce(poidsCorps pc: Double) -> [String: Niveau] {
        var meilleures: [String: Meilleur] = [:]
        for h in historique {
            for e in Carnet.exercices(h) {
                guard let id = e["exerciceId"]?.texte, NiveauForce.parExercice[id] != nil else { continue }
                let exo = biblio.trouver(id)
                for s in Carnet.series(e) where Carnet.fait(s) {
                    let v = Series.valeur(exo, poids: s["poids"], reps: s["reps"])
                    if v > 0 && (meilleures[id] == nil || v > meilleures[id]!.valeur) { meilleures[id] = Meilleur(valeur: v, poids: s["poids"], reps: s["reps"], date: h["date"]) }
                }
            }
        }
        return NiveauForce.parExercice.keys.reduce(into: [:]) { $0[$1] = niveauForce($1, meilleure: meilleures[$1], poidsCorps: pc, genre: nil) }
    }

    private func niveauForce(_ exerciceId: String, meilleure: Meilleur?, poidsCorps pc: Double, genre: String?) -> Niveau? {
        guard let cle = NiveauForce.parExercice[exerciceId], let s = NiveauForce.standards[cle] else { return nil }
        let g = (genre.map { $0.isEmpty ? nil : $0 } ?? nil) ?? profil["gender"]?.texte
        let seuils = g == "f" ? s.f : s.h
        let kg = seuils.map { MathJS.arrondi($0 * pc * 2) / 2 }
        guard let best = meilleure else {
            return Niveau(seuilsKg: kg, poidsCorps: pc, best: nil, ratio: nil, position: nil, centile: nil, rang: nil, nom: nil)
        }
        let ratio = best.valeur / pc
        let xs = [0] + seuils + [seuils[4] * 1.25]
        var idx = -1
        for (i, t) in seuils.enumerated() where ratio >= t { idx = i }
        return Niveau(seuilsKg: kg, poidsCorps: pc, best: best, ratio: ratio, position: NiveauForce.interpoler(ratio, xs, [0, 10, 30, 50, 70, 90, 100]),
                      centile: MathJS.arrondi(NiveauForce.interpoler(ratio, xs, [0] + NiveauForce.centiles + [99])), rang: idx, nom: idx < 0 ? "Pas encore débutant" : NiveauForce.noms[idx])
    }

    /// La jauge du niveau de force, telle qu'elle se dit (`jaugeForceHTML`).
    public struct Jauge: Equatable, Sendable {
        public struct Palier: Equatable, Sendable, Identifiable {
            public var id: String { nom }
            public let nom: String
            /// « 52,5 kg ».
            public let charge: String
        }
        public let paliers: [Palier]
        /// La place du repère sur la jauge (0 à 100), une fois une série faite.
        public let position: Double?
        /// Le rang du niveau atteint (0 … 4), −1 en dessous du premier seuil.
        public let rang: Int?
        /// « Intermédiaire · plus fort que ~52 % des pratiquants ».
        public let titre: String?
        public let note: String
    }

    public func jauge(_ n: Niveau, aujourdHui: String) -> Jauge {
        let paliers = NiveauForce.noms.enumerated().map { Jauge.Palier(nom: $1, charge: JSONValeur.nombreFr(n.seuilsKg[$0]) + " kg") }
        let corps = JSONValeur.nombreFr(n.poidsCorps)
        guard let best = n.best, let ratio = n.ratio, let centile = n.centile else {
            return Jauge(paliers: paliers, position: nil, rang: nil, titre: nil,
                         note: "Fais au moins une série de cet exercice pour te situer. Repères pour ton poids (\(corps) kg), en charge maximale sur 1 répétition :")
        }
        let jour = best.date?.texte ?? MathJS.cle(best.date)
        // Dans l'app : « 60 kg × 12 hier », pas « le Hier ».
        let proche = DatesFr.proche(jour, aujourdHui: aujourdHui), recent = jour == aujourdHui || jour == Jours.decaler(aujourdHui, -1)
        let quand = Regles.natives && recent ? proche.lowercased() : "le " + DatesFr.apresLe(proche)
        return Jauge(paliers: paliers, position: n.position, rang: n.rang, titre: "\(n.nom ?? "") · plus fort que ~\(JSONValeur.chaineJS(centile)) % des pratiquants",
                     note: "1RM estimé \(JSONValeur.chaineJS(MathJS.arrondi(best.valeur))) kg (\(JSONValeur.nombreFr(MathJS.nombre(best.poids))) kg × \(MathJS.cle(best.reps)) \(quand)) · "
                        + "\(MathJS.fixe(ratio, 2).replacingOccurrences(of: ".", with: ",")) × ton poids de corps (\(corps) kg)")
    }
}

// MARK: La fiche

extension Carnet {
    /// La fiche d'un exercice (`afficherFicheExerciceBiblio`) : comment le faire, où on en est, toutes les fois où on
    /// l'a fait.
    public struct FicheExercice: Equatable, Sendable, Identifiable {
        public struct Record: Equatable, Sendable, Identifiable {
            public var id: String { titre }
            public let titre: String
            /// « 62,5 kg », ou « — » tant qu'il n'y a rien.
            public let valeur: String
            /// « × 10 rép. · 3 déc. 2026 ».
            public let detail: String?
        }

        /// Une séance où l'exercice a été fait.
        public struct Passage: Equatable, Sendable, Identifiable {
            public var id: Int { rang }
            /// Le rang de la séance dans l'historique.
            public let rang: Int
            public let seance: String?
            public let nom: String
            /// « jeu. 3 décembre 2026 ».
            public let date: String
            public let colonnes: [String]
            public let lignes: [DetailSeance.Ligne]
            public let note: String?
        }

        /// Une mesure que la courbe peut tracer.
        public struct Mesure: Equatable, Sendable, Identifiable {
            public var id: String { cle }
            public let cle: String
            /// « 1RM », « VOL », « RÉPS » (ou « DURÉE »), « POIDS ».
            public let nom: String
        }

        /// Ce que la fiche dit tant que l'exercice n'a pas été fait.
        public static let sansSeance = "Pas encore de séance sur cet exercice : la courbe et les records apparaîtront ici."
        public static let jamaisPratique = "Pas encore pratiqué."
        public static let sansRepereDeForce = "Pas de repère de force pour cet exercice, seulement pour les grands mouvements (développé couché, squat, soulevé de terre…)."
        /// Les mesures tracées d'office.
        public static let mesuresCochees: Set<String> = ["1rm", "vol", "reps"]
        /// Ce que la fiche dit d'un exercice créé par un autre compte.
        public static let creeParUnAutre = "Exercice personnalisé créé par un autre utilisateur — visible par tous, modifiable seulement par son créateur."

        public let id: String
        public let nom: String
        // Instructions
        public let photos: [String]
        public let provenance: Bibliotheque.Provenance?
        public let principal: String
        public let secondaires: [String]
        /// Les clés du muscle principal et des autres, pour colorer le corps.
        public let groupe: String
        public let groupesSecondaires: [String]
        /// L'identifiant de la vidéo de démonstration (bêta), quand l'exercice de la bibliothèque en a une.
        public let video: String?
        /// « sous-épineux et petit rond » : la coiffe des rotateurs, quand c'est elle qui travaille d'abord.
        public let coiffe: String?
        public let faisceaux: [Faisceaux.Ligne]
        public let faisceauxEstimes: Bool
        public let materiel: String
        /// Un exercice que la personne a créé : elle peut le modifier.
        public let modifiable: Bool
        /// Un exercice créé par un autre compte : visible par tous, modifiable seulement par son créateur.
        public let dUnAutre: Bool
        public let consignes: [String]
        // Résumé
        public let seances: Int
        public let series: Int
        /// « Hier », « jeu. 3 déc. », ou « — ».
        public let derniere: String
        public let records: [Record]
        /// Le niveau de force : la jauge, ou rien pour un exercice sans repère (`sansRepere`) ou qui ne se compte pas en kilos.
        public let jauge: Jauge?
        public let sansRepere: Bool
        public let mesures: [Mesure]
        // Historique
        public let passages: [Passage]
    }

    /// Les mesures que la courbe d'un exercice peut tracer (`metriquesFiche`) : sans charge ou au temps, ni 1RM ni
    /// volume en kilos — restent les répétitions (ou la durée), et la charge d'une tenue chargée.
    static func mesures(_ mes: Mesure) -> [FicheExercice.Mesure] {
        let toutes = [("1rm", "1RM"), ("vol", "VOL"), ("reps", "RÉPS"), ("poids", "POIDS")]
        let gardees = mes.aPart ? toutes.filter { $0.0 == "reps" || ($0.0 == "poids" && !mes.sansCharge) } : toutes
        return gardees.map { FicheExercice.Mesure(cle: $0.0, nom: $0.0 == "reps" && mes.aPart && mes.temps ? "DURÉE" : $0.1) }
    }

    /// Le tableau des séries d'un exercice dans une séance (`tableSeriesHTML`) : la meilleure série ressort.
    func tableau(_ e: JSONValeur) -> (colonnes: [String], lignes: [DetailSeance.Ligne]) {
        let exo = trouver(e["exerciceId"]), mes = Mesure(exo)
        let series = Carnet.series(e)
        func numero(_ x: JSONValeur, _ k: Int) -> String { Series.lettreTechnique(x["technique"]?.texte) ?? String(k + 1) }
        if mes.aPart {
            // Sans charge ou au temps : une seule colonne, la série telle qu'elle se dit.
            var top = -1, mieux = 0.0
            for (k, x) in series.enumerated() {
                let v = Carnet.fait(x) ? Series.valeur(exo, poids: x["poids"], reps: x["reps"]) : 0
                if v > mieux { mieux = v; top = k }
            }
            return (["Série", mes.temps ? "Durée" : "Répétitions"],
                    series.enumerated().map { k, x in DetailSeance.Ligne(rang: k, cellules: [numero(x, k), Series.texte(exo, poids: x["poids"], reps: x["reps"])], fait: Carnet.fait(x), top: k == top) })
        }
        var top = -1, best = 0.0
        for (k, x) in series.enumerated() where Carnet.fait(x) {
            let v = Series.unRm(MathJS.nombre(x["poids"], ou: 0), MathJS.nombre(x["reps"], ou: 0))
            if v > best { best = v; top = k }
        }
        return (["Série", "kg × rép.", "1RM est.", "Volume"], series.enumerated().map { k, x in
            let p = MathJS.nombre(x["poids"], ou: 0), r = MathJS.nombre(x["reps"], ou: 0), fait = Carnet.fait(x)
            let un = fait ? Series.unRm(p, r) : 0, vol = fait ? p * r : 0
            return DetailSeance.Ligne(rang: k, cellules: [numero(x, k), "\(Series.vide(x["poids"]) ? "—" : Carnet.nombreFin(p, 2)) × \(Series.vide(x["reps"]) ? "—" : JSONValeur.chaineJS(r))",
                                                         un > 0 ? Carnet.nombreFin(un) : "–", vol > 0 ? Carnet.nombreFin(vol, 0) : "–"], fait: fait, top: k == top)
        })
    }

    /// Les séances où l'exercice a au moins une série cochée, les plus anciennes d'abord (`seancesFicheHisto`) : depuis
    /// `seuil` (un jour) quand il est donné.
    private func passages(_ id: String, depuis seuil: String? = nil) -> [(rang: Int, h: JSONValeur, e: JSONValeur)] {
        let total = historique.count, cible = JSONValeur.texte(id)
        var liste: [(rang: Int, h: JSONValeur, e: JSONValeur, cle: String)] = []
        for (i, h) in historique.enumerated() {
            guard let e = Carnet.exercices(h).first(where: { $0["exerciceId"] == cible }), Carnet.series(e).contains(where: Carnet.fait) else { continue }
            if let seuil {
                // `h.date >= seuil` : sans jour, la séance n'est dans aucune période.
                guard let jour = h["date"]?.texte, !MathJS.avant(jour, seuil) else { continue }
            }
            liste.append((i, h, e, Carnet.cleChrono(h, i, total)))
        }
        // Tri stable : deux séances à la même clé gardent leur ordre.
        return liste.enumerated().sorted { a, b in a.element.cle != b.element.cle ? MathJS.avant(a.element.cle, b.element.cle) : a.offset < b.offset }.map { ($0.element.rang, $0.element.h, $0.element.e) }
    }

    /// La fiche d'un exercice ; rien pour un exercice inconnu. `poidsCorps` : le dernier poids connu de la personne.
    public func fiche(_ id: String, aujourdHui: String, poidsCorps: Double) -> FicheExercice? {
        guard let exo = biblio.trouver(id) else { return nil }
        let mes = Mesure(exo), cible = JSONValeur.texte(id)
        let media = Bibliotheque.media(exo)
        let fx = Faisceaux.lignes(exo)

        // Le résumé : seules les séries cochées, hors échauffement, comptent (`resumeFicheHTML`).
        var fois: [(h: JSONValeur, faites: [JSONValeur])] = []
        for h in historique {
            for x in Carnet.exercices(h) where x["exerciceId"] == cible {
                let faites = Carnet.series(x).filter { Carnet.fait($0) && $0["technique"] != .texte("echauffement") }
                if !faites.isEmpty { fois.append((h, faites)) }
            }
        }
        func jour(_ h: JSONValeur) -> String { h["date"]?.texte ?? MathJS.cle(h["date"]) }
        // Les plus récentes d'abord ; à jour égal, l'ordre de l'historique.
        fois = fois.enumerated().sorted { a, b in jour(a.element.h) != jour(b.element.h) ? MathJS.avant(jour(b.element.h), jour(a.element.h)) : a.offset < b.offset }.map(\.element)
        let nbSeries = fois.reduce(0) { $0 + $1.faites.count }

        var charge: (p: Double, r: Double, d: String)?, unRm: (u: Double, p: Double, r: Double, d: String)?, serie: (v: Double, p: Double, r: Double, d: String)?
        var seanceVol: (v: Double, d: String)?, reps: (r: Double, p: Double, d: String)?, seanceTotal: (t: Double, d: String)?
        for o in fois {
            var vol = 0.0
            let d = jour(o.h)
            for s in o.faites {
                let p = MathJS.nombre(s["poids"], ou: 0), r = MathJS.nombre(s["reps"], ou: 0), v = p * r, u = Series.unRm(p, r)
                vol += v
                if p > 0 && (charge == nil || p > charge!.p || (p == charge!.p && r > charge!.r)) { charge = (p, r, d) }
                if u > 0 && (unRm == nil || u > unRm!.u) { unRm = (u, p, r, d) }
                if v > 0 && (serie == nil || v > serie!.v) { serie = (v, p, r, d) }
                if r > 0 && (reps == nil || r > reps!.r) { reps = (r, p, d) }
            }
            if vol > 0 && (seanceVol == nil || vol > seanceVol!.v) { seanceVol = (vol, d) }
            if mes.aPart {
                let t = o.faites.reduce(0.0) { $0 + MathJS.nombre($1["reps"], ou: 0) }
                if t > 0 && (seanceTotal == nil || t > seanceTotal!.t) { seanceTotal = (t, d) }
            }
        }
        func kg(_ n: Double) -> String { Carnet.nombreFin(n, 1) + " kg" }
        func compte(_ n: Double) -> String { mes.temps ? Series.texteDuree(.nombre(n)) : JSONValeur.chaineJS(n) + " rép." }
        func ligne(_ titre: String, _ valeur: String, _ detail: String) -> FicheExercice.Record { FicheExercice.Record(titre: titre, valeur: valeur, detail: detail.isEmpty ? nil : detail) }
        let fmt = DatesFr.courte
        var records: [FicheExercice.Record]
        if mes.aPart {
            // Sans charge ou au temps : la plus longue série, la séance la plus fournie, et le lest le plus lourd s'il y en a eu.
            records = [
                ligne(mes.temps ? "Tenue la plus longue" : "Plus de répétitions", reps.map { compte($0.r) } ?? "—",
                      reps.map { ($0.p > 0 ? (mes.sansCharge ? "avec " : "à ") + Carnet.nombreFin($0.p, 1) + " kg · " : "") + fmt($0.d) } ?? ""),
                ligne(mes.temps ? "Meilleure séance (temps total)" : "Meilleure séance (répétitions)", seanceTotal.map { compte($0.t) } ?? "—", seanceTotal.map { fmt($0.d) } ?? "")
            ]
            if let c = charge {
                records.append(ligne(mes.sansCharge ? "Lest le plus lourd" : "Charge la plus lourde", kg(c.p),
                                     (mes.temps ? "· " + Series.texteDuree(.nombre(c.r)) : "× " + JSONValeur.chaineJS(c.r) + " rép.") + " · " + fmt(c.d)))
            }
        } else {
            records = [
                ligne("Charge la plus lourde", charge.map { kg($0.p) } ?? "—", charge.map { "× \(JSONValeur.chaineJS($0.r)) rép. · \(fmt($0.d))" } ?? ""),
                ligne("1RM estimé", unRm.map { kg($0.u) } ?? "—", unRm.map { "d'après \(Carnet.nombreFin($0.p, 1)) kg × \(JSONValeur.chaineJS($0.r)) · \(fmt($0.d))" } ?? ""),
                ligne("Meilleure série (volume)", serie.map { Carnet.nombreFin($0.v, 0) + " kg" } ?? "—", serie.map { "\(Carnet.nombreFin($0.p, 1)) kg × \(JSONValeur.chaineJS($0.r)) · \(fmt($0.d))" } ?? ""),
                ligne("Meilleure séance (volume)", seanceVol.map { Carnet.nombreFin($0.v, 0) + " kg" } ?? "—", seanceVol.map { fmt($0.d) } ?? ""),
                ligne("Plus de répétitions", reps.map { JSONValeur.chaineJS($0.r) + " rép." } ?? "—", reps.map { "à \(Carnet.nombreFin($0.p, 1)) kg · \(fmt($0.d))" } ?? "")
            ]
        }

        let niveau = mes.aPart ? nil : niveauForce(id, poidsCorps: poidsCorps)
        // L'historique : toutes les séances, la plus récente en tête.
        let passes: [FicheExercice.Passage] = passages(id).reversed().map { o in
            let t = tableau(o.e)
            return FicheExercice.Passage(rang: o.rang, seance: o.h["id"]?.texte, nom: MathJS.vrai(o.h["programmeNom"]) ? o.h["programmeNom"]!.chaineJS : "Séance libre",
                                         date: DatesFr.longue(jour(o.h)), colonnes: t.colonnes, lignes: t.lignes, note: MathJS.vrai(o.e["notes"]) ? o.e["notes"]!.chaineJS : nil)
        }
        return FicheExercice(id: exo.id, nom: exo.nom, photos: media.photos, provenance: media.photos.first.flatMap(Bibliotheque.provenance),
                             principal: Bibliotheque.nomsGroupes[exo.groupe] ?? "", secondaires: exo.secondaires.filter { $0 != exo.groupe }.compactMap { Bibliotheque.nomsGroupes[$0] },
                             groupe: exo.groupe, groupesSecondaires: exo.secondaires.filter { $0 != exo.groupe }, video: exo.perso ? nil : VideosSW.video(exo.id),
                             coiffe: Carnet.texteCoiffe(exo), faisceaux: fx.lignes, faisceauxEstimes: fx.estimes,
                             materiel: exo.aDisques ? exo.nomMateriel : Bibliotheque.nomsMateriels[exo.materiel] ?? "", modifiable: exo.perso && biblio.siens.contains(exo.id),
                             dUnAutre: exo.perso && !biblio.siens.contains(exo.id), consignes: media.consignes,
                             seances: fois.count, series: nbSeries, derniere: fois.first.map { DatesFr.proche(jour($0.h), aujourdHui: aujourdHui) } ?? "—", records: records,
                             jauge: niveau.map { jauge($0, aujourdHui: aujourdHui) }, sansRepere: !mes.aPart && niveau == nil, mesures: Carnet.mesures(mes), passages: passes)
    }

    // MARK: La courbe

    /// Les périodes de la courbe (`PERIODES_FICHE`).
    public enum Periode: String, CaseIterable, Sendable, Identifiable {
        case mois = "1m", trimestre = "3m", semestre = "6m", an = "1an", tout
        public var id: String { rawValue }
        public var nom: String {
            switch self {
            case .mois: return "1 m"
            case .trimestre: return "3 m"
            case .semestre: return "6 m"
            case .an: return "1 an"
            case .tout: return "Tout"
            }
        }
        /// Le nombre de jours montrés ; 0 : tout.
        var jours: Int {
            switch self {
            case .mois: return 30
            case .trimestre: return 91
            case .semestre: return 182
            case .an: return 365
            case .tout: return 0
            }
        }
    }

    /// La courbe de progression d'un exercice (`creerCourbeFiche`) : pour chaque mesure, la variation en % depuis la
    /// première séance affichée.
    public struct Courbe: Equatable, Sendable {
        public struct Serie: Equatable, Sendable, Identifiable {
            public var id: String { cle }
            public let cle: String
            public let nom: String
            /// Un point par séance ; rien quand la mesure est nulle ce jour-là.
            public let points: [Double?]
        }
        /// « 3 déc. », une par séance, la plus ancienne d'abord.
        public let dates: [String]
        public let series: [Serie]
    }

    /// Une variation telle que la courbe l'écrit : « +12,5 % », « −3 % », « 0 % ».
    public static func variation(_ v: Double) -> String { (v > 0 ? "+" : "") + nombreFin(v) + "\u{a0}%" }

    public func courbe(_ id: String, periode: Periode, aujourdHui: String) -> Courbe {
        let seuil = periode.jours > 0 ? Jours.decaler(aujourdHui, -periode.jours) : nil
        let seances = passages(id, depuis: seuil)
        let chiffres = seances.map { Carnet.chiffres($0.e) }
        let series: [Courbe.Serie] = Carnet.mesures(Mesure(biblio.trouver(id))).map { m in
            let vals: [Double] = chiffres.map { c in
                switch m.cle {
                case "1rm": return c.un
                case "vol": return c.vol
                case "reps": return c.reps
                default: return c.poids
                }
            }
            // Chaque courbe part de 0 % : sa première valeur non nulle sert de base.
            let base = vals.first { $0 > 0 }
            return Courbe.Serie(cle: m.cle, nom: m.nom, points: vals.map { v in
                guard let base else { return 0 }
                return v > 0 ? MathJS.arrondi((v / base - 1) * 1000) / 10 : nil
            })
        }
        return Courbe(dates: seances.map { DatesFr.jourCourt($0.h["date"]?.texte ?? MathJS.cle($0.h["date"])) }, series: series)
    }
}
