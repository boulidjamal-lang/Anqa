import Foundation

/// Les zones de volume hebdomadaire (MV / MEV / MAV / MRV) : chaque série de travail faite dans la semaine compte 1
/// pour le groupe principal de l'exercice et 0,5 pour chacun de ses groupes secondaires ; le total situe le muscle
/// dans l'une des quatre zones — repères de Renaissance Periodization, identiques pour tous les niveaux. Les seuils de
/// chaque muscle peuvent être remplacés par les réglages de la personne (`profil.zonesPerso`).
public enum ZonesVolume {
    public struct Seuils: Equatable, Sendable {
        public let mv: Double
        public let mev: Double
        public let mav: Double
        public let mrv: Double
    }

    /// Les seuils par défaut des muscles suivis.
    static let defauts: [String: Seuils] = [
        "pectoraux": Seuils(mv: 4, mev: 8, mav: 12, mrv: 22),
        "dos": Seuils(mv: 6, mev: 10, mav: 14, mrv: 25),
        "epaules": Seuils(mv: 6, mev: 8, mav: 16, mrv: 26),
        "biceps": Seuils(mv: 4, mev: 8, mav: 14, mrv: 26),
        "triceps": Seuils(mv: 4, mev: 6, mav: 10, mrv: 18),
        "quadriceps": Seuils(mv: 6, mev: 8, mav: 12, mrv: 20),
        "ischios": Seuils(mv: 3, mev: 6, mav: 10, mrv: 20),
        "fessiers": Seuils(mv: 2, mev: 4, mav: 8, mrv: 16),
        "adducteurs": Seuils(mv: 2, mev: 4, mav: 8, mrv: 16),
        "mollets": Seuils(mv: 6, mev: 8, mav: 12, mrv: 20),
        "abdos": Seuils(mv: 2, mev: 6, mav: 16, mrv: 25),
        "lombaires": Seuils(mv: 2, mev: 4, mav: 8, mrv: 12),
        "avant_bras": Seuils(mv: 2, mev: 4, mav: 10, mrv: 20),
        "trapezes": Seuils(mv: 2, mev: 4, mav: 12, mrv: 26)
    ]

    /// Les zones, de la plus basse à la plus haute.
    public static let ordre = ["mv", "mev", "mav", "mrv"]

    /// Ce qu'on dit d'une zone : son nom, son sigle d'origine, ce qu'elle veut dire.
    public struct Info: Equatable, Sendable {
        public let sigle: String
        public let nom: String
        public let court: String
        public let desc: String
    }

    public static let infos: [String: Info] = [
        "sous": Info(sigle: "", nom: "Trop peu", court: "Trop peu", desc: "Pas assez pour garder ton muscle : il risque de fondre doucement."),
        "mv": Info(sigle: "MV", nom: "Entretien", court: "Entretien", desc: "Tu gardes ton muscle sans vraiment en gagner. Utile pour une semaine légère, ou pour un muscle qui n'est pas ta priorité."),
        "mev": Info(sigle: "MEV", nom: "Progression", court: "Progression", desc: "Assez pour que le muscle commence à se développer."),
        "mav": Info(sigle: "MAV", nom: "Zone idéale", court: "Zone idéale", desc: "Le meilleur rapport effort / résultat : c'est là que tu progresses le plus."),
        "mrv": Info(sigle: "MRV", nom: "Trop", court: "Trop", desc: "Plus que ce que ton corps arrive à récupérer : fatigue, et risque de stagner ou même de régresser.")
    ]

    /// Les seuils en vigueur d'un muscle : ceux par défaut, remplacés clé par clé par les réglages de la personne.
    public static func seuils(_ groupe: String, profil: [String: JSONValeur] = [:]) -> Seuils? {
        guard let d = defauts[groupe] else { return nil }
        guard let perso = profil["zonesPerso"]?[groupe], MathJS.vrai(perso), perso.objet != nil else { return d }
        func valeur(_ cle: String, _ defaut: Double) -> Double { perso[cle] != nil ? MathJS.nombre(perso[cle]) : defaut }
        return Seuils(mv: valeur("mv", d.mv), mev: valeur("mev", d.mev), mav: valeur("mav", d.mav), mrv: valeur("mrv", d.mrv))
    }

