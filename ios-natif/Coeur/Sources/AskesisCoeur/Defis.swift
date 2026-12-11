import Foundation

/// Ce qui compte dans un défi entre gymbros (`CRITERES_DEFI`) : la charge la plus lourde, les répétitions cumulées ou le tonnage.
public enum CritereDefi: String, CaseIterable, Sendable, Identifiable {
    case charge, reps, tonnage
    public var id: String { rawValue }
    public var nom: String { self == .charge ? "Charge max" : self == .reps ? "Répétitions" : "Tonnage" }
    public var explication: String {
        switch self {
        case .charge: return "la série validée la plus lourde"
        case .reps: return "le total des répétitions"
        case .tonnage: return "le total des kilos soulevés (charge × répétitions)"
        }
    }
}

public struct MembreDefi: Equatable, Sendable {
    public let pseudo: String
    /// A relevé le défi (sinon : invité, sans réponse).
    public let accepte: Bool
    public var score: Double
}

/// Un défi tel que le serveur le rend (`mes_defis`), nettoyé (`nettoyerDefi`).
public struct DefiGymbro: Equatable, Sendable, Identifiable {
    public let id: String
    public let createur: String
    public let exerciceId: String
    public let exerciceNom: String
    public let critere: CritereDefi
    public let debut: String
    public let fin: String
    /// J'ai relevé le défi (sinon : j'y suis invité).
    public let moiAccepte: Bool
    public var membres: [MembreDefi]
}

/// Une ligne du classement d'un défi.
public struct LigneDefi: Equatable, Sendable, Identifiable {
    public var id: String { moi ? "moi" : pseudo.lowercased() }
    public let pseudo: String
    public let moi: Bool
    public let score: Double
}

/// Un défi gagné, gardé sur l'appareil : il donne le badge « Vainqueur » et de l'XP de saison.
public struct DefiGagne: Equatable, Sendable {
    public let id: String
    public let exercice: String
    public let critere: String
    public let fin: String

    var json: JSONValeur { ["id": .texte(id), "exercice": .texte(exercice), "critere": .texte(critere), "fin": .texte(fin)] }

    init(id: String, exercice: String, critere: String, fin: String) {
        self.id = id; self.exercice = exercice; self.critere = critere; self.fin = fin
    }

    /// Relu depuis l'appareil : seuls les défis qui ont un jour de fin et un exercice comptent (`defisGagnes`).
    init?(json j: JSONValeur) {
        guard let fin = j["fin"]?.texte, let exercice = j["exercice"]?.texte else { return nil }
        self.init(id: j["id"]?.texte ?? "", exercice: exercice, critere: j["critere"]?.texte ?? "", fin: fin)
    }
}

public enum Defis {
    public static let messageSqlAbsent = "Les défis ne sont pas encore activés sur le serveur : l'administrateur doit exécuter le SQL « Saison et défis »."
    public static let messageTropDeDefis = "Tu as déjà 5 défis en cours : attends qu'un se termine."
    public static let messageEchec = "Le défi n'a pas pu être lancé : vérifie ta connexion et réessaie."
    public static let messageSansReponse = "Pas de réponse du serveur : réessaie dans un instant."
    public static let messageAjouteUnGymbro = "Ajoute d'abord un gymbro : un défi se joue à plusieurs."
    public static let durees = [7, 14, 30]
    public static let xpVictoire = PasseSaisonRegles.gainDefiGymbro

    /// Les exercices que propose le formulaire quand rien n'est cherché, après les miens (`CLASSIQUES_DEFI`).
    static let classiques = ["developpe couche avec barre", "squat", "souleve de terre", "traction", "developpe militaire", "rowing barre buste penche",
                             "pompe", "dips", "presse a cuisses", "hip thrust a la barre", "curl a la barre", "fentes"]

    // MARK: Ce que dit le serveur

