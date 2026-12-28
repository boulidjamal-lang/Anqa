import Foundation

/// Progrès : ce que disent les 365 derniers jours, jour par jour (`buildMasterArrays`) — de quoi lire une période
/// (7 jours, 30 jours, 3 mois…) sans rien recalculer. Une valeur par jour, du plus ancien à aujourd'hui ; rien là où
/// la journée n'a jamais été ouverte (ce n'est pas une journée où l'on n'a rien mangé).
public struct SeriesProgres: Equatable, Sendable {
    public static let profondeur = 365

    public let aujourdHui: String
    /// « 24/07 ».
    public let etiquettes: [String]
    /// Les calories mangées, l'objectif du jour et ses macros.
    public let consomme: [Double?]
    public let cible: [Double?]
    public let cibleP: [Double?]
    public let cibleC: [Double?]
    public let cibleF: [Double?]
    public let proteines: [Double?]
    public let glucides: [Double?]
    public let lipides: [Double?]
    public let pas: [Double?]
    public let eauBue: [Double?]
    /// L'eau à boire ce jour-là : calculable même sans repas noté.
    public let eauObjectif: [Double]
    public let poids: [Double?]
    /// Une journée « renseignée » : quelque chose y a été mangé.
    public let rempli: [Bool]
    /// Le jour est dans sa cible de calories, aux règles de l'app (`Cibles.dansLaCible`).
    let dansCible: [Bool]
    /// De combien on peut le passer aujourd'hui sans en sortir, en % (5, ou 15 en prise de masse).
    let margeCible: Int
    public let sportMin: [Double]
    /// Les minutes de chaque sport connu.
    public let sports: [String: [Double]]
    /// La composition du corps : le gras et l'eau en %, tels qu'ils sont notés ; le muscle et l'os, notés en kg,
    /// rapportés au poids du même jour.
    public let grasse: [JSONValeur?]
    public let muscle: [Double?]
    public let os: [Double?]
    public let eau: [JSONValeur?]
    /// Le dernier poids connu aujourd'hui, et les mesures du profil (pour les mensurations).
    public let dernierPoids: Double
    let mesures: [String: JSONValeur]
    let poidsVise: Double?
    /// Le poids tel que `LecturePoids` le lit : les pesées qui comptent (sans celles de quelqu'un d'autre, ni une faute de
    /// frappe), et la ligne qui les suit, jusqu'à la dernière.
    private(set) var peseesSures: [Double?] = []
    private(set) var ligne: [Double?] = []
    /// Dans l'app, aucun poids n'est connu : les 70 kg d'office ne sont le poids de personne.
    private(set) var sansPoids = false

    public var taille: Int { etiquettes.count }

    /// La tendance du poids, jour par jour.
    var tendance: [Double?] { Regles.natives ? ligne : moyenneGlissante(poids, 7) }

    fileprivate mutating func suivre(_ l: LecturePoids, sansPoids: Bool) {
        let decalage = Jours.ecart(de: l.premier, a: jour(0))
        peseesSures = (0..<taille).map { i in decalage.flatMap { l.pesee($0 + i) } }
        ligne = (0..<taille).map { i in decalage.flatMap { l.ligne.indices.contains($0 + i) ? l.ligne[$0 + i] : nil } }
        self.sansPoids = sansPoids
    }

    /// Le jour d'un rang (`dateIsoPourIndexStats`).
    public func jour(_ i: Int) -> String { Jours.decaler(aujourdHui, -(taille - 1 - i)) }
}