    /// La zone où se trouve un muscle (`cleZoneVolume`) : « sous », « mv », « mev », « mav » ou « mrv ».
    public static func cle(_ groupe: String, _ series: Double, profil: [String: JSONValeur] = [:]) -> String? {
        guard let z = seuils(groupe, profil: profil) else { return nil }
        if series >= z.mrv { return "mrv" }
        if series >= z.mav { return "mav" }
        if series >= z.mev { return "mev" }
        if series >= z.mv { return "mv" }
        return "sous"
    }

    /// Les séries comptées par demi-série (`arrondiSeries`, `formatSeries`).
    static func arrondiSeries(_ n: Double) -> Double { MathJS.arrondi(n * 2) / 2 }
    public static func formatSeries(_ n: Double) -> String { JSONValeur.chaineJS(arrondiSeries(n)).replacingOccurrences(of: ".", with: ",") }
    static func pluriel(_ n: Double) -> String { n >= 2 ? "s" : "" }

    /// Ce qu'il reste à faire pour atteindre la zone suivante (`phraseProchaineZone`).
    static func phrase(_ z: Seuils, _ series: Double) -> String {
        func s(_ n: Double) -> String { n > 1 ? "s" : "" }
        if series < z.mev {
            let manque = (z.mev - series).rounded(.up)
            return "Encore \(JSONValeur.chaineJS(manque)) série\(s(manque)) pour commencer à progresser"
        }
        if series < z.mav {
            let manque = (z.mav - series).rounded(.up)
            return "Ça progresse : encore \(JSONValeur.chaineJS(manque)) série\(s(manque)) pour la zone idéale"
        }
        if series < z.mrv {
            let reste = (z.mrv - series).rounded(.up)
            return "Parfait : encore \(JSONValeur.chaineJS(reste)) série\(s(reste)) de marge avant « trop »"
        }
        return "Trop de séries : ton corps ne récupère plus bien, lève le pied cette semaine"
    }
}

extension Carnet {
    /// Les séries comptées par groupe, et par faisceau (`ajouterSeriesParGroupe`).
    public struct SeriesCumulees: Equatable, Sendable {
        public var groupes: [String: Double] = [:]
        public var faisceaux: [String: Double] = [:]
        /// Les groupes dans l'ordre où ils sont apparus (JavaScript énumère les clés d'un objet dans cet ordre).
        public var ordre: [String] = []
    }

    /// Les séries de travail d'une liste d'exercices (séance, entrée d'historique) : 1 par série pour le groupe
    /// principal, 0,5 par groupe secondaire. `repere` : les repères de 1RM déjà calculés, par exercice et par jour.
    func ajouterSeriesParGroupe(_ acc: inout SeriesCumulees, _ exercices: [JSONValeur], jour: String, repere: inout [String: Double], profil: [String: JSONValeur]) {
        for e in exercices {
            guard let exo = trouver(e["exerciceId"]) else { continue }
            if Regles.natives && exo.souplesse { continue }
            let cle = MathJS.cle(e["exerciceId"]) + "|" + jour
            let ref: Double
            if let deja = repere[cle] { ref = deja } else { ref = reference1RM(e["exerciceId"], jour: jour, courants: exercices); repere[cle] = ref }
            let n = Double(Carnet.series(e).filter { Carnet.estSerieDeTravail($0, repere: ref) }.count)
            if n == 0 { continue }
            func compter(_ groupe: String, _ poids: Double) {
                if acc.groupes[groupe] == nil { acc.ordre.append(groupe) }
                acc.groupes[groupe, default: 0] += poids
                if Faisceaux.table[groupe] != nil, let r = Faisceaux.repartition(exo, groupe) {
                    for (f, part) in r { acc.faisceaux[f, default: 0] += poids * part }
                }
            }
            if ZonesVolume.seuils(exo.groupe, profil: profil) != nil { compter(exo.groupe, n) }
            for g in exo.secondaires where g != exo.groupe && ZonesVolume.seuils(g, profil: profil) != nil { compter(g, n * 0.5) }
        }
    }

    /// Les séries de travail d'une semaine, du lundi au dimanche (`seriesSemaine`).
    public func seriesSemaine(lundi: String) -> SeriesCumulees {
        let dimanche = Jours.decaler(lundi, 6)
        var acc = SeriesCumulees(), repere: [String: Double] = [:]
        for h in historique {
            guard let d = h["date"]?.texte, !MathJS.avant(d, lundi), !MathJS.avant(dimanche, d) else { continue }
            ajouterSeriesParGroupe(&acc, Carnet.exercices(h), jour: d, repere: &repere, profil: profil)
        }
        return acc
    }
}

