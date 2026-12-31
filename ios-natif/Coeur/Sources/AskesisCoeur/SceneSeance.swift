import Foundation

/// La séance en cours, un exercice à la fois : celui qu'on fait et ses voisins, la série à saisir ; après une série, le repos en
/// grand et ce qui vient ensuite ; et la séance entière en une liste. L'écran n'a plus qu'à dessiner.
extension Entrainement {
    /// Ce qu'on est allé voir de soi-même : un exercice (son repère), une de ses séries. Rien : la séance suit son cours.
    public struct Choix: Equatable, Sendable {
        public var exercice: Int
        public var serie: Int?
        public init(exercice: Int, serie: Int? = nil) { self.exercice = exercice; self.serie = serie }
    }

    public struct Scene: Equatable, Sendable {
        /// Un exercice dans la barre du haut : la part de ses séries faites.
        public struct Segment: Equatable, Sendable, Identifiable {
            public let id: Int
            public let part: Double
            public let courant: Bool
        }

        /// L'exercice d'avant ou d'après, au bord de l'écran.
        public struct Voisin: Equatable, Sendable {
            public let id: Int
            public let exerciceId: String?
            public let nom: String
            public let groupe: String
            public let fini: Bool
        }

        /// Une série de l'exercice : « Série 3 », « 14 × 12 ».
        public struct Pastille: Equatable, Sendable, Identifiable {
            public var id: Int { rang }
            public let rang: Int
            public let titre: String
            public let valeur: String
            public let faite: Bool
            public let record: Bool
            /// Celle qui est dans le pavé.
            public let choisie: Bool
        }

        /// « Haut du corps ».
        public let titre: String
        public let segments: [Segment]
        /// « 3/5 » : l'exercice à l'écran, et combien il y en a.
        public let place: String
        /// L'exercice à l'écran, ses séries dépliées ; rien dans une séance encore vide.
        public let exercice: VueExercice?
        /// « Biceps, avant-bras · 8 à 12 reps ».
        public let sousTitre: String
        /// Les muscles secondaires de l'exercice, pour son dessin.
        public let secondaires: [String]
        public let avant: Voisin?
        public let apres: Voisin?
        public let pastilles: [Pastille]
        /// La série dans le pavé : son rang, si elle est déjà faite, et la dernière fois (« 14 kg × 10 »). Rien quand l'exercice est
        /// fini et qu'on n'a pas choisi de série.
        public let serie: Int?
        public let faite: Bool
        public let derniereFois: String?
        public let repos: EtatRepos
        /// Il reste une série à faire dans la séance.
        public let resteAFaire: Bool
        /// Ce qu'on regarde n'est pas ce que la séance attend.
        public let ailleurs: Bool
        /// La question « il t'en restait combien ? », quand le repos n'est pas en grand : la série dont on parle, et les réponses.
        public let rir: DemandeRir?

        /// Le pavé de la série à l'écran.
        public var pave: Pave? { serie.flatMap { si in exercice.flatMap { $0.series.indices.contains(si) ? $0.series[si].pave : nil } } }
    }

    public struct DemandeRir: Equatable, Sendable {
        public let ei: Int
        public let si: Int
        /// « Série 3 : il t'en restait combien ? ».
        public let question: String
        public let choix: [ChoixRir]
    }

    public enum EtatRepos: Equatable, Sendable {
        case aucun
        /// Tout l'écran est à lui.
        case enGrand(GrandRepos)
        /// Il tourne encore, mais on est allé voir un autre exercice ou une autre série.
        case reduit
        /// Le temps est écoulé : à toi.
        case fini
    }