extension Calculs {
    /// Les séries de Progrès (`buildMasterArrays`).
    public func seriesProgres() -> SeriesProgres {
        let n = SeriesProgres.profondeur
        var etiquettes: [String] = [], consomme: [Double?] = [], cible: [Double?] = [], cibleP: [Double?] = [], cibleC: [Double?] = [], cibleF: [Double?] = []
        var proteines: [Double?] = [], glucides: [Double?] = [], lipides: [Double?] = [], pas: [Double?] = [], eauBue: [Double?] = [], eauObjectif: [Double] = []
        var poids: [Double?] = [], rempli: [Bool] = [], dansCible: [Bool] = [], sportMin: [Double] = []
        var grasse: [JSONValeur?] = [], muscle: [Double?] = [], os: [Double?] = [], eau: [JSONValeur?] = []
        var sports: [String: [Double]] = [:]
        for cle in Cardio.noms.keys { sports[cle] = [] }
        let mesures = profil["mesures"]?.objet ?? [:]
        for i in stride(from: n - 1, through: 0, by: -1) {
            let ds = Jours.decaler(aujourdHui, -i), lettres = Array(ds.utf8)
            etiquettes.append(lettres.count >= 10 ? String(decoding: lettres[8..<10] + [0x2F] + lettres[5..<7], as: UTF8.self) : ds)
            eauObjectif.append(quotaEau(ds))
            var parSport: [String: Double] = [:], minutesJour = 0.0
            if let d = journees[ds], d.estVraiJS {
                let ouverte = JSONValeur.objet(Coffre.journeeOuverte(d))
                let totaux = Calculs.totaux(ouverte), t = cibles(jour: ds)
                consomme.append(totaux.kcal)
                cible.append(t.cible)
                cibleP.append(t.proteines)
                cibleC.append(t.glucides)
                cibleF.append(t.lipides)
                proteines.append(totaux.proteines)
                glucides.append(totaux.glucides)
                lipides.append(totaux.lipides)
                pas.append(MathJS.nombre(d["steps"], ou: 0))
                eauBue.append(MathJS.nombre(d["eauMl"], ou: 0))
                rempli.append(totaux.kcal > 0)
                dansCible.append(t.dansLaCible(mange: totaux.kcal))
                let w = MathJS.nombre(d["weight"])
                let pesee: Double? = w.isFinite && w > 0 ? w : nil
                poids.append(pesee)

                // Le muscle et l'os ne sont donnés qu'en kg : rapportés au poids DU MÊME JOUR, tout se lit en %.
                let mesure = mesures[ds].flatMap { $0.estVraiJS ? $0 : nil }
                let reference: JSONValeur? = MathJS.vrai(mesure?["poids"]) ? mesure?["poids"] : pesee.map { .nombre($0) }
                func notee(_ cle: String) -> JSONValeur? { mesure?[cle].flatMap { $0.estNul ? nil : $0 } }
                func enPourcent(_ cle: String) -> Double? {
                    guard let v = notee(cle), let reference, reference.estVraiJS else { return nil }
                    return MathJS.nombre(v) / MathJS.nombre(reference) * 100
                }
                grasse.append(notee("grassePct"))
                muscle.append(enPourcent("muscleKg"))
                os.append(enPourcent("osKg"))
                eau.append(notee("eauPct"))

                for sport in ouverte["workouts"]?.liste ?? [] where MathJS.vrai(sport["type"]) {
                    let minutes = MathJS.nombre(sport["time"], ou: 0)
                    parSport[MathJS.cle(sport["type"]), default: 0] += minutes
                    minutesJour += minutes
                }
            } else {
                consomme.append(nil); cible.append(nil); cibleP.append(nil); cibleC.append(nil); cibleF.append(nil)
                proteines.append(nil); glucides.append(nil); lipides.append(nil); pas.append(nil); eauBue.append(nil)
                rempli.append(false)
                dansCible.append(false)
                poids.append(nil); grasse.append(nil); muscle.append(nil); os.append(nil); eau.append(nil)
            }
            sportMin.append(minutesJour)
            for cle in Cardio.noms.keys {
                let minutes = parSport[cle] ?? 0
                sports[cle]?.append(minutes != 0 && !minutes.isNaN ? minutes : 0)
            }
        }
        let vise = MathJS.nombre(profil["poidsVise"])
        var series = SeriesProgres(aujourdHui: aujourdHui, etiquettes: etiquettes, consomme: consomme, cible: cible, cibleP: cibleP, cibleC: cibleC, cibleF: cibleF, proteines: proteines,
                             glucides: glucides, lipides: lipides, pas: pas, eauBue: eauBue, eauObjectif: eauObjectif, poids: poids, rempli: rempli, dansCible: dansCible, margeCible: cibles(jour: aujourdHui).margePourCent, sportMin: sportMin, sports: sports,
                             grasse: grasse, muscle: muscle, os: os, eau: eau, dernierPoids: dernierPoidsConnu(aujourdHui), mesures: mesures, poidsVise: vise > 0 ? vise : nil)
        series.suivre(lecturePoids(), sansPoids: Regles.natives && dernierPoids(aujourdHui) == nil)
        return series
    }
}

