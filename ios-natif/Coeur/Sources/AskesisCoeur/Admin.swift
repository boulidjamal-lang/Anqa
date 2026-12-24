import Foundation

// L'Administration, comme sur le site (index.html, « ADMINISTRATION ») : la vue d'ensemble, les comptes, la fiche d'un
// compte, le journal des actions, les signalements, les erreurs des appareils, le tableau de bord. Ici, ce qui ne
// dépend pas du serveur : les mots, les tris, les filtres, les regroupements. L'administrateur est reconnu par le
// serveur (`est_admin`) : l'app n'ouvre l'onglet qu'à lui, et ce sont les règles d'accès du serveur qui décident.

/// Un compte vu de l'Administration (`admin_liste_comptes`), avec son nom d'utilisateur (table `pseudos`).
public struct CompteAdmin: Equatable, Sendable, Identifiable {
    public let id: String
    public var email: String?
    public var pseudo: String?
    /// « suspendu », « supprime » (archivé) ou `nil`.
    public var statut: String?
    /// La dernière synchronisation (millisecondes) ; 0 : jamais.
    public var maj: Double
    public var creeLe: JSONValeur
    public var derniereConnexion: JSONValeur
    public var journees: Int

    public init(id: String, email: String? = nil, pseudo: String? = nil, statut: String? = nil, maj: Double = 0, creeLe: JSONValeur = .nul, derniereConnexion: JSONValeur = .nul, journees: Int = 0) {
        self.id = id
        self.email = email
        self.pseudo = pseudo
        self.statut = statut
        self.maj = maj
        self.creeLe = creeLe
        self.derniereConnexion = derniereConnexion
        self.journees = journees
    }

    /// Une ligne de `admin_liste_comptes` ; `nil` sans identifiant.
    public init?(ligne l: JSONValeur) {
        guard let id = l["utilisateur"].flatMap({ $0.estNul ? nil : $0.chaineJS }), !id.isEmpty else { return nil }
        let email = l["email"]?.texte
        let statut = l["statut"]?.texte
        self.init(id: id, email: (email?.isEmpty ?? true) ? nil : email, statut: (statut?.isEmpty ?? true) ? nil : statut,
                  maj: MathJS.nombre(l["maj"], ou: 0), creeLe: l["cree_le"] ?? .nul, derniereConnexion: l["derniere_connexion"] ?? .nul,
                  journees: Int(MathJS.nombre(l["nb_journees"], ou: 0)))
    }

    /// « @alex.fit », sinon l'adresse, sinon « Compte 1a2b3c4d » (`nomCompteAdmin`).
    public var nom: String { Admin.nomCompte(pseudo: pseudo, email: email, id: id) }
    /// L'adresse, sinon « Compte 1a2b3c4d » : le nom des confirmations et du journal.
    public var nomCourt: String { email ?? Admin.compteSansNom(id) }
}

/// Les filtres de la liste des comptes (Tous, Actifs, Inactifs, Suspendus, Archivés).
public enum FiltreComptes: String, CaseIterable, Sendable, Identifiable {
    case tous, actif, inactif, suspendu, supprime
    public var id: String { rawValue }
    public var nom: String {
        switch self {
        case .tous: return "Tous"
        case .actif: return "Actifs"
        case .inactif: return "Inactifs"
        case .suspendu: return "Suspendus"
        case .supprime: return "Archivés"
        }
    }
}

/// Les chiffres du haut de la liste (`admin_apercu`).
public struct ApercuAdmin: Equatable, Sendable {
    public var total: Int?, actifs: Int?, inactifs: Int?, suspendus: Int?, supprimes: Int?
    public init(total: Int? = nil, actifs: Int? = nil, inactifs: Int? = nil, suspendus: Int? = nil, supprimes: Int? = nil) {
        self.total = total; self.actifs = actifs; self.inactifs = inactifs; self.suspendus = suspendus; self.supprimes = supprimes
    }
    public func nombre(_ f: FiltreComptes) -> Int? {
        switch f {
        case .tous: return total
        case .actif: return actifs
        case .inactif: return inactifs
        case .suspendu: return suspendus
        case .supprime: return supprimes
        }
    }
}

/// Ce qui s'affiche à droite d'un compte dans la liste (`etiquetteCompteAdmin`).
public enum EtiquetteCompte: Equatable, Sendable {
    case toi
    case signale(Int)
    case suspendu
    case archive
    case enSeance
    case nouveau
    case inactif
    case depuis(String)

    public var texte: String {
        switch self {
        case .toi: return "Toi"
        case .signale(let n): return "Signalé" + (n > 1 ? " ×\(n)" : "")
        case .suspendu: return "Suspendu"
        case .archive: return "Archivé"
        case .enSeance: return "En séance"
        case .nouveau: return "Nouveau"
        case .inactif: return "Inactif"
        case .depuis(let t): return t
        }
    }
}

/// Les sortes d'état affichées (une icône ET un mot, jamais la couleur seule).
public enum EtatAdmin: String, Equatable, Sendable { case ok, ko, attention, attente, neutre }

/// Une pastille de la fiche d'un compte.
public struct PuceAdmin: Equatable, Sendable, Identifiable {
    public var id: String { texte }
    public let texte: String
    /// « ok », « attention », « alerte », « direct » ou vide.
    public let sorte: String
    public init(_ texte: String, _ sorte: String = "") { self.texte = texte; self.sorte = sorte }
}

/// Un appareil d'un compte (`admin_compte_details` › `appareils`).
public struct AppareilAdmin: Equatable, Sendable, Identifiable {
    public let id: String
    public let plateforme: String
    public let mobile: Bool
    /// « Version du 7 déc. · synchro il y a 2 h · 3 journées pas envoyées ».
    public let detail: String
    /// `nil` sans version connue.
    public let aJour: Bool?
}

/// Ce que dit le serveur d'un compte (`admin_compte_details`).
public struct DetailsCompte: Equatable, Sendable {
    public var appareils: [AppareilAdmin] = []
    public var erreurs7j = 0
    public var derniereErreur = ""
    /// « 3 », « — » quand le serveur ne le dit pas.
    public var gymbros = "—"
    public var signale = "—"
    public var ia = "—"
    public var enSeance = false
}

// MARK: - Le journal

/// Une action du journal : de l'administration (`journal_admin`) ou d'un utilisateur (`journal_utilisateurs`).
public struct EntreeJournal: Equatable, Sendable, Identifiable {
    public let id: String
    public let brut: JSONValeur
    /// « admin » ou « utilisateur ».
    public let origine: String
    public var action: String { brut["action"]?.texte ?? "" }
    public var faitLe: String { brut["fait_le"].map { $0.estNul ? "" : $0.chaineJS } ?? "" }
}

// MARK: - Signalements, erreurs, tableau de bord

/// Un signalement Gymbro (`admin_signalements`, ou la table elle-même sans le SQL « Administration »).
public struct SignalementAdmin: Equatable, Sendable, Identifiable {
    public let id: String
    public let brut: JSONValeur
    public var cible: String { brut["cible"].map { $0.estNul ? "" : $0.chaineJS } ?? "" }
    public var ciblePseudo: String? { brut["cible_pseudo"]?.texte }
    public var auteurPseudo: String? { brut["auteur_pseudo"]?.texte }
    public var motif: String? { brut["motif"]?.texte.flatMap { $0.isEmpty ? nil : $0 } }
    public var traite: Bool { brut["traite"] == .bool(true) }
    public var cibleStatut: String? { brut["cible_statut"]?.texte }
    public var cibleNb: Int { max(1, Int(MathJS.nombre(brut["cible_nb"], ou: 1))) }
    public var cibleBio: String? { brut["cible_bio"]?.texte.flatMap { $0.isEmpty ? nil : $0 } }
    public var cibleAvatar: String? { brut["cible_avatar"]?.texte.flatMap { $0.isEmpty ? nil : $0 } }
    public var creeLe: JSONValeur { brut["cree_le"] ?? .nul }
}

