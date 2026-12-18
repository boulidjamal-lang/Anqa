import Foundation

/// Une série d'un gymbro en direct : sa charge, ses répétitions, et si elle bat un record.
public struct SerieDirecte: Equatable, Sendable {
    public let poids: Double
    public let reps: Int
    public let record: Bool
}

/// Un exercice d'une séance en direct : `n` séries prévues, `s` les séries (une case vide tant qu'elle n'est pas faite).
public struct ExoDirect: Equatable, Sendable {
    public let id: String
    public let nom: String
    public let n: Int
    public let s: [SerieDirecte?]
    public var faites: Int { s.compactMap { $0 }.count }
}

/// La séance en cours d'un gymbro, telle qu'il la publie (`gymbro_direct`, `nettoyerDirect`).
public struct DirectAmi: Equatable, Sendable, Identifiable {
    public var id: String { pseudo.lowercased() }
    public let pseudo: String
    public let nom: String
    /// L'heure de début, en millisecondes depuis 1970.
    public let debut: Double?
    /// Quand le repos en cours a commencé, et sa durée prévue en secondes.
    public let repos: Double?
    public let reposCible: Double?
    /// La séance est terminée : elle reste visible de son partenaire de duo.
    public let fini: Bool
    /// Dernière mise à jour, en millisecondes depuis 1970.
    public let maj: Double
    public let ex: [ExoDirect]
}

/// Un exercice d'une invitation à s'entraîner à deux.
public struct ExoDuo: Equatable, Sendable {
    public let id: String
    public let nom: String
    public let n: Int
    /// Lié à l'exercice suivant (superset).
    public let ss: Bool
}

/// Les exercices de la séance de celui qui invite, sans ses charges.
public struct ProgrammeDuo: Equatable, Sendable {
    public let nom: String
    public let debut: Double?
    public let ex: [ExoDuo]
}

public enum StatutDuo: String, Sendable { case attente, acceptee, refusee, terminee }

/// Une invitation à s'entraîner ensemble, reçue ou envoyée (`nettoyerDuo`).
public struct DuoGymbro: Equatable, Sendable, Identifiable {
    public let id: String
    public let pseudo: String
    public let statut: StatutDuo
    /// C'est moi qui ai invité.
    public let hote: Bool
    public let creeLe: Double
    public let programme: ProgrammeDuo?
}

/// Le duo d'une séance en cours, gardé dans la séance (`s.duo`) : seul le statut avance, jamais en arrière.
public struct DuoEnCours: Equatable, Sendable {
    public let id: String
    public let pseudo: String
    public let hote: Bool
    public var statut: StatutDuo

    public var json: JSONValeur { ["id": .texte(id), "pseudo": .texte(pseudo), "hote": .bool(hote), "statut": .texte(statut.rawValue)] }

    public init(id: String, pseudo: String, hote: Bool, statut: StatutDuo) {
        self.id = id; self.pseudo = pseudo; self.hote = hote; self.statut = statut
    }

    init?(json: JSONValeur?) {
        guard let j = json, let id = j["id"]?.texte, let pseudo = j["pseudo"]?.texte, let s = j["statut"]?.texte.flatMap(StatutDuo.init(rawValue:)) else { return nil }
        self.init(id: id, pseudo: pseudo, hote: j["hote"] == .bool(true), statut: s)
    }

    /// Invitation envoyée ou séance à deux acceptée : le duo compte (`duoDe`).
    public var actif: Bool { statut == .attente || statut == .acceptee }
}

/// Les séances en direct et à deux (voir « Gymbro en direct et séances à deux » dans le SQL du site).
public enum Direct {
    public static let messageSqlAbsent = "Cette fonction n'est pas encore activée sur le serveur : l'administrateur doit exécuter le SQL « Gymbro en direct et séances à deux » (Administration › Serveur et SQL)."

    // MARK: Ce que dit le serveur

    /// Une valeur de 0 à `max` exclu, ou `nil` (`nombre` de `nettoyerDirect`).
    static func borne(_ v: JSONValeur?, _ max: Double) -> Double? {
        let n = MathJS.nombre(v)
        return n.isFinite && n >= 0 && n < max ? n : nil
    }

    private static func nomPropre(_ v: JSONValeur?, _ longueur: Int, _ defaut: String) -> String {
        guard let t = v?.texte else { return defaut }
        let p = t.trimmingCharacters(in: .whitespacesAndNewlines)
        return p.isEmpty ? defaut : String(p.prefix(longueur))
    }