// MARK: La période

/// La période que Progrès regarde, la même pour tous ses onglets (`PERIODES_STATS`).
public enum PeriodeProgres: Equatable, Hashable, Sendable {
    case jours7, jours30, mois3, mois6, an, tout
    /// Une plage choisie à la main : le rang du premier et du dernier jour, parmi les 365.
    case perso(debut: Int, fin: Int)

    /// Les périodes proposées, dans l'ordre ; « Perso » en dernier.
    public static let proposees: [PeriodeProgres] = [.jours7, .jours30, .mois3, .mois6, .an, .tout]

    /// La clé gardée d'une ouverture à l'autre.
    public var cle: String {
        switch self {
        case .jours7: return "7"
        case .jours30: return "30"
        case .mois3: return "90"
        case .mois6: return "180"
        case .an: return "365"
        case .tout: return "tout"
        case .perso: return "perso"
        }
    }

    /// La période d'une clé gardée ; 30 jours pour une clé inconnue. « Perso » revient sur les 30 derniers jours.
    public init(cle: String) {
        switch cle {
        case "7": self = .jours7
        case "90": self = .mois3
        case "180": self = .mois6
        case "365": self = .an
        case "tout": self = .tout
        case "perso": self = .perso(debut: SeriesProgres.profondeur - 30, fin: SeriesProgres.profondeur - 1)
        default: self = .jours30
        }
    }

    /// « 30 jours », « 3 mois », « Tout », « Perso » (`LIBELLES_PERIODE`).
    public var libelle: String {
        switch self {
        case .jours7: return "7 jours"
        case .jours30: return "30 jours"
        case .mois3: return "3 mois"
        case .mois6: return "6 mois"
        case .an: return "1 an"
        case .tout: return "Tout"
        case .perso: return "Perso"
        }
    }

    /// Le nombre de jours regardés ; rien pour « Tout » et « Perso ».
    var jours: Int? {
        switch self {
        case .jours7: return 7
        case .jours30: return 30
        case .mois3: return 91
        case .mois6: return 182
        case .an: return 365
        case .tout, .perso: return nil
        }
    }

    /// Les périodes réservées à Pro (`periodePro`).
    public var pro: Bool {
        switch self {
        case .jours7, .jours30, .mois3: return false
        default: return true
        }
    }
}

extension SeriesProgres {
    /// Les rangs du premier et du dernier jour de la période (`appliquerPeriodeStats`, `bornesPlage`). « Tout » part
    /// du premier jour où quelque chose est noté (repas, pesée, pas, sport).
    public func bornes(_ periode: PeriodeProgres) -> (s: Int, e: Int) {
        let n = taille
        switch periode {
        case .perso(let debut, let fin):
            let e = Swift.max(0, Swift.min(n - 1, fin))
            return (Swift.max(0, Swift.min(e, debut)), e)
        case .tout:
            let premier = (0..<n).first { i in rempli[i] || poids[i] != nil || (pas[i] ?? 0) > 0 || sportMin[i] > 0 }
            return (premier ?? 0, n - 1)
        default:
            return (Swift.max(0, n - (periode.jours ?? n)), n - 1)
        }
    }

    /// « 8 nov. → 8 déc. · comparé aux 30 jours d'avant » (`majPeriodeAffichee`).
    public func resume(_ periode: PeriodeProgres) -> String { "\(plage(periode)) · \(comparaison(periode))" }

    /// « comparé aux 30 jours d'avant », « tout l'historique » : la fin de `resume`, seule.
    public func comparaison(_ periode: PeriodeProgres) -> String {
        let (s, e) = bornes(periode), n = e - s + 1
        return periode == .tout ? "tout l’historique" : n == 1 ? "comparé à la veille" : "comparé aux \(n) jours d’avant"
    }

    /// « 8 nov. → 8 déc. ».
    public func plage(_ periode: PeriodeProgres) -> String {
        let (s, e) = bornes(periode)
        return "\(DatesFr.courtePg(jour(s), aujourdHui: aujourdHui)) → \(DatesFr.courtePg(jour(e), aujourdHui: aujourdHui))"
    }