/// Progrès › Muscu › séries par muscle et semaine en cours muscle par muscle : ce que dit l'appli web de la charge
/// d'entraînement de chaque muscle (`renderGrilleMuscu`, `renderZonesMuscu`).
public struct ProgresZones: Equatable, Sendable {
    /// Une case de la grille : les séries d'un muscle une semaine donnée.
    public struct Case: Equatable, Sendable {
        /// « 12 », « 7,5 » ; vide si rien n'a été fait.
        public let texte: String
        /// « sous », « mv », « mev », « mav », « mrv », ou « vide ».
        public let zone: String
        public let aria: String
    }

    public struct LigneGrille: Equatable, Sendable, Identifiable {
        public var id: String { groupe }
        public let groupe: String
        public let nom: String
        public let cases: [Case]
    }

    /// Un tronçon de la barre d'un muscle.
    public struct Troncon: Equatable, Sendable {
        public let zone: String
        /// Sa largeur relative (`flex`) et la part remplie (de 0 à 1).
        public let poids: Double
        public let remplissage: Double
    }

    /// Un faisceau d'un muscle : ses séries et sa part.
    public struct LigneFaisceau: Equatable, Sendable, Identifiable {
        public var id: String { cle }
        public let cle: String
        public let nom: String
        /// « 3 séries · 25 % ».
        public let texte: String
        /// Sa part du muscle, de 0 à 100.
        public let part: Double
    }

    public struct DetailFaisceaux: Equatable, Sendable {
        /// « Détail par faisceau · 1 point à surveiller ».
        public let titre: String
        public let lignes: [LigneFaisceau]
        public let alertes: [String]
        /// Sans alerte : « Répartition équilibrée cette semaine. » ou pourquoi on ne juge pas encore.
        public let avis: String?
        public let note: String
    }

    /// Un muscle de la semaine en cours : sa zone, ses séries, ce qu'il reste à faire.
    public struct LigneSemaine: Equatable, Sendable, Identifiable {
        public var id: String { groupe }
        public let groupe: String
        public let nom: String
        public let zone: String
        /// « Zone idéale · 12 séries ».
        public let resume: String
        public let phrase: String
        public let series: Double
        public let troncons: [Troncon]
        /// La place du curseur sur la barre, de 0 à 1, et le tronçon où il tombe.
        public let curseur: Double
        public let tronconCurseur: Int
        public let faisceaux: DetailFaisceaux?
    }

    /// « Zone de chaque muscle sur les 8 dernières semaines ».
    public let colonnes: [String]
    public let principales: [LigneGrille]
    public let autres: [LigneGrille]
    public let grilleVide: String?
    /// « Cette semaine · 7 déc – 13 déc ».
    public let titreSemaine: String
    public let actifs: [LigneSemaine]
    public let inactifs: [LigneSemaine]
    public let semaineVide: String?

    public static let titreGrille = "Séries par muscle"
    public static var legendeGrille: String {
        Regles.natives ? "Une colonne par tranche de 7 jours (date du premier) ; soulignés, les 7 derniers. Touche une case pour son détail."
            : "Une colonne par semaine (date du lundi) ; soulignée, la semaine en cours. Touche une case pour son détail."
    }
    public static var titreSemaineDepliee: String { Regles.natives ? "Tes 7 derniers jours, muscle par muscle" : "Cette semaine, muscle par muscle" }
    public static let noteSemaine = "Seules les séries de travail comptent (proches de l'échec) : 1 pour le muscle principal de l'exercice, 0,5 pour ses muscles secondaires. Les séries marquées « Échauffement » et celles trop légères par rapport à ton 1RM récent (plus de 5 répétitions en réserve estimées) sont ignorées."
    public static let titreZones = "Les 4 zones d'entraînement"
    public static let noteZones = "Trop peu, efficace ou trop : les zones disent si tes séries de la semaine servent encore."
    public static var semaineAucune: String { Regles.natives ? "Aucune série faite ces 7 derniers jours." : "Aucune série faite cette semaine pour l'instant." }
    public static let grilleAucune = "Aucune série sur les 8 dernières semaines."
    /// Les grands muscles, seuls montrés d'abord dans la grille.
    static let grands = ["pectoraux", "dos", "epaules", "quadriceps", "ischios", "fessiers", "biceps", "triceps"]
    /// La légende de la grille : les quatre zones, puis « trop peu ».
    public static let legende = ZonesVolume.ordre + ["sous"]