    /// Un défi du serveur, ou `nil` s'il n'a pas la forme attendue : les données viennent d'autres comptes (`nettoyerDefi`).
    static func nettoyer(_ r: JSONValeur) -> DefiGymbro? {
        func jour(_ x: JSONValeur?) -> String? {
            guard let t = x?.texte, t.utf8.count >= 10 else { return nil }
            let d = String(t.prefix(10))
            return d.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil ? d : nil
        }
        guard r.objet != nil, let id = r["id"]?.texte, id.utf8.count == 36,
              id.range(of: #"^[0-9a-fA-F-]{36}$"#, options: .regularExpression) != nil,
              let debut = jour(r["debut"]), let fin = jour(r["fin"]) else { return nil }
        let membres = (r["membres"]?.liste ?? []).filter { ($0["pseudo"]?.texte ?? "").isEmpty == false }.prefix(21).map { m -> MembreDefi in
            let s = MathJS.nombre(m["score"], ou: 0)
            return MembreDefi(pseudo: m["pseudo"]?.texte ?? "", accepte: m["statut"]?.texte == "accepte", score: MathJS.max(0, MathJS.min(1e7, s)))
        }
        let nom = (r["exercice_nom"]?.texte).flatMap { $0.isEmpty ? nil : $0 } ?? "Exercice"
        return DefiGymbro(id: id, createur: r["createur"]?.texte ?? "", exerciceId: r["exercice_id"]?.texte ?? "", exerciceNom: String(nom.prefix(80)),
                          critere: CritereDefi(rawValue: r["critere"]?.texte ?? "") ?? .charge, debut: debut, fin: fin,
                          moiAccepte: r["mon_statut"]?.texte == "accepte", membres: Array(membres))
    }

    /// Mon score : d'après mes séances, celle en cours comprise (`scoreDefi`). La charge max est la série la plus lourde, les
    /// répétitions et le tonnage s'additionnent ; les échauffements ne comptent pas.
    public static func score(_ d: DefiGymbro, seances: [JSONValeur], seanceEnCours: JSONValeur?, aujourdHui: String) -> Double {
        var toutes = seances
        if let active = seanceEnCours { toutes.append(["date": .texte(aujourdHui), "exercices": active["exercices"] ?? .nul]) }
        var v = 0.0
        for h in toutes {
            guard let date = h["date"]?.texte, !MathJS.avant(date, d.debut), !MathJS.avant(d.fin, date) else { continue }
            for e in h["exercices"]?.liste ?? [] where e["exerciceId"]?.texte == d.exerciceId {
                for x in e["series"]?.liste ?? [] {
                    guard MathJS.vrai(x["fait"]), x["technique"]?.texte != "echauffement" else { continue }
                    let p = MathJS.max(0, MathJS.nombre(x["poids"], ou: 0)), r = MathJS.max(0, MathJS.nombre(x["reps"], ou: 0))
                    guard r > 0 else { continue }
                    switch d.critere {
                    case .charge: v = MathJS.max(v, p)
                    case .reps: v += r
                    case .tonnage: v += p * r
                    }
                }
            }
        }
        return MathJS.arrondi(v * 10) / 10
    }

    /// Le classement d'un défi (`classementDefi`) : ceux qui ont relevé le défi, du meilleur score au plus faible ; mon score vient
    /// de mes séances (le plus à jour). À égalité, moi d'abord, puis par nom.
    public static func classement(_ d: DefiGymbro, monPseudo: String?, monScore: Double) -> [LigneDefi] {
        d.membres.filter(\.accepte).map { m in
            let moi = monPseudo.map { $0.lowercased() == m.pseudo.lowercased() } ?? false
            return LigneDefi(pseudo: m.pseudo, moi: moi, score: moi && d.moiAccepte ? monScore : m.score)
        }.sorted { a, b in
            if a.score != b.score { return a.score > b.score }
            if a.moi != b.moi { return a.moi }
            return a.pseudo.localizedCompare(b.pseudo) == .orderedAscending
        }
    }

    // MARK: Ce qu'on affiche

    /// La valeur d'une ligne : « 12 reps », « 1,2 t », « 80 kg » (`valeurDefi`).
    public static func valeur(_ d: DefiGymbro, _ v: Double) -> (valeur: String, unite: String) {
        if d.critere == .reps { return (JSONValeur.nombreFr(v, decimales: 0), "reps") }
        if d.critere == .tonnage && v >= 10000 { return (JSONValeur.nombreFr(v / 1000, decimales: 1), "t") }
        return (JSONValeur.nombreFr(v, decimales: 1), "kg")
    }

    /// Le défi est fini (son dernier jour est passé).
    public static func fini(_ d: DefiGymbro, aujourdHui: String) -> Bool { MathJS.avant(d.fin, aujourdHui) }

    /// « encore 5 j », « dernier jour », « terminé le 7 déc. 2026 » (`carteDefiHTML`).
    public static func quand(_ d: DefiGymbro, aujourdHui: String) -> String {
        if fini(d, aujourdHui: aujourdHui) { return "terminé le " + DatesFr.courte(d.fin) }
        let jours = (Jours.ecart(de: aujourdHui, a: d.fin) ?? 0) + 1
        return jours > 1 ? "encore \(jours) j" : "dernier jour"
    }

    /// La durée du défi, en jours.
    public static func duree(_ d: DefiGymbro) -> Int { (Jours.ecart(de: d.debut, a: d.fin) ?? 0) + 1 }

    /// La phrase d'une invitation (`carteDefiHTML`).
    public static func invitation(_ d: DefiGymbro) -> String {
        (d.createur.isEmpty ? "Un gymbro" : "@" + d.createur) + " te lance un défi : \(d.critere.explication) sur \(duree(d)) jours."
    }

    /// Les défis à montrer (`defisHTML`) : les invitations, les défis en cours, puis les trois derniers terminés que j'ai relevés.
    public static func affiches(_ defis: [DefiGymbro], aujourdHui: String) -> [DefiGymbro] {
        let ouvert = { (d: DefiGymbro) in !MathJS.avant(d.fin, aujourdHui) }
        return defis.filter { !$0.moiAccepte && ouvert($0) } + defis.filter { $0.moiAccepte && ouvert($0) }
            + Array(defis.filter { $0.moiAccepte && !ouvert($0) }.prefix(3))
    }

    /// Les invitations en attente (`invitationsDefis`).
    public static func invitations(_ defis: [DefiGymbro], aujourdHui: String) -> [DefiGymbro] {
        defis.filter { !$0.moiAccepte && !MathJS.avant($0.fin, aujourdHui) }
    }

    /// L'explication sous le formulaire (`majFormDefi`).
    public static func explication(exercice: String?, critere: CritereDefi, jours: Int) -> String {
        (exercice ?? "L'exercice choisi") + " : \(critere.explication) en \(jours) jours, d'après vos séances. Le premier gagne un badge et \(xpVictoire) XP de saison."
    }

    // MARK: Rang, dépassement, victoire

    public struct Verdict: Equatable, Sendable {
        /// Mon rang dans chaque défi relevé à plusieurs (à garder pour la prochaine fois).
        public var rangs: [String: Double] = [:]
        /// Les défis gagnés, anciens compris (50 au plus).
        public var gagnes: [DefiGagne] = []
        /// Un défi vient d'être gagné.
        public var victoire: DefiGagne?
        /// Quelqu'un m'a dépassé dans un défi en cours : le défi et celui qui est devant.
        public var depasse: (defi: DefiGymbro, devant: String)?

        public static func == (a: Verdict, b: Verdict) -> Bool {
            a.rangs == b.rangs && a.gagnes == b.gagnes && a.victoire == b.victoire && a.depasse?.defi == b.depasse?.defi && a.depasse?.devant == b.depasse?.devant
        }
    }

    /// Le rang vu la dernière fois pour chaque défi : dépassé, on prévient ; un défi terminé à la première place (sans ex æquo)
    /// devient un badge (`verifierDefis`).
    public static func verifier(_ defis: [DefiGymbro], rangsVus: [String: Double], gagnes avant: [DefiGagne], aujourdHui: String,
                                classement: (DefiGymbro) -> [LigneDefi]) -> Verdict {
        var v = Verdict(gagnes: avant)
        for d in defis where d.moiAccepte {
            let cl = classement(d)
            guard let i = cl.firstIndex(where: \.moi), cl.count >= 2 else { continue }
            let rang = i + 1
            v.rangs[d.id] = Double(rang)
            if MathJS.avant(d.fin, aujourdHui) {
                if rang == 1 && cl[0].score > 0 && cl[0].score > cl[1].score && !v.gagnes.contains(where: { $0.id == d.id }) {
                    let g = DefiGagne(id: d.id, exercice: d.exerciceNom, critere: d.critere.rawValue, fin: d.fin)
                    v.gagnes.append(g)
                    v.victoire = v.victoire ?? g
                }
            } else if let vu = rangsVus[d.id], vu != 0, Double(rang) > vu, v.depasse == nil {
                v.depasse = (d, cl[i - 1].pseudo)
            }
        }
        v.gagnes = Array(v.gagnes.suffix(50))
        return v
    }

    // MARK: Lancer un défi

    /// Les exercices proposés sans recherche (`exercicesClassiques`) : les grands classiques du défi, quand la bibliothèque les a.
    static func exercicesClassiques(_ tous: [Exercice]) -> [Exercice] {
        func n(_ e: Exercice) -> String { Calculs.normaliserRecherche(.texte(e.nom)) }
        return classiques.compactMap { k in
            tous.first { n($0) == k } ?? tous.filter { n($0).hasPrefix(k) }.min { n($0).count < n($1).count }
        }
    }

    /// Mes exercices les plus pratiqués, du plus fréquent au moins fréquent (`exercicesFrequents`).
    static func exercicesFrequents(_ seances: [JSONValeur], biblio: Bibliotheque) -> [Exercice] {
        var n: [String: Int] = [:], ordre: [String] = []
        for h in seances {
            for e in h["exercices"]?.liste ?? [] {
                guard let id = e["exerciceId"]?.texte, !id.isEmpty else { continue }
                if n[id] == nil { ordre.append(id) }
                n[id, default: 0] += 1
            }
        }
        return ordre.enumerated().sorted { a, b in n[a.element]! == n[b.element]! ? a.offset < b.offset : n[a.element]! > n[b.element]! }
            .compactMap { biblio.trouver($0.element) }
    }

    /// Les exercices que montre le formulaire (`majListeExercicesDefi`) : ceux qui contiennent la recherche (30 au plus), sinon mes
    /// 12 plus fréquents complétés des classiques ; l'exercice choisi est toujours en tête.
    public static func propositions(recherche: String, choisi: String?, seances: [JSONValeur], biblio: Bibliotheque) -> [Exercice] {
        let q = Calculs.normaliserRecherche(.texte(recherche))
        let tous = biblio.exercices
        var liste: [Exercice]
        if !q.isEmpty {
            liste = Array(tous.filter { Calculs.normaliserRecherche(.texte($0.nom)).contains(q) }.prefix(30))
        } else {
            liste = Array(exercicesFrequents(seances, biblio: biblio).prefix(12))
            if liste.count < 12 { liste = Array((liste + exercicesClassiques(tous).filter { c in !liste.contains(where: { $0.id == c.id }) }).prefix(12)) }
        }
        if let choisi, let e = biblio.trouver(choisi), !liste.contains(where: { $0.id == e.id }) { liste.insert(e, at: 0) }
        return liste
    }
}