    /// « 1 jour », « 30 jours » : la durée d'une plage choisie à la main.
    public func duree(_ periode: PeriodeProgres) -> String {
        let (s, e) = bornes(periode), n = e - s + 1
        return n == 1 ? "1 jour" : "\(n) jours"
    }

    /// La période d'avant, de même durée, si elle tient dans les 365 jours ; rien pour « Tout ».
    public func precedente(_ periode: PeriodeProgres) -> (s: Int, e: Int)? {
        let (s, e) = bornes(periode), n = e - s + 1
        return s - n >= 0 && periode != .tout ? (s - n, s - 1) : nil
    }
}

extension DatesFr {
    /// « 7 déc. », avec l'année quand ce n'est pas celle en cours (`dateCourtePg`).
    public static func courtePg(_ jour: String, aujourdHui: String, avecAnnee: Bool = false) -> String {
        avecAnnee || jour.prefix(4) != aujourdHui.prefix(4) ? (Jours.numero(jour) == nil ? "Invalid Date" : courte(jour)) : jourCourt(jour)
    }
}

// MARK: Le bilan d'une période

/// La moyenne glissante (`moyenneGlissante`) : le poids brut bouge de 1 à 2 kg d'un jour à l'autre, seule la
/// tendance dit quelque chose. Rien tant qu'il n'y a pas deux valeurs dans la fenêtre. L'app suit `Tendance`, sans retard.
func moyenneGlissante(_ valeurs: [Double?], _ fenetre: Int) -> [Double?] {
    if Regles.natives { return Tendance.lisser(valeurs) }
    return valeurs.indices.map { i in
        var somme = 0.0, n = 0
        for j in Swift.max(0, i - fenetre + 1)...i {
            if let v = valeurs[j] { somme += v; n += 1 }
        }
        return n >= 2 ? MathJS.arrondi((somme / Double(n)) * 100) / 100 : nil
    }
}

/// Le rythme en kg par semaine d'une tendance (`rythmeTendance`) : l'écart entre sa première et sa dernière valeur,
/// rapporté aux jours qui les séparent (six au moins : deux pesées proches ne s'extrapolent pas).
func rythmeTendance(_ tendance: [Double?]) -> Double? {
    guard let i0 = tendance.firstIndex(where: { $0 != nil }), let i1 = tendance.lastIndex(where: { $0 != nil }), let a = tendance[i0], let b = tendance[i1] else { return nil }
    return (b - a) / Double(Swift.max(i1 - i0, 6)) * 7
}

/// « +1,2 kg », « −0,4 kg », « — » (`fmtSigne`).
func texteSigne(_ v: Double?, _ unite: String = "", decimales: Int = 1) -> String {
    guard let v, v.isFinite else { return "—" }
    return (v > 0 ? "+" : v < 0 ? "−" : "") + MathJS.fixe(abs(v), decimales).replacingOccurrences(of: ".", with: ",") + unite
}

/// Tout ce que les courbes ne disent pas d'un coup d'œil (`bilanPeriode`).
public struct BilanPeriode: Equatable, Sendable {
    public let jours: Int
    public let semaines: Double
    /// Les journées qui comptent dans les moyennes : des repas notés, terminées, pas à moitié remplies.
    public let joursRemplis: Int
    public let pesees: Int
    public let moyConso: Double
    public let moyCible: Double
    public let ecartMoyen: Double
    public let ecartCumule: Double
    /// L'écart cumulé converti en kilos (7 700 kcal par kilo).
    public let deltaPrevu: Double?
    /// La tendance du poids : sa variation sur la période, son rythme par semaine, ses deux bouts.
    public let deltaPoids: Double?
    public let rythmeSemaine: Double?
    public let poidsDebut: Double?
    public let poidsFin: Double?
    public let poidsRef: Double
    public let protParKg: Double?
    public let moyPas: Double
    public let moyEau: Double
    public let moyEauObjectif: Double
    /// Les journées à ± 10 % de l'objectif (l'app : jusqu'à 10 % en dessous, 5 % au-dessus).
    public let dansLaCible: Int
    public let partCible: Double
    public let minutesSport: Double
    public let joursSport: Int
    public let minutesParSemaine: Double
}

