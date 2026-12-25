import Foundation

/// Ce que l'écran de la séance en cours montre — les mêmes textes, série par série, que l'appli web.
extension Entrainement {
    public struct Vue: Equatable, Sendable {
        public let titre: String
        /// « 3/12 séries · exo 2/4 » ; vide tant qu'il n'y a aucune série.
        public let progression: String
        /// La part des séries faites, de 0 à 1.
        public let avancement: Double
        public internal(set) var chrono: String
        public let notes: String
        /// Les exercices liés en superset : la taille de chaque bloc, dans l'ordre.
        public let blocs: [Int]
        public internal(set) var exercices: [VueExercice]

        /// La séance sans ce qui avance tout seul chaque seconde : son chrono, celui des repos et des tenues.
        public var fige: Vue {
            var v = self
            v.chrono = ""
            v.exercices = v.exercices.map(\.fige)
            return v
        }
    }

    public struct Bandeau: Equatable, Sendable {
        public let texte: String
        /// Le haut de la plage est atteint sur toutes les séries de cette séance (rien à appliquer).
        public let fait: Bool
        /// Une charge est proposée : « Appliquer » ou ignorer.
        public let proposition: Bool
    }

    public struct VueExercice: Equatable, Sendable, Identifiable {
        /// Le repère de l'exercice dans la séance.
        public let id: Int
        public let rang: Int
        public let exerciceId: String?
        public let nom: String
        /// La clé du groupe musculaire de l'exercice (pour sa vignette).
        public let groupe: String
        public let replie: Bool
        /// « 2/3 séries ».
        public let progression: String
        public let fini: Bool
        public let bandeau: Bandeau?
        /// « Série », « Préc. », « Kg » ou « Lest » (s'il y a une charge), « Reps » ou « Sec. ».
        public let colonnes: [String]
        /// Le tempo et sa lecture (« Descente 3 s · … ») ; `nil` pour une tenue.
        public let tempo: (valeur: String, resume: String)?
        /// La plage visée, et l'exemple montré quand elle est vide (« 8-12 », « 30-60 »).
        public let objectif: (valeur: String, exemple: String)
        /// La note de l'exercice, et ce qui s'affiche tant qu'elle est vide ; `nil` si elle n'est pas ouverte.
        public let note: (valeur: String, exemple: String)?
        public let avecCharge: Bool
        public let auTemps: Bool
        public internal(set) var series: [VueSerie]

        /// L'exercice sans ce qui avance tout seul chaque seconde (le compte à rebours d'un repos, le chronomètre d'une tenue) :
        /// deux instants d'un même repos sont égaux. L'écran ne refait un exercice que si cette image-là change ; sinon un menu
        /// ouvert dessus se referait chaque seconde.
        public var fige: VueExercice {
            var e = self
            for i in e.series.indices {
                if let r = e.series[i].repos { e.series[i].repos = Repos(libelle: r.libelle, chrono: "", fini: r.fini, part: 0) }
                if e.series[i].pave?.chronoEnMarche == true { e.series[i].pave?.chrono = "" }
            }
            return e
        }

        public static func == (a: VueExercice, b: VueExercice) -> Bool {
            a.id == b.id && a.rang == b.rang && a.exerciceId == b.exerciceId && a.nom == b.nom && a.replie == b.replie && a.progression == b.progression && a.fini == b.fini && a.bandeau == b.bandeau
                && a.colonnes == b.colonnes && a.tempo?.valeur == b.tempo?.valeur && a.tempo?.resume == b.tempo?.resume && a.objectif == b.objectif
                && a.note?.valeur == b.note?.valeur && a.note?.exemple == b.note?.exemple && a.avecCharge == b.avecCharge && a.auTemps == b.auTemps && a.series == b.series
        }
    }

    /// Le pavé de saisie de la série à faire : charge et répétitions au pouce.
    public struct Pave: Equatable, Sendable {
        /// « Série 2 · Dégressif ».
        public let titre: String
        /// « Préc. 60kg×8 ».
        public let prec: String?
        /// « Charge » ou « Lest » ; `nil` quand il n'y a rien à charger.
        public let libellePoids: String?
        public let poids: String?
        public let pasPoids: Double
        /// « Répétitions » ou « Durée ».
        public let libelleReps: String
        public let reps: String
        public let pasReps: Double
        /// Sous les répétitions : la plage visée, « reps », ou pour une tenue « 30–60 s · 1 min 30 ».
        public let unite: String
        /// Le poids de la barre, à choisir (10, 15 ou 20 kg) ; `nil` hors barre.
        public var barre: Double?
        /// Les disques à charger, pour un exercice à la barre.
        public let disques: Series.Barre?
        /// « + Ajouter un lest ».
        public let lest: Bool
        /// Le chronomètre d'une tenue : « Chronomètre », ou « 0:42 · Arrêter » quand il tourne.
        public internal(set) var chrono: String?
        public let chronoEnMarche: Bool
        public let valider: String
    }