    public static func titreInactifs(_ n: Int) -> String { Regles.natives ? "Muscles pas travaillés ces 7 derniers jours (\(n))" : "Muscles pas encore travaillés cette semaine (\(n))" }
    public static func boutonAutres(_ n: Int) -> String { n > 1 ? "Voir les \(n) autres muscles" : "Voir l'autre muscle" }
    public static let boutonGrands = "Seulement les grands muscles"

    static let rappels: [String: String] = [
        "pectoraux": "incliné → haut, décliné et dips → bas, à plat → surtout le milieu",
        "epaules": "développés et élévations frontales → antérieur, élévations latérales → latéral, oiseau et face pull → postérieur",
        "dos": "tractions et tirages verticaux → largeur, rowings → épaisseur",
        "quadriceps": "squats, presse et fentes → surtout les vastes, leg extension et sissy squat → droit fémoral",
        "ischios": "leg curl et nordic → surtout le semi-tendineux, soulevé de terre roumain et good morning → surtout le biceps fémoral",
        "fessiers": "hip thrust, squats et soulevés de terre → grand fessier, abductions et exercices sur une jambe → moyen fessier",
        "mollets": "mollets debout → gastrocnémiens, mollets assis → soléaire, relevés de pointe de pied → tibial antérieur",
        "biceps": "curl incliné (coude derrière le corps) → longue portion, curl au pupitre ou concentré → courte portion, curl marteau → brachial",
        "triceps": "extensions au-dessus de la tête → longue portion, pushdowns, dips et développés prise serrée → vastes latéral et médial"
    ]

    /// Sous ce nombre de séries sur un muscle, pas d'avis sur ses faisceaux.
    static let seriesMinFaisceaux = 4.0

    /// Les points à surveiller sur les faisceaux d'un muscle (`avisFaisceaux`).
    static func avis(_ groupe: String, _ f: [String: Double], _ total: Double) -> [String] {
        func v(_ cle: String) -> Double { f[cle] ?? 0 }
        var a: [String] = []
        if total < seriesMinFaisceaux { return a }
        switch groupe {
        case "epaules":
            if v("delt_post") < v("delt_ant") * 0.5 { a.append("Le deltoïde postérieur reçoit moins de la moitié du travail de l'antérieur (les développés pectoraux sollicitent aussi l'antérieur). Ajoute de l'oiseau ou du face pull : l'épaule sera plus équilibrée et mieux protégée.") }
            if v("delt_lat") < total * 0.2 { a.append("Le deltoïde latéral est peu ciblé, alors que c'est lui qui élargit les épaules. Ajoute des élévations latérales.") }
        case "pectoraux":
            if v("pec_haut") < total * 0.25 { a.append("Le haut des pectoraux est peu ciblé. Ajoute un développé ou un écarté incliné.") }
        case "dos":
            if v("dos_largeur") < total * 0.35 { a.append("Il y a peu de tirages verticaux. Ajoute des tractions ou du tirage vertical pour la largeur du dos.") }
            if v("dos_epaisseur") < total * 0.35 { a.append("Il y a peu de rowings. Ajoute du rowing pour l'épaisseur du milieu du dos.") }
        case "quadriceps":
            if v("quad_droit") < total * 0.2 { a.append("Le droit fémoral travaille peu dans les squats et la presse. Ajoute du leg extension.") }
        case "ischios":
            if v("isch_biceps") < total * 0.4 { a.append("Tes ischios travaillent surtout en flexion du genou. Ajoute un mouvement de hanche (soulevé de terre roumain, good morning).") }
            if v("isch_semi") < total * 0.4 { a.append("Tes ischios travaillent surtout en extension de hanche. Ajoute du leg curl.") }
        case "fessiers":
            if v("fes_moyen") < total * 0.2 { a.append("Le moyen fessier est peu ciblé (stabilité du bassin et des genoux). Ajoute de l'abduction de hanche ou des exercices sur une jambe.") }
        case "mollets":
            let mollet = v("mol_gastro") + v("mol_soleaire")
            if mollet >= seriesMinFaisceaux && v("mol_soleaire") < mollet * 0.3 { a.append("Le soléaire est peu travaillé. Ajoute des mollets assis (genoux pliés).") }
            if mollet >= seriesMinFaisceaux && v("mol_gastro") < mollet * 0.3 { a.append("Les gastrocnémiens sont peu travaillés. Ajoute des mollets debout, jambes tendues.") }
        case "biceps":
            if v("bic_long") < total * 0.3 { a.append("La longue portion est peu ciblée. Ajoute un curl incliné (coude derrière le corps).") }
            if v("bic_court") < total * 0.3 { a.append("La courte portion est peu ciblée. Ajoute un curl au pupitre ou un curl concentré.") }
            if v("bic_brachial") < total * 0.18 { a.append("Le brachial est peu ciblé. Ajoute du curl marteau.") }
        case "triceps":
            if v("tri_long") < total * 0.3 { a.append("La longue portion, la plus grosse du triceps, travaille surtout bras au-dessus de la tête. Ajoute une extension au-dessus de la tête.") }
        default: break
        }
        return a
    }