extension SeriesProgres {
    /// Une journée comptée dans les moyennes (`jourComptable`) : des repas notés, et terminée — aujourd'hui, encore
    /// en cours, tirerait tout vers le bas. Moins de 60 % de l'objectif noté : sans doute des repas oubliés.
    func comptable(_ i: Int) -> Bool {
        if !rempli[i] || i >= taille - 1 { return false }
        guard let c = cible[i], let mange = consomme[i] else { return true }
        return !(c > 0 && mange < c * 0.6)
    }

    static func moyenne(_ valeurs: [Double]) -> Double { valeurs.isEmpty ? 0 : valeurs.reduce(0, +) / Double(valeurs.count) }

    public func bilan(_ s: Int, _ e: Int) -> BilanPeriode {
        let idx = s <= e ? Array(s...e) : []
        let remplis = idx.filter(comptable)
        var ecartCumule = 0.0
        for i in remplis { ecartCumule += mange(i) - (cible[i] ?? 0) }
        // Le poids : on compare les tendances lissées, pas deux pesées isolées.
        let lisse = self.tendance
        let tendance = idx.compactMap { lisse[$0] }
        let debut = tendance.first, fin = tendance.last
        let delta: Double? = debut != nil && fin != nil ? fin! - debut! : nil
        let pesees = idx.filter { poids[$0] != nil }.count
        let jours = idx.count, semaines = Double(jours) / 7
        let dans = remplis.filter { i in
            if Regles.natives { return dansCible[i] }
            let t = cible[i] ?? 0
            return t > 0 && abs((consomme[i] ?? 0) - t) <= t * 0.1
        }.count
        var minutes = 0.0, joursSport = 0
        for i in idx {
            minutes += sportMin[i]
            if sportMin[i] > 0 { joursSport += 1 }
        }
        func vraie(_ x: Double?) -> Double? { x.flatMap { $0 != 0 && !$0.isNaN ? $0 : nil } }
        let reference = vraie(fin) ?? vraie(debut) ?? (sansPoids ? 0 : dernierPoids)
        let prot = remplis.map { proteines[$0] ?? 0 }
        // Les pas et l'eau, dans l'app : sur les jours finis où ils sont notés. Sur les jours où l'on a noté ses repas, 9 000 pas par jour
        // devenaient « Aucun pas noté ».
        func notes(_ serie: [Double?]) -> [Int] { Regles.natives ? idx.filter { $0 < taille - 1 && (serie[$0] ?? 0) > 0 } : remplis }
        let marches = notes(pas), bus = notes(eauBue)
        return BilanPeriode(jours: jours, semaines: semaines, joursRemplis: remplis.count, pesees: pesees,
                            moyConso: MathJS.arrondi(Self.moyenne(remplis.map(mange))), moyCible: MathJS.arrondi(Self.moyenne(remplis.map { cible[$0] ?? 0 })),
                            ecartMoyen: remplis.isEmpty ? 0 : MathJS.arrondi(ecartCumule / Double(remplis.count)), ecartCumule: MathJS.arrondi(ecartCumule),
                            deltaPrevu: remplis.isEmpty ? nil : ecartCumule / 7700, deltaPoids: delta,
                            rythmeSemaine: delta != nil && semaines >= 1 ? rythmeTendance(idx.map { lisse[$0] }) : nil,
                            poidsDebut: debut, poidsFin: fin, poidsRef: reference,
                            protParKg: reference > 0 && !prot.isEmpty ? Self.moyenne(prot) / reference : nil,
                            moyPas: MathJS.arrondi(Self.moyenne(marches.map { pas[$0] ?? 0 })), moyEau: MathJS.arrondi(Self.moyenne(bus.map { eauBue[$0] ?? 0 })),
                            moyEauObjectif: MathJS.arrondi(Self.moyenne(bus.map { eauObjectif[$0] })), dansLaCible: dans,
                            partCible: remplis.isEmpty ? 0 : MathJS.arrondi(Double(dans) / Double(remplis.count) * 100),
                            minutesSport: minutes, joursSport: joursSport, minutesParSemaine: semaines > 0 ? MathJS.arrondi(minutes / semaines) : 0)
    }