    /// La séance en direct d'un gymbro, ou `nil` si elle n'a pas la forme attendue : les valeurs viennent d'un autre compte (`nettoyerDirect`).
    static func nettoyer(_ r: JSONValeur, maintenant: Double) -> DirectAmi? {
        guard let pseudo = r["pseudo"]?.texte, !pseudo.isEmpty, let d = r["donnees"], d.objet != nil, let exListe = d["ex"]?.liste else { return nil }
        let ex = exListe.prefix(30).filter { $0.objet != nil || $0.liste != nil }.map { e -> ExoDirect in
            let s: [SerieDirecte?] = (e["s"]?.liste ?? []).prefix(20).map { x in
                guard let a = x.liste, let p = borne(a.first, 1000), let r = borne(a.count > 1 ? a[1] : nil, 1000) else { return nil }
                return SerieDirecte(poids: p, reps: Int(MathJS.arrondi(r)), record: (a.count > 2 ? a[2] : nil) == .nombre(1))
            }
            let n = Int((borne(e["n"], 100) ?? 0).rounded(.down))
            return ExoDirect(id: (e["id"]?.texte).map { String($0.prefix(80)) } ?? "", nom: nomPropre(e["nom"], 80, "Exercice"), n: max(s.count, min(20, n)), s: s)
        }
        let maj = Gymbro.millisecondes(iso: r["maj"]?.texte)
        return DirectAmi(pseudo: pseudo, nom: nomPropre(d["nom"], 60, "Séance libre"), debut: borne(d["debut"], 1e14), repos: borne(d["repos"], 1e14),
                         reposCible: borne(d["rc"], 3600), fini: MathJS.vrai(d["fini"]), maj: maj > 0 ? maj : maintenant, ex: ex)
    }

    /// Les exercices d'une invitation, ou `nil` (`nettoyerProgrammeDuo`).
    static func nettoyerProgramme(_ p: JSONValeur?) -> ProgrammeDuo? {
        guard let p, p.objet != nil, let liste = p["ex"]?.liste else { return nil }
        let debut = MathJS.nombre(p["debut"])
        let ex = liste.prefix(30).compactMap { e -> ExoDuo? in
            guard e.objet != nil, let id = e["id"]?.texte, !id.isEmpty else { return nil }
            let n = MathJS.nombre(e["n"], ou: 3).rounded(.down)
            return ExoDuo(id: String(id.prefix(80)), nom: nomPropre(e["nom"], 80, "Exercice"), n: Int(max(1, min(20, n))), ss: e["ss"] == .nombre(1))
        }
        return ProgrammeDuo(nom: nomPropre(p["nom"], 60, "Séance libre"), debut: debut > 0 ? debut : nil, ex: Array(ex))
    }

    /// Une invitation, ou `nil` (`nettoyerDuo`).
    static func nettoyerDuo(_ r: JSONValeur) -> DuoGymbro? {
        guard let id = r["id"]?.texte, let pseudo = r["pseudo"]?.texte, !pseudo.isEmpty, let statut = r["statut"]?.texte.flatMap(StatutDuo.init(rawValue:)) else { return nil }
        return DuoGymbro(id: id, pseudo: pseudo, statut: statut, hote: r["hote"] == .bool(true), creeLe: Gymbro.millisecondes(iso: r["cree_le"]?.texte), programme: nettoyerProgramme(r["programme"]))
    }

    // MARK: Publier ma séance

    /// Ma séance en un résumé léger (`instantaneSeance`) : les exercices, les séries faites, le repos en cours ; jamais les notes.
    static func instantane(_ s: SeanceEnCours, repos: [String: Double], reposCible: (Int) -> Double, carnet: Carnet) -> JSONValeur {
        // Le repos en cours : le plus récent des minuteurs, avec sa durée prévue, pour que les autres sachent quand il est reparti.
        var plusRecent = 0.0, reposEi = -1
        for k in repos.keys.sorted() {
            let t = repos[k] ?? 0
            if t > plusRecent { plusRecent = t; reposEi = Int(k.split(separator: "_", omittingEmptySubsequences: false).first.flatMap { Int($0) } ?? -1) }
        }
        var o: [String: JSONValeur] = ["v": 1, "nom": .texte(String(s.nom.prefix(60))), "debut": s.champs["debut"] ?? .nul]
        if plusRecent != 0 && s.exercices.indices.contains(reposEi) {
            o["repos"] = .nombre(plusRecent)
            o["rc"] = .nombre(reposCible(reposEi))
        }
        o["ex"] = .liste(s.exercices.prefix(30).map { e in
            let id = (e.exerciceId?.texte).map { String($0.prefix(80)) } ?? (MathJS.vrai(e.exerciceId) ? String((e.exerciceId?.chaineJS ?? "").prefix(80)) : "")
            let nom = carnet.trouver(e.exerciceId)?.nom ?? (MathJS.vrai(e.champs["nom"]) ? e.champs["nom"]!.chaineJS : "Exercice")
            let series: [JSONValeur] = e.series.prefix(20).map { x in
                MathJS.vrai(x["fait"]) ? .liste([.nombre(MathJS.nombre(x["poids"], ou: 0)), .nombre(MathJS.nombre(x["reps"], ou: 0)), .nombre(MathJS.vrai(x["record"]) ? 1 : 0)]) : .nul
            }
            return ["id": .texte(id), "nom": .texte(String(nom.prefix(80))), "n": .nombre(Double(min(e.series.count, 20))), "s": .liste(series)]
        })
        return .objet(o)
    }

