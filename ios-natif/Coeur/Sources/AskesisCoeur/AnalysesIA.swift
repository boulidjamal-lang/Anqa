import Foundation

/// Les analyses que l'IA fait des chiffres de la personne : sa période (Progrès), sa journée, des idées de repas. Chacune
/// est une consigne (le texte envoyé à Gemini, mot pour mot celui de l'appli web) et une réponse en français affichée telle
/// quelle ; avant d'envoyer, l'appli vérifie qu'il y a de quoi analyser et le dit sinon.
public enum AnalysePeriode {
    /// Début après la fin : rien à analyser.
    public static let sansDonnees = "Aucune donnée sur cette période : élargis la sélection."
    public static let sansJournee = "Aucune journée renseignée sur cette période : rien à analyser."

    public enum Preparation: Equatable, Sendable {
        /// Ce qu'il faut envoyer à l'IA.
        case consigne(String)
        /// Rien à envoyer : la phrase qui dit pourquoi.
        case rien(String)
    }

    /// `lancerAnalysePeriode` : la consigne de la période `s…e` (rangs des séries), avec ses séances de musculation et leurs
    /// séries faites.
    public static func preparer(_ series: SeriesProgres, de s: Int, a e: Int, seances: Int, seriesFaites: Int) -> Preparation {
        // Début au-delà de la fin : la période est vide (`slice` rend un tableau vide).
        guard s >= 0, s < series.etiquettes.count, s <= e else { return .rien(sansDonnees) }
        let dernier = Swift.min(e, series.etiquettes.count - 1)
        let b = series.bilan(s, e)
        if b.joursRemplis == 0 && seances == 0 { return .rien(sansJournee) }
        func nf(_ v: Double?) -> String { v.map { JSONValeur.chaineJS($0) } ?? "inconnu" }
        func dixieme(_ v: Double) -> String { JSONValeur.chaineJS(MathJS.arrondi(v * 10) / 10) }
        func js(_ v: Double) -> String { JSONValeur.chaineJS(v) }
        let signe = b.ecartMoyen > 0 ? "+" : ""
        let proteines = b.protParKg.map { dixieme($0) + " g par kg de poids" } ?? "inconnu"
        let reel = b.deltaPoids.map { dixieme($0) + " kg" } ?? "inconnue"
        let prevu = b.deltaPrevu.map { dixieme($0) + " kg" } ?? "inconnue"
        let consigne = """
        Tu es un coach nutrition et préparateur physique. Analyse cette période en français, maximum 200 mots, sans markdown, en t'adressant directement à la personne (tutoiement).

        Période : \(series.etiquettes[s]) → \(series.etiquettes[dernier]) (\(b.jours) jours, dont \(b.joursRemplis) renseignés).
        Calories consommées : \(js(b.moyConso)) kcal/j en moyenne, pour un objectif de \(js(b.moyCible)) kcal/j.
        Écart moyen : \(signe)\(js(b.ecartMoyen)) kcal/j, soit \(js(b.ecartCumule)) kcal cumulés.
        \(Regles.natives ? "Jours dans la cible (au plus 10 % en dessous et \(series.margeCible) % au-dessus)" : "Jours à ± 10 % de l'objectif") : \(b.dansLaCible) sur \(b.joursRemplis) (\(js(b.partCible)) %).
        Protéines : \(proteines).
        Poids : \(nf(b.poidsDebut)) kg → \(nf(b.poidsFin)) kg (tendance lissée\(Regles.natives ? "" : " sur 7 jours"), \(b.pesees) pesées).
        Variation réelle : \(reel) ; variation prédite par la balance énergétique : \(prevu).
        Activité : \(js(b.minutesParSemaine)) min de sport par semaine sur \(b.joursSport) jours actifs, \(js(b.moyPas)) pas par jour.
        Musculation : \(seances) séance\(seances > 1 ? "s" : "") sur la période, \(seriesFaites) séries faites.

        Commente d'abord la cohérence entre la prévision et la variation réelle de poids, puis la régularité du suivi (repas et séances), puis donne exactement deux conseils concrets et chiffrés. Si trop de jours ne sont pas renseignés, dis-le au lieu de conclure sur des moyennes fragiles.
        """
        return .consigne(consigne)
    }
}