    public func bilan(_ periode: PeriodeProgres) -> BilanPeriode {
        let (s, e) = bornes(periode)
        return bilan(s, e)
    }
}

// MARK: Corps

/// Progrès › Corps : la tendance du poids et son rythme, la courbe, la composition, la projection vers le poids
/// visé, les mensurations.
public struct ProgresCorps: Equatable, Sendable {
    /// Comment lire un chiffre : bon, à surveiller, mauvais — ou rien à en dire.
    public enum Ton: String, Sendable {
        case neutre = "", bon = "pos", attention = "att", mauvais = "neg"
    }

    /// Un chiffre clé : « Tendance », « 73,9 kg », « −0,4 kg sur la période ».
    public struct Cle: Equatable, Sendable, Identifiable {
        public var id: String { titre }
        public let titre: String
        public let valeur: String
        public let ton: Ton
        public let sous: String
    }

    /// Une mesure de la composition : son nom, sa courbe sur la période, sa dernière valeur et son écart depuis la
    /// première.
    public struct Compo: Equatable, Sendable, Identifiable {
        public var id: String { nom }
        public let nom: String
        public let valeurs: [Double?]
        /// « 18,4 % », ou « — » sans mesure.
        public let texte: String
        /// « −1,2 pt ».
        public let ecart: String?
        public let vide: Bool
    }

    public struct Mensuration: Equatable, Sendable, Identifiable {
        public var id: String { nom }
        public let nom: String
        /// « 82 cm ».
        public let valeur: String
        /// « −1,5 cm », « = », ou rien sans mesure d'avant.
        public let ecart: String
        /// « bon », « mauvais », ou rien.
        public let sens: String
    }

    /// Ce qu'il faut dire tant qu'il n'y a aucune pesée sur la période.
    public let vide: String?
    public let cles: [Cle]
    /// L'explication de la courbe ; `noteToujoursVisible` : elle dit qu'il manque des pesées, à montrer d'office.
    public let note: String
    public let noteToujoursVisible: Bool
    /// Aucune pesée : pas de graphique vide.
    public let sansGraphique: Bool
    public let etiquettes: [String]
    /// La tendance (appli web : la moyenne sur 7 jours), et les pesées.
    public let tendance: [Double?]
    public let pesees: [Double?]
    public let compo: [Compo]
    public let noteCompo: String
    public let sansCompo: Bool
    /// « À ce rythme, objectif 70 kg vers le 12 mars. » ; vide sans poids visé ou sans tendance.
    public let projection: String
    /// « Modifier », « Fixer un poids visé » — ou rien tant qu'il n'y a pas deux pesées.
    public let actionProjection: String?
    /// Ce qui suit « Fixer un poids visé ».
    public let suiteProjection: String
    public let mensurations: [Mensuration]
    public let mensurationsVide: String?

    public static let titreCourbe = "Ta courbe de poids"
    public static let titreCompo = "Composition corporelle"
    public static let titreMensurations = "Mensurations"
    public static let legendeMensurations = "Écart depuis le début de la période (ou ta première mesure)."
    static let mensurations: [(cle: String, nom: String)] = [("tailleCm", "Tour de taille"), ("hanchesCm", "Hanches"), ("poitrineCm", "Poitrine"), ("brasCm", "Bras"), ("cuisseCm", "Cuisse")]
}

/// La projection de la tendance vers le poids visé (`projectionPoids`).
struct ProjectionPoids: Equatable {
    var vise: Double?
    var rythme: Double?
    var reste: Double?
    var atteint = false, stable = false, eloigne = false
    var jours: Double?
    var date: String?
}

extension SeriesProgres {
    func projection(_ b: BilanPeriode) -> ProjectionPoids? {
        guard let fin = b.poidsFin else { return nil }
        let r = b.rythmeSemaine
        guard let vise = poidsVise else { return ProjectionPoids(vise: nil, rythme: r) }
        let reste = vise - fin
        if abs(reste) < 0.3 { return ProjectionPoids(vise: vise, rythme: r, atteint: true) }
        guard let r, abs(r) >= 0.02 else { return ProjectionPoids(vise: vise, rythme: b.rythmeSemaine, reste: reste, stable: true) }
        if (r < 0) != (reste < 0) { return ProjectionPoids(vise: vise, rythme: r, reste: reste, eloigne: true) }
        let jours = MathJS.arrondi(reste / r * 7)
        return ProjectionPoids(vise: vise, rythme: r, reste: reste, jours: jours, date: Jours.decaler(aujourdHui, Int(jours)))
    }

