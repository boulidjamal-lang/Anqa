import Foundation

/// « Programme par IA » : un questionnaire en sept étapes, une consigne contrainte à la bibliothèque d'exercices, des programmes
/// proposés que la personne coche avant de les ajouter (`genererProgrammesIA`). Rien n'est ajouté sans sa validation.
public struct ReponsesProgrammeIA: Equatable, Sendable {
    public struct Charge: Equatable, Sendable, Identifiable {
        public var id: String { cle }
        public let cle: String
        public let nom: String
        /// Ce qui est écrit dans les deux champs (vide : rien).
        public var kg = ""
        public var reps = ""
    }

    public var objectif: String?
    public var echeance = ""
    public var phrase = ""
    public var niveau: String?
    public var charges: [Charge] = ProgrammeIA.charges.map { Charge(cle: $0.cle, nom: $0.nom) }
    /// Les clés des jours (« lu »…), dans l'ordre de la semaine.
    public var jours: [String] = []
    public var duree: Int? = 60
    /// « full_body », « haut_bas », « ppl » ou « autre » (laisse l'IA choisir) ; `nil` tant que rien n'est choisi.
    public var split: String?
    /// Le matériel coché ; rien : toute la bibliothèque.
    public var materiels: [String] = []
    /// Dans l'ordre où la personne les a posés (`iaProgPriorites`, un objet JavaScript : la place d'une clé ne change pas
    /// quand on la réécrit, elle passe à la fin quand on l'a retirée).
    public var niveauxPriorite: [(groupe: String, valeur: String)] = []
    /// Les muscles « Priorité », du plus ancien au plus récent (`iaProgOrdrePriorites`).
    public private(set) var ordrePriorites: [String] = []
    public var inclure = ""
    public var exclure = ""
    public var sommeil: String?
    public var stress: String?
    public var limites: [String] = []
    public var notes = ""

    public init() {}

    public static func == (a: ReponsesProgrammeIA, b: ReponsesProgrammeIA) -> Bool {
        a.objectif == b.objectif && a.echeance == b.echeance && a.phrase == b.phrase && a.niveau == b.niveau && a.charges == b.charges && a.jours == b.jours
            && a.duree == b.duree && a.split == b.split && a.materiels == b.materiels && a.niveauxPriorite.map { "\($0.groupe)=\($0.valeur)" } == b.niveauxPriorite.map { "\($0.groupe)=\($0.valeur)" }
            && a.inclure == b.inclure && a.exclure == b.exclure && a.sommeil == b.sommeil && a.stress == b.stress && a.limites == b.limites && a.notes == b.notes
    }

    /// Les réponses telles que l'assistant les relit : les quatre textes libres sans espaces autour (`.value.trim()`).
    var relues: ReponsesProgrammeIA {
        var r = self
        func rogner(_ t: String) -> String { t.trimmingCharacters(in: .whitespacesAndNewlines) }
        r.phrase = rogner(phrase); r.inclure = rogner(inclure); r.exclure = rogner(exclure); r.notes = rogner(notes)
        return r
    }

    public var priorites: [String] { niveauxPriorite.filter { $0.valeur == "priorite" }.map(\.groupe) }
    public var maintenir: [String] { niveauxPriorite.filter { $0.valeur == "maintenir" }.map(\.groupe) }

    public func priorite(_ groupe: String) -> String { niveauxPriorite.first { $0.groupe == groupe }?.valeur ?? "normal" }

    /// Une priorité choisie pour un muscle (`choisirPrioriteIAProgramme`). Au-delà de deux « Priorité », la plus ancienne
    /// repasse en « Normal ».
    public mutating func choisirPriorite(_ g: String, _ v: String) {
        ordrePriorites.removeAll { $0 == g }
        if v == "priorite" {
            ordrePriorites.append(g)
            while ordrePriorites.count > 2 {
                let ancien = ordrePriorites.removeFirst()
                if let i = niveauxPriorite.firstIndex(where: { $0.groupe == ancien }) { niveauxPriorite[i].valeur = "normal" } else { niveauxPriorite.append((ancien, "normal")) }
            }
        }
        if v == "normal" {
            niveauxPriorite.removeAll { $0.groupe == g }
        } else if let i = niveauxPriorite.firstIndex(where: { $0.groupe == g }) {
            niveauxPriorite[i].valeur = v
        } else {
            niveauxPriorite.append((g, v))
        }
    }

}