    public struct ChoixRir: Equatable, Sendable, Identifiable {
        public var id: Double { valeur }
        public let valeur: Double
        public let libelle: String
        public let choisi: Bool
    }

    public struct Repos: Equatable, Sendable {
        /// « Repos », puis « Go ! » une fois le temps écoulé.
        public let libelle: String
        /// « 1:12 », puis « +0:08 ».
        public let chrono: String
        public let fini: Bool
        /// La part du repos écoulée, de 0 à 1.
        public let part: Double
    }

    public struct VueSerie: Equatable, Sendable, Identifiable {
        public var id: Int { rang }
        public let rang: Int
        /// La série à faire, dépliée en pavé de saisie.
        public internal(set) var pave: Pave?
        /// Le numéro de la série, ou la lettre de son type (W, D, P, É).
        public let numero: String
        public let technique: String?
        /// « R2 », « R5+ ».
        public let rir: String?
        /// La performance de la dernière fois : « 60kg×8 », « 45 s », ou « — ».
        public let prec: String
        public let aPrec: Bool
        public let poids: String?
        public let reps: String
        /// Ce que montre le champ des répétitions tant qu'il est vide : la plage visée, ou « — ».
        public let attente: String
        public let faite: Bool
        /// « Nouveau record · 112 kg estimés sur 1 répétition ».
        public let record: String?
        /// « Reps en réserve ? » : les choix, quand c'est demandé pour cette série.
        public let choixRir: [ChoixRir]?
        /// « Trop légère pour compter par muscle. »
        public let legere: Bool
        public internal(set) var repos: Repos?
        /// « 2 paliers », « Ajouter les paliers » ; `nil` hors dégressif.
        public let paliers: String?
        /// Les paliers dépliés : poids et répétitions de chacun.
        public let paliersOuverts: [[String]]?
    }

    /// `v ?? ''`, écrit comme dans un champ.
    private static func champ(_ v: JSONValeur?) -> String { v == nil || v == .nul ? "" : v!.chaineJS }

    /// Ce que l'écran montre maintenant.
    public func vue() -> Vue? {
        guard let s = seance else { return nil }
        let carnet = carnet, t = depot.maintenant()
        let total = s.seriesEnTout, faites = s.seriesFaites
        let enCours = Regles.natives ? serieAFaire()?.ei : s.exercices.firstIndex { $0.courante != nil }
        let progression = total == 0 ? "" : "\(faites)/\(total) série\(total > 1 ? "s" : "") · exo \(enCours.map { $0 + 1 } ?? s.exercices.count)/\(s.exercices.count)"
        let courants = s.exercices.map(\.json)
        return Vue(titre: s.nom, progression: progression, avancement: total == 0 ? 0 : Double(faites) / Double(total), chrono: SeanceEnCours.chrono(s.tempsActif(t)),
                   notes: MathJS.vrai(s.champs["notes"]) ? s.champs["notes"]!.chaineJS : "", blocs: Carnet.blocs(s.exercices.map(\.lie)).map(\.count),
                   exercices: s.exercices.indices.map { vueExercice($0, carnet: carnet, courants: courants, maintenant: t) })
    }