    /// « À ce rythme, objectif 70 kg vers le 12 mars. » (`texteProjection`) ; vide sans poids visé.
    func texte(_ p: ProjectionPoids?) -> String {
        guard let p, let vise = p.vise else { return "" }
        let kg = JSONValeur.nombreFr(vise)
        if p.atteint { return "Objectif de \(kg) kg atteint. Bravo !" }
        if p.eloigne { return "Attention : à ce rythme, tu t'éloignes de ton objectif de \(kg) kg." }
        if p.stable { return "Objectif \(kg) kg : il reste \(JSONValeur.nombreFr(abs(p.reste ?? 0))) kg." }
        if (p.jours ?? 0) > 730 { return "À ce rythme, ton objectif de \(kg) kg est encore loin (plus de 2 ans)." }
        return "À ce rythme, objectif \(kg) kg vers le \(DatesFr.apresLe(DatesFr.courtePg(p.date ?? "", aujourdHui: aujourdHui)))."
    }

    /// Progrès › Corps sur une période (`afficherChiffresClesPoids`, `renderChartsPoids`, `renderExtrasCorps`).
    public func corps(_ periode: PeriodeProgres) -> ProgresCorps {
        let (s, e) = bornes(periode)
        return corps(s, e)
    }

    public func corps(_ s: Int, _ e: Int) -> ProgresCorps {
        let b = bilan(s, e)
        var cles: [ProgresCorps.Cle] = []
        if b.pesees > 0 {
            // Le rythme sain se juge en pourcentage du poids : 0,7 kg par semaine, c'est raisonnable à 100 kg et
            // brutal à 55.
            var ton = ProgresCorps.Ton.neutre, avis = ""
            if let r = b.rythmeSemaine, b.poidsRef > 0 {
                let pct = abs(r) / b.poidsRef * 100, ecrit = MathJS.fixe(pct, 1).replacingOccurrences(of: ".", with: ",")
                if pct < 0.2 { avis = "poids stable" }
                else if pct <= 1 { ton = .bon; avis = ecrit + " % du poids par semaine — rythme durable" }
                else { ton = .attention; avis = ecrit + " % par semaine — rapide, surveille la masse musculaire" }
            }
            cles = [
                ProgresCorps.Cle(titre: "Tendance", valeur: b.poidsFin.map { JSONValeur.nombreFr(MathJS.arrondi($0 * 10) / 10) + " kg" } ?? "—", ton: .neutre,
                                 sous: b.deltaPoids != nil ? texteSigne(b.deltaPoids, " kg") + " sur la période" : "Il faut au moins deux pesées."),
                ProgresCorps.Cle(titre: "Rythme", valeur: b.rythmeSemaine == nil ? "—" : texteSigne(b.rythmeSemaine, " kg/sem."), ton: ton,
                                 sous: b.pesees < 2 ? "Il faut au moins deux pesées." : avis)
            ]
        }
        let note = b.pesees < 2
            ? "Pèse-toi au moins deux fois sur la période pour voir une tendance. Idéalement le matin, à jeun, toujours dans les mêmes conditions."
            : "Les points sont les pesées, la ligne est \(Regles.natives ? "ta tendance" : "la moyenne sur 7 jours"). C’est la ligne qui compte : le poids brut bouge de 1 à 2 kg par jour selon l’hydratation et le transit."
        let plage = s <= e ? Array(s...e) : []
        let lisse = tendance

        // La composition : la valeur la plus récente de la période, et l'écart depuis la première.
        func compo(_ nom: String, _ serie: [JSONValeur?]) -> ProgresCorps.Compo {
            let valeurs = plage.map { serie[$0] }, connues = valeurs.compactMap { $0 }
            guard let derniere = connues.last.map({ MathJS.nombre($0) }), let premiere = connues.first.map({ MathJS.nombre($0) }) else {
                return ProgresCorps.Compo(nom: nom, valeurs: valeurs.map { _ in nil }, texte: "—", ecart: nil, vide: true)
            }
            let ecart = derniere - premiere
            return ProgresCorps.Compo(nom: nom, valeurs: valeurs.map { $0.map { MathJS.nombre($0) } },
                                      texte: virgule(JSONValeur.chaineJS(MathJS.arrondi(derniere * 10) / 10)) + " %",
                                      ecart: connues.count > 1 ? texteSigne(ecart, " pt" + (abs(ecart) >= 2 ? "s" : "")) : nil, vide: false)
        }
        let mesurees = plage.filter { grasse[$0] != nil }.count

        // La projection vers le poids visé.
        let phrase = b.pesees >= 2 ? texte(projection(b)) : ""

        // Les mensurations : la dernière de la période, et l'écart depuis le début de la période (ou la première).
        let debut = jour(s), fin = jour(e)
        let dates = mesures.keys.filter { !MathJS.avant(fin, $0) }.sorted(by: MathJS.avant)
        let lignes: [ProgresCorps.Mensuration] = ProgresCorps.mensurations.compactMap { cle, nom in
            let avec = dates.filter { MathJS.vrai(mesures[$0]) && MathJS.nombre(mesures[$0]?[cle]) > 0 }
            guard let derniere = avec.last, let premiere = avec.first else { return nil }
            let v = MathJS.nombre(mesures[derniere]?[cle])
            let reference = avec.last { MathJS.avant($0, debut) } ?? premiere
            let ecart: Double? = reference != derniere ? v - MathJS.nombre(mesures[reference]?[cle]) : nil
            var sens = ""
            if let ecart, !(abs(ecart) < 0.1) {
                // Le tour de taille et les hanches : moins, c'est mieux ; ailleurs, plus, c'est mieux.
                sens = cle == "tailleCm" || cle == "hanchesCm" ? (ecart < 0 ? "bon" : "mauvais") : (ecart > 0 ? "bon" : "")
            }
            return ProgresCorps.Mensuration(nom: nom, valeur: JSONValeur.nombreFr(v) + " cm", ecart: ecart.map { abs($0) < 0.1 ? "=" : texteSigne($0, " cm") } ?? "", sens: sens)
        }
        return ProgresCorps(vide: b.pesees > 0 ? nil : "Aucune pesée sur cette période. Élargis la sélection ou ajoute ton poids du jour.", cles: cles,
                            note: note, noteToujoursVisible: b.pesees < 2, sansGraphique: b.pesees == 0,
                            etiquettes: plage.map { etiquettes[$0] }, tendance: plage.map { lisse[$0] }, pesees: plage.map { Regles.natives ? peseesSures[$0] : poids[$0] },
                            compo: [compo("Masse grasse", grasse), compo("Muscle", muscle.map { $0.map { .nombre($0) } })],
                            noteCompo: mesurees > 0
                                ? "Composition globale (corps entier) mesurée par ta balance ou saisie à la main, tout en % du poids (muscle et os, donnés en kg par Withings, sont convertis par rapport au poids du jour)."
                                : Regles.natives ? "Rien de noté sur cette période. Une balance qui mesure la masse grasse le donne ; note-le ici, ou importe-le de Withings avec le +."
                                : "Aucune composition corporelle enregistrée sur cette période. Ajoute-en une depuis ton Profil (ou importe ta pesée Withings).",
                            sansCompo: mesurees == 0, projection: phrase,
                            actionProjection: !phrase.isEmpty ? "Modifier" : b.pesees >= 2 ? "Fixer un poids visé" : nil,
                            suiteProjection: phrase.isEmpty && b.pesees >= 2 ? "pour voir quand tu l'atteins à ce rythme." : "",
                            mensurations: lignes,
                            mensurationsVide: lignes.isEmpty ? "Aucune mensuration pour l'instant. Le tour de taille dit souvent mieux que la balance si tu perds du gras en gagnant du muscle." : nil)
    }

    /// « 18.4 » → « 18,4 » : le premier point devient une virgule (`String(x).replace('.', ',')`).
    func virgule(_ t: String) -> String {
        guard let point = t.firstIndex(of: ".") else { return t }
        var s = t
        s.replaceSubrange(point...point, with: ",")
        return s
    }
}