public enum ProgrammeIA {
    public static let objectifs: [(cle: String, libelle: String, court: String)] = [
        ("muscle", "Prise de muscle (hypertrophie)", "Prise de muscle"), ("force", "Force", "Force"), ("perte_gras", "Perte de gras", "Perte de gras"),
        ("endurance", "Endurance musculaire", "Endurance musculaire"), ("recomposition", "Recomposition corporelle", "Recomposition"),
        ("forme", "Remise en forme générale", "Remise en forme générale"),
    ]
    public static let niveaux: [(cle: String, libelle: String, court: String, sous: String)] = [
        ("debutant", "Débutant (moins d'un an)", "Débutant", "Moins d'un an d'entraînement régulier"),
        ("intermediaire", "Intermédiaire (1 à 3 ans)", "Intermédiaire", "Entre 1 et 3 ans"),
        ("avance", "Avancé (plus de 3 ans)", "Avancé", "Plus de 3 ans"),
    ]
    public static let echeances = ["", "3 mois", "6 mois", "1 an"]
    public static let durees = [30, 45, 60, 75, 90]
    public static let sommeils = ["moins de 6 h", "6 à 7 h", "7 à 8 h", "plus de 8 h"]
    public static let limitesProposees = ["aucune", "épaule", "coude", "poignet", "bas du dos", "genou", "hanche", "nuque"]
    public static let jours: [(cle: String, court: String, long: String)] = [("lu", "Lu", "lundi"), ("ma", "Ma", "mardi"), ("me", "Me", "mercredi"), ("je", "Je", "jeudi"), ("ve", "Ve", "vendredi"), ("sa", "Sa", "samedi"), ("di", "Di", "dimanche")]
    public static let priorites: [(cle: String, libelle: String)] = [("maintenir", "Maintenir"), ("normal", "Normal"), ("priorite", "Priorité")]
    public static let sections = ["Objectif", "Expérience", "Rythme", "Matériel", "Priorités", "Exercices", "Récupération", "Récapitulatif"]
    public static let nbEtapes = 7

    /// Chaque répartition impose un nombre de programmes et une structure précise décrite à l'IA ; « autre » la laisse choisir.
    public static let splits: [(cle: String, nombre: Int?, nom: String, structure: String?, sous: String)] = [
        ("full_body", 1, "Full body", "Un seul programme \"Full body\" qui travaille l'ensemble du corps à chaque séance.", "Tout le corps à chaque séance : un seul programme"),
        ("haut_bas", 2, "Haut / Bas", "Exactement 2 programmes : \"Haut du corps\" (pectoraux, dos, épaules, biceps, triceps) et \"Bas du corps\" (quadriceps, ischio-jambiers, fessiers, mollets), abdos et lombaires répartis sur les deux.", "2 programmes qui alternent"),
        ("ppl", 3, "Push / Pull / Legs", "Exactement 3 programmes : \"Push\" (pectoraux, épaules, triceps), \"Pull\" (dos, biceps) et \"Legs\" (quadriceps, ischio-jambiers, fessiers, mollets).", "3 programmes : pousser, tirer, jambes"),
        ("autre", nil, "Choisie par l'IA", nil, "Selon tes jours et ton objectif"),
    ]

    static func split(_ cle: String?) -> (nombre: Int?, nom: String, structure: String?) {
        let s = splits.first { $0.cle == (cle ?? "autre") } ?? splits[3]
        return (s.nombre, s.nom, s.structure)
    }

    /// Les grands mouvements dont on demande la meilleure série récente ; `trouve` reconnaît l'exercice correspondant.
    public static let charges: [(cle: String, nom: String)] = [("squat", "Squat à la barre"), ("dc", "Développé couché"), ("sdt", "Soulevé de terre"), ("tractions", "Tractions")]