/// Des erreurs de même sorte et même message (`groupesErreursAdmin`) ; seules les non réglées comptent.
public struct GroupeErreurs: Equatable, Sendable, Identifiable {
    public var id: String { type + "|" + message }
    public let type: String
    public let message: String
    public let lignes: [JSONValeur]
    /// Les occurrences pas encore réglées, la plus récente d'abord.
    public let ouvertes: [JSONValeur]
}

/// Le tableau de bord (`admin_tableau_de_bord`).
public struct TableauAdmin: Equatable, Sendable {
    public struct Tuile: Equatable, Sendable, Identifiable {
        public var id: String { titre }
        public let titre: String
        public let valeur: String
        public let sous: String
        /// +1 : en hausse ; -1 : en baisse ; 0 : égal ou sans comparaison.
        public let sens: Int
        public let direct: Bool
    }
    public struct Jour: Equatable, Sendable, Identifiable {
        public var id: String { jour }
        public let jour: String
        public let n: Int
    }
    public let actifsJour: Int
    public let actifs7j: Int
    public let comptes: Int
    public let parJour: [Jour]
    public let tuiles: [Tuile]
    /// « Repas », « Musculation »… : le nombre de comptes sur 7 jours, du plus utilisé au moins utilisé.
    public let usage: [(nom: String, n: Int)]
    public let enSeance: [String]

    public static func == (a: TableauAdmin, b: TableauAdmin) -> Bool {
        a.actifsJour == b.actifsJour && a.actifs7j == b.actifs7j && a.comptes == b.comptes && a.parJour == b.parJour && a.tuiles == b.tuiles
            && a.usage.map(\.nom) == b.usage.map(\.nom) && a.usage.map(\.n) == b.usage.map(\.n) && a.enSeance == b.enSeance
    }
}

// MARK: - Message à tous

/// Le message de l'administrateur affiché en haut de Repas du jour, chez chacun (table `annonces`).
public struct Annonce: Equatable, Sendable, Identifiable {
    public let id: String
    public let texte: String
    public let important: Bool
    /// « maj », « lien » ou `nil`.
    public let bouton: String?
    /// Le lien, seulement s'il commence par https:// (sinon aucun bouton).
    public let lien: String?
    public let pourPro: Bool
    public let jusqua: JSONValeur

    public init?(_ l: JSONValeur) {
        guard let id = l["id"].flatMap({ $0.estNul ? nil : $0.chaineJS }) else { return nil }
        self.id = id
        texte = l["texte"]?.texte ?? ""
        important = l["ton"]?.texte == "important"
        bouton = l["bouton"]?.texte.flatMap { $0.isEmpty ? nil : $0 }
        let brut = l["lien"]?.texte ?? ""
        lien = bouton == "lien" && Admin.lienValide(brut) ? brut : nil
        pourPro = l["pour"]?.texte == "pro"
        jusqua = l["jusqua"] ?? .nul
    }

    public init(id: String, texte: String, important: Bool, bouton: String?, lien: String?, pourPro: Bool, jusqua: JSONValeur) {
        self.id = id
        self.texte = texte
        self.important = important
        self.bouton = bouton
        self.lien = bouton == "lien" && Admin.lienValide(lien ?? "") ? lien : nil
        self.pourPro = pourPro
        self.jusqua = jusqua
    }

    /// Encore en ligne : sans date de fin, ou avant elle.
    public func enCours(maintenantMs: Double) -> Bool {
        guard jusqua.estVraiJS else { return true }
        let fin = Admin.millisecondes(jusqua)
        return fin.isNaN || fin == 0 ? false : fin > maintenantMs
    }
}

// MARK: - Les règles

public enum Admin {
    public static let horsLigne = "Pas de connexion au serveur."
    /// Inactif : rien envoyé depuis 30 jours.
    public static let inactifMs: Double = 30 * 24 * 60 * 60 * 1000
    /// Sans recherche ni filtre, les comptes les plus récents seulement.
    public static let comptesMontres = 6
    /// La version du site la plus récente que connaît cette app (`VERSION_APPLI`) : un appareil plus ancien est dit « Ancien ».
    public static let versionSite = "2026-12-07"

    // MARK: Les mots

    /// « Compte 1a2b3c4d ».
    public static func compteSansNom(_ id: String) -> String { "Compte " + String(id.prefix(8)) }

    /// `nomCompteAdmin` : « @pseudo », sinon l'adresse, sinon « Compte 1a2b3c4d ».
    public static func nomCompte(pseudo: String?, email: String?, id: String) -> String {
        if let p = pseudo, !p.isEmpty { return "@" + p }
        if let e = email, !e.isEmpty { return e }
        return compteSansNom(id)
    }

    /// `accord` : « 1 journée », « 3 journées », « 0 journée » ; le pluriel est donné quand il n'est pas en « s ».
    public static func accord(_ n: Double, _ mot: String, _ pluriel: String? = nil) -> String {
        JSONValeur.nombreFr(n) + " " + (abs(n) >= 2 ? (pluriel ?? mot + "s") : mot)
    }
    public static func accord(_ n: Int, _ mot: String, _ pluriel: String? = nil) -> String { accord(Double(n), mot, pluriel) }