    public struct GrandRepos: Equatable, Sendable {
        /// La série qu'on vient de finir.
        public let ei: Int
        public let si: Int
        /// « Série 3 faite · 14 kg × 12 ».
        public let faite: String
        public let record: String?
        /// Trop légère pour compter par muscle.
        public let legere: Bool
        /// « Ensuite : série 4 », « Ensuite : Élévation latérale ».
        public let ensuite: String
        /// « 14 kg × 12 · la dernière fois 14 kg × 9 ».
        public let detail: String
        public let exerciceId: String?
        public let groupe: String
        /// « sur 2:20 ».
        public let duree: String
        /// « Il t'en restait combien ? » : rien pour un échauffement, une tenue, ou si la question est coupée dans les réglages.
        public let rir: [ChoixRir]?
        /// « 2 paliers », « Ajouter les paliers » d'une série dégressive.
        public let paliers: String?
    }

    /// Le repos qui avance : « 1:27 », puis « +0:08 » une fois fini.
    public struct CompteRepos: Equatable, Sendable {
        public let chrono: String
        public let part: Double
        public let fini: Bool
    }

    /// Un exercice dans la liste de toute la séance.
    public struct LigneDeSeance: Equatable, Sendable, Identifiable {
        public let id: Int
        public let rang: Int
        public let exerciceId: String?
        public let nom: String
        public let groupe: String
        public let faites: Int
        public let nombre: Int
        /// « 62,5 kg × 12 » (sa dernière série faite), « en cours », « 8 kg × 15 » (ce qui est prévu).
        public let detail: String
        public let fini: Bool
        public let enCours: Bool
        /// Enchaîné avec le précédent, sans repos (un superset).
        public let lie: Bool
    }

    // MARK: Où en est la séance

    /// La dernière série cochée, d'après son heure.
    func derniereFaite() -> (ei: Int, si: Int)? {
        guard let s = seance else { return nil }
        var derniere: (ei: Int, si: Int, quand: Double)?
        for (ei, exo) in s.exercices.enumerated() {
            for (si, set) in exo.series.enumerated() where MathJS.vrai(set["fait"]) {
                let quand = MathJS.nombre(set["faitA"], ou: 0)
                if quand > 0, quand >= (derniere?.quand ?? 0) { derniere = (ei, si, quand) }
            }
        }
        return derniere.map { ($0.ei, $0.si) }
    }

    /// Un superset s'enchaîne sans repos : après cette série, c'est le tour d'un exercice qui la suit dans le même bloc.
    func enchaineSansRepos(_ ei: Int, _ si: Int) -> Bool {
        guard let s = seance, let suite = serieAFaire(), suite.ei > ei, s.exercices.indices.contains(ei) else { return false }
        return Carnet.blocs(s.exercices.map(\.lie)).contains { $0.contains(ei) && $0.contains(suite.ei) }
    }

    /// Le repos de la dernière série faite, qu'il tourne ou qu'il vienne de finir.
    private func reposCourant() -> (ei: Int, si: Int, sec: Double, cible: Double, fini: Bool)? {
        guard let (cle, _) = repos.max(by: { $0.value < $1.value }), let (ei, si) = Entrainement.position(cle), let r = reposEnCours(ei, si) else { return nil }
        return (ei, si, r.sec, r.cible, r.fini)
    }

    public func compteRepos() -> CompteRepos? {
        reposCourant().map { r in CompteRepos(chrono: Series.texteRepos(r.sec, cible: r.cible), part: r.cible > 0 ? min(1, r.sec / r.cible) : 1, fini: r.fini) }
    }

    // MARK: L'écran