    static func correspond(_ cle: String, nom: String, materiel: String) -> Bool {
        func re(_ p: String) -> Bool { nom.range(of: p, options: [.regularExpression, .caseInsensitive]) != nil }
        switch cle {
        case "squat": return re("squat") && materiel == "barre" && !re("sumo|hack|bulgare|front|avant|zercher|smith")
        case "dc": return re("d[ée]velopp[ée] couch[ée]") && materiel == "barre" && !re("inclin|d[ée]clin|serr[ée]|sol")
        case "sdt": return re("soulev[ée] de terre") && materiel == "barre" && !re("roumain|jambes tendues|sumo|une jambe")
        default: return re("^tractions?\\b") && !re("assist")
        }
    }

    // MARK: Charges

    /// Les meilleures séries (1RM estimé) des 8 dernières semaines, par exercice (`historiqueRecentPourIA`) : les plus pratiquées d'abord.
    struct MeilleureSerie {
        var n = 0
        var un = 0.0
        var poids = 0.0
        var reps = 0.0
        var vu = false
    }

    static func meilleuresSeries(_ carnet: Carnet, aujourdHui: String) -> (ordre: [String], parId: [String: MeilleureSerie]) {
        let depuis = Jours.decaler(aujourdHui, -56)
        var par: [String: MeilleureSerie] = [:], ordre: [String] = []
        for h in carnet.historique where !MathJS.avant(h["date"]?.chaineJS ?? "undefined", depuis) {
            for x in Carnet.exercices(h) {
                let id = MathJS.cle(x["exerciceId"])
                for z in Carnet.series(x) {
                    guard Carnet.fait(z), z["technique"] != .texte("echauffement"), MathJS.nombre(z["reps"]) > 0 else { continue }
                    let poids = MathJS.nombre(z["poids"], ou: 0), reps = MathJS.nombre(z["reps"])
                    let v = Series.unRm(poids, reps)
                    if par[id] == nil { ordre.append(id) }
                    var o = par[id] ?? MeilleureSerie()
                    o.n += 1
                    if !o.vu || v > o.un { o.un = v; o.poids = poids; o.reps = reps; o.vu = true }
                    par[id] = o
                }
            }
        }
        return (ordre, par)
    }

    /// Pré-remplit les charges vides avec la meilleure série des 8 dernières semaines (`preremplirChargesIAProgramme`) ; rend
    /// le nombre de champs remplis.
    @discardableResult
    public static func preremplir(_ charges: inout [ReponsesProgrammeIA.Charge], carnet: Carnet, aujourdHui: String) -> Int {
        let depuis = Jours.decaler(aujourdHui, -56)
        var auto = 0
        for i in charges.indices where charges[i].kg.isEmpty && charges[i].reps.isEmpty {
            var meilleure: (v: Double, poids: Double, reps: Double)?
            for h in carnet.historique where !MathJS.avant(h["date"]?.chaineJS ?? "undefined", depuis) {
                for x in Carnet.exercices(h) {
                    guard let exo = carnet.trouver(x["exerciceId"]), correspond(charges[i].cle, nom: exo.nom, materiel: exo.materiel) else { continue }
                    for z in Carnet.series(x) {
                        guard Carnet.fait(z), z["technique"] != .texte("echauffement"), MathJS.nombre(z["reps"]) > 0 else { continue }
                        let poids = MathJS.nombre(z["poids"], ou: 0), reps = MathJS.nombre(z["reps"])
                        let v = Series.unRm(poids, reps)
                        if meilleure == nil || v > meilleure!.v { meilleure = (v, poids, reps) }
                    }
                }
            }
            if let m = meilleure {
                charges[i].kg = JSONValeur.chaineJS(m.poids)
                charges[i].reps = JSONValeur.chaineJS(m.reps)
                auto += 1
            }
        }
        return auto
    }

    // MARK: Récapitulatif