extension Carnet {
    /// Les séances de musculation d'une période et les séries qui y ont été faites.
    func comptePeriode(debut: String, fin: String) -> (seances: Int, series: Int) {
        let h = seancesPeriode(debut: debut, fin: fin).seances
        let faites = h.reduce(0) { n, s in n + Carnet.exercices(s).reduce(0) { m, e in m + Carnet.series(e).filter(Carnet.fait).count } }
        return (h.count, faites)
    }
}

extension ClientIA {
    /// `geminiGenerate` : une consigne, une réponse en texte (avec l'accord de la personne). `tache` : « periode »,
    /// « journee », « recettes », « programme ».
    ///
    /// Le coach du jour, les idées de repas et le bilan de période se font sur l'iPhone quand Apple Intelligence est le
    /// moteur ; si elle échoue (demande trop longue…), l'IA en ligne prend le relais quand elle est là (`geminiGenerate`).
    public func generer(_ consigne: String, tache: String) async throws -> String {
        // L'IA en ligne coupée : l'iPhone prend aussi les programmes (leur catalogue tient chez les serveurs privés d'Apple).
        if Self.tachesLocales.contains(tache) || !enLigne, moteurActif() == .apple, appleIntelligencePrete, let m = moteurLocal {
            do {
                return try await m.repondre(consigne: consigne)
            } catch {
                if etat?.pret != true { throw ErreurIA.lisible(nomLocal + " : " + Self.texteLocal(error)) }
            }
        }
        return try await textes([.objet(["text": .texte(consigne)])], tache: tache, candidats: 1)[0]
    }
}

extension Calculs {
    /// Les mêmes calculs, la journée `jour` ouverte comme `getDay` le fait : une journée notée à l'ancienne (un seul sport, à
    /// plat) y compte son sport, pour l'objectif et l'eau.
    func ouvrant(_ jour: String) -> Calculs {
        var j = journees
        j[jour] = .objet(Coffre.journeeOuverte(journees[jour]))
        return Calculs(journees: j, profil: profil, programmes: programmes, seances: seances, aujourdHui: aujourdHui, accesPro: accesPro, fuseau: fuseau)
    }
}

/// « Analyser ma journée » (Repas) : la consigne de `lancerAnalyseJour`.
public enum AnalyseJournee {
    static let sports = ["musculation": "Musculation", "course": "Course", "natation": "Natation", "cyclisme": "Vélo", "hiit": "HIIT", "foot": "Sport co", "marche_rapide": "Marche", "rameur": "Rameur"]

    /// Ce que la valeur donne dans un gabarit JavaScript : le texte même, « undefined » quand elle manque.
    static func js(_ v: JSONValeur?) -> String { v?.chaineJS ?? "undefined" }