    public func scene(_ choix: Choix? = nil, reposReduit: Bool = false) -> Scene? {
        guard let s = seance else { return nil }
        let carnet = carnet, suite = serieAFaire()
        guard !s.exercices.isEmpty else {
            return Scene(titre: s.nom, segments: [], place: "", exercice: nil, sousTitre: "", secondaires: [], avant: nil, apres: nil, pastilles: [], serie: nil, faite: false,
                         derniereFois: nil, repos: .aucun, resteAFaire: false, ailleurs: false, rir: nil)
        }
        var ei = suite?.ei ?? derniereFaite()?.ei ?? s.exercices.count - 1, si = suite?.si, ailleurs = false
        if let c = choix, let i = s.exercices.firstIndex(where: { $0.id == c.exercice }) {
            let exo = s.exercices[i]
            si = c.serie.flatMap { exo.series.indices.contains($0) ? $0 : nil } ?? exo.courante
            ei = i
            ailleurs = suite.map { $0.ei != ei || $0.si != si } ?? (si != nil)
        }
        let exo = s.exercices[ei], complet = carnet.trouver(exo.exerciceId), mesure = Mesure(complet)
        let vue = vueExercice(ei, carnet: carnet, courants: s.exercices.map(\.json), maintenant: depot.maintenant(), deplier: true, choisie: si)

        // Le repos : en grand après une série, sauf si on est allé voir ailleurs.
        var etat = EtatRepos.aucun
        if let r = reposCourant(), suite != nil {
            etat = r.fini ? .fini : reposReduit || ailleurs ? .reduit : .enGrand(grandRepos(r.ei, r.si, cible: r.cible, carnet: carnet))
        }
        var rir: DemandeRir?
        if case .enGrand = etat {} else if let d = rirDemande, let choix = choixRir(d.ei, d.si) {
            rir = DemandeRir(ei: d.ei, si: d.si, question: (d.ei == ei ? "Série \(d.si + 1)" : nomDe(d.ei, carnet) + ", série \(d.si + 1)") + " : il t'en restait combien ?", choix: choix)
        }

        let muscles = ([complet?.groupe].compactMap { $0 } + (complet?.secondaires ?? [])).filter { !$0.isEmpty }.prefix(3).map(Bibliotheque.nomGroupe)
        let noms = muscles.enumerated().map { $0.offset == 0 ? $0.element : $0.element.prefix(1).lowercased() + $0.element.dropFirst() }.joined(separator: ", ")
        var morceaux = [noms]
        if let p = Series.plage(exo.champs["plage"]) {
            morceaux.append((p.min == p.max ? JSONValeur.chaineJS(p.min) : JSONValeur.chaineJS(p.min) + " à " + JSONValeur.chaineJS(p.max)) + (mesure.temps ? " s" : " reps"))
        }
        if let t = vue.tempo?.valeur, !t.isEmpty { morceaux.append("tempo " + t) }

        func voisin(_ i: Int) -> Scene.Voisin? {
            guard s.exercices.indices.contains(i) else { return nil }
            let v = s.exercices[i], c = carnet.trouver(v.exerciceId)
            return Scene.Voisin(id: v.id, exerciceId: v.exerciceId?.texte, nom: nomDe(i, carnet), groupe: c?.groupe ?? "", fini: !v.series.isEmpty && v.courante == nil)
        }
        let pastilles = exo.series.indices.map { z -> Scene.Pastille in
            let set = exo.series[z], fait = MathJS.vrai(set["fait"]), t = set["technique"]?.texte
            return Scene.Pastille(rang: z, titre: t == "echauffement" ? "Échauf." : Series.nomTechnique(t) ?? "Série \(z + 1)", valeur: valeurCourte(ei, z, mesure: mesure, avecCharge: vue.avecCharge),
                                  faite: fait, record: fait && MathJS.vrai(set["record"]), choisie: z == si)
        }
        return Scene(titre: s.nom, segments: s.exercices.enumerated().map { i, x in
                         Scene.Segment(id: x.id, part: x.series.isEmpty ? 0 : Double(x.faites) / Double(x.series.count), courant: i == ei)
                     }, place: "\(ei + 1)/\(s.exercices.count)", exercice: vue, sousTitre: morceaux.filter { !$0.isEmpty }.joined(separator: " · "), secondaires: complet?.secondaires ?? [],
                     avant: voisin(ei - 1), apres: voisin(ei + 1), pastilles: pastilles, serie: si, faite: si.map { MathJS.vrai(exo.series[$0]["fait"]) } ?? false,
                     derniereFois: si.flatMap { derniereFois(ei, $0, carnet: carnet) }, repos: etat, resteAFaire: suite != nil, ailleurs: ailleurs, rir: rir)
    }