    /// Les exercices de ma séance, sans mes charges, pour l'invité (`programmeDuo`).
    static func programmeDuo(_ s: SeanceEnCours, carnet: Carnet) -> JSONValeur {
        let ex: [JSONValeur] = s.exercices.prefix(30).map { e in
            let id = (e.exerciceId?.texte).map { String($0.prefix(80)) } ?? ""
            let nom = carnet.trouver(e.exerciceId)?.nom ?? (MathJS.vrai(e.champs["nom"]) ? e.champs["nom"]!.chaineJS : "Exercice")
            var o: [String: JSONValeur] = ["id": .texte(id), "nom": .texte(String(nom.prefix(80))), "n": .nombre(Double(max(1, min(e.series.count, 20))))]
            if e.lie { o["ss"] = 1 }
            return .objet(o)
        }
        return ["nom": .texte(String(s.nom.prefix(60))), "debut": s.champs["debut"] ?? .nul, "ex": .liste(ex)]
    }

    // MARK: Ce qu'on en montre

    public struct Resume: Equatable, Sendable {
        public let series: Int
        public let volume: Int
        public let records: Int
        /// L'exercice en cours (le premier dont toutes les séries ne sont pas faites), ou -1.
        public let courant: Int
        public let minutes: Int?
    }

    /// `resumeDirect` : séries faites, volume, records, exercice en cours, minutes depuis le début.
    public static func resume(_ d: DirectAmi, maintenant: Double) -> Resume {
        var series = 0, volume = 0.0, records = 0
        for e in d.ex { for x in e.s.compactMap({ $0 }) { series += 1; volume += x.poids * Double(x.reps); if x.record { records += 1 } } }
        let courant = d.ex.firstIndex { $0.faites < $0.n } ?? -1
        return Resume(series: series, volume: Int(MathJS.arrondi(volume)), records: records, courant: courant,
                      minutes: d.debut.flatMap { $0 != 0 ? Int(MathJS.max(0, MathJS.arrondi((maintenant - $0) / 60000))) : nil })
    }

    /// Encore au repos ? Jusqu'à 30 s après la durée prévue ; au-delà, il est reparti (`reposDirect`). Rend les secondes écoulées.
    public static func reposEcoule(_ d: DirectAmi, maintenant: Double) -> Int? {
        guard let r = d.repos, r != 0, !d.fini else { return nil }
        let sec = Int(((maintenant - r) / 1000).rounded(.down))
        return sec >= 0 && Double(sec) <= (d.reposCible.flatMap { $0 != 0 ? $0 : nil } ?? 180) + 30 ? sec : nil
    }

    /// « 4:05 » (`dureeMinSec`).
    public static func dureeMinSec(_ sec: Int) -> String { "\(sec / 60):" + Texte.gauche("\(sec % 60)", 2, "0") }

    /// « à l'instant », « il y a 12 min », « il y a 2 h » (`ilYA`).
    public static func ilYA(_ ms: Double, maintenant: Double) -> String {
        let min = Int(MathJS.max(0, MathJS.arrondi((maintenant - ms) / 60000)))
        return min < 1 ? "à l'instant" : min < 60 ? "il y a \(min) min" : "il y a \(min / 60) h"
    }

    /// Une série faite en clair : « 80 kg × 8 », ou « 12 reps », « 45 s » quand l'exercice se mesure autrement (`chipDirectHTML`).
    public static func texteSerie(_ x: SerieDirecte, exo: Exercice?) -> String {
        (Mesure(exo).aPart ? Series.texte(exo, poids: .nombre(x.poids), reps: .nombre(Double(x.reps))) : Gymbro.poidsFr(x.poids) + " kg × \(x.reps)") + (x.record ? " 🏆" : "")
    }
}