    /// Les séances de musculation d'un jour, exercice par exercice avec sa meilleure série (`resumeSeanceMuscuJour`) ; rien
    /// quand il n'y en a pas.
    static func resumeSeances(_ carnet: Carnet, jour: String) -> String {
        let seances = carnet.historique.filter { $0["date"] == .texte(jour) }
        if seances.isEmpty { return "" }
        return seances.map { s -> String in
            let exos = Carnet.exercices(s).compactMap { e -> String? in
                let faites = Carnet.series(e).filter(Carnet.fait)
                if faites.isEmpty { return nil }
                let exo = carnet.trouver(e["exerciceId"]), aPart = Mesure(exo).aPart
                var meilleure = faites[0]
                for b in faites.dropFirst() {
                    let mieux = aPart ? Series.valeur(exo, poids: b["poids"], reps: b["reps"]) > Series.valeur(exo, poids: meilleure["poids"], reps: meilleure["reps"])
                        : MathJS.nombre(b["poids"], ou: 0) > MathJS.nombre(meilleure["poids"], ou: 0)
                    if mieux { meilleure = b }
                }
                let serie = aPart ? Series.texte(exo, poids: meilleure["poids"], reps: meilleure["reps"])
                    : "\(MathJS.vrai(meilleure["poids"]) ? js(meilleure["poids"]) : "?")kg×\(MathJS.vrai(meilleure["reps"]) ? js(meilleure["reps"]) : "?")"
                return "\(js(e["nom"])) (\(faites.count) série(s), meilleure \(serie))"
            }
            let nom = MathJS.vrai(s["programmeNom"]) ? js(s["programmeNom"]) : "Séance libre"
            return "\(nom) — \(exos.isEmpty ? "aucun détail" : exos.joined(separator: ", "))"
        }.joined(separator: " / ")
    }

    /// La consigne envoyée à l'IA pour la journée `jour`.
    public static func consigne(_ calculs: Calculs, carnet: Carnet, jour: String) -> String {
        let calculs = calculs.ouvrant(jour)
        let journee = JSONValeur.objet(Coffre.journeeOuverte(calculs.journees[jour]))
        let totaux = Calculs.totaux(journee), t = calculs.cibles(jour: jour)
        func nombre(_ x: Double) -> String { JSONValeur.chaineJS(x) }
        var sportsDuJour = "aucun"
        if let l = journee["workouts"]?.liste, !l.isEmpty {
            sportsDuJour = l.map { w in
                let nom = w["type"].flatMap { $0.texte.flatMap { sports[$0] } }
                return "\(MathJS.vrai(nom.map { JSONValeur.texte($0) }) ? nom! : js(w["type"])) (\(js(w["time"])) min)"
            }.joined(separator: ", ")
        }
        let musculation = resumeSeances(carnet, jour: jour)
        var prevue = ""
        if let p = t.seancePrevue {
            prevue = " Séance de musculation prévue \(calculs.momentSeance(p)) (\(p.aProgramme ? js(p.programmeNom) : "Séance"), ~\(nombre(t.prevueKcal)) kcal), déjà comptée dans l'objectif."
        }
        let pas = MathJS.nombre(journee["steps"], ou: 0), eau = MathJS.nombre(journee["eauMl"], ou: 0)
        var texte = "Tu es un coach nutrition & sport haut de gamme. Analyse cette journée et donne un clair, motivant et actionnable en français (max 180 mots, sans markdown).\n"
        texte += "Objectif: \(js(t.objectif)). Poids: \(nombre(t.poids)) kg. Pas: \(nombre(pas)). Eau bue: \(nombre(eau)) / \(nombre(calculs.quotaEau(jour))) ml. Sports: \(sportsDuJour).\(prevue)"
        if !musculation.isEmpty { texte += "\nDétail de la séance de musculation du jour: \(musculation)." }
        texte += "\nCalories consommées: \(nombre(totaux.kcal)) / objectif \(nombre(t.cible)) kcal. Protéines \(nombre(totaux.proteines))/\(nombre(t.proteines))g, Glucides \(nombre(totaux.glucides))/\(nombre(t.glucides))g, Lipides \(nombre(totaux.lipides))/\(nombre(t.lipides))g."
        return texte
    }
}

/// « Idées de l'IA selon mes macros » : deux idées de repas qui complètent ce qu'il reste à manger (`chercherRecettesMacros`).
public enum IdeesRepas {
    public static let objectifAtteint = "Tu as déjà atteint (ou dépassé) ton objectif calorique du jour, bravo ! Pas besoin de recette supplémentaire."