    static let moisCourts = ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
    static let moisLongs = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]
    static let joursLongs = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
    static let joursCourts = ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]

    /// Un instant tel que le serveur le donne (millisecondes en nombre ou en chiffres, ou date ISO) → millisecondes ;
    /// `.nan` si illisible.
    public static func millisecondes(_ t: JSONValeur?) -> Double {
        guard let t else { return .nan }
        switch t {
        case .nombre(let n): return n
        case .texte(let s):
            if !s.isEmpty, s.allSatisfy({ $0.isASCII && $0.isNumber }) { return Double(s) ?? .nan }
            return dateISO(s) ?? .nan
        default: return .nan
        }
    }

    /// « 2026-12-08T10:15:00.123456+00:00 », « 2026-12-08 10:15:00+00 », « 2026-12-08 » (minuit UTC, comme `new Date`).
    public static func dateISO(_ s: String) -> Double? {
        let c = Array(s.utf8)
        func nombre(_ debut: Int, _ longueur: Int) -> Int? {
            guard debut + longueur <= c.count else { return nil }
            var n = 0
            for i in debut..<(debut + longueur) {
                guard c[i] >= 48 && c[i] <= 57 else { return nil }
                n = n * 10 + Int(c[i] - 48)
            }
            return n
        }
        guard let annee = nombre(0, 4), c.count >= 10, c[4] == 45, let mois = nombre(5, 2), c[7] == 45, let jour = nombre(8, 2) else { return nil }
        var h = 0, mi = 0, se = 0, ms = 0.0, decalage = 0, fuseauDonne = false
        var i = 10
        if c.count > 10 {
            guard c[10] == 84 || c[10] == 32, let hh = nombre(11, 2), c.count > 13, c[13] == 58, let mm = nombre(14, 2) else { return nil }
            h = hh; mi = mm; i = 16
            if i < c.count && c[i] == 58 {
                guard let ss = nombre(17, 2) else { return nil }
                se = ss; i = 19
            }
            if i < c.count && (c[i] == 46 || c[i] == 44) {
                i += 1
                var chiffres = "", j = i
                while j < c.count && c[j] >= 48 && c[j] <= 57 { chiffres.append(Character(UnicodeScalar(c[j]))); j += 1 }
                ms = (Double("0." + chiffres) ?? 0) * 1000
                i = j
            }
            if i < c.count {
                fuseauDonne = true
                if c[i] == 90 || c[i] == 122 { i += 1 } else if c[i] == 43 || c[i] == 45 {
                    let signe = c[i] == 45 ? -1 : 1
                    guard let dh = nombre(i + 1, 2) else { return nil }
                    var dm = 0
                    var k = i + 3
                    if k < c.count && c[k] == 58 { k += 1 }
                    if let m2 = nombre(k, 2) { dm = m2; k += 2 }
                    decalage = signe * (dh * 60 + dm)
                    i = k
                } else { return nil }
            }
            // Pas d'indication de fuseau : heure locale (comme `new Date` pour une date avec heure).
            if !fuseauDonne {
                var cal = Calendar(identifier: .gregorian)
                cal.timeZone = .current
                guard let d = cal.date(from: DateComponents(year: annee, month: mois, day: jour, hour: h, minute: mi, second: se)) else { return nil }
                return d.timeIntervalSince1970 * 1000 + ms
            }
        }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        guard let d = cal.date(from: DateComponents(year: annee, month: mois, day: jour, hour: h, minute: mi, second: se)) else { return nil }
        return d.timeIntervalSince1970 * 1000 + ms - Double(decalage) * 60_000
    }

    private static func calendrier(_ fuseau: TimeZone) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = fuseau
        return c
    }

    private static func minuit(_ ms: Double, _ fuseau: TimeZone) -> Double {
        calendrier(fuseau).startOfDay(for: Date(timeIntervalSince1970: ms / 1000)).timeIntervalSince1970 * 1000
    }

    /// « 12 oct. 2025 » (`toLocaleDateString('fr-FR', { day: 'numeric', month: 'short', year: 'numeric' })`).
    public static func dateCourte(_ ms: Double, annee: Bool = true, fuseau: TimeZone = .current) -> String {
        let c = calendrier(fuseau).dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: ms / 1000))
        return "\(c.day ?? 1) \(moisCourts[(c.month ?? 1) - 1])" + (annee ? " \(c.year ?? 1970)" : "")
    }

    /// « 08/12/26 14:05 » (`toLocaleString('fr-FR', { day, month, year: '2-digit', hour, minute })`).
    public static func dateJournal(_ ms: Double, fuseau: TimeZone = .current) -> String {
        guard ms.isFinite else { return "Invalid Date" }
        let c = calendrier(fuseau).dateComponents([.year, .month, .day, .hour, .minute], from: Date(timeIntervalSince1970: ms / 1000))
        func d2(_ n: Int?) -> String { String(format: "%02d", n ?? 0) }
        return "\(d2(c.day))/\(d2(c.month))/\(d2((c.year ?? 0) % 100)) \(d2(c.hour)):\(d2(c.minute))"
    }

    /// « lundi 8 décembre 2026 à 14:05:09 » (`toLocaleString('fr-FR', { weekday: 'long', day, month: 'long', year, hour, minute, second })`).
    public static func dateComplete(_ ms: Double, fuseau: TimeZone = .current) -> String {
        let c = calendrier(fuseau).dateComponents([.weekday, .year, .month, .day, .hour, .minute, .second], from: Date(timeIntervalSince1970: ms / 1000))
        func d2(_ n: Int?) -> String { String(format: "%02d", n ?? 0) }
        return "\(joursLongs[(c.weekday ?? 1) - 1]) \(c.day ?? 1) \(moisLongs[(c.month ?? 1) - 1]) \(c.year ?? 1970) à \(d2(c.hour)):\(d2(c.minute)):\(d2(c.second))"
    }

    /// « 08/12/2026 14:05:09 » (`toLocaleString('fr-FR')`).
    public static func dateHeure(_ ms: Double, fuseau: TimeZone = .current) -> String {
        let c = calendrier(fuseau).dateComponents([.year, .month, .day, .hour, .minute, .second], from: Date(timeIntervalSince1970: ms / 1000))
        func d2(_ n: Int?) -> String { String(format: "%02d", n ?? 0) }
        return "\(d2(c.day))/\(d2(c.month))/\(c.year ?? 1970) \(d2(c.hour)):\(d2(c.minute)):\(d2(c.second))"
    }

    /// `depuisAdmin` : « à l'instant », « il y a 5 min », « il y a 3 h », « hier », « il y a 6 j », « il y a 2 mois »,
    /// « le 12 oct. 2025 », « jamais ».
    public static func depuis(_ t: JSONValeur?, maintenant: Double, fuseau: TimeZone = .current) -> String {
        guard let t, t.estVraiJS else { return "jamais" }
        let ms = millisecondes(t)
        if ms.isNaN || ms == 0 { return "jamais" }
        let d = maintenant - ms
        if d < 60_000 { return "à l'instant" }
        if d < 3_600_000 { return "il y a \(Int(MathJS.arrondi(d / 60_000))) min" }
        let jours = Int(MathJS.arrondi((minuit(maintenant, fuseau) - minuit(ms, fuseau)) / 864e5))
        if jours <= 0 { return "il y a \(Int((d / 3_600_000).rounded(.down))) h" }
        if jours == 1 { return "hier" }
        if jours < 30 { return "il y a \(jours) j" }
        if jours < 365 { return "il y a \(max(1, Int(MathJS.arrondi(Double(jours) / 30.4)))) mois" }
        return "le " + dateCourte(ms, fuseau: fuseau)
    }
    public static func depuis(_ ms: Double, maintenant: Double, fuseau: TimeZone = .current) -> String {
        depuis(ms == 0 ? .nul : .nombre(ms), maintenant: maintenant, fuseau: fuseau)
    }

    /// `libelleVersion` : « 7 déc. » (court) ou « 7 décembre 2026 » ; la version telle quelle si ce n'est pas une date.
    public static func libelleVersion(_ v: String, court: Bool) -> String {
        let jour = String(v.prefix(10))
        guard Jours.numero(jour) != nil, let a = Int(jour.prefix(4)), let m = Int(jour.dropFirst(5).prefix(2)), let j = Int(jour.suffix(2)), (1...12).contains(m) else { return v }
        return court ? "\(j) \(moisCourts[m - 1])" : "\(j) \(moisLongs[m - 1]) \(a)"
    }

    /// Un lien de bouton accepté : « https:// » puis rien que des caractères visibles.
    public static func lienValide(_ s: String) -> Bool {
        s.hasPrefix("https://") && s.count > 8 && !s.unicodeScalars.contains { CharacterSet.whitespacesAndNewlines.contains($0) }
    }

    // MARK: Les comptes

    /// `estInactif` : ni suspendu ni archivé, et rien envoyé depuis 30 jours (ou jamais).
    public static func estInactif(_ c: CompteAdmin, maintenant: Double) -> Bool {
        if c.statut != nil { return false }
        if c.maj == 0 { return true }
        return maintenant - c.maj > inactifMs
    }

    /// Les comptes retenus par le filtre et la recherche (`rafraichirListeComptes`) : le sien d'abord, puis du plus
    /// récemment synchronisé au plus ancien. Les archivés sortent de « Tous », sauf pendant une recherche.
    public static func comptesRetenus(_ comptes: [CompteAdmin], filtre: FiltreComptes, recherche: String, moi: String, maintenant: Double) -> [CompteAdmin] {
        let q = recherche.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let qSansArobase = String(q.drop { $0 == "@" })
        let retenus = comptes.enumerated().filter { _, c in
            switch filtre {
            case .actif: if c.statut != nil { return false }
            case .suspendu: if c.statut != "suspendu" { return false }
            case .inactif: if !estInactif(c, maintenant: maintenant) { return false }
            case .supprime: if c.statut != "supprime" { return false }
            case .tous: if c.statut == "supprime" && q.isEmpty { return false }
            }
            if q.isEmpty { return true }
            let nom = (c.email ?? c.id).lowercased()
            let pseudo = (c.pseudo ?? "").lowercased()
            return nom.contains(q) || (!pseudo.isEmpty && (pseudo.contains(qSansArobase) || ("@" + pseudo).contains(q)))
        }
        return retenus.sorted { a, b in
            let ma = a.element.id == moi, mb = b.element.id == moi
            if ma != mb { return ma }
            if a.element.maj != b.element.maj { return a.element.maj > b.element.maj }
            return a.offset < b.offset
        }.map(\.element)
    }

    /// `etiquetteCompteAdmin`.
    public static func etiquette(_ c: CompteAdmin, moi: Bool, signalements: Int, enSeance: Set<String>, maintenant: Double) -> EtiquetteCompte {
        if moi { return .toi }
        if signalements > 0 { return .signale(signalements) }
        if c.statut == "suspendu" { return .suspendu }
        if c.statut == "supprime" { return .archive }
        if let p = c.pseudo, !p.isEmpty, enSeance.contains(p.lowercased()) { return .enSeance }
        if c.creeLe.estVraiJS {
            let cree = millisecondes(c.creeLe)
            if !cree.isNaN && maintenant - cree < 7 * 864e5 { return .nouveau }
        }
        if estInactif(c, maintenant: maintenant) { return .inactif }
        return .depuis(depuis(c.maj, maintenant: maintenant))
    }

    /// La ligne sous le nom d'un compte : « Ton compte », son adresse, ou « Sans nom d'utilisateur ».
    public static func sousTitre(_ c: CompteAdmin, moi: Bool) -> String {
        if moi { return "Ton compte" }
        if let p = c.pseudo, !p.isEmpty { return c.email ?? "" }
        return "Sans nom d’utilisateur"
    }

    /// Les pastilles de la fiche (`rendreCompteAdmin`).
    public static func puces(_ c: CompteAdmin, moi: Bool, enSeance: Bool, maintenant: Double) -> [PuceAdmin] {
        var p: [PuceAdmin] = []
        if enSeance { p.append(PuceAdmin("En séance", "direct")) }
        if moi { p.append(PuceAdmin("Toi")) }
        if c.statut == "suspendu" { p.append(PuceAdmin("Suspendu", "attention")) } else if c.statut == "supprime" { p.append(PuceAdmin("Archivé")) } else if estInactif(c, maintenant: maintenant) { p.append(PuceAdmin("Inactif")) } else { p.append(PuceAdmin("Actif", "ok")) }
        return p
    }

    /// `admin_compte_details` lu (`chargerDetailsCompteAdmin`, `ligneAppareilAdmin`).
    public static func details(_ d: JSONValeur, maintenant: Double) -> DetailsCompte {
        var r = DetailsCompte()
        let appareils = d["appareils"]?.liste ?? []
        r.appareils = appareils.enumerated().map { i, a in
            let plateforme = a["plateforme"]?.texte.flatMap { $0.isEmpty ? nil : $0 } ?? "Appareil"
            let mobile = ["iPhone", "iPad", "Android"].contains { (a["plateforme"]?.chaineJS ?? "").contains($0) }
            let version = a["version"].flatMap { $0.estVraiJS ? $0.chaineJS : nil }
            let attente = Int(MathJS.nombre(a["en_attente"], ou: 0))
            let detail = (version.map { "Version du " + libelleVersion($0, court: true) + " · " } ?? "") + "synchro " + depuis(a["synchro_le"], maintenant: maintenant)
                + (attente > 0 ? " · " + accord(attente, "journée pas envoyée", "journées pas envoyées") : "")
            let id = a["appareil"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? "appareil-\(i)"
            return AppareilAdmin(id: id + "-\(i)", plateforme: plateforme, mobile: mobile, detail: detail, aJour: version.map { !$0.utf16.lexicographicallyPrecedes(versionSite.utf16) })
        }
        r.erreurs7j = Int(MathJS.nombre(d["erreurs_7j"], ou: 0))
        r.derniereErreur = d["erreur"].flatMap { $0.estNul ? nil : $0.chaineJS } ?? ""
        if let g = d["gymbros"], !g.estNul { r.gymbros = g.chaineJS }
        if let s = d["signale"], !s.estNul {
            let n = MathJS.nombre(s, ou: 0)
            r.signale = s.estVraiJS ? accord(n, "fois", "fois") : "Jamais"
        }
        if let ia = d["ia_mois"], !ia.estNul { r.ia = accord(MathJS.nombre(ia, ou: 0), "essai") }
        r.enSeance = d["en_seance"] == .bool(true)
        return r
    }

    // MARK: Le journal

    public static let libellesAction: [String: String] = [
        "u_aliment_cree": "🍽 Aliment créé (en attente de validation)",
        "u_recette_creee": "🍲 Recette créée",
        "u_recette_modifiee": "✏ Recette modifiée",
        "u_recette_supprimee": "🗑 Recette supprimée",
        "u_exercice_creee": "🏋 Exercice personnalisé créé",
        "u_exercice_modifiee": "✏ Exercice personnalisé modifié",
        "u_exercice_supprimee": "🗑 Exercice personnalisé supprimé",
        "suspendre": "⏸ Compte suspendu",
        "reactiver": "▶ Compte réactivé",
        "supprimer": "🗄 Compte archivé",
        "signalement_classe": "🏳 Signalement classé",
        "erreurs_reglees": "✅ Erreurs marquées réglées",
        "annonce_publiee": "📣 Message à tous publié",
        "annonce_retiree": "🔕 Message à tous retiré",
        "effacer": "⚠ Compte effacé définitivement",
        "rattacher": "⇄ Données rattachées",
        "donnees_importees": "⬆ Données importées (fichier)",
        "unites_corrigees": "📏 Unités g/ml corrigées",
        "aliment_supprime": "🍽 Aliment supprimé",
        "aliment_modifie": "✏ Aliment modifié",
        "aliment_valide_vers_base": "✅ Aliment validé et ajouté à la base",
        "aliments_valides_transferes": "✅ Aliments validés transférés dans la base",
        "aliment_valide": "✅ Aliment validé",
        "aliment_devalide": "↩ Validation d’aliment retirée",
        "aliment_base_modifie": "✏ Aliment de la base modifié",
        "aliments_fusionnes": "🔗 Doublons d’aliments fusionnés",
        "aliment_base_supprime": "🗑 Aliment de la base supprimé",
        "aliments_copies_ciqual_retires": "🧹 Copies d’aliments de la base retirées",
        "exercice_base_modifie": "✏ Exercice de base modifié",
        "exercice_modifie": "✏ Exercice personnalisé modifié",
        "exercice_base_supprime": "🗑 Exercice de base supprimé",
        "exercice_supprime": "🗑 Exercice personnalisé supprimé",
        "exercice_base_restaure": "↩ Exercice de base restauré",
        "exercice_fusionne": "⇄ Exercices fusionnés",
        "recette_modifiee_admin": "✏ Recette modifiée",
        "recette_supprimee_admin": "🗑 Recette supprimée",
        "recette_partagee": "🌍 Recette partagée avec tous",
        "recette_retiree_du_partage": "🔒 Recette retirée du partage",
        "couleurs_app_modifiees": "🎨 Couleurs de l’appli modifiées",
    ]

    static let libellesDetail: [String: String] = [
        "createur": "Créateur", "resultat": "Résultat", "vers": "Fusionné vers (id)", "versNom": "Fusionné vers",
        "nom": "Nom", "code_barre": "Code-barres", "kcal100": "Kcal / 100 g", "p100": "Protéines / 100 g", "c100": "Glucides / 100 g", "f100": "Lipides / 100 g",
        "portions": "Portions", "ingredients": "Ingrédients", "groupe": "Groupe", "materiel": "Matériel", "video": "Vidéo",
    ]
    static let valeursDetail = ["ajoute": "ajouté à la base", "existe": "déjà présent dans la base (doublon retiré)"]

    /// Le titre d'une action : son libellé, sinon son code.
    public static func libelleAction(_ action: String) -> String { libellesAction[action] ?? action }

    /// `texteValeurJournal`.
    public static func texteValeur(_ v: JSONValeur?) -> String {
        guard let v, !v.estNul, v != .texte("") else { return "—" }
        if let l = v.liste {
            let t = l.map { x -> String in
                if x.estObjetSimple || x.liste != nil {
                    let nom = x["nom"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? JSONValeur.texteJSON(x)
                    let g = x["grammes"].flatMap { $0.estNul ? nil : $0 }
                    return nom + (g.map { " (" + $0.chaineJS + " g)" } ?? "")
                }
                return x.chaineJS
            }.joined(separator: ", ")
            return t.isEmpty ? "—" : t
        }
        if v.estObjetSimple { return JSONValeur.texteJSON(v) }
        if let t = v.texte, let mot = valeursDetail[t] { return mot }
        return v.chaineJS
    }

    /// `changementsJournal` : seulement les champs qui ont changé, « avant → après ».
    static func changements(_ avant: JSONValeur?, _ apres: JSONValeur?) -> [(String, String)] {
        let a = avant?.objet ?? [:], b = apres?.objet ?? [:]
        var cles: [String] = []
        for k in JSONValeur.clesDansLOrdre(avant) + JSONValeur.clesDansLOrdre(apres) where !cles.contains(k) { cles.append(k) }
        return cles.filter { JSONValeur.texteJSON(a[$0]) != JSONValeur.texteJSON(b[$0]) }
            .map { (libellesDetail[$0] ?? $0, texteValeur(a[$0]) + " → " + texteValeur(b[$0])) }
    }

    /// `lignesDetailJournal` : tout ce que dit une entrée, au toucher. `comptes` : les comptes connus, par identifiant.
    public static func lignesDetail(_ e: EntreeJournal, comptes: [String: CompteAdmin], fuseau: TimeZone = .current) -> [(String, String)] {
        var lignes: [(String, String)] = []
        func ajouter(_ l: String, _ v: String?) { if let v, !v.isEmpty { lignes.append((l, v)) } }
        func texte(_ cle: String) -> String? { e.brut[cle].flatMap { $0.estNul ? nil : $0.chaineJS } }
        let ms = millisecondes(e.brut["fait_le"])
        ajouter("Date", e.brut["fait_le"]?.estVraiJS == true && !ms.isNaN ? dateComplete(ms, fuseau: fuseau) : "")
        let par = ["fait_par", "admin_email", "auteur", "par", "admin"].lazy.compactMap { texte($0) }.first { !$0.isEmpty } ?? ""
        ajouter("Par", par + (e.origine == "utilisateur" ? " (utilisateur)" : ""))
        ajouter("Action", libellesAction[e.action] != nil ? e.action : "")
        ajouter("Cible", texte("cible_libelle"))
        if let id = texte("cible_id"), let c = comptes[id] { ajouter("Compte concerné", c.email ?? "") }
        ajouter("Identifiant", texte("cible_id"))
        ajouter("Motif", texte("motif"))
        var det = e.brut["detail"]
        if let t = det?.texte, let j = try? JSONValeur(json: t), j.estObjetSimple || j.liste != nil { det = j }
        if let d = det, d.estObjetSimple {
            for k in JSONValeur.clesDansLOrdre(d) where k != "avant" && k != "apres" {
                ajouter(libellesDetail[k] ?? k, texteValeur(d[k]))
            }
            if d["avant"]?.estVraiJS == true || d["apres"]?.estVraiJS == true {
                let ch = changements(d["avant"], d["apres"])
                if ch.isEmpty { lignes.append(("Modifications", "aucune valeur changée")) } else { ch.forEach { lignes.append(("Modifié : " + $0.0, $0.1)) } }
            }
        } else if let d = det, !d.estNul, d != .texte("") {
            ajouter("Détail", texteValeur(d))
        }
        let connus: Set<String> = ["id", "action", "fait_le", "fait_par", "admin_email", "auteur", "par", "admin", "cible_id", "cible_libelle", "motif", "detail", "origine", "email", "utilisateur"]
        for k in JSONValeur.clesDansLOrdre(e.brut) where !connus.contains(k) {
            if let v = e.brut[k], !v.estNul, v != .texte("") { ajouter(k, texteValeur(v)) }
        }
        return lignes
    }

    /// La ligne sous le titre d'une entrée : la cible, « par … » pour un utilisateur, le motif.
    public static func resumeEntree(_ e: EntreeJournal) -> String {
        var t = e.brut["cible_libelle"]?.texte ?? ""
        if e.origine == "utilisateur", let m = e.brut["email"]?.texte, !m.isEmpty { t += (t.isEmpty ? "" : " · ") + "par " + m }
        if let m = e.brut["motif"]?.texte, !m.isEmpty { t += (t.isEmpty ? "" : " · ") + "« " + m + " »" }
        return t.isEmpty ? "—" : t
    }

    /// Le journal des deux origines, du plus récent au plus ancien.
    public static func journal(admin: [JSONValeur], utilisateurs: [JSONValeur]) -> [EntreeJournal] {
        let a = admin.enumerated().map { i, l in EntreeJournal(id: "a-" + (l["id"].map { $0.chaineJS } ?? "\(i)") + "-\(i)", brut: l, origine: "admin") }
        let u = utilisateurs.enumerated().map { i, l -> EntreeJournal in
            var o = l.objet ?? [:]
            if o["fait_par"] == nil { o["fait_par"] = l["email"] ?? .nul }
            return EntreeJournal(id: "u-" + (l["id"].map { $0.chaineJS } ?? "\(i)") + "-\(i)", brut: .objet(o), origine: "utilisateur")
        }
        return (a + u).enumerated().sorted { x, y in
            let fx = x.element.faitLe, fy = y.element.faitLe
            if fx != fy { return fy.compare(fx, locale: Locale(identifier: "fr")) == .orderedAscending }
            return x.offset < y.offset
        }.map(\.element)
    }

    // MARK: Les signalements

    /// Le nombre de signalements en attente par compte visé.
    public static func signalementsParCompte(_ liste: [SignalementAdmin]) -> [String: Int] {
        liste.reduce(into: [:]) { $0[$1.cible, default: 0] += 1 }
    }

    /// Les signalements lus dans la table elle-même (sans la fonction du SQL « Administration ») : les noms
    /// d'utilisateur viennent des comptes connus, il n'y a ni bio ni photo.
    public static func signalementsDeLaTable(_ lignes: [JSONValeur], comptes: [String: CompteAdmin]) -> [SignalementAdmin] {
        let nb = lignes.reduce(into: [String: Int]()) { $0[$1["cible"]?.chaineJS ?? "", default: 0] += 1 }
        return lignes.enumerated().map { i, s in
            var o = s.objet ?? [:]
            let cible = s["cible"]?.chaineJS ?? "", auteur = s["auteur"]?.chaineJS ?? ""
            o["auteur_pseudo"] = comptes[auteur]?.pseudo.map { .texte($0) } ?? .nul
            o["cible_pseudo"] = comptes[cible]?.pseudo.map { .texte($0) } ?? .nul
            o["cible_nb"] = .nombre(Double(nb[cible] ?? 1))
            o["cible_statut"] = comptes[cible]?.statut.map { .texte($0) } ?? .nul
            return SignalementAdmin(id: s["id"].map { $0.chaineJS } ?? "s\(i)", brut: .objet(o))
        }
    }

    // MARK: Les erreurs

    public static let libellesTypeErreur = ["synchro": "Synchro", "ia": "IA", "js": "Appli", "photo": "Photo"]
    public static let libellesEcranErreur = ["repas": "Repas du jour", "seance": "Activité", "stats": "Progrès", "reglages": "Profil", "admin": "Administration"]
    public static func libelleTypeErreur(_ t: String?) -> String { libellesTypeErreur[t ?? ""] ?? ((t ?? "").isEmpty ? "Appli" : t!) }
    public static func libelleEcranErreur(_ e: String?) -> String { libellesEcranErreur[e ?? ""] ?? (e ?? "") }

    /// `groupesErreursAdmin` : par sorte et message ; les groupes sans erreur ouverte disparaissent ; les plus
    /// fréquents d'abord, puis les plus récents.
    public static func groupesErreurs(_ lignes: [JSONValeur]) -> [GroupeErreurs] {
        var ordre: [String] = []
        var groupes: [String: (type: String, message: String, lignes: [JSONValeur])] = [:]
        for e in lignes {
            let type = e["type"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "js"
            let message = e["message"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? ""
            let cle = type + "|" + message
            if groupes[cle] == nil { groupes[cle] = (type, message, []); ordre.append(cle) }
            groupes[cle]!.lignes.append(e)
        }
        let tous = ordre.map { cle -> GroupeErreurs in
            let g = groupes[cle]!
            return GroupeErreurs(type: g.type, message: g.message, lignes: g.lignes, ouvertes: g.lignes.filter { !($0["regle_le"]?.estVraiJS ?? false) })
        }.filter { !$0.ouvertes.isEmpty }
        return tous.enumerated().sorted { a, b in
            if a.element.ouvertes.count != b.element.ouvertes.count { return a.element.ouvertes.count > b.element.ouvertes.count }
            let da = a.element.ouvertes[0]["cree_le"]?.chaineJS ?? "", db = b.element.ouvertes[0]["cree_le"]?.chaineJS ?? ""
            if da != db { return da.compare(db, locale: Locale(identifier: "fr")) == .orderedDescending }
            return a.offset < b.offset
        }.map(\.element)
    }

    /// La phrase du haut des erreurs (`rendreErreursAdmin`).
    public static func resumeErreurs(_ lignes: [JSONValeur], maintenant: Double, fuseau: TimeZone = .current) -> String {
        let groupes = groupesErreurs(lignes)
        let ouvertes = groupes.reduce(0) { $0 + $1.ouvertes.count }
        let comptes = Set(groupes.flatMap { $0.ouvertes.map { $0["utilisateur"]?.chaineJS ?? "" } })
        let reglees = lignes.filter { $0["regle_le"]?.estVraiJS ?? false }.count
        if ouvertes > 0 {
            let derniere = groupes.map { $0.ouvertes[0]["cree_le"]?.chaineJS ?? "" }.sorted().last ?? ""
            return accord(ouvertes, "erreur") + " · " + accord(comptes.count, "compte touché", "comptes touchés") + " · dernière " + depuis(.texte(derniere), maintenant: maintenant, fuseau: fuseau)
                + (reglees > 0 ? " · " + accord(reglees, "réglée masquée", "réglées masquées") : "")
        }
        return "Aucune erreur sur cette période." + (reglees > 0 ? " (" + accord(reglees, "réglée masquée", "réglées masquées") + ")" : "")
    }

    /// Les appareils d'un groupe, du plus touché au moins touché (quatre au plus) : « iPhone · Safari ×3 ».
    public static func appareilsErreurs(_ g: GroupeErreurs) -> [String] {
        var ordre: [String] = [], n: [String: Int] = [:]
        for e in g.ouvertes {
            let a = e["appareil"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "Appareil inconnu"
            if n[a] == nil { ordre.append(a) }
            n[a, default: 0] += 1
        }
        return ordre.enumerated().sorted { x, y in n[x.element]! != n[y.element]! ? n[x.element]! > n[y.element]! : x.offset < y.offset }
            .prefix(4).map { $0.element + (n[$0.element]! > 1 ? " ×\(n[$0.element]!)" : "") }
    }

    /// « 2 comptes · dernière il y a 3 h », ou le nom du compte s'il est seul.
    public static func sousTitreErreurs(_ g: GroupeErreurs, comptes: [String: CompteAdmin], maintenant: Double) -> String {
        let touches = Set(g.ouvertes.map { $0["utilisateur"]?.chaineJS ?? "" })
        let derniere = g.ouvertes[0]
        let qui: String
        if touches.count == 1 {
            let id = derniere["utilisateur"]?.chaineJS ?? ""
            qui = comptes[id]?.nom ?? compteSansNom(id)
        } else { qui = accord(touches.count, "compte") }
        return qui + " · dernière " + depuis(derniere["cree_le"], maintenant: maintenant)
    }

    /// Le texte copié par « Copier le détail » (`copierDetailErreurAdmin`).
    public static func detailErreurs(_ g: GroupeErreurs, comptes: [String: CompteAdmin], fuseau: TimeZone = .current) -> String {
        let l = g.ouvertes
        func liste(_ f: (JSONValeur) -> String?) -> String {
            var vus: [String] = []
            for e in l { if let v = f(e), !v.isEmpty, !vus.contains(v) { vus.append(v) } }
            return vus.isEmpty ? "—" : vus.joined(separator: ", ")
        }
        func date(_ e: JSONValeur) -> String {
            let ms = millisecondes(e["cree_le"])
            return ms.isNaN ? "Invalid Date" : dateHeure(ms, fuseau: fuseau)
        }
        let avecDetail = l.first { $0["detail"]?.estVraiJS ?? false }
        let nbComptes: Int = Set(l.map { $0["utilisateur"]?.chaineJS ?? "" }).count
        let premiere: String = "Erreur Askēsis (" + libelleTypeErreur(g.type) + ") : " + g.message
        let fois: String = "\(l.count) fois, " + accord(nbComptes, "compte") + ", du " + date(l[l.count - 1]) + " au " + date(l[0])
        let qui: String = "Comptes : " + liste { e -> String? in
            let id = e["utilisateur"]?.chaineJS ?? ""
            return comptes[id]?.nom ?? compteSansNom(id)
        }
        let appareils: String = "Appareils : " + liste { e -> String? in e["appareil"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } }
        let ecrans: String = "Écrans : " + liste { e -> String? in libelleEcranErreur(e["ecran"]?.texte) }
        let versions: String = "Versions : " + liste { e -> String? in e["version"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } }
        let detail: String = avecDetail.map { "Détail :\n" + ($0["detail"]?.chaineJS ?? "") } ?? ""
        return [premiere, fois, qui, appareils, ecrans, versions, detail].filter { !$0.isEmpty }.joined(separator: "\n")
    }

    // MARK: Le tableau de bord

    /// `rendreTableauAdmin` : le chiffre du jour, les tuiles, l'usage sur 7 jours, les 30 jours d'activité.
    public static func tableau(_ t: JSONValeur) -> TableauAdmin {
        func n(_ v: JSONValeur?) -> Int { Int(MathJS.nombre(v, ou: 0)) }
        func noms(_ l: [String]) -> String { l.prefix(3).map { "@" + $0 }.joined(separator: ", ") + (l.count > 3 ? "…" : "") }
        func delta(_ a: JSONValeur?, _ b: JSONValeur?) -> (String, Int) {
            let d = n(a) - n(b)
            if d == 0 { return ("= vs les 7 jours d’avant", 0) }
            return ((d > 0 ? "▲" : "▼") + " \(abs(d)) vs les 7 jours d’avant", d > 0 ? 1 : -1)
        }
        let enSeance = (t["en_seance"]?.liste ?? []).map { $0["pseudo"].flatMap { $0.estVraiJS ? $0.chaineJS : nil } ?? "?" }
        let nouveaux = (t["nouveaux_7j"]?.liste ?? []).map { $0.chaineJS }
        var tuiles: [TableauAdmin.Tuile] = []
        let s = delta(t["seances_7j"], t["seances_7j_avant"]), r = delta(t["repas_7j"], t["repas_7j_avant"])
        tuiles.append(.init(titre: "Séances · 7 j", valeur: "\(n(t["seances_7j"]))", sous: s.0, sens: s.1, direct: false))
        tuiles.append(.init(titre: "Repas notés · 7 j", valeur: "\(n(t["repas_7j"]))", sous: r.0, sens: r.1, direct: false))
        tuiles.append(.init(titre: "En séance maintenant", valeur: "\(enSeance.count)", sous: enSeance.isEmpty ? "Personne" : noms(enSeance), sens: 0, direct: !enSeance.isEmpty))
        if t["duos_7j"] != nil { tuiles.append(.init(titre: "Séances à deux · 7 j", valeur: "\(n(t["duos_7j"]))", sous: accord(n(t["duos_comptes_7j"]), "compte"), sens: 0, direct: false)) }
        tuiles.append(.init(titre: "Nouveaux comptes · 7 j", valeur: "\(nouveaux.count)", sous: nouveaux.isEmpty ? "Aucun" : noms(nouveaux), sens: 0, direct: false))
        if let pro = t["pro"], pro.estObjetSimple {
            tuiles.append(.init(titre: "Askēsis Pro", valeur: "\(n(pro["total"]))",
                                sous: "\(n(pro["fondateur"])) fondateurs, \(n(pro["payant"])) abonnés" + (n(pro["offert"]) > 0 ? ", \(n(pro["offert"])) offerts" : ""), sens: 0, direct: false))
        }
        let u = t["usage_7j"]?.objet ?? [:]
        let sortes: [(String, String)] = [("Repas", "repas"), ("Musculation", "musculation"), ("Cardio", "cardio"), ("Gymbro", "gymbro")]
        var presentes: [(i: Int, nom: String, n: Int)] = []
        for (i, s) in sortes.enumerated() {
            guard let v = u[s.1], !v.estNul else { continue }
            presentes.append((i: i, nom: s.0, n: n(v)))
        }
        presentes.sort { a, b in a.n != b.n ? a.n > b.n : a.i < b.i }
        let usage: [(nom: String, n: Int)] = presentes.map { (nom: $0.nom, n: $0.n) }
        let parJour = (t["par_jour"]?.liste ?? []).map { TableauAdmin.Jour(jour: $0["jour"]?.chaineJS ?? "", n: n($0["n"])) }
        return TableauAdmin(actifsJour: n(t["actifs_jour"]), actifs7j: n(t["actifs_7j"]), comptes: n(t["comptes"]), parJour: parJour, tuiles: tuiles, usage: usage, enSeance: enSeance)
    }

    /// « lun. 8 déc. · 3 actifs » : la bulle d'une colonne du graphique.
    public static func bulleJour(_ j: TableauAdmin.Jour) -> String {
        guard let num = Jours.numero(j.jour) else { return j.jour + " · \(j.n)" + (j.n > 1 ? " actifs" : " actif") }
        let (a, m, d) = Jours.civil(num)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let jour = cal.date(from: DateComponents(year: a, month: m, day: d, hour: 12)).map { cal.component(.weekday, from: $0) } ?? 1
        return "\(joursCourts[jour - 1]) \(d) \(moisCourts[m - 1]) · \(j.n)" + (j.n > 1 ? " actifs" : " actif")
    }

    // MARK: Le message à tous

    /// Le message à afficher (`chargerAnnonce`) : le plus récent encore en cours, pour tous ou pour les Pro (si le
    /// compte l'est), que la personne n'a pas fermé.
    public static func annonceAffichee(_ lignes: [JSONValeur], fermees: [String], pro: Bool, maintenantMs: Double) -> Annonce? {
        lignes.compactMap(Annonce.init).first { a in
            !a.texte.isEmpty && a.enCours(maintenantMs: maintenantMs) && (!a.pourPro || pro) && !fermees.contains(a.id)
        }
    }

    /// « En ligne jusqu’au mar. 15 déc. · tout le monde ».
    public static func enLigne(_ a: Annonce, fuseau: TimeZone = .current) -> String {
        var t = "En ligne "
        let ms = millisecondes(a.jusqua)
        if a.jusqua.estVraiJS && !ms.isNaN {
            let c = calendrier(fuseau).dateComponents([.weekday, .month, .day], from: Date(timeIntervalSince1970: ms / 1000))
            t += "jusqu’au \(joursCourts[(c.weekday ?? 1) - 1]) \(c.day ?? 1) \(moisCourts[(c.month ?? 1) - 1])"
        } else { t += "sans date de fin" }
        return t + (a.pourPro ? " · comptes Pro" : " · tout le monde")
    }

    // MARK: Import et export

    public static let importMaxOctets = 5 * 1024 * 1024
    public static let importMaxJours = 3700
    static let importMaxAlimentsParRepas = 200
    static let importMaxSportsParJour = 50

    /// `structureValide` : un objet de journées « AAAA-MM-JJ », chacune un objet, ses repas des listes.
    public static func structureValide(_ d: JSONValeur?) -> Bool {
        guard let o = d?.objet else { return false }
        return o.allSatisfy { cle, j in
            guard cle.utf8.count == 10, Array(cle.utf8).enumerated().allSatisfy({ i, c in [4, 7].contains(i) ? c == 45 : (c >= 48 && c <= 57) }) else { return false }
            guard let jo = j.objet else { return false }
            if let m = jo["meals"] {
                guard let mo = m.objet else { return false }
                if !mo.values.allSatisfy({ $0.liste != nil }) { return false }
            }
            if let w = jo["workouts"], w.liste == nil { return false }
            return true
        }
    }

    private static func nombreImporte(_ v: JSONValeur?, _ mini: Double, _ maxi: Double, _ defaut: Double) -> Double {
        let n = (v ?? .nul).nombreJS
        guard v != nil, n.isFinite else { return defaut }
        return Swift.min(maxi, Swift.max(mini, n))
    }
    /// `String(v).slice(0, max)` : coupé en unités UTF-16, comme JavaScript.
    private static func texteImporte(_ v: JSONValeur?, _ max: Int) -> String? {
        guard let v, !v.estNul else { return nil }
        return String(decoding: Array(v.chaineJS.utf16.prefix(max)), as: UTF16.self)
    }

    /// `assainirJourneeImport` : chaque aliment et chaque sport reconstruit à partir de champs bornés.
    public static func assainirJourneeImport(_ brut: JSONValeur) -> JSONValeur {
        var j = brut.objet ?? [:]
        if let meals = j["meals"]?.objet {
            var propres: [String: JSONValeur] = [:]
            for (m, liste) in meals {
                propres[m] = .liste((liste.liste ?? []).prefix(importMaxAlimentsParRepas).map { it in
                    var p: [String: JSONValeur] = [
                        "name": .texte(texteImporte(it["name"], 200).flatMap { $0.isEmpty ? nil : $0 } ?? "Aliment"),
                        "grams": .nombre(nombreImporte(it["grams"], 0, 100_000, 0)),
                        "kcal": .nombre(nombreImporte(it["kcal"], 0, 100_000, 0)),
                        "p": .nombre(nombreImporte(it["p"], 0, 10_000, 0)),
                        "c": .nombre(nombreImporte(it["c"], 0, 10_000, 0)),
                        "f": .nombre(nombreImporte(it["f"], 0, 10_000, 0)),
                        "unite": .texte(it["unite"] == .texte("ml") ? "ml" : "g"),
                    ]
                    if let t = texteImporte(it["code"], 64) { p["code"] = .texte(t) }
                    return .objet(p)
                })
            }
            j["meals"] = .objet(propres)
        }
        if let w = j["workouts"]?.liste {
            j["workouts"] = .liste(w.prefix(importMaxSportsParJour).map { s in
                var p: [String: JSONValeur] = ["type": .texte(texteImporte(s["type"], 60) ?? ""), "time": .nombre(nombreImporte(s["time"], 0, 1440, 0))]
                if let t = texteImporte(s["source"], 30) { p["source"] = .texte(t) }
                if let t = texteImporte(s["nom"], 200) { p["nom"] = .texte(t) }
                if let v = s["seriesFaites"] { p["seriesFaites"] = .nombre(nombreImporte(v, 0, 10_000, 0)) }
                return .objet(p)
            })
        }
        return .objet(j)
    }

    /// `sansIdentifiants` : la clé Gemini et les jetons Withings n'ont rien à faire dans un fichier.
    public static func sansIdentifiants(_ profil: JSONValeur?) -> [String: JSONValeur] {
        var p = profil?.objet ?? [:]
        p["geminiKey"] = nil
        p["withings"] = nil
        return p
    }

    /// Le nom du fichier exporté : « askesis-nom-2026-12-08.json ».
    public static func nomExport(_ nom: String, jour: String) -> String {
        let propre = String(nom.unicodeScalars.map { s -> Character in
            let c = Character(s)
            return (s.isASCII && (c.isLetter || c.isNumber)) || ".@-".contains(c) ? c : "_"
        })
        return "askesis-\(propre)-\(jour).json"
    }

    // MARK: Abonnement et objectif adapté

    /// `abonnementProValide`.
    public static func proValide(_ a: JSONValeur?, maintenantMs: Double) -> Bool {
        guard let a, a.estObjetSimple else { return false }
        guard ["actif", "essai", "annule", "impaye"].contains(a["statut"]?.texte ?? "") else { return false }
        guard let fin = a["fin"], fin.estVraiJS else { return true }
        let ms = millisecondes(fin)
        return !ms.isNaN && ms > maintenantMs
    }

    /// Le libellé de l'abonnement (`afficherProAdmin`) : « Gratuit », « Membre fondateur », « Pro offert »,
    /// « Annuel · actif · fin 08/12/2027 ».
    public static func libellePro(_ a: JSONValeur?, fuseau: TimeZone = .current) -> String {
        guard let a, a.estObjetSimple else { return "Gratuit" }
        switch a["formule"]?.texte {
        case "fondateur": return "Membre fondateur"
        case "offert": return "Pro offert"
        default:
            var t = (a["formule"]?.texte == "an" ? "Annuel" : "Mensuel") + " · " + (a["statut"].map { $0.estNul ? "null" : $0.chaineJS } ?? "undefined")
            let ms = millisecondes(a["fin"])
            if a["fin"]?.estVraiJS == true && !ms.isNaN {
                let c = calendrier(fuseau).dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: ms / 1000))
                t += " · fin " + String(format: "%02d/%02d/%d", c.day ?? 1, c.month ?? 1, c.year ?? 1970)
            }
            return t
        }
    }

    /// Une semaine de l'objectif adapté d'un compte (`afficherAjustementAdmin`).
    public struct SemaineAjustee: Equatable, Sendable, Identifiable {
        public var id: String { semaine }
        public let semaine: String
        public let ajustement: String
        public let reelle: String
        public let formule: String
        public let joursPesees: String
    }

    /// L'historique de l'objectif adapté (le plus récent en haut), et la phrase du bas.
    public static func ajustements(_ profil: JSONValeur?) -> (semaines: [SemaineAjustee], note: String) {
        let p = profil?.objet ?? [:]
        let h = Array((p["ajustements"]?.liste ?? []).reversed())
        let etat = "Réglage : " + (p["ajustementBalance"] == .bool(false) ? "désactivé par l'utilisateur" : "activé") + " ; ne s'applique qu'avec Pro."
        if h.isEmpty { return ([], etat + " Aucune semaine enregistrée : il faut Pro, 10 jours de repas notés et 4 pesées.") }
        func fr(_ v: JSONValeur?) -> String {
            guard let v, !v.estNul else { return "—" }
            let n = v.nombreJS
            return n.isNaN ? "NaN" : JSONValeur.nombreFr(n, decimales: 3)
        }
        let semaines = h.map { x -> SemaineAjustee in
            let l = x["l"]?.chaineJS ?? ""
            let k = MathJS.nombre(x["k"], ou: 0)
            let kcal = (k > 0 ? "+" : k < 0 ? "−" : "") + JSONValeur.nombreFr(abs(k), decimales: 3) + " kcal"
            let date: String = {
                guard let num = Jours.numero(String(l.prefix(10))) else { return l }
                let (_, m, d) = Jours.civil(num)
                return "\(d) \(moisCourts[m - 1])"
            }()
            return SemaineAjustee(semaine: date + (x["rec"]?.estVraiJS == true ? "*" : ""), ajustement: kcal, reelle: fr(x["r"]), formule: fr(x["f"]), joursPesees: fr(x["j"]) + " · " + fr(x["p"]))
        }
        return (semaines, etat + (h.contains { $0["rec"]?.estVraiJS == true } ? " * semaine reconstituée à partir des données déjà notées." : ""))
    }
}

extension JSONValeur {
    /// Le texte JSON d'une valeur, les clés dans l'ordre où elles sont rangées (pour comparer et afficher).
    static func texteJSON(_ v: JSONValeur?) -> String {
        guard let v else { return "undefined" }
        return v.json
    }

    /// Les clés d'un objet dans l'ordre où le serveur les rend (celui de `jsonb` : les plus courtes d'abord, puis octet
    /// par octet) — l'ordre que le site affiche.
    static func clesDansLOrdre(_ v: JSONValeur?) -> [String] {
        (v?.objet.map { Array($0.keys) } ?? []).sorted { a, b in
            let ua = Array(a.utf8), ub = Array(b.utf8)
            return ua.count != ub.count ? ua.count < ub.count : ua.lexicographicallyPrecedes(ub)
        }
    }
}
