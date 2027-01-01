import Foundation
import Observation

/// « Réglages musculation » (`muscu-reglages-modal`) : les seuils de chaque zone de volume muscle par muscle, le RIR
/// demandé après chaque série, le repos par défaut, le pas de charge de chaque matériel. Ils vivent dans le profil
/// (`zonesPerso`, `demanderRir`, `reposDefaut`, `incrementsCharge`) : ils partent avec lui vers le serveur.
@MainActor
@Observable
public final class ModeleReglagesMuscu {
    public struct LigneZone: Equatable, Sendable, Identifiable {
        public var id: String { groupe }
        public let groupe: String
        public let nom: String
        public let mv: Int
        public let mev: Int
        public let mav: Int
        public let mrv: Int
        /// Les seuils ne sont plus ceux par défaut : le bouton « valeurs par défaut » apparaît.
        public let perso: Bool

        public subscript(zone: String) -> Int {
            switch zone {
            case "mv": return mv
            case "mev": return mev
            case "mav": return mav
            default: return mrv
            }
        }
    }

    public struct LigneIncrement: Equatable, Sendable, Identifiable {
        public var id: String { materiel }
        public let materiel: String
        public let nom: String
        public let valeur: Double
        public let parDefaut: Double
    }

    /// Les durées de repos proposées (secondes).
    public static let repos = [60, 90, 120, 180]
    public static let reposParDefaut = 90

    @ObservationIgnored private let application: Application
    public private(set) var zones: [LigneZone] = []
    public private(set) var increments: [LigneIncrement] = []
    public private(set) var rirDemande = true
    public private(set) var reposDefaut = ModeleReglagesMuscu.reposParDefaut
    /// Ce que la dernière saisie a de faux (seuils qui n'augmentent pas) ; vide sinon.
    public private(set) var erreur = ""

    public init(application: Application) {
        self.application = application
        relire()
    }

    private var profil: [String: JSONValeur] { application.depot?.coffre.profil ?? [:] }

    private func relire() {
        let p = profil
        zones = Bibliotheque.groupes.compactMap { g in
            guard let s = ZonesVolume.seuils(g.cle, profil: p) else { return nil }
            let perso = MathJS.vrai(p["zonesPerso"]?[g.cle]) && p["zonesPerso"]?[g.cle]?.objet != nil
            return LigneZone(groupe: g.cle, nom: g.nom, mv: Int(s.mv), mev: Int(s.mev), mav: Int(s.mav), mrv: Int(s.mrv), perso: perso)
        }
        increments = Bibliotheque.materiels.map { m in
            LigneIncrement(materiel: m.cle, nom: Bibliotheque.nomMaterielEntier(m.cle), valeur: Bibliotheque.increment(m.cle, profil: p), parDefaut: m.increment)
        }
        rirDemande = p["demanderRir"] != .bool(false)
        reposDefaut = Int(MathJS.nombre(p["reposDefaut"], ou: Double(Self.reposParDefaut)))
    }

    // MARK: Zones de volume

    /// Change un seuil d'un muscle (`modifierZonePerso`) : entier, et les quatre doivent aller en augmentant, de 1 à 40.
    /// Faux : rien n'est gardé et `erreur` le dit.
    public func modifierZone(_ groupe: String, _ zone: String, _ valeur: String) {
        guard let d = ZonesVolume.defauts[groupe], let actuel = ZonesVolume.seuils(groupe, profil: profil), ZonesVolume.ordre.contains(zone) else { return }
        var z = ["mv": actuel.mv, "mev": actuel.mev, "mav": actuel.mav, "mrv": actuel.mrv]
        z[zone] = MathJS.arrondi(MathJS.nombre(.texte(valeur)))
        let mv = z["mv"]!, mev = z["mev"]!, mav = z["mav"]!, mrv = z["mrv"]!
        guard mv >= 1, mv < mev, mev < mav, mav < mrv, mrv <= 40 else {
            erreur = "\(Bibliotheque.nomGroupe(groupe)) : les seuils doivent aller en augmentant (entretien < progression < zone idéale < trop), de 1 à 40 séries."
            relire()
            return
        }
        erreur = ""
        let identique = mv == d.mv && mev == d.mev && mav == d.mav && mrv == d.mrv
        application.depot?.modifierProfil { p in
            var perso = p["zonesPerso"]?.objet ?? [:]
            if identique { perso.removeValue(forKey: groupe) } else { perso[groupe] = .objet(["mv": .nombre(mv), "mev": .nombre(mev), "mav": .nombre(mav), "mrv": .nombre(mrv)]) }
            p["zonesPerso"] = perso.isEmpty ? nil : .objet(perso)
        }
        relire()
    }

    /// Un muscle revient à ses seuils par défaut, ou tous (`groupe` absent).
    public func reinitialiserZones(_ groupe: String? = nil) {
        erreur = ""
        application.depot?.modifierProfil { p in
            if let groupe {
                var perso = p["zonesPerso"]?.objet ?? [:]
                perso.removeValue(forKey: groupe)
                p["zonesPerso"] = perso.isEmpty ? nil : .objet(perso)
            } else {
                p["zonesPerso"] = nil
            }
        }
        relire()
    }

    public var zonesPersonnalisees: Bool { zones.contains { $0.perso } }

    // MARK: Séance

    /// Demander le RIR après chaque série (`modifierDemandeRir`) : « oui » est l'état par défaut, il n'est pas écrit.
    public func demanderRir(_ oui: Bool) {
        application.depot?.modifierProfil { p in p["demanderRir"] = oui ? nil : .bool(false) }
        relire()
    }

    public func choisirRepos(_ secondes: Int) {
        application.depot?.modifierProfil { p in p["reposDefaut"] = .nombre(Double(secondes)) }
        relire()
    }

    /// Change le pas de charge d'un matériel (`modifierIncrementCharge`) : de 0 à 50 kg, 0 = pas de proposition. Une valeur
    /// hors limites est ignorée ; la valeur par défaut n'est pas écrite.
    public func modifierIncrement(_ materiel: String, _ valeur: String) {
        let v = MathJS.nombre(.texte(valeur.replacingOccurrences(of: ",", with: ".")))
        guard let defaut = Bibliotheque.materiels.first(where: { $0.cle == materiel })?.increment, v.isFinite, v >= 0, v <= 50 else {
            relire()
            return
        }
        application.depot?.modifierProfil { p in
            var perso = p["incrementsCharge"]?.objet ?? [:]
            if v == defaut { perso.removeValue(forKey: materiel) } else { perso[materiel] = .nombre(v) }
            p["incrementsCharge"] = perso.isEmpty ? nil : .objet(perso)
        }
        relire()
    }
}