    /// Le détail par faisceau d'un muscle (`detailFaisceauxHTML`) ; rien sans séance sur ses faisceaux.
    static func detail(_ groupe: String, _ f: [String: Double]) -> DetailFaisceaux? {
        guard let liste = Faisceaux.table[groupe] else { return nil }
        let total = liste.reduce(0.0) { $0 + (f[$1.cle] ?? 0) }
        if !(total > 0) { return nil }
        let alertes = avis(groupe, f, total)
        let lignes = liste.map { x -> LigneFaisceau in
            let n = f[x.cle] ?? 0, part = n / total * 100
            return LigneFaisceau(cle: x.cle, nom: x.nom, texte: "\(ZonesVolume.formatSeries(n)) série\(ZonesVolume.arrondiSeries(n) >= 2 ? "s" : "") · \(JSONValeur.chaineJS(MathJS.arrondi(part))) %", part: part)
        }
        return DetailFaisceaux(titre: "Détail par faisceau" + (alertes.isEmpty ? "" : " · \(alertes.count) point\(alertes.count > 1 ? "s" : "") à surveiller"), lignes: lignes, alertes: alertes,
                         avis: alertes.isEmpty ? (total >= seriesMinFaisceaux ? "Répartition équilibrée cette semaine." : "Encore trop peu de séries pour juger l'équilibre entre les faisceaux.") : nil,
                         note: "Estimation d'après le type de mouvement : \(rappels[groupe] ?? "").")
    }

    /// « 7 déc » : un jour sans son point (`fmt`).
    static func jourCourt(_ jour: String) -> String { DatesFr.jourCourt(jour).replacingOccurrences(of: ".", with: "") }

    static func ligne(_ groupe: String, _ series: Double, _ z: ZonesVolume.Seuils, profil: [String: JSONValeur], faisceaux: [String: Double]?) -> LigneSemaine {
        let cle = ZonesVolume.cle(groupe, series, profil: profil) ?? "sous"
        let fin = z.mrv + 4, v = Swift.max(0, Swift.min(fin, series.isNaN ? 0 : series))
        let bornes: [(Double, Double, String)] = [(0, z.mv, "sous"), (z.mv, z.mev, "mv"), (z.mev, z.mav, "mev"), (z.mav, z.mrv, "mav"), (z.mrv, fin, "mrv")]
        let troncons = bornes.map { Troncon(zone: $0.2, poids: $0.1 - $0.0, remplissage: Swift.max(0, Swift.min(1, (v - $0.0) / ($0.1 - $0.0)))) }
        let rang = bornes.firstIndex { v >= $0.0 && v < $0.1 } ?? 0
        return LigneSemaine(groupe: groupe, nom: Bibliotheque.nomGroupe(groupe), zone: cle,
                            resume: "\(ZonesVolume.infos[cle]?.court ?? "") · \(ZonesVolume.formatSeries(series)) série\(ZonesVolume.pluriel(series))",
                            phrase: ZonesVolume.phrase(z, series), series: series, troncons: troncons, curseur: v / fin, tronconCurseur: v >= fin ? 4 : rang,
                            faisceaux: faisceaux.flatMap { detail(groupe, $0) })
    }
}