    private func vueExercice(_ ei: Int, carnet: Carnet, courants: [JSONValeur], maintenant t: Double) -> VueExercice {
        let exo = seance!.exercices[ei]
        let complet = carnet.trouver(exo.exerciceId), mesure = Mesure(complet)
        let nom = complet?.nom ?? Entrainement.champ(exo.champs["nom"])
        let nbFaites = exo.faites
        let progression = "\(nbFaites)/\(exo.series.count) série\(exo.series.count > 1 ? "s" : "")"
        let fini = !exo.series.isEmpty && nbFaites == exo.series.count
        // Au poids du corps, la charge ne s'affiche que si un lest est en jeu : déjà noté sur une série, ou demandé (`chargeVisible`).
        let avecCharge = !mesure.sansCharge || (mesure.lest && (MathJS.vrai(exo.champs["lest"]) || exo.series.contains { MathJS.nombre($0["poids"]) > 0 }))
        let plage = exo.champs["plage"]
        let objectif = (Series.normaliserPlage(plage) ?? "", mesure.temps ? "30-60" : "8-12")
        guard !exo.replie else {
            return VueExercice(id: exo.id, rang: ei, exerciceId: exo.exerciceId?.texte, nom: nom, groupe: complet?.groupe ?? "", replie: true, progression: progression, fini: fini, bandeau: nil, colonnes: [], tempo: nil,
                               objectif: objectif, note: nil, avecCharge: avecCharge, auTemps: mesure.temps, series: [])
        }
        let precedente = carnet.dernierePerf(exo.exerciceId)
        // Le repère des séries de travail (meilleure série des 8 dernières semaines, séance comprise).
        let repere = complet != nil ? carnet.reference1RM(exo.exerciceId, jour: depot.aujourdHui(), courants: courants) : 0
        let courante = exo.courante
        let pas = Bibliotheque.increment(complet?.materiel ?? "autre", profil: carnet.profil)
        let cibleReps: (JSONValeur?) -> String = { technique in technique != .texte("echauffement") && MathJS.vrai(plage) ? Series.textePlage(plage) : "" }

        let series: [VueSerie] = exo.series.enumerated().map { si, set in
            let ref = precedente.flatMap { si < $0.series.count ? $0.series[si] : nil }
            let aPrec = ref.map { !($0["poids"] == nil || $0["poids"] == .nul) || !($0["reps"] == nil || $0["reps"] == .nul) } ?? false
            let precTexte = aPrec ? (mesure.aPart ? Series.texte(complet, poids: ref!["poids"], reps: ref!["reps"])
                : "\(ref!["poids"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? "—")kg×\(ref!["reps"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? "—")") : "—"
            let technique = set["technique"]?.texte
            let fait = MathJS.vrai(set["fait"])
            let demande = rirDemande.map { $0.ei == ei && $0.si == si } ?? false
            // Sous la série : le record, la demande de RIR, la série trop légère, le repos, les paliers.
            let record: String? = fait && MathJS.vrai(set["record"])
                ? "Nouveau record · " + (mesure.aPart ? Series.texte(complet, poids: set["poids"], reps: set["reps"])
                    : JSONValeur.nombreFr(MathJS.arrondi(Series.unRm(MathJS.nombre(set["poids"]), MathJS.nombre(set["reps"])))) + " kg estimés sur 1 répétition") : nil
            let choix: [ChoixRir]? = demande && fait ? [(0.0, "0"), (1, "1"), (2, "2"), (3, "3"), (4, "4"), (6, "5+")].map { v, l in
                ChoixRir(valeur: v, libelle: l, choisi: !(set["rir"] == nil || set["rir"] == .nul) && MathJS.nombre(set["rir"]) == v)
            } : nil
            let legere = complet != nil && fait && set["technique"] != .texte("echauffement") && !Carnet.estSerieDeTravail(.objet(set), repere: repere) && !demande
            let repos: Repos? = reposEnCours(ei, si).map { r in
                Repos(libelle: r.fini ? "Go !" : "Repos", chrono: Series.texteRepos(r.sec, cible: r.cible), fini: r.fini, part: r.cible > 0 ? min(1, r.sec / r.cible) : 1)
            }
            var paliers: String?, ouverts: [[String]]?
            if set["technique"] == .texte("degressif") {
                let liste = MathJS.vrai(set["paliers"]) ? (set["paliers"]?.liste ?? []) : []
                paliers = liste.isEmpty ? "Ajouter les paliers" : "\(liste.count) palier\(liste.count > 1 ? "s" : "")"
                if paliersOuverts.contains("\(ei)_\(si)") { ouverts = liste.map { [Entrainement.champ($0["poids"]), Entrainement.champ($0["reps"])] } }
            }
            let numero = Series.lettreTechnique(technique) ?? String(si + 1)
            let rir: String? = Series.vide(set["rir"]) ? nil : "R" + (MathJS.nombre(set["rir"]) > 5 ? "5+" : set["rir"]!.chaineJS)

            var pave: Pave?
            if si == courante {
                let poids = depart(ei, si, .poids), reps = depart(ei, si, .reps)
                let cible = cibleReps(set["technique"])
                let unite: String = mesure.temps ? (cible.isEmpty ? "s" : cible + " s") + (reps >= 60 ? " · " + Series.texteDuree(reps) : "") : (cible.isEmpty ? "reps" : cible)
                let enMarche = MathJS.vrai(set["chrono"])
                var chrono: String?
                if mesure.temps {
                    if enMarche {
                        let sec = Int(MathJS.max(0, ((t - MathJS.nombre(set["chrono"])) / 1000).rounded(.down)))
                        chrono = "\(sec / 60):" + (sec % 60 < 10 ? "0" : "") + "\(sec % 60) · Arrêter"
                    } else { chrono = "Chronomètre" }
                }
                let estBarre = complet?.materiel == "barre", barre: Double? = Regles.natives && estBarre ? complet.map(carnet.barre) : nil
                let disques: Series.Barre? = !estBarre ? nil : barre.map { Series.barre(poids, barre: $0) } ?? Series.barre(poids)
                pave = Pave(titre: "Série \(si + 1)" + (Series.nomTechnique(technique).map { " · " + $0 } ?? ""), prec: aPrec ? "Préc. " + precTexte : nil,
                            libellePoids: avecCharge ? (mesure.lest ? "Lest" : "Charge") : nil, poids: avecCharge ? JSONValeur.nombreFr(poids, decimales: 2) : nil, pasPoids: pas == 0 || pas.isNaN ? 1 : pas,
                            libelleReps: mesure.temps ? "Durée" : "Répétitions", reps: JSONValeur.chaineJS(reps), pasReps: mesure.temps ? 5 : 1, unite: unite,
                            barre: barre, disques: disques, lest: !avecCharge && mesure.lest && !mesure.temps, chrono: chrono, chronoEnMarche: enMarche,
                            valider: "Valider la série \(si + 1)")
            }
            return VueSerie(rang: si, pave: pave, numero: numero, technique: technique, rir: rir, prec: precTexte, aPrec: aPrec,
                            poids: avecCharge ? Entrainement.champ(set["poids"]) : nil, reps: Entrainement.champ(set["reps"]),
                            attente: MathJS.vrai(plage) && set["technique"] != .texte("echauffement") ? Series.textePlage(plage) : "—", faite: fait,
                            record: record, choixRir: choix, legere: legere, repos: repos, paliers: paliers, paliersOuverts: ouverts)
        }

        var note: (String, String)?
        if MathJS.vrai(exo.champs["noteOuverte"]) || MathJS.vrai(exo.champs["notes"]) {
            let exemple = carnet.derniereNote(exo.exerciceId).map { "Dernière note (" + DatesFr.proche($0.date?.texte ?? MathJS.cle($0.date), aujourdHui: depot.aujourdHui()) + ") : " + $0.texte }
            note = (MathJS.vrai(exo.champs["notes"]) ? exo.champs["notes"]!.chaineJS : "", exemple ?? "Réglage machine, sensations, douleur…")
        }
        let tempo: (String, String)? = mesure.temps ? nil : {
            let v = MathJS.vrai(exo.champs["tempo"]) ? exo.champs["tempo"]!.chaineJS : ""
            return (v, v.isEmpty ? "" : Series.resumeTempo(v))
        }()
        return VueExercice(id: exo.id, rang: ei, exerciceId: exo.exerciceId?.texte, nom: nom, groupe: complet?.groupe ?? "", replie: false, progression: progression, fini: fini, bandeau: bandeau(exo, carnet: carnet, mesure: mesure),
                           colonnes: ["Série", "Préc."] + (avecCharge ? [mesure.lest ? "Lest" : "Kg"] : []) + [mesure.temps ? "Sec." : "Reps"], tempo: tempo, objectif: objectif, note: note,
                           avecCharge: avecCharge, auTemps: mesure.temps, series: series)
    }