    public struct Idee: Equatable, Identifiable, Sendable {
        public let id: Int
        public let nom: String
        /// « 230 kcal · P 25g · G 18g · L 4g ».
        public let meta: String
        public let ingredients: [String]
        /// « 2 ingrédients ».
        public var boutonIngredients: String { "\(ingredients.count) ingrédient\(ingredients.count > 1 ? "s" : "")" }
    }

    public enum Preparation: Equatable, Sendable {
        case consigne(String)
        case rien(String)
    }

    public enum Lecture: Equatable, Sendable {
        case idees([Idee])
        /// Pas de JSON exploitable : la réponse brute plutôt que rien.
        case brut(String)
    }

    /// La consigne pour `repas` (« breakfast »… ou `nil` : un repas ou une collation), ou la phrase qui dit qu'il n'y a rien à
    /// proposer.
    public static func preparer(_ calculs: Calculs, jour: String, repas: String?) -> Preparation {
        let calculs = calculs.ouvrant(jour)
        let journee = JSONValeur.objet(Coffre.journeeOuverte(calculs.journees[jour]))
        let totaux = Calculs.totaux(journee), t = calculs.cibles(jour: jour)
        let reste = (kcal: MathJS.max(0, t.cible - totaux.kcal), p: MathJS.max(0, t.proteines - totaux.proteines),
                     c: MathJS.max(0, t.glucides - totaux.glucides), f: MathJS.max(0, t.lipides - totaux.lipides))
        // Objectif déjà atteint ou dépassé : pas la peine de consommer une requête IA.
        if reste.kcal <= 0 { return .rien(objectifAtteint) }
        let libelle = repas.flatMap { Repas.libelles[$0] }.map { $0.replacingOccurrences(of: #"^\S+\s"#, with: "", options: .regularExpression) }
        func nombre(_ x: Double) -> String { JSONValeur.chaineJS(x) }
        let objet = libelle.map { " " + $0.lowercased() } ?? " repas ou collations"
        let consigne = """
        Tu es un coach nutrition. Propose 2 idées de\(objet) simples et rapides à préparer, en français, pour aider la personne à se rapprocher de ses objectifs nutritionnels du jour sans les dépasser. Réponds UNIQUEMENT un tableau JSON (sans texte autour), un objet par idée : {"nom": string, "kcal": number, "p": number (protéines en g), "c": number (glucides en g), "f": number (lipides en g), "ingredients": array de strings — un ingrédient principal par élément, avec sa quantité approximative (ex. "150 g de blanc de poulet")}.

        Objectif du jour : \(AnalyseJournee.js(t.objectif)).
        Il reste à consommer aujourd'hui : \(nombre(reste.kcal)) kcal, dont \(nombre(reste.p))g de protéines, \(nombre(reste.c))g de glucides, \(nombre(reste.f))g de lipides.
        """
        return .consigne(consigne)
    }

    /// La réponse de l'IA : un tableau JSON d'idées (même entouré de phrases), sinon son texte tel quel (`parseJsonArray`).
    public static func lire(_ reponse: String) -> Lecture {
        var texte = reponse
        if let d = reponse.firstIndex(of: "["), let f = reponse.lastIndex(of: "]"), d < f { texte = String(reponse[d...f]) }
        guard let liste = (try? JSONValeur(json: texte))?.liste, !liste.isEmpty else { return .brut(reponse.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return .idees(liste.enumerated().map { rang, r in
            func entier(_ c: String) -> String { JSONValeur.chaineJS(MathJS.arrondi(MathJS.nombre(r[c], ou: 0))) }
            let nom = MathJS.vrai(r["nom"]) ? AnalyseJournee.js(r["nom"]) : "Idée de repas"
            return Idee(id: rang, nom: nom, meta: "\(entier("kcal")) kcal · P \(entier("p"))g · G \(entier("c"))g · L \(entier("f"))g",
                        ingredients: (r["ingredients"]?.liste ?? []).map { AnalyseJournee.js($0) })
        })
    }
}