    private func nomDe(_ ei: Int, _ carnet: Carnet) -> String {
        guard let exo = seance?.exercices[ei] else { return "" }
        return carnet.trouver(exo.exerciceId)?.nom ?? exo.champs["nom"].map { $0.estNul ? "" : $0.chaineJS } ?? ""
    }

    /// La charge et les répétitions d'une série : les siennes, ou celles d'où part sa saisie.
    private func valeurs(_ ei: Int, _ si: Int) -> (poids: Double, reps: Double) { (depart(ei, si, .poids), depart(ei, si, .reps)) }

    /// « 14 kg × 12 », « 12 reps », « +10 kg × 8 », « 45 s ».
    private func valeurDite(_ ei: Int, _ si: Int, carnet: Carnet) -> String {
        let v = valeurs(ei, si), complet = carnet.trouver(seance?.exercices[ei].exerciceId), mesure = Mesure(complet)
        if !mesure.aPart && v.poids <= 0 { return "\(JSONValeur.nombreFr(v.reps, decimales: 0)) reps" }
        return Series.texte(complet, poids: .nombre(v.poids), reps: .nombre(v.reps))
    }

    /// « 14 × 12 », « 12 reps », « 45 s ».
    private func valeurCourte(_ ei: Int, _ si: Int, mesure: Mesure, avecCharge: Bool) -> String {
        let v = valeurs(ei, si), poids = JSONValeur.nombreFr(v.poids, decimales: 2)
        if mesure.temps { return avecCharge && v.poids > 0 ? "\(poids) · \(Series.texteDuree(v.reps))" : Series.texteDuree(v.reps) }
        let reps = JSONValeur.nombreFr(v.reps, decimales: 0)
        return avecCharge && v.poids > 0 ? "\(poids) × \(reps)" : "\(reps) reps"
    }

    /// Cette série la dernière fois : « 14 kg × 10 ».
    private func derniereFois(_ ei: Int, _ si: Int, carnet: Carnet) -> String? {
        guard let exo = seance?.exercices[ei], let ref = carnet.dernierePerf(exo.exerciceId)?.series, ref.indices.contains(si), !Series.vide(ref[si]["reps"]) else { return nil }
        let complet = carnet.trouver(exo.exerciceId)
        if !Mesure(complet).aPart && !(MathJS.nombre(ref[si]["poids"], ou: 0) > 0) { return "\(ref[si]["reps"]!.chaineJS) reps" }
        return Series.texte(complet, poids: ref[si]["poids"], reps: ref[si]["reps"])
    }

    /// Les réponses à « il t'en restait combien ? » ; rien pour un échauffement ou une tenue.
    private func choixRir(_ ei: Int, _ si: Int) -> [ChoixRir]? {
        guard let s = seance, s.exercices.indices.contains(ei), s.exercices[ei].series.indices.contains(si) else { return nil }
        let set = s.exercices[ei].series[si]
        guard MathJS.vrai(set["fait"]), set["technique"] != .texte("echauffement"), !Mesure(carnet.trouver(s.exercices[ei].exerciceId)).temps else { return nil }
        let note = Series.vide(set["rir"]) ? nil : MathJS.nombre(set["rir"])
        return [(0.0, "0"), (1, "1"), (2, "2"), (3, "3"), (4, "4"), (6, "5+")].map { v, l in ChoixRir(valeur: v, libelle: l, choisi: note == v || (v == 6 && (note ?? 0) >= 5)) }
    }