extension Carnet {
    /// Séries par muscle sur les 8 dernières semaines, et la semaine en cours muscle par muscle.
    public func progresZones(aujourdHui: String) -> ProgresZones {
        // Dans l'app, huit tranches de 7 jours, la dernière jusqu'à aujourd'hui : aucune n'est à moitié faite.
        let natif = Regles.natives
        let lundi = natif ? Jours.decaler(aujourdHui, -6) : Calculs.lundiDe(aujourdHui)
        let semaines = (0..<8).map { Jours.decaler(lundi, -7 * $0) }
        let parSemaine = semaines.map { natif ? series(du: $0, au: Jours.decaler($0, 6)).groupes : seriesSemaine(lundi: $0).groupes }
        let groupes = Bibliotheque.groupes.map(\.cle).filter { ZonesVolume.defauts[$0] != nil }
        let lignes = groupes.filter { g in parSemaine.contains { ($0[g] ?? 0) > 0 } }
        let chrono = Array(semaines.reversed()), parChrono = Array(parSemaine.reversed())
        func ligneGrille(_ g: String) -> ProgresZones.LigneGrille {
            let nom = Bibliotheque.nomGroupe(g)
            let cases: [ProgresZones.Case] = parChrono.enumerated().map { i, s in
                let n = s[g] ?? 0
                let nomSemaine = i == chrono.count - 1 ? (natif ? "7 derniers jours" : "cette semaine")
                    : natif ? "du \(ProgresZones.jourCourt(chrono[i])) au \(ProgresZones.jourCourt(Jours.decaler(chrono[i], 6)))" : "semaine du " + ProgresZones.jourCourt(chrono[i])
                if n == 0 { return ProgresZones.Case(texte: "", zone: "vide", aria: "\(nom) · \(nomSemaine) : aucune série") }
                let z = ZonesVolume.cle(g, n, profil: profil) ?? "sous", info = ZonesVolume.infos[z]
                let seuils = ZonesVolume.seuils(g, profil: profil)
                let conseil = z == "sous" || z == "mv" ? " (vise \(JSONValeur.chaineJS(seuils?.mev ?? 0)))" : z == "mrv" ? " (allège un peu)" : ""
                return ProgresZones.Case(texte: ZonesVolume.formatSeries(n), zone: z,
                                         aria: "\(nom) · \(nomSemaine) : \(ZonesVolume.formatSeries(n)) série\(n >= 2 ? "s" : "") · \((info?.nom ?? "").lowercased())\(conseil)")
            }
            return ProgresZones.LigneGrille(groupe: g, nom: nom, cases: cases)
        }
        let grille = lignes.map(ligneGrille)
        let principales = grille.filter { ProgresZones.grands.contains($0.groupe) }, autres = grille.filter { !ProgresZones.grands.contains($0.groupe) }

        // La semaine en cours : les muscles travaillés (le plus de séries d'abord), puis les autres.
        let semaine = natif ? series7Jours(aujourdHui) : seriesSemaine(lundi: lundi)
        let travailles = groupes.enumerated().filter { (semaine.groupes[$0.element] ?? 0) > 0 }.sorted { a, z in
            let sa = semaine.groupes[a.element] ?? 0, sz = semaine.groupes[z.element] ?? 0
            return sa != sz ? sa > sz : a.offset < z.offset
        }.map(\.element)
        let reposes = groupes.filter { !((semaine.groupes[$0] ?? 0) > 0) }
        func ligne(_ g: String, avecFaisceaux: Bool) -> ProgresZones.LigneSemaine? {
            guard let z = ZonesVolume.seuils(g, profil: profil) else { return nil }
            return ProgresZones.ligne(g, semaine.groupes[g] ?? 0, z, profil: profil, faisceaux: avecFaisceaux ? semaine.faisceaux : nil)
        }
        return ProgresZones(colonnes: chrono.map { String(ProgresZones.jourCourt($0).split(separator: " ")[0]) }, principales: principales, autres: autres,
                            grilleVide: lignes.isEmpty ? ProgresZones.grilleAucune : nil,
                            titreSemaine: (natif ? "7 derniers jours" : "Cette semaine") + " · \(ProgresZones.jourCourt(lundi)) – \(ProgresZones.jourCourt(Jours.decaler(lundi, 6)))",
                            actifs: travailles.compactMap { ligne($0, avecFaisceaux: true) }, inactifs: reposes.compactMap { ligne($0, avecFaisceaux: false) },
                            semaineVide: travailles.isEmpty ? ProgresZones.semaineAucune : nil)
    }
}