    public struct BlocRecap: Equatable, Sendable, Identifiable {
        public var id: Int { etape }
        public let etape: Int
        public let titre: String
        public let texte: String
    }

    /// « On a bien compris ? » (`rendreRecapIAProgramme`).
    public static func recapitulatif(_ reponses: ReponsesProgrammeIA) -> [BlocRecap] {
        let r = reponses.relues
        func noms(_ gs: [String]) -> String { gs.map(Bibliotheque.nomGroupe).joined(separator: ", ") }
        func fr(_ x: Double) -> String { JSONValeur.nombreFr(x, decimales: 1) }
        let objectif = objectifs.first { $0.cle == r.objectif }
        let chargesSaisies = r.charges.filter { !$0.kg.isEmpty && !$0.reps.isEmpty }
        let jours = ProgrammeIA.jours.filter { r.jours.contains($0.cle) }
        let seances = Swift.max(1, jours.count)
        let s = split(r.split)
        let tousMateriels = Bibliotheque.materiels.count
        let materiels = Bibliotheque.materiels.filter { r.materiels.contains($0.cle) }
        let priorites = r.priorites, maintenir = r.maintenir
        func joindre(_ l: [String]) -> String { l.filter { !$0.isEmpty }.joined(separator: " · ") }
        return [
            BlocRecap(etape: 1, titre: "Objectif", texte: joindre([objectif?.court ?? "—", r.echeance.isEmpty ? "" : "dans " + r.echeance, r.phrase.isEmpty ? "" : "« " + r.phrase + " »"])),
            BlocRecap(etape: 2, titre: "Expérience", texte: ([niveaux.first { $0.cle == r.niveau }?.libelle ?? "—"] + chargesSaisies.map { "\($0.nom) \(fr(MathJS.nombre(.texte($0.kg)))) kg × \($0.reps)" }).joined(separator: " · ")),
            BlocRecap(etape: 3, titre: "Rythme", texte: "\(jours.isEmpty ? "—" : jours.map(\.court).joined(separator: ", ")) (\(seances) séance\(seances > 1 ? "s" : "")) · \(r.duree.map { "\($0) min" } ?? "—") · \(s.nom)"),
            BlocRecap(etape: 4, titre: "Matériel", texte: !materiels.isEmpty && materiels.count < tousMateriels ? materiels.map(\.nom).joined(separator: ", ") : "Salle complète"),
            BlocRecap(etape: 5, titre: "Priorités", texte: joindre([priorites.isEmpty ? "Aucune priorité" : "Priorité : " + noms(priorites), maintenir.isEmpty ? "" : "Maintenir : " + noms(maintenir)])),
            BlocRecap(etape: 6, titre: "Exercices", texte: { let t = joindre([r.inclure.isEmpty ? "" : "À garder : " + r.inclure, r.exclure.isEmpty ? "" : "À éviter : " + r.exclure]); return t.isEmpty ? "Pas de préférence" : t }()),
            BlocRecap(etape: 7, titre: "Récupération", texte: joindre([r.sommeil.map { "Sommeil " + $0 } ?? "", r.stress.map { "stress \($0)/5" } ?? "", r.limites.isEmpty ? "aucune gêne" : "gêne : " + r.limites.joined(separator: ", "), r.notes])),
        ]
    }

    // MARK: Consigne

    public enum Erreur: Error, Equatable, Sendable {
        /// Une réponse obligatoire manque : l'étape où la dire, et le message.
        case manque(etape: Int, message: String)
        case aucunExercice
    }

    public struct Preparation: Equatable, Sendable {
        public let consigne: String
        /// Les lignes « identifiant|nom|groupe|matériel » de la liste d'exercices permis.
        public let catalogue: [String]
        public let idsValides: Set<String>
        public let nombreProgrammes: Int?
        public let seances: Int
    }