    private func grandRepos(_ ei: Int, _ si: Int, cible: Double, carnet: Carnet) -> GrandRepos {
        let s = seance!, serie = vueExercice(ei, carnet: carnet, courants: s.exercices.map(\.json), maintenant: depot.maintenant(), deplier: true).series[si]
        let suite = serieAFaire() ?? (ei, si), meme = suite.ei == ei, prochain = s.exercices[suite.ei]
        let avant = derniereFois(suite.ei, suite.si, carnet: carnet)
        return GrandRepos(ei: ei, si: si, faite: "Série \(si + 1) faite · " + valeurDite(ei, si, carnet: carnet), record: serie.record, legere: serie.legere,
                          ensuite: "Ensuite : " + (meme ? "série \(suite.si + 1)" : nomDe(suite.ei, carnet)), detail: valeurDite(suite.ei, suite.si, carnet: carnet) + (avant.map { " · la dernière fois " + $0 } ?? ""),
                          exerciceId: prochain.exerciceId?.texte, groupe: carnet.trouver(prochain.exerciceId)?.groupe ?? "",
                          duree: "sur \(Int(cible) / 60):" + (Int(cible) % 60 < 10 ? "0" : "") + "\(Int(cible) % 60)", rir: carnet.rirDemande ? choixRir(ei, si) : nil, paliers: serie.paliers)
    }

    /// Le chronomètre d'une tenue : « Chronomètre », ou « 0:42 · Arrêter » quand il tourne. Rien pour un exercice à répétitions.
    public func chronoDeTenue(_ ei: Int, _ si: Int) -> (texte: String, enMarche: Bool)? {
        guard let s = seance, s.exercices.indices.contains(ei), s.exercices[ei].series.indices.contains(si), Mesure(carnet.trouver(s.exercices[ei].exerciceId)).temps else { return nil }
        let depart = s.exercices[ei].series[si]["chrono"]
        guard MathJS.vrai(depart) else { return ("Chronomètre", false) }
        let sec = Int(MathJS.max(0, ((depot.maintenant() - MathJS.nombre(depart)) / 1000).rounded(.down)))
        return ("\(sec / 60):" + (sec % 60 < 10 ? "0" : "") + "\(sec % 60) · Arrêter", true)
    }

    /// Les paliers d'une série dégressive : la charge et les répétitions de chacun, telles qu'on les a tapées.
    public func paliers(_ ei: Int, _ si: Int) -> [[String]] {
        guard let s = seance, s.exercices.indices.contains(ei), s.exercices[ei].series.indices.contains(si) else { return [] }
        func champ(_ v: JSONValeur?) -> String { v == nil || v == .nul ? "" : v!.chaineJS }
        return (s.exercices[ei].series[si]["paliers"]?.liste ?? []).map { [champ($0["poids"]), champ($0["reps"])] }
    }

    // MARK: Toute la séance

    public func lignesDeSeance() -> [LigneDeSeance] {
        guard let s = seance else { return [] }
        let carnet = carnet, suite = serieAFaire()
        return s.exercices.enumerated().map { ei, exo in
            let fini = !exo.series.isEmpty && exo.courante == nil, enCours = suite?.ei == ei && exo.faites > 0
            let derniere = exo.series.lastIndex { MathJS.vrai($0["fait"]) }
            let detail = exo.series.isEmpty ? "aucune série" : enCours ? "en cours" : valeurDite(ei, fini ? (derniere ?? 0) : (exo.courante ?? 0), carnet: carnet)
            return LigneDeSeance(id: exo.id, rang: ei, exerciceId: exo.exerciceId?.texte, nom: nomDe(ei, carnet), groupe: carnet.trouver(exo.exerciceId)?.groupe ?? "", faites: exo.faites,
                                 nombre: exo.series.count, detail: detail, fini: fini, enCours: suite?.ei == ei, lie: ei > 0 && s.exercices[ei - 1].lie)
        }
    }
}

extension Entrainement.Scene {
    /// La même, sans le chronomètre d'une tenue qui avance tout seul (`VueExercice.fige`).
    var figee: Entrainement.Scene {
        Entrainement.Scene(titre: titre, segments: segments, place: place, exercice: exercice?.fige, sousTitre: sousTitre, secondaires: secondaires, avant: avant, apres: apres, pastilles: pastilles,
                           serie: serie, faite: faite, derniereFois: derniereFois, repos: repos, resteAFaire: resteAFaire, ailleurs: ailleurs, rir: rir)
    }
}