    /// Le bandeau de progression sous le tempo (`blocProgressionHTML`) : la charge proposée, ou, une fois toutes les
    /// séries cochées au haut de la plage, le conseil pour la prochaine fois.
    private func bandeau(_ exo: SeanceEnCours.Exercice, carnet: Carnet, mesure: Mesure) -> Bandeau? {
        if let sug = carnet.suggestion(exo.json) {
            let max = JSONValeur.chaineJS(sug.max)
            let debut = sug.temps ? "La dernière fois, toutes tes séries ont tenu \(Series.texteDuree(sug.max))"
                : sug.parRir ? "La dernière fois, tu as atteint \(max) répétitions avec encore de la marge (2 en réserve ou plus)" : "La dernière fois, toutes tes séries ont atteint \(max) répétitions"
            let pas = JSONValeur.chaineJS(MathJS.arrondi(sug.increment * 2) / 2).replacingOccurrences(of: ".", with: ",")
            return Bandeau(texte: "\(debut) : monte de \(pas) kg.", fait: false, proposition: true)
        }
        guard let plage = Series.plage(exo.champs["plage"]) else { return nil }
        let travail = exo.series.filter { $0["technique"] != .texte("echauffement") }
        guard !travail.isEmpty, travail.allSatisfy({ MathJS.vrai($0["fait"]) && MathJS.nombre($0["reps"]) >= plage.max }) else { return nil }
        let conseil = !mesure.sansCharge || travail.contains { MathJS.nombre($0["poids"]) > 0 } ? "la prochaine fois, on te proposera de monter la charge."
            : mesure.temps ? "la prochaine fois, vise plus long." : "la prochaine fois, vise plus de répétitions, ou ajoute un lest."
        return Bandeau(texte: "Haut de la plage \(mesure.temps ? "tenu" : "atteint") sur toutes les séries : \(conseil)", fait: true, proposition: false)
    }
}