    /// La consigne envoyée à l'IA (`genererProgrammesIA`) : la personne, les repères de volume, la liste des exercices permis.
    public static func preparer(_ reponses: ReponsesProgrammeIA, calculs: Calculs, carnet: Carnet) -> Result<Preparation, Erreur> {
        let r = reponses.relues
        guard let objectif = objectifs.first(where: { $0.cle == r.objectif }) else { return .failure(.manque(etape: 1, message: "Choisis un objectif.")) }
        guard let niveau = niveaux.first(where: { $0.cle == r.niveau }) else { return .failure(.manque(etape: 2, message: "Choisis ton expérience.")) }
        let jours = ProgrammeIA.jours.filter { r.jours.contains($0.cle) }
        if jours.isEmpty { return .failure(.manque(etape: 3, message: "Choisis au moins un jour d'entraînement.")) }
        let seances = jours.count
        let s = split(r.split)
        let materiels = Bibliotheque.materiels.filter { r.materiels.contains($0.cle) }
        let dispo = carnet.biblio.exercices.filter { r.materiels.isEmpty || r.materiels.contains($0.materiel) }
        if dispo.isEmpty { return .failure(.aucunExercice) }
        func js(_ x: Double) -> String { JSONValeur.chaineJS(x) }
        let lignesCatalogue = dispo.map { e in "\(e.id)|\(e.nom)|\(Bibliotheque.nomGroupe(e.groupe))|\(Bibliotheque.nomMateriel(e.materiel))" }
        let catalogue = lignesCatalogue.joined(separator: "\n")
        let suivis = Bibliotheque.groupes.filter { ZonesVolume.defauts[$0.cle] != nil }
        let reperes = suivis.map { g -> String in
            let z = ZonesVolume.seuils(g.cle, profil: carnet.profil)!
            return "\(g.nom) : maintien \(js(z.mv)), croissance dès \(js(z.mev)), zone idéale \(js(z.mav)) à \(js(z.mrv - 1)), plafond \(js(z.mrv))"
        }.joined(separator: "\n")
        let (ordre, par) = meilleuresSeries(carnet, aujourdHui: calculs.aujourdHui)
        let histo: [String] = ordre.enumerated().sorted { a, b in
            let na = par[a.element]?.n ?? 0, nb = par[b.element]?.n ?? 0
            return na != nb ? na > nb : a.offset < b.offset
        }.prefix(12).compactMap { _, id in
            guard let o = par[id], let exo = carnet.biblio.trouver(id) else { return nil }
            return "\(exo.nom) : \(JSONValeur.nombreFr(o.poids, decimales: 1)) kg × \(js(o.reps))"
        }
        let poidsCorps = calculs.dernierPoidsConnu(calculs.aujourdHui)
        let p = carnet.profil
        let profil = [
            p["gender"] == .texte("f") ? "femme" : MathJS.vrai(p["gender"]) ? "homme" : "",
            MathJS.vrai(p["age"]) ? AnalyseJournee.js(p["age"]) + " ans" : "",
            MathJS.vrai(p["height"]) ? AnalyseJournee.js(p["height"]) + " cm" : "",
            poidsCorps != 0 && !poidsCorps.isNaN ? js(poidsCorps) + " kg" : "",
        ].filter { !$0.isEmpty }.joined(separator: ", ")

        let charges = r.charges.filter { !$0.kg.isEmpty && !$0.reps.isEmpty }
        let nombreProgrammes = s.nombre
        func pluriel(_ n: Int) -> String { n > 1 ? "s" : "" }
        var l: [String] = []
        l.append("Tu es un coach de musculation expérimenté. Compose \(nombreProgrammes.map { "\($0) programme\(pluriel($0))" } ?? "le nombre de programmes le plus adapté (1 à 4)") d'entraînement sur mesure, STRICTEMENT à partir de la liste d'exercices disponibles ci-dessous. N'invente JAMAIS un exercice hors de cette liste : utilise uniquement les identifiants fournis, tels quels.")
        l.append("")
        l.append("La personne :")
        l.append(profil.isEmpty ? "" : "- Profil : " + profil)
        l.append("- Objectif : \(objectif.libelle)\(r.echeance.isEmpty ? "" : ", d'ici " + r.echeance)\(r.phrase.isEmpty ? "" : ". En ses mots : « " + r.phrase + " »")")
        l.append("- Expérience : \(niveau.libelle)")
        l.append(charges.isEmpty ? "" : "- Meilleures séries actuelles : " + charges.map { "\($0.nom) \($0.kg) kg × \($0.reps)\($0.nom == "Tractions" ? " (lest ; 0 = poids du corps)" : "")" }.joined(separator: " ; "))
        l.append(histo.isEmpty ? "" : "- Meilleures séries des 8 dernières semaines dans son suivi :\n  " + histo.joined(separator: "\n  "))
        l.append("- Jours d'entraînement : \(jours.map(\.long).joined(separator: ", ")) (\(seances) séance\(pluriel(seances)) par semaine)")
        l.append("- Durée par séance : \(r.duree.map { "\($0) minutes" } ?? "non précisée")")
        l.append("- Matériel : \(materiels.isEmpty ? "salle complète" : materiels.map(\.nom).joined(separator: ", "))")
        l.append(s.structure.map { "- Répartition (split) imposée : " + $0 } ?? "- Répartition : à toi de choisir la plus adaptée aux jours et à l'objectif.")
        l.append(r.priorites.isEmpty ? "" : "- Muscles en PRIORITÉ (plus de séries, placés en début de séance) : " + r.priorites.map(Bibliotheque.nomGroupe).joined(separator: ", "))
        l.append(r.maintenir.isEmpty ? "" : "- Muscles à seulement MAINTENIR (volume minimal) : " + r.maintenir.map(Bibliotheque.nomGroupe).joined(separator: ", "))
        l.append(r.inclure.isEmpty ? "" : "- Exercices à garder absolument (prends ceux de la liste qui correspondent le mieux) : " + r.inclure)
        l.append(r.exclure.isEmpty ? "" : "- Exercices ou mouvements à NE JAMAIS inclure : " + r.exclure)
        l.append((r.sommeil.map { "- Sommeil : " + $0 + " par nuit" } ?? "") + (r.stress.map { " ; stress " + $0 + "/5" } ?? ""))
        l.append(r.limites.isEmpty ? "" : "- Zones sensibles à ménager : " + r.limites.joined(separator: ", ") + " (évite les mouvements qui les chargent fortement, préfère des variantes plus sûres)")
        l.append(r.notes.isEmpty ? "" : "- Précisions : " + r.notes)
        l.append("")
        l.append("Repères de volume hebdomadaire (séries de travail par muscle et par semaine ; une série compte 1 pour le muscle principal de l'exercice et 0,5 pour ses muscles secondaires, multipliée par le nombre de fois où le programme est fait dans la semaine) :")
        l.append(reperes)
        l.append("Vise la zone idéale pour les muscles en priorité, au moins la croissance pour les autres, le maintien pour ceux à maintenir, et ne dépasse jamais le plafond. Adapte à l'expérience, au sommeil et au stress (moins de volume si sommeil court ou stress élevé), et à la durée de séance (environ 2 à 3 minutes par série, repos compris).")
        l.append("")
        l.append("Exercices disponibles (identifiant|nom|groupe musculaire principal|matériel), un par ligne :")
        l.append(catalogue)
        l.append("")
        l.append("Réponds UNIQUEMENT avec un JSON (sans texte autour, sans markdown) de cette forme exacte :")
        l.append(#"{"explication": [string, ...] (2 à 4 phrases courtes en français, tutoiement, qui expliquent les choix : répartition, priorités, volume, précautions), "programmes":[{"nom": string (court, évocateur, en français), "exercices": [{"exerciceId": string (un identifiant EXACT de la liste), "series": number (2 à 5), "reps": number (répétitions cibles, 4 à 20), "poids": number ou null (charge de départ conseillée en kg par série, déduite des séries actuelles quand c'est possible, pour les haltères le poids d'UN haltère ; null si tu ne peux pas l'estimer), "plage": string (plage de répétitions visée, par exemple "8-12" ; "reps" doit en être le bas)}]}]}"#)
        l.append("")
        l.append("Règles :")
        l.append(nombreProgrammes.map { "- Génère exactement \($0) programme\(pluriel($0))." } ?? "- Génère entre 1 et 4 programmes, cohérents avec \(seances) séance(s) par semaine.")
        l.append("- Chaque programme a entre 4 et 10 exercices, tenant dans la durée de séance.")
        l.append(s.structure != nil ? "- Respecte EXACTEMENT la répartition imposée, y compris le nombre et le rôle de chaque programme." : "- Si plusieurs programmes, ils se complètent au lieu de se répéter.")
        l.append("- N'utilise que des exerciceId présents dans la liste.")
        l.append("- Aucun exercice à éviter (ni un équivalent évident) ne doit apparaître.")
        l.append("- Les charges de départ restent prudentes : mieux vaut commencer un peu léger.")
        return .success(Preparation(consigne: l.joined(separator: "\n"), catalogue: lignesCatalogue, idsValides: Set(dispo.map(\.id)), nombreProgrammes: nombreProgrammes, seances: seances))
    }

    // MARK: Réponse

    /// Un programme proposé par l'IA.
    public struct Proposition: Equatable, Sendable, Identifiable {
        public struct Exercice: Equatable, Sendable {
            public let exerciceId: String
            public let series: Int
            public let reps: Int
            public let poids: Double?
            public let plage: String?
        }
        public let id: Int
        public let nom: String
        public let exercices: [Exercice]
    }

    public struct Lecture: Equatable, Sendable {
        public let propositions: [Proposition]
        public let explication: [String]
    }

    /// La réponse de l'IA : les programmes (un identifiant hors liste est écarté plutôt que de tout casser) et l'explication.
    /// `nil` quand rien d'exploitable n'est revenu.
    public static func lire(_ texte: String, idsValides: Set<String>) -> Lecture? {
        let reponse = AnalyseIA.lire(texte)
        let brutes = reponse?["programmes"]?.liste ?? []
        var propositions: [Proposition] = []
        for p in brutes {
            let exercices: [Proposition.Exercice] = (p["exercices"]?.liste ?? []).compactMap { e in
                guard MathJS.vrai(e), let id = e["exerciceId"]?.texte, idsValides.contains(id) else { return nil }
                let n = MathJS.max(2, MathJS.min(5, MathJS.nombre(.nombre(MathJS.arrondi(MathJS.nombre(e["series"]))), ou: 3)))
                let reps = MathJS.max(4, MathJS.min(20, MathJS.nombre(.nombre(MathJS.arrondi(MathJS.nombre(e["reps"]))), ou: 10)))
                let brut = MathJS.nombre(e["poids"])
                let poids: Double? = brut.isFinite && brut > 0 ? MathJS.arrondi(brut * 2) / 2 : nil
                let plage = Series.normaliserPlage(e["plage"]).flatMap { $0.isEmpty ? nil : $0 }
                return Proposition.Exercice(exerciceId: id, series: Int(n), reps: Int(reps), poids: poids, plage: plage)
            }
            if exercices.isEmpty { continue }
            let nom = MathJS.vrai(p["nom"]) ? AnalyseJournee.js(p["nom"]) : "Programme IA"
            propositions.append(Proposition(id: propositions.count, nom: String(nom.utf16.prefix(80)) ?? nom, exercices: exercices))
        }
        if propositions.isEmpty { return nil }
        let explication = (reponse?["explication"]?.liste ?? []).map { AnalyseJournee.js($0) }.filter { !$0.isEmpty }.prefix(5)
        return Lecture(propositions: propositions, explication: Array(explication))
    }

    /// Les séries par semaine et par muscle si l'on suit les programmes cochés : chacun revient (séances par semaine ÷ nombre de
    /// programmes) fois, une série compte 1 pour le muscle principal et 0,5 pour les secondaires (`rendreVolumeIAProgramme`).
    public static func volume(_ retenus: [Proposition], seances: Int, carnet: Carnet) -> [(groupe: String, series: Double)] {
        if retenus.isEmpty { return [] }
        let freq = Double(seances) / Double(retenus.count)
        var vol: [String: Double] = [:], ordre: [String] = []
        func ajouter(_ g: String, _ n: Double) {
            if vol[g] == nil { ordre.append(g) }
            vol[g, default: 0] += n
        }
        for p in retenus {
            for e in p.exercices {
                guard let exo = carnet.biblio.trouver(e.exerciceId) else { continue }
                let n = Double(e.series) * freq
                if ZonesVolume.defauts[exo.groupe] != nil { ajouter(exo.groupe, n) }
                for g in exo.secondaires where g != exo.groupe && ZonesVolume.defauts[g] != nil { ajouter(g, n * 0.5) }
            }
        }
        let arrondis = ordre.map { ($0, MathJS.arrondi(vol[$0]! * 2) / 2) }.filter { $0.1 > 0 }
        return arrondis.enumerated().sorted { a, b in a.element.1 != b.element.1 ? a.element.1 > b.element.1 : a.offset < b.offset }.map { (groupe: $0.element.0, series: $0.element.1) }
    }

    /// Une ligne de l'aperçu d'un programme : « Développé couché — 4×8–12 · 60 kg » (`rendrePreviewProgrammesIA`).
    public static func ligne(_ e: Proposition.Exercice, carnet: Carnet) -> String {
        let exo = carnet.biblio.trouver(e.exerciceId)
        let nom = exo?.nom ?? e.exerciceId
        let objectif = e.plage.map { Series.textePlage(.texte($0)) } ?? String(e.reps)
        let charge = e.poids.map { " · \(ZonesVolume.formatSeries($0)) kg" } ?? ""
        return "\(nom) — \(e.series)×\(objectif)\(Mesure(exo).temps ? " s" : "")\(charge)"
    }

    /// Les séries par semaine des programmes cochés, muscle par muscle (`rendreVolumeIAProgramme`).
    public struct Volume: Equatable, Sendable {
        /// « Séries par semaine », puis le total.
        public let titre: String
        public let total: String
        public let note: String
        public let lignes: [ProgresZones.LigneSemaine]
    }

    public static func resumeVolume(_ retenus: [Proposition], seances: Int, carnet: Carnet) -> Volume? {
        if retenus.isEmpty { return nil }
        let v = volume(retenus, seances: seances, carnet: carnet)
        let freq = Double(seances) / Double(retenus.count)
        let freqTexte = abs(freq - MathJS.arrondi(freq)) < 0.05 ? JSONValeur.chaineJS(MathJS.arrondi(freq)) : ZonesVolume.formatSeries(MathJS.arrondi(freq * 10) / 10)
        let lignes = v.map { g, n in ProgresZones.ligne(g, n, ZonesVolume.seuils(g, profil: carnet.profil)!, profil: carnet.profil, faisceaux: nil) }
        return Volume(titre: "Séries par semaine", total: ZonesVolume.formatSeries(v.reduce(0) { $0 + $1.series }),
                      note: "\(seances) séance\(seances > 1 ? "s" : "") par semaine : chaque programme revient \(freqTexte) fois.", lignes: lignes)
    }

    /// Le programme à ajouter au compte (même forme qu'un programme créé à la main).
    public static func programme(_ p: Proposition, id: String, maintenant: Double) -> JSONValeur {
        let exercices: [JSONValeur] = p.exercices.map { e in
            var o: [String: JSONValeur] = ["exerciceId": .texte(e.exerciceId), "supersetSuivant": .bool(false)]
            o["series"] = .liste((0..<e.series).map { _ in
                .objet(["poids": e.poids.map { .nombre($0) } ?? .nul, "reps": .nombre(Double(e.reps)), "technique": .nul])
            })
            if let plage = e.plage { o["plage"] = .texte(plage) }
            return .objet(o)
        }
        return .objet(["id": .texte(id), "nom": .texte(p.nom), "exercices": .liste(exercices), "creeLe": .nombre(maintenant), "maj": .nombre(maintenant)])
    }
}
